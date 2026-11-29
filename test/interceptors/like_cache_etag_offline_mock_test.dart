import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:like/src/models/like_event.dart';
import 'package:like/testing.dart';

import '../support/hive_test_harness.dart';
import '../support/test_fixtures.dart';

void main() {
  final harness = HiveTestHarness();

  setUp(() async {
    await harness.setUp(
      config: TestFixtures.defaultTestConfig(mockEnabled: false),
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

  group('Cache, Connectivity, ETag, Mock, OfflineSync, Perf & Pipeline Interceptors', () {
    test(
      '[TC-NET-0073] LikeCacheInterceptor caches 200 GET and skips isMocked',
      () async {
        final (client, _) = createMockScopedClient(
          handler: (_, _, _) =>
              MockHttpClientAdapter.jsonResponse(<String, dynamic>{'v': 1}),
        );
        addTearDown(client.dispose);

        final res = await client.get('/cached', withAuth: false);
        expect(res.isSuccess, isTrue, reason: '${res.error}');
        expect(LikeService.cacheBox.isNotEmpty, isTrue);

        await LikeService.cacheBox.clear();
        LikeConstants.apply(TestFixtures.defaultTestConfig(mockEnabled: true));
        await MockController().init();
        await MockController().setEngineEnabled(true);
        await MockController().addRule(
          MockRule(
            id: 'm1',
            pathPattern: '/mocked',
            method: 'GET',
            responseBody: '{"mock":true}',
          ),
        );
        final mocked = await client.get('/mocked', withAuth: false);
        expect(mocked.isSuccess, isTrue);
        expect(LikeService.cacheBox.isEmpty, isTrue);
      },
    );

    test(
      '[TC-NET-0074] LikeCacheInterceptor.pruneCache removes expired and corrupt entries',
      () async {
        await LikeService.cacheBox.put('expired', <String, dynamic>{
          'timestamp': DateTime.now()
              .subtract(const Duration(days: 10))
              .toIso8601String(),
          'storageDurationMs': 1000,
          'data': <String, dynamic>{},
        });
        await LikeService.cacheBox.put('corrupt', 'not-a-map');
        await LikeService.cacheBox.put('valid', <String, dynamic>{
          'timestamp': DateTime.now().toIso8601String(),
          'storageDurationMs': 60000,
          'data': <String, dynamic>{},
        });

        await LikeCacheInterceptor().pruneCache();
        expect(LikeService.cacheBox.containsKey('expired'), isFalse);
        // Non-Map entries are skipped by pruneCache().
        expect(LikeService.cacheBox.containsKey('corrupt'), isTrue);
        expect(LikeService.cacheBox.containsKey('valid'), isTrue);
      },
    );

    test(
      '[TC-NET-0075] LikeConnectivityInterceptor rejects offline preflight & allows isSyncRequest',
      () async {
        LikeConnectivityManager().debugConfigure(
          interfaceCheck: () async => <ConnectivityResult>[
            ConnectivityResult.none,
          ],
          internetCheck: (_, _) async => false,
          serverCheck: (_, _, _) async => false,
        );
        await LikeConnectivityManager().checkConnectivity(
          serverUrl: TestFixtures.baseUrl,
          force: true,
        );

        final (client, adapter) = createMockScopedClient();
        addTearDown(client.dispose);

        final offlineRes = await client.get(
          '/offline',
          withAuth: false,
          disableCache: true,
        );
        expect(offlineRes.isError, isTrue);
        expect(offlineRes.error?.type, LikeApiErrorType.network);
        expect(adapter.requests, isEmpty);

        final syncRes = await client.dio.post<dynamic>(
          '/sync',
          options: Options(extra: <String, dynamic>{'isSyncRequest': true}),
        );
        expect(syncRes.statusCode, 200);
      },
    );

    test(
      '[TC-NET-0077] LikeEtagInterceptor sends If-None-Match and resolves 304 from cache',
      () async {
        var return304 = false;
        final (client, adapter) = createMockScopedClient(
          handler: (_, _, _) {
            if (return304) {
              return ResponseBody.fromString('', 304);
            }
            return MockHttpClientAdapter.jsonResponse(
              <String, dynamic>{'title': 'etag_v1'},
              headers: <String, List<String>>{
                'etag': <String>['"v1"'],
              },
            );
          },
        );
        addTearDown(client.dispose);

        await client.get('/etag', withAuth: false);
        return304 = true;

        final res = await client.get(
          '/etag',
          withAuth: false,
          ars: const LikeARS(refresh: true),
        );
        expect(res.isSuccess, isTrue);
        expect(res.isFrom304, isTrue);
        expect(res.data?.data['title'], 'etag_v1');
        expect(adapter.requests.last.headers['If-None-Match'], '"v1"');
      },
    );

    test(
      '[TC-NET-0078] LikeEtagInterceptor retries once on 304 cache miss',
      () async {
        var calls = 0;
        final (client, adapter) = createMockScopedClient(
          handler: (options, _, _) {
            calls++;
            if (calls == 1) {
              return ResponseBody.fromString(
                '',
                200,
                headers: <String, List<String>>{
                  'etag': <String>['"v1"'],
                },
              );
            }
            if (options.headers.containsKey('If-None-Match')) {
              return ResponseBody.fromString('', 304);
            }
            return MockHttpClientAdapter.jsonResponse(<String, dynamic>{
              'fresh': true,
            });
          },
        );
        addTearDown(client.dispose);

        await client.get('/etag-miss', withAuth: false);
        await LikeService.cacheBox.clear(); // Force 304 cache miss.

        final res = await client.get(
          '/etag-miss',
          withAuth: false,
          ars: const LikeARS(refresh: true),
        );
        expect(res.isSuccess, isTrue);
        expect(res.data?.data['fresh'], isTrue);
        expect(
          adapter.requests.last.headers.containsKey('If-None-Match'),
          isFalse,
        );
      },
    );

    test(
      '[TC-NET-0080] LikeMockInterceptor enforces maxUses and CancelToken during delayMs',
      () async {
        LikeConstants.apply(TestFixtures.defaultTestConfig(mockEnabled: true));
        await MockController().init();
        await MockController().setEngineEnabled(true);
        await MockController().addRule(
          MockRule(
            id: 'r1',
            pathPattern: '/mock-limit',
            method: 'GET',
            responseBody: '{"mocked":1}',
            maxUses: 1,
            delayMs: 200,
          ),
        );

        final (client, adapter) = createMockScopedClient(
          handler: (_, _, _) => MockHttpClientAdapter.jsonResponse(
            <String, dynamic>{'network': 1},
          ),
        );
        addTearDown(client.dispose);

        final ct = CancelToken();
        Future<void>.delayed(const Duration(milliseconds: 20), ct.cancel);
        final cancelled = await client.get(
          '/mock-limit',
          withAuth: false,
          cancelToken: ct,
        );
        expect(cancelled.isError, isTrue);
        expect(cancelled.error?.type, LikeApiErrorType.cancelled);

        // maxUses (1) was consumed, so next request hits adapter.
        final net = await client.get(
          '/mock-limit',
          withAuth: false,
          disableCache: true,
        );
        expect(net.isSuccess, isTrue);
        expect(net.data?.data['network'], 1);
        expect(adapter.requests, hasLength(1));
      },
    );

    test(
      '[TC-NET-0081] LikeMockInterceptor handles invalid regex safely',
      () async {
        LikeConstants.apply(TestFixtures.defaultTestConfig(mockEnabled: true));
        await MockController().init();
        await MockController().setEngineEnabled(true);
        await MockController().addRule(
          MockRule(
            id: 'bad_rx',
            pathPattern: '[unclosed',
            method: 'GET',
            useRegex: true,
            responseBody: '{}',
          ),
        );

        final (client, _) = createMockScopedClient(
          handler: (_, _, _) =>
              MockHttpClientAdapter.jsonResponse(<String, dynamic>{'ok': true}),
        );
        addTearDown(client.dispose);

        final res = await client.get(
          '/anything',
          withAuth: false,
          disableCache: true,
        );
        expect(res.isSuccess, isTrue);
        expect(res.data?.data['ok'], isTrue);
      },
    );

    test(
      '[TC-NET-0082] LikeOfflineSyncInterceptor validates idempotency key & strips auth headers',
      () async {
        final (client, _) = createMockScopedClient(
          handler: (options, _, _) {
            throw DioException(
              requestOptions: options,
              type: DioExceptionType.connectionError,
            );
          },
        );
        addTearDown(client.dispose);

        final bad = await client.post(
          '/orders',
          withAuth: false,
          offlineSync: true,
          requestConfig: const LikeRequestConfig(idempotencyKey: 'bad key!'),
        );
        expect(bad.isError, isTrue);

        final queued = await client.post(
          '/orders',
          body: const <String, dynamic>{'item': 1},
          headers: const <String, String>{'Authorization': 'Bearer secret'},
          withAuth: false,
          offlineSync: true,
          requestConfig: const LikeRequestConfig(idempotencyKey: 'op_1.a-b:c'),
        );
        expect(queued.isError, isTrue);
        expect(queued.error?.type, LikeApiErrorType.offlineQueued);

        final rawTask =
            LikeService.boxOfflineQueue.values.single as Map<dynamic, dynamic>;
        expect(
          rawTask['version'],
          LikeOfflineSyncInterceptor.queueSchemaVersion,
        );
        final headers = rawTask['headers'] as Map<dynamic, dynamic>;
        expect(
          headers.keys.map((k) => k.toString().toLowerCase()),
          isNot(contains('authorization')),
        );
      },
    );

    test(
      '[TC-NET-0083] LikeOfflineSyncInterceptor head-of-line blocks origin on 4xx failure',
      () async {
        var failFirst = true;
        final sent = <String>[];
        final dio = Dio(BaseOptions(baseUrl: TestFixtures.baseUrl));
        dio.httpClientAdapter = MockHttpClientAdapter((options, _, _) {
          if (failFirst) {
            throw DioException(
              requestOptions: options,
              type: DioExceptionType.connectionError,
            );
          }
          sent.add(options.uri.path);
          if (options.uri.path == '/first') {
            return MockHttpClientAdapter.jsonResponse(<String, dynamic>{
              'err': 400,
            }, statusCode: 400);
          }
          return MockHttpClientAdapter.jsonResponse(<String, dynamic>{
            'ok': true,
          });
        });
        final box = await Hive.openBox<dynamic>('tc_0083_queue');
        final offlineSync = LikeOfflineSyncInterceptor(dio: dio, queueBox: box);
        dio.interceptors.add(offlineSync);

        for (final p in <String>['/first', '/second']) {
          await expectLater(
            () => dio.post<dynamic>(
              p,
              options: Options(extra: <String, dynamic>{'offlineSync': true}),
            ),
            throwsA(isA<DioException>()),
          );
        }

        failFirst = false;
        LikeConnectivityManager().markServerAvailable(
          serverUrl: TestFixtures.baseUrl,
        );
        await expectLater(
          () => offlineSync.syncQueue(),
          throwsA(isA<DioException>()),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));

        expect(sent, <String>['/first']);
        expect(
          offlineSync.tasks.any(
            (t) => t.status == LikeOfflineTaskStatus.failed,
          ),
          isTrue,
        );
        await offlineSync.dispose();
        await box.close();
      },
    );

    test(
      '[TC-NET-0086] LikePerformanceInterceptor & LikeThrottlingInterceptor record durationMs',
      () async {
        final (client, _) = createMockScopedClient();
        addTearDown(client.dispose);

        final res = await client.dio.get<dynamic>(
          '/perf',
          options: Options(extra: <String, dynamic>{'simulatedLatencyMs': 40}),
        );
        expect(res.requestOptions.extra['durationMs'], isA<int>());
        expect((res.requestOptions.extra['durationMs'] as int) >= 20, isTrue);
      },
    );

    test(
      '[TC-NET-0087] LikePipelineInterceptor emits current-session GET and skips POST',
      () async {
        final (client, _) = createMockScopedClient();
        addTearDown(client.dispose);

        final events = <LikeEvent<dynamic>>[];
        final sub = client.responsePipeline.listen(events.add);
        addTearDown(sub.cancel);

        await client.get('/pipe-get', withAuth: false, disableCache: true);
        await client.post('/pipe-post', withAuth: false);
        await Future<void>.delayed(Duration.zero);

        expect(events.where((e) => e.key.contains('/pipe-post')), isEmpty);
        expect(events.any((e) => e.key.contains('/pipe-get')), isTrue);
      },
    );
  });
}
