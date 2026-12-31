import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:like/testing.dart';
import '../support/hive_test_harness.dart';
import '../support/test_fixtures.dart';

void main() {
  final harness = HiveTestHarness();
  final config = TestFixtures.defaultTestConfig().copyWith(
    automaticConnectivityChecksEnabled: false,
    backgroundSyncEnabled: false,
    maxAutoRetries: 0,
    cacheAuthenticatedGets: false,
  );
  Future<void> setup({bool cacheEnabled = true, bool offlineEnabled = true}) =>
      harness.setUp(
        config: config.copyWith(
          cacheEnabled: cacheEnabled,
          offlineSyncEnabled: offlineEnabled,
        ),
      );

  tearDown(() async => harness.tearDown());

  DioException offline(RequestOptions o) =>
      DioException(requestOptions: o, type: DioExceptionType.connectionError);

  test(
    'unified cacheFallbackEnabled returns successful marked cache fallback',
    () async {
      await harness.setUp(
        config: config.copyWith(
          cacheEnabled: true,
          offlineSyncEnabled: false,
          cacheFallbackEnabled: true,
        ),
      );
      final (warmClient, _) = createMockScopedClient(
        handler: (_, _, _) =>
            MockHttpClientAdapter.jsonResponse({'value': 'cached'}),
      );
      addTearDown(warmClient.dispose);
      final warm = await warmClient.get(
        '/fallback',
        singleFetch: true,
        resetSingleFetch: true,
      );
      expect(warm.isSuccess, isTrue);

      final (failingClient, _) = createMockScopedClient(
        handler: (options, _, _) => MockHttpClientAdapter.jsonResponse({
          'error': 'server down',
        }, statusCode: 503),
      );
      addTearDown(failingClient.dispose);
      final fallback = await failingClient.get(
        '/fallback',
        singleFetch: true,
        resetSingleFetch: true,
      );

      expect(fallback.isSuccess, isTrue);
      expect(fallback.data?.data['value'], 'cached');
      expect(fallback.isFromCache, isTrue);
      expect(fallback.isCacheFallback, isTrue);
      final state = fallback.toStateResponse();
      expect(state.state, LikeState.success);
      expect(state.isCacheFallback, isTrue);
      expect(state.error, isNull);
    },
  );

  test('legacy error and exception config flags enable unified fallback', () {
    expect(config.copyWith(cacheOnError: true).cacheFallbackEnabled, isTrue);
    expect(
      config.copyWith(cacheOnException: true).cacheFallbackEnabled,
      isTrue,
    );
    expect(
      config.copyWith(cacheFallbackEnabled: false).cacheFallbackEnabled,
      isFalse,
    );
  });

  test('offline persistence is independent of response caching', () async {
    await setup(cacheEnabled: false);
    final (client, _) = createMockScopedClient(
      handler: (o, _, _) => throw offline(o),
    );
    addTearDown(client.dispose);
    final result = await client.post(
      '/messages',
      body: {'text': 'offline'},
      offlineSync: true,
    );
    expect(result.error?.type, LikeApiErrorType.offlineQueued);
    expect(LikeService.boxOfflineQueue.length, 1);
    expect(Hive.isBoxOpen(config.boxApiCache), isFalse);
  });

  test(
    'explicit offlineSync survives unrelated ARS flags and persists to Hive',
    () async {
      await setup();
      final (client, _) = createMockScopedClient(
        handler: (o, _, _) => throw offline(o),
      );
      addTearDown(client.dispose);
      final result = await client.post(
        '/messages?channel=chat',
        body: {'text': 'offline'},
        offlineSync: true,
        ars: const LikeARS(disableCache: true),
      );
      expect(result.error?.type, LikeApiErrorType.offlineQueued);
      final entry = Map.from(LikeService.boxOfflineQueue.values.single as Map);
      expect(
        Uri.parse(entry['url'] as String).queryParameters['channel'],
        'chat',
      );
      await LikeService.boxOfflineQueue.flush();
      expect(LikeService.boxOfflineQueue.length, 1);
    },
  );

  test(
    'known offline preflight persists POST without reaching transport',
    () async {
      await harness.setUp(
        config: config.copyWith(automaticConnectivityChecksEnabled: true),
      );
      LikeConnectivityManager().debugConfigure(
        interfaceCheck: () async => [ConnectivityResult.none],
        internetCheck: (_, _) async => false,
        serverCheck: (_, _, _) async => false,
      );
      LikeConnectivityManager().markServerUnavailable(
        serverUrl: TestFixtures.baseUrl,
      );
      final (client, adapter) = createMockScopedClient();
      addTearDown(client.dispose);
      final result = await client.post(
        '/messages',
        body: {'text': 'offline'},
        offlineSync: true,
      );
      expect(result.error?.type, LikeApiErrorType.offlineQueued);
      expect(adapter.requests, isEmpty);
      expect(LikeService.boxOfflineQueue.length, 1);
    },
  );

  test(
    'authenticated request without owner reports why it was not queued',
    () async {
      await setup();
      final (client, _) = createMockScopedClient(
        config: const LikeClientConfig(baseUrl: TestFixtures.baseUrl),
        handler: (o, _, _) => throw offline(o),
      );
      addTearDown(client.dispose);
      final result = await client.post(
        '/messages',
        withAuth: true,
        offlineSync: true,
      );
      expect(result.error?.transportReason, 'offline_queue_session_required');
      expect(LikeService.boxOfflineQueue.isEmpty, isTrue);
    },
  );

  test(
    'disabled offline configuration never claims a mutation was queued',
    () async {
      await setup(offlineEnabled: false);
      final (client, _) = createMockScopedClient(
        handler: (o, _, _) => throw offline(o),
      );
      addTearDown(client.dispose);
      final result = await client.post('/messages', offlineSync: true);
      expect(result.error?.transportReason, 'offline_queue_disabled');
      expect(result.error?.type, isNot(LikeApiErrorType.offlineQueued));
    },
  );

  test('network-only GET cannot populate memory cache', () async {
    await setup();
    final (client, adapter) = createMockScopedClient();
    addTearDown(client.dispose);
    await client.get('/private', disableCache: true);
    await client.get('/private', sessionStale: true);
    expect(adapter.requests.length, 2);
  });

  test('cancelled read cannot resolve from memory cache', () async {
    await setup();
    final (client, _) = createMockScopedClient();
    addTearDown(client.dispose);
    await client.get('/private', sessionStale: true);
    final result = await client.get(
      '/private',
      sessionStale: true,
      cancelToken: CancelToken()..cancel(),
    );
    expect(result.error?.type, LikeApiErrorType.cancelled);
  });

  test('Accept-Language variants are distinct in memory and disk', () async {
    await setup();
    final (client, adapter) = createMockScopedClient(
      handler: (o, _, _) => MockHttpClientAdapter.jsonResponse({
        'lang': o.headers['Accept-Language'],
      }),
    );
    addTearDown(client.dispose);
    await client.get(
      '/translated',
      headers: {'Accept-Language': 'en'},
      sessionStale: true,
    );
    final result = await client.get(
      '/translated',
      headers: {'Accept-Language': 'ta'},
      sessionStale: true,
    );
    expect(result.data?.data['lang'], 'ta');
    final english = await client.get(
      '/translated',
      headers: {'Accept-Language': 'en'},
      singleFetch: true,
    );
    expect(english.data?.data['lang'], 'en');
    expect(adapter.requests.length, 2);
  });

  test('HTTP no-store cannot populate memory or persisted cache', () async {
    await setup();
    final (client, adapter) = createMockScopedClient(
      handler: (o, _, _) => MockHttpClientAdapter.jsonResponse(
        {'ok': true},
        headers: {
          'cache-control': ['no-store'],
        },
      ),
    );
    addTearDown(client.dispose);
    await client.get('/secret', sessionStale: true);
    await client.get('/secret', sessionStale: true, singleFetch: true);
    expect(adapter.requests.length, 2);
    expect(LikeService.cacheBox.isEmpty, isTrue);
  });

  test('L2 hit preserves representation headers', () async {
    await setup();
    final (client, adapter) = createMockScopedClient(
      handler: (o, _, _) => MockHttpClientAdapter.jsonResponse(
        {'ok': true},
        headers: {
          'x-version': ['v1'],
        },
      ),
    );
    addTearDown(client.dispose);
    await client.get('/metadata');
    final result = await client.get('/metadata', singleFetch: true);
    expect(adapter.requests.length, 1);
    expect(result.data?.headers.value('x-version'), 'v1');
  });

  test('explicit networkOnly policy bypasses L1 and L2', () async {
    await setup();
    final (client, adapter) = createMockScopedClient();
    addTearDown(client.dispose);
    await client.get('/policy', sessionStale: true);
    await client.get(
      '/policy',
      requestConfig: const LikeRequestConfig(
        cachePolicy: LikeCachePolicy.networkOnly,
      ),
    );
    expect(adapter.requests.length, 2);
  });

  test('API cache byte budget evicts least recently accessed entry', () async {
    await harness.setUp(
      config: config.copyWith(
        cacheEnabled: true,
        offlineSyncEnabled: true,
        maxApiCacheMB: 0.0007,
      ),
    );
    LikeService.resetCacheStats();

    Future<void> persist(String path) async {
      final options = RequestOptions(
        method: 'GET',
        baseUrl: TestFixtures.baseUrl,
        path: path,
        extra: {
          LikeSessionIdentity.scopeKey: 'budget-test',
          LikeSessionIdentity.currentKey: () => true,
        },
      );
      final response = Response(
        requestOptions: options,
        data: {'value': 'x' * 45},
        statusCode: 200,
      );
      expect(LikeSessionIdentity.canCacheResponse(response), isTrue);
      await LikeService.saveResponseToCache(response);
    }

    await persist('/a');
    expect(
      LikeService.cacheBox.isNotEmpty,
      isTrue,
      reason: 'first response must persist',
    );
    await persist('/b');
    final keyA = LikeSessionIdentity.forRequest(
      RequestOptions(
        method: 'GET',
        baseUrl: TestFixtures.baseUrl,
        path: '/a',
        extra: {
          LikeSessionIdentity.scopeKey: 'budget-test',
          LikeSessionIdentity.currentKey: () => true,
        },
      ),
    );
    final keyB = LikeSessionIdentity.forRequest(
      RequestOptions(
        method: 'GET',
        baseUrl: TestFixtures.baseUrl,
        path: '/b',
        extra: {LikeSessionIdentity.scopeKey: 'budget-test'},
      ),
    );
    expect(
      LikeService.cacheBox.length,
      2,
      reason: 'budget should fit two entries',
    );
    final entryA = Map<String, dynamic>.from(
      LikeService.cacheBox.get(keyA) as Map,
    );
    await LikeService.cacheBox.put(keyA, {
      ...entryA,
      'lastAccessed': 999999999999999,
    });
    final entryB = Map<String, dynamic>.from(
      LikeService.cacheBox.get(keyB) as Map,
    );
    await LikeService.cacheBox.put(keyB, {...entryB, 'lastAccessed': 1});
    await persist('/c');

    final keyC = LikeSessionIdentity.forRequest(
      RequestOptions(
        method: 'GET',
        baseUrl: TestFixtures.baseUrl,
        path: '/c',
        extra: {LikeSessionIdentity.scopeKey: 'budget-test'},
      ),
    );
    expect(LikeService.cacheBox.containsKey(keyA), isTrue);
    expect(LikeService.cacheBox.containsKey(keyB), isFalse);
    expect(LikeService.cacheBox.containsKey(keyC), isTrue);
    final stats = LikeService.cacheStats;
    expect(stats.writes, 3);
    expect(stats.evictions, 1);
    expect(stats.bytes, lessThanOrEqualTo(0.0007 * 1024 * 1024));
  });

  test('expired L2 entry is deleted on read', () async {
    await setup();
    final (client, _) = createMockScopedClient();
    addTearDown(client.dispose);
    await client.get('/expires');
    final key = LikeSessionIdentity.forRequest(
      RequestOptions(
        method: 'GET',
        baseUrl: TestFixtures.baseUrl,
        path: '/expires',
        extra: {LikeSessionIdentity.scopeKey: client.sessionScope.key},
      ),
    );
    final entry = Map<String, dynamic>.from(
      LikeService.cacheBox.get(key) as Map,
    );
    entry['timestamp'] = DateTime.now()
        .subtract(const Duration(days: 8))
        .toIso8601String();
    await LikeService.cacheBox.put(key, entry);
    await LikeService.fetchResponseFromCache(
      RequestOptions(
        method: 'GET',
        baseUrl: TestFixtures.baseUrl,
        path: '/expires',
        extra: {LikeSessionIdentity.scopeKey: client.sessionScope.key},
      ),
    );
    expect(LikeService.cacheBox.containsKey(key), isFalse);
  });

  test('cacheOnly never reaches the network on a cache miss', () async {
    await setup();
    final (client, adapter) = createMockScopedClient();
    addTearDown(client.dispose);
    final result = await client.get(
      '/missing',
      requestConfig: const LikeRequestConfig(
        cachePolicy: LikeCachePolicy.cacheOnly,
      ),
    );
    expect(result.isSuccess, isFalse);
    expect(adapter.requests, isEmpty);
  });
}
