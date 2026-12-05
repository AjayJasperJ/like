import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart';
import 'package:like/src/services/like_connectivity_manager.dart';

import '../support/hive_test_harness.dart';

class _TestNotifier extends ChangeNotifier with LikeChangeNotifier {}

class _RealHttpOverrides extends HttpOverrides {}

void main() {
  const mealDbBaseUrl = 'https://www.themealdb.com/api/json/v1/1';
  const searchPath = '/search.php';
  const lookupPath = '/lookup.php';

  final harness = HiveTestHarness();

  setUp(() async {
    await harness.setUp(
      config: LikeConfig(
        projectName: 'mealdb_ars_test',
        baseUrl: mealDbBaseUrl,
        enableLogging: false,
        silentConsole: true,
        staleWhileRevalidateEnabled: true,
        offlineSyncEnabled: true,
      ),
    );
    LikeConnectivityManager().debugConfigure(
      interfaceCheck: () async => <ConnectivityResult>[ConnectivityResult.wifi],
      internetCheck: (_, _) async => true,
      serverCheck: (_, _, _) async => true,
    );
  });

  tearDown(() async {
    await harness.tearDown();
  });

  group('LikeARS Live MealDB Matrix (1-by-1 & Combined)', () {
    test('1. Default LikeARS hits live MealDB and returns meal data', () async {
      await HttpOverrides.runWithHttpOverrides(() async {
        final client = LikeClient(baseUrl: mealDbBaseUrl);
        addTearDown(client.dispose);

        final res = await client.get(
          searchPath,
          query: {'s': 'Arrabiata'},
          ars: const LikeARS(),
        );
        expect(res.isSuccess, isTrue, reason: res.error?.message);
        expect(res.isFromCache, isFalse);
        final meals = res.data?.data['meals'] as List<dynamic>?;
        expect(meals, isNotNull);
        expect(meals!.first['strMeal'], contains('Arrabiata'));
      }, _RealHttpOverrides());
    });

    test('2. singleFetch & resetSingleFetch (L2 disk cache)', () async {
      await HttpOverrides.runWithHttpOverrides(() async {
        final client = LikeClient(baseUrl: mealDbBaseUrl);
        addTearDown(client.dispose);

        // First call -> network + saves to L2
        final r1 = await client.get(
          lookupPath,
          query: {'i': '52772'},
          ars: const LikeARS(singleFetch: true),
        );
        expect(r1.isSuccess, isTrue);
        expect(r1.isFromCache, isFalse);

        // Second call with singleFetch: true -> served from L2 cache
        final r2 = await client.get(
          lookupPath,
          query: {'i': '52772'},
          ars: const LikeARS(singleFetch: true),
        );
        expect(r2.isSuccess, isTrue);
        expect(r2.isFromCache, isTrue);

        // Third call with resetSingleFetch: true -> bypasses L2 singleFetch and hits network
        final r3 = await client.get(
          lookupPath,
          query: {'i': '52772'},
          ars: const LikeARS(singleFetch: true, resetSingleFetch: true),
        );
        expect(r3.isSuccess, isTrue);
        expect(r3.isFromCache, isFalse);
      }, _RealHttpOverrides());
    });

    test('3. sessionStale & resetSessionStale (L1 RAM cache)', () async {
      await HttpOverrides.runWithHttpOverrides(() async {
        final client = LikeClient(baseUrl: mealDbBaseUrl);
        addTearDown(client.dispose);

        final r1 = await client.get(
          searchPath,
          query: {'s': 'Teriyaki'},
          ars: const LikeARS(sessionStale: true),
        );
        expect(r1.isSuccess, isTrue);
        expect(r1.isFromCache, isFalse);

        // Second call -> L1 RAM cache hit
        final r2 = await client.get(
          searchPath,
          query: {'s': 'Teriyaki'},
          ars: const LikeARS(sessionStale: true),
        );
        expect(r2.isSuccess, isTrue);
        expect(r2.isFromCache, isTrue);

        // resetSessionStale: true -> clears L1 registry key and fetches from network
        final r3 = await client.get(
          searchPath,
          query: {'s': 'Teriyaki'},
          ars: const LikeARS(sessionStale: true, resetSessionStale: true),
        );
        expect(r3.isSuccess, isTrue);
        expect(r3.isFromCache, isFalse);
      }, _RealHttpOverrides());
    });

    test(
      '4. staleWhileRevalidate returns cache immediately + revalidation Future',
      () async {
        await HttpOverrides.runWithHttpOverrides(() async {
          final client = LikeClient(baseUrl: mealDbBaseUrl);
          addTearDown(client.dispose);

          // Seed L2 cache
          final seed = await client.get(
            searchPath,
            query: {'s': 'Lasagne'},
            ars: const LikeARS(),
          );
          expect(seed.isSuccess, isTrue);
          expect(seed.isFromCache, isFalse);

          // SWR call -> instant cached response + background revalidation Future
          final swr = await client.get(
            searchPath,
            query: {'s': 'Lasagne'},
            ars: const LikeARS(staleWhileRevalidate: true),
          );
          expect(swr.isSuccess, isTrue);
          expect(swr.isFromCache, isTrue);
          expect(swr.isFromStaleWhileRevalidate, isTrue);
          expect(swr.revalidation, isNotNull);

          final fresh = await swr.revalidation!;
          expect(fresh.isSuccess, isTrue);
        }, _RealHttpOverrides());
      },
    );

    test('5. disableCache bypasses L1, L2, and SWR', () async {
      await HttpOverrides.runWithHttpOverrides(() async {
        final client = LikeClient(baseUrl: mealDbBaseUrl);
        addTearDown(client.dispose);

        await client.get(
          searchPath,
          query: {'s': 'Carbonara'},
          ars: const LikeARS(sessionStale: true, singleFetch: true),
        );

        final r2 = await client.get(
          searchPath,
          query: {'s': 'Carbonara'},
          ars: const LikeARS(
            disableCache: true,
            sessionStale: true,
            singleFetch: true,
            staleWhileRevalidate: true,
          ),
        );
        expect(r2.isSuccess, isTrue);
        expect(r2.isFromCache, isFalse);
      }, _RealHttpOverrides());
    });

    test(
      '6. deduplicate: true cancels earlier in-flight GET; deduplicate: false allows both',
      () async {
        await HttpOverrides.runWithHttpOverrides(() async {
          final client = LikeClient(baseUrl: mealDbBaseUrl);
          addTearDown(client.dispose);

          // deduplicate: true (Take-Latest)
          final f1 = client.get(
            searchPath,
            query: {'s': 'Curry'},
            ars: const LikeARS(disableCache: true, deduplicate: true),
          );
          final f2 = client.get(
            searchPath,
            query: {'s': 'Curry'},
            ars: const LikeARS(disableCache: true, deduplicate: true),
          );
          final resPair = await Future.wait([f1, f2]);
          expect(resPair[0].error?.type, LikeApiErrorType.cancelled);
          expect(resPair[1].isSuccess, isTrue);

          // deduplicate: false -> both complete without cancelling each other
          final f3 = client.get(
            searchPath,
            query: {'s': 'Soup'},
            ars: const LikeARS(disableCache: true, deduplicate: false),
          );
          final f4 = client.get(
            searchPath,
            query: {'s': 'Soup'},
            ars: const LikeARS(disableCache: true, deduplicate: false),
          );
          final resBoth = await Future.wait([f3, f4]);
          expect(resBoth[0].isSuccess, isTrue);
          expect(resBoth[1].isSuccess, isTrue);
        }, _RealHttpOverrides());
      },
    );

    test(
      '7. LikeChangeNotifier ARS flags: skip, refresh, checkAvailability + Zone ARS inheritance',
      () async {
        await HttpOverrides.runWithHttpOverrides(() async {
          final client = LikeClient(baseUrl: mealDbBaseUrl);
          final notifier = _TestNotifier();
          addTearDown(() {
            notifier.dispose();
            client.dispose();
          });

          final states = <LikeState>[];
          notifier.addListener(() {
            states.add(notifier.stateOf<dynamic>('meal').state);
          });

          // Initial fetch
          await notifier.load<dynamic>(
            key: 'meal',
            ars: const LikeARS(singleFetch: true),
            action: (ct, ars) =>
                client.get(lookupPath, query: {'i': '52772'}, cancelToken: ct),
          );
          expect(
            states,
            containsAllInOrder([LikeState.loading, LikeState.success]),
          );
          states.clear();

          // skip: true -> skips entirely when already success with data
          await notifier.load<dynamic>(
            key: 'meal',
            ars: const LikeARS(skip: true),
            action: (ct, ars) => throw StateError('should not execute'),
          );
          expect(states, isEmpty);

          // refresh: true -> emits refreshing (sticky data) instead of loading
          await notifier.load<dynamic>(
            key: 'meal',
            ars: const LikeARS(refresh: true, disableCache: true),
            action: (ct, ars) =>
                client.get(lookupPath, query: {'i': '52772'}, cancelToken: ct),
          );
          expect(states.first, LikeState.refreshing);
          expect(states.last, LikeState.success);
          states.clear();

          // checkAvailability: true -> emits refreshing (silent loading) when data exists
          await notifier.load<dynamic>(
            key: 'meal',
            ars: const LikeARS(checkAvailability: true, disableCache: true),
            action: (ct, ars) =>
                client.get(lookupPath, query: {'i': '52772'}, cancelToken: ct),
          );
          expect(states.first, LikeState.refreshing);
          expect(states.last, LikeState.success);
        }, _RealHttpOverrides());
      },
    );

    test(
      '8. offlineSync: true queues failed mutation on network error',
      () async {
        LikeClient.reset();
        final offlineClient = LikeClient(baseUrl: 'https://127.0.0.1:1');
        addTearDown(() {
          offlineClient.dispose();
          LikeClient.reset();
        });

        await HttpOverrides.runWithHttpOverrides(() async {
          final res = await offlineClient.post(
            '/offline-test',
            body: {'meal': 'Arrabiata'},
            ars: const LikeARS(offlineSync: true),
          );
          expect(res.isSuccess, isFalse);
          expect(LikeService.boxOfflineQueue.isNotEmpty, isTrue);
        }, _RealHttpOverrides());
      },
    );

    test(
      '9. Multiple ARS flags combined simultaneously without interrupting',
      () async {
        await HttpOverrides.runWithHttpOverrides(() async {
          final client = LikeClient(baseUrl: mealDbBaseUrl);
          final notifier = _TestNotifier();
          addTearDown(() {
            notifier.dispose();
            client.dispose();
          });

          // Combined: staleWhileRevalidate + sessionStale + singleFetch + deduplicate + refresh
          final r1 = await notifier.load<dynamic>(
            key: 'combo',
            ars: const LikeARS(
              staleWhileRevalidate: true,
              sessionStale: true,
              singleFetch: true,
              deduplicate: true,
              refresh: true,
            ),
            action: (ct, ars) => client.get(
              searchPath,
              query: {'s': 'Biryani'},
              cancelToken: ct,
            ),
          );
          expect(r1.isSuccess, isTrue);
          expect(r1.data, isNotNull);
        }, _RealHttpOverrides());
      },
    );
  });
}
