import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/testing.dart';

import '../support/hive_test_harness.dart';
import '../support/test_fixtures.dart';

void main() {
  final harness = HiveTestHarness();

  setUp(() async {
    await harness.setUp(
      config: TestFixtures.defaultTestConfig(
        extraBaseUrls: const <String, String>{
          'alt': 'https://alt.example.test',
        },
        cacheOnOffline: true,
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

  group('LikeClient HTTP, Cache, Dedup & Lifecycle (MOD-NET-0017, 0020)', () {
    test(
      '[TC-NET-0028] LikeClient get/post/put/patch/delete execute and decode JSON',
      () async {
        final (client, adapter) = createMockScopedClient(
          handler: (options, _, _) => MockHttpClientAdapter.jsonResponse(
            <String, dynamic>{'method': options.method, 'path': options.path},
          ),
        );
        addTearDown(client.dispose);

        for (final call in <Future<LikeApiResult<Response>> Function()>[
          () => client.get('/items', withAuth: false, disableCache: true),
          () => client.post(
            '/items',
            body: <String, dynamic>{'a': 1},
            withAuth: false,
          ),
          () => client.put(
            '/items/1',
            body: <String, dynamic>{'a': 2},
            withAuth: false,
          ),
          () => client.patch(
            '/items/1',
            body: <String, dynamic>{'a': 3},
            withAuth: false,
          ),
          () => client.delete('/items/1', withAuth: false),
        ]) {
          final res = await call();
          expect(res.isSuccess, isTrue);
          expect(res.data?.data, isA<Map<String, dynamic>>());
        }
        expect(adapter.requests.map((r) => r.method).toList(), <String>[
          'GET',
          'POST',
          'PUT',
          'PATCH',
          'DELETE',
        ]);
      },
    );

    test(
      '[TC-NET-0029] LikeClient.scoped isolates sessionScope, origin, and registry',
      () async {
        final (c1, _) = createMockScopedClient(
          config: TestFixtures.scopedClientConfig(
            baseUrl: 'https://one.test',
            sessionScope: const LikeSessionScope(
              environment: 'dev',
              accountId: 'u1',
            ),
          ),
        );
        final (c2, _) = createMockScopedClient(
          config: TestFixtures.scopedClientConfig(
            baseUrl: 'https://two.test',
            sessionScope: const LikeSessionScope(
              environment: 'dev',
              accountId: 'u2',
            ),
          ),
        );
        addTearDown(() {
          c1.dispose();
          c2.dispose();
        });

        await c1.get('/profile', withAuth: false);
        expect(c1.origin, 'https://one.test');
        expect(c2.origin, 'https://two.test');
        expect(c1.sessionScope.accountId, 'u1');
        expect(c2.sessionScope.accountId, 'u2');
      },
    );

    test(
      '[TC-NET-0030] LikeClient.get staleWhileRevalidate returns cached data and revalidates',
      () async {
        var version = 1;
        final (client, _) = createMockScopedClient(
          handler: (_, _, _) => MockHttpClientAdapter.jsonResponse(
            <String, dynamic>{'v': version},
          ),
        );
        addTearDown(client.dispose);

        final first = await client.get('/feed', withAuth: false);
        expect(first.isSuccess, isTrue);
        expect(first.data?.data['v'], 1);

        version = 2;
        final swr = await client.get(
          '/feed',
          withAuth: false,
          staleWhileRevalidate: true,
        );
        expect(swr.isSuccess, isTrue);
        expect(swr.isFromStaleWhileRevalidate, isTrue);
        expect(swr.data?.data['v'], 1);
        expect(swr.revalidation, isNotNull);

        final fresh = await swr.revalidation!;
        expect(fresh.isSuccess, isTrue);
        expect(fresh.data?.data['v'], 2);
      },
    );

    test(
      '[TC-NET-0031] LikeClient.get take-latest deduplication cancels earlier in-flight GET',
      () async {
        var count = 0;
        final firstStarted = Completer<void>();
        final firstGate = Completer<void>();
        final (client, _) = createMockScopedClient(
          handler: (options, _, cancelFuture) async {
            count++;
            if (count == 1) {
              if (!firstStarted.isCompleted) firstStarted.complete();
              await Future.any(<Future<void>>[firstGate.future, ?cancelFuture]);
            }
            return MockHttpClientAdapter.jsonResponse(<String, dynamic>{
              'n': count,
            });
          },
        );
        addTearDown(client.dispose);

        final f1 = client.get('/slow', withAuth: false, disableCache: true);
        await firstStarted.future;
        final f2 = client.get('/slow', withAuth: false, disableCache: true);

        final r1 = await f1;
        final r2 = await f2;
        if (!firstGate.isCompleted) firstGate.complete();

        expect(r1.isError, isTrue);
        expect(r1.error?.type, LikeApiErrorType.cancelled);
        expect(r2.isSuccess, isTrue);
      },
    );

    test(
      '[TC-NET-0032] LikeClient.get resolves namedBaseUrl and decodes >100 KB payload',
      () async {
        final big = TestFixtures.largeJsonPayload();
        final (client, adapter) = createMockScopedClient(
          handler: (_, _, _) => MockHttpClientAdapter.jsonResponse(big),
        );
        addTearDown(client.dispose);

        final res = await client.get(
          '/big',
          withAuth: false,
          disableCache: true,
          requestConfig: TestFixtures.requestConfigOverride,
        );
        expect(res.isSuccess, isTrue);
        expect(adapter.requests.single.uri.host, 'alt.example.test');
        expect((res.data?.data as List<dynamic>).length, 2500);
      },
    );

    test(
      '[TC-NET-0033] LikeClient._handleSuccess maps malformed 200 JSON to LikeApiResult.error',
      () async {
        final (client, _) = createMockScopedClient(
          handler: (_, _, _) => ResponseBody.fromString('{invalid_json', 200),
        );
        addTearDown(client.dispose);

        final res = await client.get(
          '/bad',
          withAuth: false,
          disableCache: true,
        );
        expect(res.isError, isTrue);
        expect(res.error?.type, LikeApiErrorType.unknown);
      },
    );

    test(
      '[TC-NET-0034] LikeClient.multipart uploads MultipartBytesFile cleanly',
      () async {
        final (client, adapter) = createMockScopedClient();
        addTearDown(client.dispose);

        final res = await client.multipart(
          '/upload',
          fields: const <String, String>{'title': 'pic'},
          files: TestFixtures.multipartFiles(),
          withAuth: false,
        );
        expect(res.isSuccess, isTrue);
        expect(adapter.requests.single.data, isA<FormData>());
      },
    );

    test(
      '[TC-NET-0035] LikeClient.post invalidates tagged L2 cache entries',
      () async {
        var version = 1;
        final (client, _) = createMockScopedClient(
          handler: (options, _, _) => MockHttpClientAdapter.jsonResponse(
            <String, dynamic>{'v': version},
          ),
        );
        addTearDown(client.dispose);

        await client.get(
          '/posts',
          withAuth: false,
          requestConfig: const LikeRequestConfig(cacheTags: <String>['posts']),
        );
        version = 2;
        await client.post(
          '/posts',
          body: const <String, dynamic>{'title': 'new'},
          withAuth: false,
          requestConfig: const LikeRequestConfig(
            invalidates: <String>['posts'],
          ),
        );

        final after = await client.get('/posts', withAuth: false);
        expect(after.isSuccess, isTrue);
        expect(after.data?.data['v'], 2);

        // BUG-NET-0005: multipart() must also invalidate tags on success.
        version = 3;
        await client.multipart(
          '/posts',
          fields: const <String, String>{'title': 'multi'},
          withAuth: false,
          requestConfig: const LikeRequestConfig(
            invalidates: <String>['posts'],
          ),
        );
        final afterMultipart = await client.get('/posts', withAuth: false);
        expect(afterMultipart.isSuccess, isTrue);
        expect(afterMultipart.data?.data['v'], 3);
      },
    );

    test(
      '[TC-NET-0036] LikeClient notifySync and notifyRefresh emit on streams',
      () async {
        final (client, _) = createMockScopedClient();
        addTearDown(client.dispose);

        final refreshes = <String>[];
        final syncs = <String>[];
        final s1 = client.refreshStream.listen(refreshes.add);
        final s2 = client.syncStream.listen((e) => syncs.add(e.path));
        addTearDown(() async {
          await s1.cancel();
          await s2.cancel();
        });

        client.notifyRefresh('/posts');
        client.notifySync('/posts', const <String, dynamic>{'id': 1});
        await Future<void>.delayed(Duration.zero);

        expect(refreshes, contains('/posts'));
        expect(syncs, contains('/posts'));
      },
    );

    test(
      '[TC-NET-0037] LikeClient.get resiliency fallback returns L2 cache on network error',
      () async {
        var fail = false;
        final (client, _) = createMockScopedClient(
          handler: (options, _, _) {
            if (fail) {
              throw DioException(
                requestOptions: options,
                type: DioExceptionType.connectionError,
                error: 'offline',
              );
            }
            return MockHttpClientAdapter.jsonResponse(<String, dynamic>{
              'cached': true,
            });
          },
        );
        addTearDown(client.dispose);

        final seeded = await client.get('/resilient', withAuth: false);
        expect(seeded.isSuccess, isTrue);

        fail = true;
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
        final fallback = await client.get(
          '/resilient',
          withAuth: false,
          ars: const LikeARS(refresh: true),
        );
        // Note: refresh: true bypasses preflight cache, hitting network error -> L2 fallback.
        expect(fallback.isSuccess, isTrue);
        expect(fallback.isResiliencyFallback, isTrue);
        expect(fallback.isFromCache, isTrue);
      },
    );

    test(
      '[TC-NET-0038] LikeClient.copyWith updates baseUrl without mutating original',
      () {
        final (client, _) = createMockScopedClient();
        addTearDown(client.dispose);

        final copied = client.copyWith(baseUrl: 'https://v2.example.test');
        addTearDown(copied.dispose);

        expect(client.origin, TestFixtures.baseUrl);
        expect(copied.origin, 'https://v2.example.test');
      },
    );

    test(
      '[TC-NET-0039] LikeClient.dispose closes streams and clears registry',
      () async {
        final (client, adapter) = createMockScopedClient();
        var done = false;
        client.refreshStream.listen((_) {}, onDone: () => done = true);

        client.dispose();
        await Future<void>.delayed(Duration.zero);
        expect(done, isTrue);
        expect(adapter.closed, isTrue);

        // BUG-NET-0007: LikeClient.reset() must dispose the previous singleton.
        final singleton = LikeClient();
        var singletonDone = false;
        singleton.refreshStream.listen(
          (_) {},
          onDone: () => singletonDone = true,
        );
        LikeClient.reset();
        await Future<void>.delayed(Duration.zero);
        expect(singletonDone, isTrue);
      },
    );
  });
}
