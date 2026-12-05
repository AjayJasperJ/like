import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:like/src/interceptors/like_logger_interceptor.dart';
import 'package:like/testing.dart';

import '../support/hive_test_harness.dart';
import '../support/test_fixtures.dart';

class _RecReqHandler extends RequestInterceptorHandler {
  RequestOptions? nextOptions;
  DioException? rejectedError;
  Response<dynamic>? resolvedResponse;

  @override
  void next(RequestOptions requestOptions) => nextOptions = requestOptions;

  @override
  void reject(
    DioException error, [
    bool callFollowingErrorInterceptor = false,
  ]) => rejectedError = error;

  @override
  void resolve(
    Response<dynamic> response, [
    bool callFollowingResponseInterceptor = false,
  ]) => resolvedResponse = response;
}

class _RecErrHandler extends ErrorInterceptorHandler {
  DioException? nextError;
  DioException? rejectedError;
  Response<dynamic>? resolvedResponse;

  @override
  void next(DioException err) => nextError = err;

  @override
  void reject(DioException err, [bool callFollowingErrorInterceptor = false]) =>
      rejectedError = err;

  @override
  void resolve(Response<dynamic> response) => resolvedResponse = response;
}

void main() {
  group('Interceptors Extra Coverage (Mock, Auth, OfflineSync)', () {
    test(
      'LikeMockInterceptor plain-text mismatches, pre-cancelled token, and timeout failure',
      () async {
        final harness = HiveTestHarness();
        await harness.setUp();
        try {
          LikeConstants.apply(
            LikeConstants.current.copyWith(mockEnabled: true),
          );
          final ctrl = MockController();
          await ctrl.setEngineEnabled(true);
          await ctrl.importRules(const [], clearExisting: true);

          await ctrl.addRule(
            MockRule(
              id: 'plain_query_mismatch',
              method: 'GET',
              pathPattern: '/items',
              queryParametersPattern: 'page=99',
              useRegex: false,
              statusCode: 200,
              responseBody: '{}',
            ),
          );
          await ctrl.addRule(
            MockRule(
              id: 'plain_header_mismatch',
              method: 'GET',
              pathPattern: '/items',
              headersPattern: 'x-missing-hdr',
              useRegex: false,
              statusCode: 200,
              responseBody: '{}',
            ),
          );
          await ctrl.addRule(
            MockRule(
              id: 'plain_body_mismatch',
              method: 'POST',
              pathPattern: '/items',
              requestBodyPattern: 'needle',
              useRegex: false,
              statusCode: 200,
              responseBody: '{}',
            ),
          );
          await ctrl.addRule(
            MockRule(
              id: 'timeout_rule',
              method: 'GET',
              pathPattern: '/timeout',
              failure: LikeMockFailure.timeout,
              statusCode: 200,
              responseBody: '{}',
            ),
          );

          final mock = LikeMockInterceptor();

          // Non-regex query/header/body mismatches fall through to handler.next
          final hGet = _RecReqHandler();
          mock.onRequest(
            RequestOptions(
              path: '/items',
              method: 'GET',
              queryParameters: {'page': '1'},
              headers: {'accept': 'application/json'},
            ),
            hGet,
          );
          await Future<void>.delayed(const Duration(milliseconds: 10));
          expect(hGet.nextOptions, isNotNull);

          final hPost = _RecReqHandler();
          mock.onRequest(
            RequestOptions(path: '/items', method: 'POST', data: 'haystack'),
            hPost,
          );
          await Future<void>.delayed(const Duration(milliseconds: 10));
          expect(hPost.nextOptions, isNotNull);

          // Pre-cancelled CancelToken on matching rule -> rejected with cancel
          final ct = CancelToken()..cancel('already cancelled');
          final hCancel = _RecReqHandler();
          mock.onRequest(
            RequestOptions(path: '/timeout', method: 'GET', cancelToken: ct),
            hCancel,
          );
          await Future<void>.delayed(const Duration(milliseconds: 10));
          expect(hCancel.rejectedError?.type, DioExceptionType.cancel);

          // Timeout failure branch
          final hTimeout = _RecReqHandler();
          mock.onRequest(
            RequestOptions(path: '/timeout', method: 'GET'),
            hTimeout,
          );
          await Future<void>.delayed(const Duration(milliseconds: 10));
          expect(hTimeout.rejectedError?.type, DioExceptionType.receiveTimeout);
        } finally {
          await harness.tearDown();
        }
      },
    );

    test(
      'LikeAuthInterceptor static fallbacks, stale session, FormData 401 retry & 429 rate-limit branches',
      () async {
        final harness = HiveTestHarness();
        await harness.setUp();
        final prevGetToken = LikeAuthInterceptor.getToken;
        final prevRefresh = LikeAuthInterceptor.refreshToken;
        final prevLogout = LikeAuthInterceptor.onLogout;
        final prevApiKey = LikeAuthInterceptor.getApiKey;
        try {
          var staticLogout = 0;
          LikeAuthInterceptor.getToken = () async => 'static_tok';
          LikeAuthInterceptor.refreshToken = () async => 'static_ref';
          LikeAuthInterceptor.onLogout =
              ({bool force = false, int? statusCode}) async => staticLogout++;
          LikeAuthInterceptor.getApiKey = () async => 'static_key';

          LikeConstants.apply(
            TestFixtures.defaultTestConfig().copyWith(
              rateLimitEnabled: true,
              autoRetryRateLimit: true,
              maxAutoRetries: 2,
              authConfig: null,
            ),
          );

          var fetchMode = 'ok';
          final dio = Dio(BaseOptions(baseUrl: 'https://auth-extra.test'));
          dio.interceptors.add(
            InterceptorsWrapper(
              onRequest: (o, h) {
                if (fetchMode == 'dio_err') {
                  h.reject(DioException(requestOptions: o));
                  return;
                }
                if (fetchMode == 'non_dio_err') {
                  throw StateError('fetch_boom');
                }
                h.resolve(
                  Response<dynamic>(requestOptions: o, statusCode: 200),
                );
              },
            ),
          );

          final authInt = LikeAuthInterceptor(
            dio: dio,
            retryPolicy: LikeRetryPolicy(random: () => 0.0),
          );

          // Static getToken + getApiKey fallback
          final req1 = RequestOptions(
            baseUrl: 'https://auth-extra.test',
            path: '/static',
            extra: {'withAuth': true, 'withApiKey': true},
          );
          final rh1 = _RecReqHandler();
          await authInt.onRequest(req1, rh1);
          expect(
            rh1.nextOptions?.headers['Authorization'],
            'Bearer static_tok',
          );
          expect(rh1.nextOptions?.headers['x-api-key'], 'static_key');

          // 401 with FormData clones FormData and retries via static refreshToken
          final eh401 = _RecErrHandler();
          authInt.onError(
            DioException(
              requestOptions: RequestOptions(
                baseUrl: 'https://auth-extra.test',
                path: '/upload',
                method: 'POST',
                data: FormData.fromMap({'f': 'v'}),
                extra: {'withAuth': true, 'idempotencyKey': 'idem-1'},
              ),
              response: Response<dynamic>(
                requestOptions: RequestOptions(path: '/upload'),
                statusCode: 401,
              ),
              type: DioExceptionType.badResponse,
            ),
            eh401,
          );
          await Future<void>.delayed(const Duration(milliseconds: 20));
          expect(eh401.resolvedResponse?.statusCode, 200);

          // 401 retry throws non-DioException -> wrapped in DioException
          fetchMode = 'non_dio_err';
          final eh401Boom = _RecErrHandler();
          authInt.onError(
            DioException(
              requestOptions: RequestOptions(
                baseUrl: 'https://auth-extra.test',
                path: '/upload',
                method: 'GET',
                extra: {'withAuth': true},
              ),
              response: Response<dynamic>(
                requestOptions: RequestOptions(path: '/upload'),
                statusCode: 401,
              ),
              type: DioExceptionType.badResponse,
            ),
            eh401Boom,
          );
          await Future<void>.delayed(const Duration(milliseconds: 20));
          expect(eh401Boom.nextError, isNotNull);

          // Static refreshToken throws -> triggers static onLogout
          fetchMode = 'ok';
          LikeAuthInterceptor.refreshToken = () async =>
              throw StateError('ref_boom');
          final ehRefBoom = _RecErrHandler();
          authInt.onError(
            DioException(
              requestOptions: RequestOptions(
                baseUrl: 'https://auth-extra.test',
                path: '/upload',
                method: 'GET',
                extra: {'withAuth': true},
              ),
              response: Response<dynamic>(
                requestOptions: RequestOptions(path: '/upload'),
                statusCode: 401,
              ),
              type: DioExceptionType.badResponse,
            ),
            ehRefBoom,
          );
          await Future<void>.delayed(const Duration(milliseconds: 20));
          expect(staticLogout, 1);

          // Stale session in onError -> cancelled DioException
          final staleReq = RequestOptions(
            baseUrl: 'https://auth-extra.test',
            path: '/stale',
            extra: {
              'withAuth': true,
              LikeSessionIdentity.scopeKey: 'old_scope',
              LikeSessionIdentity.currentKey: () => false,
            },
          );
          final ehStale = _RecErrHandler();
          authInt.onError(DioException(requestOptions: staleReq), ehStale);
          await Future<void>.delayed(const Duration(milliseconds: 10));
          expect(ehStale.nextError?.type, DioExceptionType.cancel);

          // 429 with retry-after=1 sets origin rate-limit window; cancelled onRequest rejects
          final rlCt = CancelToken();
          final eh429 = _RecErrHandler();
          authInt.onError(
            DioException(
              requestOptions: RequestOptions(
                baseUrl: 'https://auth-extra.test',
                path: '/rl',
                method: 'GET',
                cancelToken: rlCt,
                extra: {'requireIdempotencyKey': true, 'idempotencyKey': 'k'},
              ),
              response: Response<dynamic>(
                requestOptions: RequestOptions(path: '/rl'),
                statusCode: 429,
                headers: Headers.fromMap({
                  'retry-after': ['1'],
                }),
              ),
              type: DioExceptionType.badResponse,
            ),
            eh429,
          );
          await Future<void>.delayed(const Duration(milliseconds: 20));
          // Second request during active rate-limit window gets cancelled
          final reqCt = CancelToken();
          final rhRl = _RecReqHandler();
          unawaited(
            authInt.onRequest(
              RequestOptions(
                baseUrl: 'https://auth-extra.test',
                path: '/rl2',
                cancelToken: reqCt,
              ),
              rhRl,
            ),
          );
          reqCt.cancel('abort wait');
          rlCt.cancel('abort 429');
          await Future<void>.delayed(const Duration(milliseconds: 30));
          expect(rhRl.rejectedError?.type, DioExceptionType.cancel);
          expect(eh429.nextError?.type, DioExceptionType.cancel);

          // 429 when retry-after exceeds max wait (retryPolicy.rateLimit returns null)
          final eh429Null = _RecErrHandler();
          authInt.onError(
            DioException(
              requestOptions: RequestOptions(
                baseUrl: 'https://auth-extra.test',
                path: '/rl-null',
                method: 'GET',
              ),
              response: Response<dynamic>(
                requestOptions: RequestOptions(path: '/rl-null'),
                statusCode: 429,
                headers: Headers.fromMap({
                  'retry-after': ['9999'],
                }),
              ),
              type: DioExceptionType.badResponse,
            ),
            eh429Null,
          );
          await Future<void>.delayed(const Duration(milliseconds: 10));
          expect(eh429Null.nextError?.response?.statusCode, 429);

          // 429 when dio.fetch throws DioException and when origin is unavailable
          fetchMode = 'dio_err';
          final eh429Dio = _RecErrHandler();
          authInt.onError(
            DioException(
              requestOptions: RequestOptions(
                baseUrl: 'https://auth-extra.test',
                path: '/rl-dio',
                method: 'GET',
              ),
              response: Response<dynamic>(
                requestOptions: RequestOptions(path: '/rl-dio'),
                statusCode: 429,
                headers: Headers.fromMap({
                  'retry-after': ['0'],
                }),
              ),
              type: DioExceptionType.badResponse,
            ),
            eh429Dio,
          );
          await Future<void>.delayed(const Duration(milliseconds: 20));
          expect(eh429Dio.nextError, isNotNull);

          LikeConnectivityManager().debugConfigure(
            interfaceCheck: () async => [ConnectivityResult.none],
            internetCheck: (_, _) async => false,
            serverCheck: (_, _, _) async => false,
          );
          await LikeConnectivityManager().checkServerReachability(
            'https://auth-extra.test',
            force: true,
          );
          final eh429Offline = _RecErrHandler();
          authInt.onError(
            DioException(
              requestOptions: RequestOptions(
                baseUrl: 'https://auth-extra.test',
                path: '/rl-off',
                method: 'GET',
              ),
              response: Response<dynamic>(
                requestOptions: RequestOptions(path: '/rl-off'),
                statusCode: 429,
                headers: Headers.fromMap({
                  'retry-after': ['0'],
                }),
              ),
              type: DioExceptionType.badResponse,
            ),
            eh429Offline,
          );
          await Future<void>.delayed(const Duration(milliseconds: 10));
          expect(eh429Offline.nextError?.response?.statusCode, 429);
        } finally {
          LikeAuthInterceptor.getToken = prevGetToken;
          LikeAuthInterceptor.refreshToken = prevRefresh;
          LikeAuthInterceptor.onLogout = prevLogout;
          LikeAuthInterceptor.getApiKey = prevApiKey;
          await harness.tearDown();
        }
      },
    );

    test(
      'LikeOfflineSyncInterceptor taskChanges, synthetic gating, origin mismatch, failure backoff & cancelSync(origin)',
      () async {
        final harness = HiveTestHarness();
        await harness.setUp();
        try {
          final box = await Hive.openBox<dynamic>('off_extra_cov');
          var session = const LikeSessionScope(
            environment: 'dev',
            accountId: 'u1',
          );
          var failReplay = false;
          var notifyBoom = false;
          final slowCompleter = Completer<void>();
          var useSlow = false;

          final dio = Dio(BaseOptions(baseUrl: 'https://off-extra.test'));
          dio.interceptors.add(
            InterceptorsWrapper(
              onRequest: (o, h) async {
                if (useSlow) {
                  await slowCompleter.future;
                }
                if (failReplay) {
                  h.reject(
                    DioException(
                      requestOptions: o,
                      type: DioExceptionType.connectionTimeout,
                    ),
                  );
                  return;
                }
                h.resolve(
                  Response<dynamic>(requestOptions: o, statusCode: 200),
                );
              },
            ),
          );

          final offlineSync = LikeOfflineSyncInterceptor(
            dio: dio,
            queueBox: box,
            autoSchedule: false,
            currentSession: () => session,
            notifyRefresh: (_) async {
              if (notifyBoom) throw StateError('refresh_boom');
            },
          );

          final emitted = <List<LikeOfflineTask>>[];
          final sub = offlineSync.taskChanges.listen(emitted.add);

          // Lowercase idempotency-key header normalization
          final rh = _RecReqHandler();
          offlineSync.onRequest(
            RequestOptions(
              method: 'POST',
              path: '/orders',
              headers: {'idempotency-key': 'order-1'},
            ),
            rh,
          );
          expect(rh.nextOptions?.headers['Idempotency-Key'], 'order-1');

          // Synthetic task when mockEnabled is false
          LikeConstants.apply(
            LikeConstants.current.copyWith(mockEnabled: false),
          );
          await box.put('syn_1', {
            'scope': session.key,
            'origin': LikeConnectivityManager.canonicalOrigin(
              'https://off-extra.test',
            ),
            'path': '/syn',
            'method': 'POST',
            'synthetic': true,
            'eligible': true,
            'nextAttemptAt': '',
          });
          expect(
            offlineSync.tasks.single.status,
            LikeOfflineTaskStatus.blocked,
          );
          await expectLater(
            () => offlineSync.syncSingle('syn_1'),
            throwsStateError,
          );
          await offlineSync.syncQueue();

          // Origin mismatch deletes entry and throws StateError
          await box.put('bad_origin', {
            'scope': session.key,
            'origin': 'https://expected.test',
            'url': 'https://different.test/x',
            'path': '/x',
            'method': 'POST',
            'eligible': true,
          });
          await expectLater(
            () => offlineSync.syncSingle('bad_origin'),
            throwsStateError,
          );
          expect(box.containsKey('bad_origin'), isFalse);

          // Session mismatch in syncSingle & during async getToken
          await box.put('other_scope', {
            'scope': 'other',
            'path': '/x',
            'method': 'POST',
            'eligible': true,
          });
          await expectLater(
            () => offlineSync.syncSingle('other_scope'),
            throwsStateError,
          );

          // Notify refresh throws -> logs warning without failing syncSingle
          notifyBoom = true;
          await box.put('ok_no_origin', {
            'scope': session.key,
            'path': 'https://off-extra.test/no-origin',
            'method': 'POST',
            'eligible': true,
          });
          await offlineSync.syncSingle('ok_no_origin');
          expect(box.containsKey('ok_no_origin'), isFalse);
          notifyBoom = false;

          // Non-4xx failure records attempt & schedules retry
          failReplay = true;
          await box.put('retry_1', {
            'scope': session.key,
            'origin': LikeConnectivityManager.canonicalOrigin(
              'https://off-extra.test',
            ),
            'path': '/retry',
            'method': 'POST',
            'eligible': true,
            'attempts': 0,
            'maxAttempts': 2,
          });
          await expectLater(
            () => offlineSync.syncSingle('retry_1'),
            throwsA(isA<DioException>()),
          );
          final recorded = Map<String, dynamic>.from(box.get('retry_1') as Map);
          expect(recorded['attempts'], 1);
          expect(recorded['status'], 'pending');

          // Already failed task in syncQueue blocks origin
          await box.put('failed_1', {
            'scope': session.key,
            'origin': LikeConnectivityManager.canonicalOrigin(
              'https://off-extra.test',
            ),
            'path': '/failed',
            'method': 'POST',
            'eligible': true,
            'status': 'failed',
            'attempts': 3,
            'maxAttempts': 3,
          });
          await offlineSync.syncQueue();

          // retryTask while running throws StateError, and cancelSync(origin: ...) cancels drain
          failReplay = false;
          useSlow = true;
          await box.put('slow_1', {
            'scope': session.key,
            'origin': LikeConnectivityManager.canonicalOrigin(
              'https://off-extra.test',
            ),
            'path': '/slow',
            'method': 'POST',
            'eligible': true,
          });
          await box.delete('retry_1');
          await box.delete('failed_1');
          final drainFuture = offlineSync.syncQueue(
            origin: 'https://off-extra.test',
          );
          await Future<void>.delayed(const Duration(milliseconds: 20));
          await expectLater(
            () => offlineSync.retryTask('slow_1'),
            throwsStateError,
          );
          offlineSync.cancelSync(origin: 'https://off-extra.test');
          slowCompleter.complete();
          await drainFuture;

          // autoSchedule: true exercises _queueBox.watch(), _publish(), and _scheduleNext()
          final autoSync = LikeOfflineSyncInterceptor(
            dio: dio,
            queueBox: box,
            autoSchedule: true,
            currentSession: () => session,
          );
          final autoSub = autoSync.taskChanges.listen(emitted.add);
          await box.put('auto_1', {
            'scope': session.key,
            'origin': LikeConnectivityManager.canonicalOrigin(
              'https://off-extra.test',
            ),
            'path': '/auto',
            'method': 'POST',
            'eligible': true,
            'nextAttemptAt': '',
          });
          await Future<void>.delayed(const Duration(milliseconds: 30));
          await autoSub.cancel();
          await autoSync.dispose();

          // onError when queueBox is closed hits catch block
          await sub.cancel();
          await offlineSync.dispose();
          await box.close();

          final closedSync = LikeOfflineSyncInterceptor(
            dio: dio,
            queueBox: box,
            autoSchedule: false,
          );
          final ehClosed = _RecErrHandler();
          await closedSync.onError(
            DioException(
              requestOptions: RequestOptions(
                baseUrl: 'https://off-extra.test',
                path: '/closed',
                method: 'POST',
                extra: {'offlineSync': true},
              ),
              type: DioExceptionType.connectionError,
            ),
            ehClosed,
          );
          expect(
            ehClosed.nextError?.message,
            'Unable to persist offline action',
          );
          await closedSync.dispose();
        } finally {
          await harness.tearDown();
        }
      },
    );

    test(
      'LikeRetryInterceptor non-SocketException unknown, offline origin, exponential backoff & non-DioException fetch error',
      () async {
        final harness = HiveTestHarness();
        await harness.setUp();
        try {
          LikeConstants.apply(
            TestFixtures.defaultTestConfig().copyWith(
              maxAutoRetries: 3,
              retryDelays: const <int>[0],
            ),
          );

          final dio = Dio(BaseOptions(baseUrl: 'https://retry-extra.test'));
          var throwStateError = false;
          dio.interceptors.add(
            InterceptorsWrapper(
              onRequest: (o, h) {
                if (throwStateError) {
                  throw StateError('retry_fetch_boom');
                }
                h.reject(
                  DioException(
                    requestOptions: o,
                    type: DioExceptionType.connectionTimeout,
                  ),
                );
              },
            ),
          );

          final retryInt = LikeRetryInterceptor(
            dio: dio,
            policy: LikeRetryPolicy(random: () => 0.0),
          );

          // 1. DioExceptionType.unknown with non-SocketException -> not retryable
          final ehUnknown = _RecErrHandler();
          await retryInt.onError(
            DioException(
              requestOptions: RequestOptions(
                baseUrl: 'https://retry-extra.test',
                path: '/unk',
                method: 'GET',
              ),
              type: DioExceptionType.unknown,
              error: StateError('not socket'),
            ),
            ehUnknown,
          );
          expect(ehUnknown.nextError?.type, DioExceptionType.unknown);

          // 2. Origin unavailable -> skips retry immediately
          LikeConnectivityManager().debugConfigure(
            interfaceCheck: () async => [ConnectivityResult.none],
            internetCheck: (_, _) async => false,
            serverCheck: (_, _, _) async => false,
          );
          await LikeConnectivityManager().checkServerReachability(
            'https://retry-extra.test',
            force: true,
          );
          final ehOffline = _RecErrHandler();
          await retryInt.onError(
            DioException(
              requestOptions: RequestOptions(
                baseUrl: 'https://retry-extra.test',
                path: '/off',
                method: 'GET',
              ),
              type: DioExceptionType.connectionTimeout,
            ),
            ehOffline,
          );
          expect(
            ehOffline.nextError?.requestOptions.extra[LikeRetryInterceptor
                .retryCountKey],
            isNull,
          );

          // Restore online origin
          LikeConnectivityManager().debugConfigure(
            interfaceCheck: () async => [ConnectivityResult.wifi],
            internetCheck: (_, _) async => true,
            serverCheck: (_, _, _) async => true,
          );
          await LikeConnectivityManager().checkServerReachability(
            'https://retry-extra.test',
            force: true,
          );

          // 3. attemptIndex >= delays.length exercises exponential backoff (lines 148-151)
          final ehBackoff = _RecErrHandler();
          await retryInt.onError(
            DioException(
              requestOptions: RequestOptions(
                baseUrl: 'https://retry-extra.test',
                path: '/exp',
                method: 'GET',
                extra: {LikeRetryInterceptor.retryCountKey: 1},
              ),
              type: DioExceptionType.connectionTimeout,
            ),
            ehBackoff,
          );
          expect(ehBackoff.nextError, isNotNull);

          // 4. dio.fetch throwing non-DioException hits catch (error, stackTrace)
          throwStateError = true;
          final ehNonDio = _RecErrHandler();
          await retryInt.onError(
            DioException(
              requestOptions: RequestOptions(
                baseUrl: 'https://retry-extra.test',
                path: '/boom',
                method: 'GET',
              ),
              type: DioExceptionType.connectionTimeout,
            ),
            ehNonDio,
          );
          expect(ehNonDio.nextError?.error, isA<StateError>());
        } finally {
          await harness.tearDown();
        }
      },
    );

    test(
      'LikeLoggerInterceptor fallback enableApiHeaderLog & onError disableLogger',
      () async {
        final harness = HiveTestHarness();
        await harness.setUp();
        try {
          LikeConstants.apply(
            TestFixtures.defaultTestConfig().copyWith(
              silentConsole: false,
              verboseLogging: true,
              enableApiHeaderLog: false,
            ),
          );
          final logger = LikeLoggerInterceptor();
          final rh = _RecReqHandler();
          logger.onRequest(RequestOptions(path: '/log-hdr'), rh);
          await Future<void>.delayed(const Duration(milliseconds: 10));
          expect(rh.nextOptions, isNotNull);

          final eh = _RecErrHandler();
          logger.onError(
            DioException(
              requestOptions: RequestOptions(
                path: '/log-disabled',
                extra: {'disableLogger': true},
              ),
            ),
            eh,
          );
          await Future<void>.delayed(const Duration(milliseconds: 10));
          expect(eh.nextError, isNotNull);
        } finally {
          await harness.tearDown();
        }
      },
    );

    test(
      'LikeAuthInterceptor global refreshToken, pre-cancelled rate-limit & stale session mid-retry',
      () async {
        final harness = HiveTestHarness();
        await harness.setUp();
        try {
          var isCurrent = true;
          LikeConstants.apply(
            TestFixtures.defaultTestConfig().copyWith(
              rateLimitEnabled: true,
              autoRetryRateLimit: true,
              maxAutoRetries: 2,
              authConfig: LikeAuthConfig(
                getToken: () async => 'g_tok',
                refreshToken: () async {
                  // Flip session to stale during refresh so _retryRequest hits line 372
                  isCurrent = false;
                  return 'g_new_tok';
                },
              ),
            ),
          );

          final dio = Dio(BaseOptions(baseUrl: 'https://auth-high.test'));
          dio.interceptors.add(
            InterceptorsWrapper(
              onRequest: (o, h) => h.resolve(
                Response<dynamic>(requestOptions: o, statusCode: 200),
              ),
            ),
          );
          final authInt = LikeAuthInterceptor(
            dio: dio,
            retryPolicy: LikeRetryPolicy(random: () => 0.0),
          );

          // 1. Global authConfig.refreshToken (line 147) + stale session in _retryRequest (line 372)
          final ehStaleRetry = _RecErrHandler();
          authInt.onError(
            DioException(
              requestOptions: RequestOptions(
                baseUrl: 'https://auth-high.test',
                path: '/stale-retry',
                method: 'GET',
                extra: {
                  'withAuth': true,
                  LikeSessionIdentity.currentKey: () => isCurrent,
                },
              ),
              response: Response<dynamic>(
                requestOptions: RequestOptions(path: '/stale-retry'),
                statusCode: 401,
              ),
              type: DioExceptionType.badResponse,
            ),
            ehStaleRetry,
          );
          await Future<void>.delayed(const Duration(milliseconds: 20));
          expect(ehStaleRetry.nextError?.response?.statusCode, 401);

          // 2. 429 with pre-cancelled CancelToken hits _cancellableDelay early return (line 350)
          final preCancelled = CancelToken()..cancel('already');
          final ehPreCancel = _RecErrHandler();
          authInt.onError(
            DioException(
              requestOptions: RequestOptions(
                baseUrl: 'https://auth-high.test',
                path: '/rl-pre',
                method: 'GET',
                cancelToken: preCancelled,
              ),
              response: Response<dynamic>(
                requestOptions: RequestOptions(path: '/rl-pre'),
                statusCode: 429,
                headers: Headers.fromMap({
                  'retry-after': ['0'],
                }),
              ),
              type: DioExceptionType.badResponse,
            ),
            ehPreCancel,
          );
          await Future<void>.delayed(const Duration(milliseconds: 10));
          expect(ehPreCancel.nextError?.type, DioExceptionType.cancel);

          // 3. 429 when session becomes stale after delay (lines 309-310)
          var rlCurrent = true;
          final ehRlStale = _RecErrHandler();
          authInt.onError(
            DioException(
              requestOptions: RequestOptions(
                baseUrl: 'https://auth-high.test',
                path: '/rl-stale',
                method: 'GET',
                extra: {LikeSessionIdentity.currentKey: () => rlCurrent},
              ),
              response: Response<dynamic>(
                requestOptions: RequestOptions(path: '/rl-stale'),
                statusCode: 429,
                headers: Headers.fromMap({
                  'retry-after': ['1'],
                }),
              ),
              type: DioExceptionType.badResponse,
            ),
            ehRlStale,
          );
          await Future<void>.delayed(const Duration(milliseconds: 20));
          rlCurrent = false;
          await Future<void>.delayed(const Duration(milliseconds: 1050));
          expect(ehRlStale.nextError?.type, DioExceptionType.cancel);
        } finally {
          await harness.tearDown();
        }
      },
    );
  });
}
