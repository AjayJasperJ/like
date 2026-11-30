import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:like/like.dart';
import 'package:like/src/interceptors/like_cache_interceptor.dart';
import 'package:like/src/interceptors/like_connectivity_interceptor.dart';
import 'package:like/src/interceptors/like_etag_interceptor.dart';
import 'package:like/src/interceptors/like_logger_interceptor.dart';
import 'package:like/src/interceptors/like_mock_interceptor.dart';
import 'package:like/src/interceptors/like_offline_sync_interceptor.dart';
import 'package:like/src/interceptors/like_perf_interceptors.dart';
import 'package:like/src/interceptors/like_retry_interceptor.dart';
import 'package:like/src/services/like_mock_controller.dart';
import 'package:like/testing.dart';
import '../support/hive_test_harness.dart';

class _RecordingRequestHandler extends RequestInterceptorHandler {
  RequestOptions? nextOptions;
  DioException? rejectedError;
  Response<dynamic>? resolvedResponse;

  @override
  void next(RequestOptions requestOptions) {
    nextOptions = requestOptions;
  }

  @override
  void reject(
    DioException error, [
    bool callFollowingErrorInterceptor = false,
  ]) {
    rejectedError = error;
  }

  @override
  void resolve(
    Response<dynamic> response, [
    bool callFollowingResponseInterceptor = false,
  ]) {
    resolvedResponse = response;
  }
}

class _RecordingResponseHandler extends ResponseInterceptorHandler {
  Response<dynamic>? nextResponse;

  @override
  void next(Response<dynamic> response) {
    nextResponse = response;
  }
}

class _RecordingErrorHandler extends ErrorInterceptorHandler {
  DioException? nextError;
  DioException? rejectedError;
  Response<dynamic>? resolvedResponse;

  @override
  void next(DioException err) {
    nextError = err;
  }

  @override
  void reject(DioException err, [bool callFollowingErrorInterceptor = false]) {
    rejectedError = err;
  }

  @override
  void resolve(Response<dynamic> response) {
    resolvedResponse = response;
  }
}

void main() {
  group('Interceptors Coverage (Mock, Logger, Connectivity, Retry, OfflineSync)', () {
    test(
      'LikeMockInterceptor matching rules: regex baseUrl, query, headers, body, failure, cancel',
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
              id: 'r1',
              method: 'POST',
              baseUrlPattern: 'example\\.com',
              pathPattern: '^/api/items',
              queryParametersPattern: 'page=1',
              headersPattern: 'x-test',
              requestBodyPattern: 'hello',
              useRegex: true,
              responseBody: '{"ok":true}',
              statusCode: 201,
              delayMs: 5,
            ),
          );
          await ctrl.addRule(
            MockRule(
              id: 'r_fail',
              method: 'GET',
              pathPattern: '/fail-offline',
              responseBody: '{}',
              failure: LikeMockFailure.offline,
            ),
          );

          final interceptor = LikeMockInterceptor();

          final req1 = RequestOptions(
            baseUrl: 'https://api.example.com',
            path: '/api/items',
            method: 'POST',
            queryParameters: {'page': 1},
            headers: {'x-test': 'yes'},
            data: 'hello world',
          );
          final h1 = _RecordingRequestHandler();
          interceptor.onRequest(req1, h1);
          await Future<void>.delayed(const Duration(milliseconds: 25));
          expect(h1.resolvedResponse?.statusCode, 201);

          final reqFail = RequestOptions(
            baseUrl: 'https://api.example.com',
            path: '/fail-offline',
            method: 'GET',
          );
          final hFail = _RecordingRequestHandler();
          interceptor.onRequest(reqFail, hFail);
          await Future<void>.delayed(const Duration(milliseconds: 15));
          expect(hFail.rejectedError?.type, DioExceptionType.connectionError);

          await ctrl.importRules(const [], clearExisting: true);
          await ctrl.setEngineEnabled(false);
          LikeConstants.apply(
            LikeConstants.current.copyWith(mockEnabled: false),
          );
        } finally {
          await harness.tearDown();
        }
      },
    );

    test(
      'LikeLoggerInterceptor onRequest, onResponse (SWR/cache/resiliency), onError',
      () async {
        final interceptor = LikeLoggerInterceptor();

        final req = RequestOptions(
          path: '/log-test',
          method: 'POST',
          data: FormData.fromMap({'field1': 'val1'}),
          queryParameters: {'q': '1'},
          extra: {'enableApiHeaderLog': true},
        );
        final rh = _RecordingRequestHandler();
        interceptor.onRequest(req, rh);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(rh.nextOptions, same(req));

        final respSwr = Response<dynamic>(
          requestOptions: req,
          statusCode: 200,
          data: {'ok': true},
          extra: {'isFromStaleWhileRevalidate': true},
        );
        final resh1 = _RecordingResponseHandler();
        interceptor.onResponse(respSwr, resh1);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(resh1.nextResponse, same(respSwr));

        final respResiliency = Response<dynamic>(
          requestOptions: req,
          statusCode: 200,
          extra: {'isResiliencyFallback': true},
        );
        final resh2 = _RecordingResponseHandler();
        interceptor.onResponse(respResiliency, resh2);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(resh2.nextResponse, same(respResiliency));

        final err = DioException.requestCancelled(
          requestOptions: req,
          reason: 'cancelled_by_user',
        );
        final eh = _RecordingErrorHandler();
        interceptor.onError(err, eh);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(eh.nextError, same(err));
      },
    );

    test(
      'LikeOfflineSyncInterceptor idempotency, queue onError, retryTask, cancelTask, resume, dispose',
      () async {
        final harness = HiveTestHarness();
        await harness.setUp();
        final box = await Hive.openBox<dynamic>('offline_cov_box');
        final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'));
        final queuedMsgs = <String>[];
        LikeConstants.apply(
          LikeConstants.current.copyWith(
            toastConfig: LikeToastConfig(actionQueued: queuedMsgs.add),
          ),
        );
        final interceptor = LikeOfflineSyncInterceptor(
          dio: dio,
          queueBox: box,
          autoSchedule: false,
        );
        try {
          // Valid idempotency key
          final reqValid = RequestOptions(
            baseUrl: 'https://api.example.test',
            path: '/mutate',
            method: 'POST',
            extra: {'offlineSync': true, 'idempotencyKey': 'valid_key-1:2.3'},
          );
          final rh1 = _RecordingRequestHandler();
          interceptor.onRequest(reqValid, rh1);
          expect(
            rh1.nextOptions?.headers['Idempotency-Key'],
            'valid_key-1:2.3',
          );

          // Invalid idempotency key rejected
          final reqInvalid = RequestOptions(
            baseUrl: 'https://api.example.test',
            path: '/mutate',
            method: 'POST',
            extra: {
              'offlineSync': true,
              'idempotencyKey': 'bad key with spaces!',
            },
          );
          final rh2 = _RecordingRequestHandler();
          interceptor.onRequest(reqInvalid, rh2);
          expect(rh2.rejectedError?.error, isA<ArgumentError>());

          // Network error queues request and invokes actionQueued toast
          final eh = _RecordingErrorHandler();
          await interceptor.onError(
            DioException(
              requestOptions: reqValid,
              type: DioExceptionType.connectionError,
            ),
            eh,
          );
          expect(box.length, 1);
          expect(queuedMsgs, isNotEmpty);

          final key = box.keys.first;
          await interceptor.retryTask(key);
          interceptor.resume();
          await interceptor.cancelTask(key);
          expect(box.isEmpty, true);
        } finally {
          await interceptor.dispose();
          await box.close();
          await harness.tearDown();
        }
      },
    );

    test(
      'LikeConnectivityInterceptor and LikeRetryInterceptor basic paths',
      () async {
        final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:1'));
        final retry = LikeRetryInterceptor(
          dio: dio,
          policy: LikeRetryPolicy(
            maximumDelay: Duration.zero,
            random: () => 0.0,
          ),
        );
        final err = DioException(
          requestOptions: RequestOptions(
            path: '/retry-test',
            extra: {'x-retry-count': 3},
          ),
          type: DioExceptionType.connectionTimeout,
        );
        final eh = _RecordingErrorHandler();
        retry.onError(err, eh);
        for (var i = 0; i < 40; i++) {
          if (eh.nextError != null || eh.resolvedResponse != null) break;
          await Future<void>.delayed(const Duration(milliseconds: 25));
        }
        expect(eh.nextError != null || eh.resolvedResponse != null, true);

        final connInt = LikeConnectivityInterceptor();
        final req = RequestOptions(path: '/conn-test');
        final rh = _RecordingRequestHandler();
        connInt.onRequest(req, rh);
        for (var i = 0; i < 40; i++) {
          if (rh.nextOptions != null || rh.rejectedError != null) break;
          await Future<void>.delayed(const Duration(milliseconds: 25));
        }
        expect(rh.nextOptions != null || rh.rejectedError != null, true);
      },
    );

    test(
      'LikeCacheInterceptor, LikeConnectivityInterceptor, LikeEtagInterceptor, LikePerfInterceptor, LikeRetryInterceptor, LikeMockInterceptor, LikeAuthInterceptor extra branches',
      () async {
        final harness = HiveTestHarness();
        await harness.setUp();
        try {
          LikeConnectivityManager().debugConfigure(
            interfaceCheck: () async => [ConnectivityResult.wifi],
            internetCheck: (_, _) async => true,
            serverCheck: (_, _, _) async => true,
          );

          // 1. LikeCacheInterceptor: null timestamp, invalid timestamp, default cacheTTL
          await LikeService.init(
            config: LikeConfig(
              projectName: 'int_cov',
              baseUrl: 'https://c.test',
            ),
          );
          final cacheBox = LikeService.cacheBox;
          await cacheBox.put('null_ts', {'data': 1});
          await cacheBox.put('bad_ts', {'timestamp': 'not-a-date'});
          await cacheBox.put('old_default_ttl', {
            'timestamp': DateTime.now()
                .subtract(const Duration(days: 365))
                .toIso8601String(),
          });
          await LikeCacheInterceptor().pruneCache();
          expect(cacheBox.containsKey('null_ts'), isFalse);
          expect(cacheBox.containsKey('bad_ts'), isFalse);
          expect(cacheBox.containsKey('old_default_ttl'), isFalse);

          // 2. LikeConnectivityInterceptor onError branches
          final conn = LikeConnectivityInterceptor();
          final respErr = DioException(
            requestOptions: RequestOptions(
              baseUrl: 'https://conn-err.test',
              path: '/x',
            ),
            response: Response<dynamic>(
              requestOptions: RequestOptions(path: '/x'),
              statusCode: 500,
            ),
            type: DioExceptionType.badResponse,
          );
          final ehResp = _RecordingErrorHandler();
          conn.onError(respErr, ehResp);
          expect(ehResp.nextError, same(respErr));

          for (final t in [
            DioExceptionType.cancel,
            DioExceptionType.badCertificate,
            DioExceptionType.badResponse,
          ]) {
            final eh = _RecordingErrorHandler();
            conn.onError(
              DioException(
                requestOptions: RequestOptions(path: '/t'),
                type: t,
              ),
              eh,
            );
            expect(eh.nextError, isNotNull);
          }

          final nestedSocketErr = DioException(
            requestOptions: RequestOptions(path: '/sock'),
            type: DioExceptionType.unknown,
            error: DioException(
              requestOptions: RequestOptions(path: '/sock'),
              error: const SocketException('fail'),
            ),
          );
          final ehSock = _RecordingErrorHandler();
          conn.onError(nestedSocketErr, ehSock);
          expect(ehSock.nextError, same(nestedSocketErr));

          // 3. LikeEtagInterceptor 304 retry DioException branch
          final etagDio = Dio(BaseOptions(baseUrl: 'https://etag-err.test'));
          etagDio.interceptors.add(
            InterceptorsWrapper(
              onRequest: (o, h) => h.reject(
                DioException(
                  requestOptions: o,
                  type: DioExceptionType.connectionError,
                ),
              ),
            ),
          );
          final etagInt = LikeEtagInterceptor(dio: etagDio);
          final ehEtag = _RecordingErrorHandler();
          etagInt.onError(
            DioException(
              requestOptions: RequestOptions(
                baseUrl: 'https://etag-err.test',
                path: '/e',
              ),
              response: Response<dynamic>(
                requestOptions: RequestOptions(path: '/e'),
                statusCode: 304,
              ),
              type: DioExceptionType.badResponse,
            ),
            ehEtag,
          );
          await Future<void>.delayed(const Duration(milliseconds: 20));
          expect(ehEtag.nextError, isNotNull);

          // 4. LikePerformanceInterceptor verboseLogging
          LikeConstants.apply(
            LikeConstants.current.copyWith(verboseLogging: true),
          );
          final perf = LikePerformanceInterceptor();
          final perfReq = RequestOptions(path: '/perf');
          perf.onRequest(perfReq, _RecordingRequestHandler());
          perf.onResponse(
            Response<dynamic>(requestOptions: perfReq, statusCode: 200),
            _RecordingResponseHandler(),
          );
          LikeConstants.apply(
            LikeConstants.current.copyWith(verboseLogging: false),
          );

          // 5. LikeRetryInterceptor: exponential backoff + cancelled zero delay + non-DioException
          final retryDio = Dio(BaseOptions(baseUrl: 'https://retry-cov.test'));
          retryDio.interceptors.add(
            InterceptorsWrapper(
              onRequest: (o, h) => throw StateError('non_dio_retry_boom'),
            ),
          );
          final retry = LikeRetryInterceptor(
            dio: retryDio,
            policy: LikeRetryPolicy(
              maximumDelay: const Duration(milliseconds: 5),
              random: () => 0.0,
            ),
          );
          final ehNonDio = _RecordingErrorHandler();
          await retry.onError(
            DioException(
              requestOptions: RequestOptions(
                baseUrl: 'https://retry-cov.test',
                path: '/r',
                extra: {
                  'x-retry-count': 2,
                  'retryDelays': [0],
                  'maxAutoRetries': 5,
                },
              ),
              type: DioExceptionType.connectionTimeout,
            ),
            ehNonDio,
          );
          expect(ehNonDio.nextError?.error, isA<StateError>());

          final preCancelled = CancelToken()..cancel('stop');
          final ehPreCancel = _RecordingErrorHandler();
          await retry.onError(
            DioException(
              requestOptions: RequestOptions(
                baseUrl: 'https://retry-cov.test',
                path: '/r2',
                cancelToken: preCancelled,
                extra: {
                  'retryDelays': [0],
                },
              ),
              type: DioExceptionType.connectionTimeout,
            ),
            ehPreCancel,
          );
          expect(ehPreCancel.nextError, isNotNull);

          // 6. LikeMockInterceptor: empty rules, non-matching baseUrl, non-2xx badResponse
          LikeConstants.apply(
            LikeConstants.current.copyWith(mockEnabled: true),
          );
          final mockCtrl = MockController();
          await mockCtrl.init();
          mockCtrl.isEngineEnabled.value = true;
          final mockInt = LikeMockInterceptor();
          final rhEmpty = _RecordingRequestHandler();
          mockInt.onRequest(RequestOptions(path: '/m'), rhEmpty);
          expect(rhEmpty.nextOptions, isNotNull);

          await mockCtrl.addRule(
            MockRule(
              id: 'r_base_regex',
              method: 'GET',
              pathPattern: '/m',
              baseUrlPattern: 'other.host',
              useRegex: true,
              statusCode: 200,
              responseBody: '{}',
            ),
          );
          await mockCtrl.addRule(
            MockRule(
              id: 'r_base_plain',
              method: 'GET',
              pathPattern: '/m',
              baseUrlPattern: 'another.host',
              useRegex: false,
              statusCode: 200,
              responseBody: '{}',
            ),
          );
          await mockCtrl.addRule(
            MockRule(
              id: 'r_500',
              method: 'GET',
              pathPattern: '/m500',
              statusCode: 500,
              responseHeaders: {'x-mock': 'yes'},
              responseBody: '{"err":true}',
            ),
          );
          final rh500 = _RecordingRequestHandler();
          mockInt.onRequest(
            RequestOptions(
              baseUrl: 'https://mock.test',
              path: '/m500',
              validateStatus: (s) => s != null && s < 400,
            ),
            rh500,
          );
          await Future<void>.delayed(const Duration(milliseconds: 20));
          expect(rh500.rejectedError?.type, DioExceptionType.badResponse);
          mockCtrl.reset();

          // 7. LikeAuthInterceptor: global authConfig, stale session, 401 isRetry logout, 429 retry
          var globalLogout = 0;
          LikeConstants.apply(
            LikeConstants.current.copyWith(
              rateLimitEnabled: true,
              autoRetryRateLimit: true,
              authConfig: LikeAuthConfig(
                getToken: () async => 'g_tok',
                refreshToken: () async => 'g_ref',
                onLogout: ({bool force = false, int? statusCode}) async =>
                    globalLogout++,
                getApiKey: () async => 'g_key',
              ),
            ),
          );
          final authDio = Dio(BaseOptions(baseUrl: 'https://auth-cov.test'));
          authDio.interceptors.add(
            InterceptorsWrapper(
              onRequest: (o, h) => h.resolve(
                Response<dynamic>(requestOptions: o, statusCode: 200),
              ),
            ),
          );
          final authInt = LikeAuthInterceptor(dio: authDio);
          final authReq = RequestOptions(
            baseUrl: 'https://auth-cov.test',
            path: '/a',
            extra: {'withAuth': true, 'withApiKey': true},
          );
          final rhAuth = _RecordingRequestHandler();
          await authInt.onRequest(authReq, rhAuth);
          expect(rhAuth.nextOptions?.headers['Authorization'], 'Bearer g_tok');

          // 401 with isRetry == true -> triggers onLogout
          final eh401Retry = _RecordingErrorHandler();
          authInt.onError(
            DioException(
              requestOptions: RequestOptions(
                baseUrl: 'https://auth-cov.test',
                path: '/a',
                extra: {'withAuth': true, 'isRetry': true},
              ),
              response: Response<dynamic>(
                requestOptions: RequestOptions(path: '/a'),
                statusCode: 401,
              ),
              type: DioExceptionType.badResponse,
            ),
            eh401Retry,
          );
          await Future<void>.delayed(const Duration(milliseconds: 30));
          expect(globalLogout, 1);

          // 429 rate-limit retry with Retry-After: 0 and FormData clone
          final eh429 = _RecordingErrorHandler();
          authInt.onError(
            DioException(
              requestOptions: RequestOptions(
                baseUrl: 'https://auth-cov.test',
                path: '/rl',
                method: 'GET',
                data: FormData.fromMap({'k': 'v'}),
              ),
              response: Response<dynamic>(
                requestOptions: RequestOptions(path: '/rl'),
                statusCode: 429,
                headers: Headers.fromMap({
                  'retry-after': ['0'],
                }),
              ),
              type: DioExceptionType.badResponse,
            ),
            eh429,
          );
          await Future<void>.delayed(const Duration(milliseconds: 30));
          expect(eh429.resolvedResponse?.statusCode, 200);

          // 8. LikeOfflineSyncInterceptor syncSingle: withAuth, legacy data, invalidates, origin mismatch
          final offBox = await Hive.openBox<dynamic>('off_sync_extra');
          final offDio = Dio(BaseOptions(baseUrl: 'https://off.test'));
          offDio.interceptors.add(
            InterceptorsWrapper(
              onRequest: (o, h) => h.resolve(
                Response<dynamic>(requestOptions: o, statusCode: 200),
              ),
            ),
          );
          final offInt = LikeOfflineSyncInterceptor(
            dio: offDio,
            queueBox: offBox,
            autoSchedule: false,
            authConfig: LikeAuthConfig(getToken: () async => 'off_tok'),
          );
          await offBox.put('k_ok', {
            'scope': '',
            'origin': LikeConnectivityManager.canonicalOrigin(
              'https://off.test',
            ),
            'path': '/items',
            'method': 'POST',
            'withAuth': true,
            'data': {
              'nested': [
                {'k': 'v'},
              ],
            },
            'invalidates': ['items'],
          });
          await offInt.syncSingle('k_ok');
          expect(offBox.containsKey('k_ok'), isFalse);

          await offBox.put('k_skip', {'eligible': false});
          await offInt.syncSingle('k_skip');
          await offInt.dispose();
          await offBox.close();
        } finally {
          await harness.tearDown();
        }
      },
    );
  });
}
