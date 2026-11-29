import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:like/like.dart';
import 'package:like/src/interceptors/like_connectivity_interceptor.dart';
import 'package:like/src/interceptors/like_logger_interceptor.dart';
import 'package:like/src/interceptors/like_offline_sync_interceptor.dart';
import 'package:like/src/interceptors/like_retry_interceptor.dart';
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
  });
}
