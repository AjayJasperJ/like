import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/testing.dart';

import '../support/test_fixtures.dart';

void main() {
  setUp(() async {
    await resetAllLikeGlobals(closeBoxes: true);
    LikeConnectivityManager().debugConfigure(
      interfaceCheck: () async => <ConnectivityResult>[ConnectivityResult.wifi],
      internetCheck: (_, _) async => true,
      serverCheck: (_, _, _) async => true,
    );
  });

  tearDown(() async {
    await resetAllLikeGlobals(closeBoxes: true);
  });

  group('LikeAuthInterceptor & LikeRetryInterceptor (MOD-NET-0035, 0044)', () {
    test(
      '[TC-NET-0069] LikeAuthInterceptor injects Bearer, x-api-key, and Idempotency-Key',
      () async {
        final dio = Dio(BaseOptions(baseUrl: TestFixtures.baseUrl));
        final adapter = MockHttpClientAdapter();
        dio.httpClientAdapter = adapter;
        dio.interceptors.add(
          LikeAuthInterceptor(dio: dio, authConfig: TestFixtures.authConfig()),
        );

        await dio.get<dynamic>(
          '/private',
          options: Options(
            extra: <String, dynamic>{'withAuth': true, 'idempotencyKey': 'k1'},
          ),
        );

        final req = adapter.requests.single;
        expect(req.headers['Authorization'], 'Bearer tok_1');
        expect(req.headers['x-api-key'], 'key_1');
        expect(req.headers['Idempotency-Key'], 'k1');
      },
    );

    test(
      '[TC-NET-0070] LikeAuthInterceptor coalesces 401 refresh and guards unsafe POST replay',
      () async {
        var refreshCalls = 0;
        var token = 'tok_1';
        final dio = Dio(BaseOptions(baseUrl: TestFixtures.baseUrl));
        final adapter = MockHttpClientAdapter((options, _, _) {
          if (options.headers['Authorization'] == 'Bearer tok_1') {
            return MockHttpClientAdapter.jsonResponse(<String, dynamic>{
              'error': 'expired',
            }, statusCode: 401);
          }
          return MockHttpClientAdapter.jsonResponse(<String, dynamic>{
            'ok': true,
          });
        });
        dio.httpClientAdapter = adapter;
        dio.interceptors.add(
          LikeSessionInterceptor(() => const LikeSessionScope()),
        );
        dio.interceptors.add(
          LikeAuthInterceptor(
            dio: dio,
            authConfig: TestFixtures.authConfig(
              getToken: () => token,
              refreshToken: () async {
                refreshCalls++;
                await Future<void>.delayed(const Duration(milliseconds: 20));
                token = 'tok_2';
                return token;
              },
            ),
          ),
        );

        final results = await Future.wait(<Future<Response<dynamic>>>[
          dio.get<dynamic>(
            '/p1',
            options: Options(extra: <String, dynamic>{'withAuth': true}),
          ),
          dio.get<dynamic>(
            '/p2',
            options: Options(extra: <String, dynamic>{'withAuth': true}),
          ),
          dio.get<dynamic>(
            '/p3',
            options: Options(extra: <String, dynamic>{'withAuth': true}),
          ),
        ]);
        expect(results.every((r) => r.statusCode == 200), isTrue);
        expect(refreshCalls, 1);

        // Unsafe POST without Idempotency-Key must NOT replay after 401.
        token = 'tok_1';
        await expectLater(
          () => dio.post<dynamic>(
            '/orders',
            options: Options(extra: <String, dynamic>{'withAuth': true}),
          ),
          throwsA(isA<DioException>()),
        );
        expect(refreshCalls, 1);
      },
    );

    test(
      '[TC-NET-0071] LikeAuthInterceptor retries 429 using Retry-After',
      () async {
        var attempts = 0;
        final dio = Dio(BaseOptions(baseUrl: TestFixtures.baseUrl));
        dio.httpClientAdapter = MockHttpClientAdapter((_, _, _) {
          attempts++;
          if (attempts == 1) {
            return ResponseBody.fromString(
              '{"error":"rate"}',
              429,
              headers: <String, List<String>>{
                Headers.contentTypeHeader: <String>[Headers.jsonContentType],
                'retry-after': <String>['0'],
              },
            );
          }
          return MockHttpClientAdapter.jsonResponse(<String, dynamic>{
            'ok': true,
          });
        });
        dio.interceptors.add(
          LikeSessionInterceptor(() => const LikeSessionScope()),
        );
        dio.interceptors.add(
          LikeAuthInterceptor(
            dio: dio,
            retryPolicy: LikeRetryPolicy(random: () => 0.0),
          ),
        );

        final res = await dio.get<dynamic>('/limited');
        expect(res.statusCode, 200);
        expect(attempts, 2);
      },
    );

    test(
      '[TC-NET-0072] LikeAuthInterceptor calls onLogout when refresh returns null',
      () async {
        var logoutCalls = 0;
        final dio = Dio(BaseOptions(baseUrl: TestFixtures.baseUrl));
        dio.httpClientAdapter = MockHttpClientAdapter(
          (_, _, _) => MockHttpClientAdapter.jsonResponse(<String, dynamic>{
            'error': 'unauthorized',
          }, statusCode: 401),
        );
        dio.interceptors.add(
          LikeSessionInterceptor(() => const LikeSessionScope()),
        );
        dio.interceptors.add(
          LikeAuthInterceptor(
            dio: dio,
            authConfig: TestFixtures.authConfig(
              refreshToken: () async => null,
              onLogout: ({int? statusCode, bool force = false}) {
                logoutCalls++;
              },
            ),
          ),
        );

        await expectLater(
          () => dio.get<dynamic>(
            '/private',
            options: Options(extra: <String, dynamic>{'withAuth': true}),
          ),
          throwsA(isA<DioException>()),
        );
        expect(logoutCalls, 1);
      },
    );

    test(
      '[TC-NET-0088] LikeRetryInterceptor retries idempotent GET up to maxAutoRetries, skips POST',
      () async {
        LikeConstants.apply(
          TestFixtures.defaultTestConfig().copyWith(
            maxAutoRetries: 2,
            retryDelays: const <int>[0, 0],
          ),
        );

        var getAttempts = 0;
        var postAttempts = 0;
        final dio = Dio(BaseOptions(baseUrl: TestFixtures.baseUrl));
        dio.httpClientAdapter = MockHttpClientAdapter((options, _, _) {
          if (options.method == 'GET') {
            getAttempts++;
            if (getAttempts < 3) {
              throw DioException(
                requestOptions: options,
                type: DioExceptionType.connectionTimeout,
              );
            }
            return MockHttpClientAdapter.jsonResponse(<String, dynamic>{
              'ok': true,
            });
          }
          postAttempts++;
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionTimeout,
          );
        });
        dio.interceptors.add(
          LikeRetryInterceptor(
            dio: dio,
            policy: LikeRetryPolicy(random: () => 0.0),
          ),
        );

        final res = await dio.get<dynamic>('/retry');
        expect(res.statusCode, 200);
        expect(getAttempts, 3);

        await expectLater(
          () => dio.post<dynamic>('/no-retry'),
          throwsA(isA<DioException>()),
        );
        expect(postAttempts, 1);
      },
    );

    test(
      '[TC-NET-0089] LikeRetryInterceptor aborts backoff when CancelToken cancels',
      () async {
        LikeConstants.apply(
          TestFixtures.defaultTestConfig().copyWith(
            maxAutoRetries: 3,
            retryDelays: const <int>[2],
          ),
        );

        var attempts = 0;
        final dio = Dio(BaseOptions(baseUrl: TestFixtures.baseUrl));
        dio.httpClientAdapter = MockHttpClientAdapter((options, _, _) {
          attempts++;
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionTimeout,
          );
        });
        dio.interceptors.add(
          LikeRetryInterceptor(
            dio: dio,
            policy: LikeRetryPolicy(random: () => 0.0),
          ),
        );

        final ct = CancelToken();
        Future<void>.delayed(const Duration(milliseconds: 50), ct.cancel);
        await expectLater(
          () => dio.get<dynamic>('/slow-retry', cancelToken: ct),
          throwsA(isA<DioException>()),
        );
        expect(attempts, 1);
      },
    );
    test('scoped custom interceptors survive LikeClient.copyWith', () async {
      final custom = InterceptorsWrapper(
        onRequest: (options, handler) {
          options.headers['X-App-Interceptor'] = 'present';
          handler.next(options);
        },
      );
      final scoped = LikeClient.scoped(LikeClientConfig(
        baseUrl: TestFixtures.baseUrl,
        authConfig: const LikeAuthConfig(
          mode: LikeAuthMode.applicationManaged,
        ),
        interceptors: [custom],
      ));
      final copied = scoped.copyWith(baseUrl: 'https://copy.example.test');
      expect(scoped.dio.interceptors, contains(same(custom)));
      expect(copied.dio.interceptors, contains(same(custom)));
      scoped.dispose();
      copied.dispose();
    });

    test('managed credentials are stripped from untrusted origins', () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'));
      final adapter = MockHttpClientAdapter();
      dio.httpClientAdapter = adapter;
      dio.interceptors.add(LikeAuthInterceptor(
        dio: dio,
        authConfig: LikeAuthConfig(
          trustedOrigins: const {'https://auth.example.test'},
          getToken: () async => 'managed-token',
          getApiKey: () async => 'managed-key',
        ),
      ));

      await dio.get<dynamic>(
        '/private',
        options: Options(extra: {'withAuth': true}),
      );
      await dio.get<dynamic>(
        'https://untrusted.example/private',
        options: Options(
          extra: {'withAuth': true},
          headers: {'Authorization': 'Bearer caller-token', 'x-api-key': 'caller-key'},
        ),
      );
      await dio.get<dynamic>(
        'https://auth.example.test/private',
        options: Options(extra: {'withAuth': true}),
      );

      expect(adapter.requests[0].headers['Authorization'], 'Bearer managed-token');
      expect(adapter.requests[0].headers['x-api-key'], 'managed-key');
      expect(adapter.requests[1].headers.containsKey('Authorization'), isFalse);
      expect(adapter.requests[1].headers.containsKey('x-api-key'), isFalse);
      expect(adapter.requests[2].headers['Authorization'], 'Bearer managed-token');
      dio.close(force: true);
    });

    test('session switch during refresh prevents retry with the old session', () async {
      var currentScope = 'user-a';
      var logoutCalls = 0;
      final refreshStarted = Completer<void>();
      final releaseRefresh = Completer<String?>();
      final dio = Dio(BaseOptions(baseUrl: TestFixtures.baseUrl));
      final adapter = MockHttpClientAdapter((options, _, _) =>
          MockHttpClientAdapter.jsonResponse({'unauthorized': true}, statusCode: 401));
      dio.httpClientAdapter = adapter;
      dio.interceptors.add(LikeAuthInterceptor(
        dio: dio,
        authConfig: LikeAuthConfig(
          getToken: () async => 'old-token',
          refreshToken: () {
            if (!refreshStarted.isCompleted) refreshStarted.complete();
            return releaseRefresh.future;
          },
          onLogout: ({statusCode, force = false}) { logoutCalls++; },
        ),
      ));

      final request = dio.get<dynamic>(
        '/private',
        options: Options(extra: {
          'withAuth': true,
          LikeSessionIdentity.scopeKey: 'user-a',
          LikeSessionIdentity.currentKey: () => currentScope == 'user-a',
        }),
      );
      await refreshStarted.future;
      currentScope = 'user-b';
      releaseRefresh.complete('new-token');
      try {
        await request;
        fail('the original 401 should be returned');
      } on DioException {
        // No replay occurs after ownership changes during refresh.
      }
      expect(adapter.requests, hasLength(1));
      expect(logoutCalls, 0);
      dio.close(force: true);
    });

    test('applicationManaged leaves credentials and 401 lifecycle to app interceptors', () async {
      var tokenReads = 0;
      var refreshCalls = 0;
      var logoutCalls = 0;
      final registry = LikeRequestRegistry();
      final auth = LikeAuthConfig(
        mode: LikeAuthMode.applicationManaged,
        getToken: () { tokenReads++; return 'like-token'; },
        refreshToken: () { refreshCalls++; return 'refreshed'; },
        onLogout: ({statusCode, force = false}) { logoutCalls++; },
      );
      final dio = LikeClientFactory.create(
        baseUrl: TestFixtures.baseUrl,
        registry: registry,
        authConfig: auth,
        customInterceptors: [
          InterceptorsWrapper(onRequest: (options, handler) {
            options.headers['Authorization'] = 'App custom-token';
            handler.next(options);
          }),
        ],
      );
      final adapter = MockHttpClientAdapter((options, _, _) {
        expect(options.headers['Authorization'], 'App custom-token');
        return MockHttpClientAdapter.jsonResponse(
          {'unauthorized': true},
          statusCode: 401,
        );
      });
      dio.httpClientAdapter = adapter;
      try {
        await dio.get<dynamic>(
          '/private',
          options: Options(extra: {'withAuth': true}),
        );
      } on DioException {
        // The app owns 401 recovery and chooses how to handle this response.
      }
      expect(tokenReads, 0);
      expect(refreshCalls, 0);
      expect(logoutCalls, 0);
      expect(adapter.requests, hasLength(1));
      dio.close(force: true);
      registry.dispose();
    });

  });
}
