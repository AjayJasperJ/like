import 'dart:async';
import 'dart:isolate';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/src/client/internal/like_helpers.dart' as internal_helpers;
import 'package:like/src/client/internal/like_mapper.dart';
import 'package:like/src/client/internal/like_registry.dart';
import 'package:like/testing.dart';

import '../support/test_fixtures.dart';

void main() {
  tearDown(() async {
    await resetAllLikeGlobals(closeBoxes: true);
  });

  group('Internal Client Helpers, Factory, ErrorHandler & Registry', () {
    test(
      '[TC-NET-0024] internal/LikeHelpers.generateRequestKey builds sorted key',
      () {
        expect(
          internal_helpers.LikeHelpers.generateRequestKey(
            'GET',
            '/a/',
            <String, dynamic>{'b': 1, 'a': 2},
          ),
          'GET:/a?a=2&b=1',
        );
      },
    );

    test(
      '[TC-NET-0025] LikeMapper.map handles large and deep payloads',
      () async {
        final large = List<Map<String, dynamic>>.generate(
          1500,
          (i) => <String, dynamic>{'id': i, 'text': 'x' * 40},
        );
        final mapped = await LikeMapper.map<int>(
          large,
          (dynamic d) => (d as List<dynamic>).length,
        );
        expect(mapped, 1500);

        Map<String, dynamic> deep = <String, dynamic>{'v': 1};
        for (var i = 0; i < 20; i++) {
          deep = <String, dynamic>{'child': deep};
        }
        final deepOut = await LikeMapper.map<bool>(
          deep,
          (dynamic d) => d is Map,
        );
        expect(deepOut, isTrue);
      },
    );

    test(
      '[TC-NET-0026] LikeMapper.map falls back to main thread on unsendable closure',
      () async {
        final port = ReceivePort();
        addTearDown(port.close);

        final result = await LikeMapper.map<int>(List<int>.filled(20000, 1), (
          dynamic d,
        ) {
          // Captures non-sendable ReceivePort -> compute throws immediately -> fallback.
          expect(port.sendPort, isNotNull);
          return (d as List<dynamic>).length;
        }, thresholdKB: 1);
        expect(result, 20000);
      },
    );

    test(
      '[TC-NET-0027] LikeRegistry.dispose cancels in-flight tokens and disables L1',
      () {
        final reg = LikeRegistry();
        final ct = CancelToken();
        reg.addInFlight(
          'k',
          Future<LikeStateResponse<dynamic>>.value(
            LikeStateResponse<dynamic>.idle(),
          ),
          cancelToken: ct,
        );
        reg.dispose();

        expect(ct.isCancelled, isTrue);
        reg.setL1('k', LikeStateResponse<dynamic>.idle());
        expect(reg.getL1('k'), isNull);
      },
    );

    test(
      '[TC-NET-0040] LikeClientFactory.create attaches interceptors in exact order',
      () {
        LikeConstants.apply(
          TestFixtures.defaultTestConfig().copyWith(mockEnabled: true),
        );
        final dio = LikeClientFactory.create(
          baseUrl: 'https://a.test/',
          registry: LikeRequestRegistry(),
        );
        addTearDown(dio.close);

        expect(dio.options.baseUrl, 'https://a.test');
        final types = dio.interceptors
            .map((i) => i.runtimeType.toString())
            .toList();
        expect(
          types,
          containsAllInOrder(<String>[
            'LikeSessionInterceptor',
            'LikeTraceCaptureInterceptor',
            'LikeMockInterceptor',
            'LikeEtagInterceptor',
            'LikeCacheInterceptor',
            'LikeConnectivityInterceptor',
            'LikeRetryInterceptor',
            'LikePerformanceInterceptor',
            'LikeThrottlingInterceptor',
            'LikeNetworkQualityInterceptor',
            'LikeAuthInterceptor',
          ]),
        );
      },
    );

    test(
      '[TC-NET-0041] LikeClientFactory.create skips LikeOfflineSyncInterceptor when box closed',
      () {
        final dio = LikeClientFactory.create(
          baseUrl: TestFixtures.baseUrl,
          registry: LikeRequestRegistry(),
        );
        addTearDown(dio.close);

        expect(
          dio.interceptors.whereType<LikeOfflineSyncInterceptor>(),
          isEmpty,
        );
      },
    );

    test(
      '[TC-NET-0042] LikeErrorHandler.parseResponse maps HTTP 300..511 codes',
      () async {
        final expected = <int, LikeApiErrorType>{
          400: LikeApiErrorType.badRequest,
          401: LikeApiErrorType.unauthorized,
          403: LikeApiErrorType.forbidden,
          404: LikeApiErrorType.notFound,
          405: LikeApiErrorType.methodNotAllowed,
          408: LikeApiErrorType.timeout,
          409: LikeApiErrorType.conflict,
          410: LikeApiErrorType.gone,
          413: LikeApiErrorType.payloadTooLarge,
          429: LikeApiErrorType.rateLimit,
          500: LikeApiErrorType.server,
          503: LikeApiErrorType.serverUnavailable,
          511: LikeApiErrorType.unauthorized,
        };

        for (final entry in expected.entries) {
          final err = await LikeErrorHandler.parseResponse(
            Response<dynamic>(
              requestOptions: RequestOptions(path: '/x'),
              statusCode: entry.key,
              data: <String, dynamic>{'message': 'm_${entry.key}'},
            ),
          );
          expect(err.type, entry.value, reason: 'Status ${entry.key}');
          expect(err.code, entry.key);
        }
      },
    );

    test(
      '[TC-NET-0043] LikeErrorHandler.handle maps DioExceptionTypes & OFFLINE_QUEUED',
      () async {
        LikeConnectivityManager().debugSetStatus(internet: true, server: true);
        final req = RequestOptions(path: '/x');

        final queued = await LikeErrorHandler.handle(
          DioException(requestOptions: req, error: 'OFFLINE_QUEUED'),
        );
        expect(queued.type, LikeApiErrorType.offlineQueued);
        expect(queued.code, 202);

        final cancelled = await LikeErrorHandler.handle(
          DioException(requestOptions: req, type: DioExceptionType.cancel),
        );
        expect(cancelled.type, LikeApiErrorType.cancelled);

        final timeout = await LikeErrorHandler.handle(
          DioException(
            requestOptions: req,
            type: DioExceptionType.connectionTimeout,
          ),
        );
        expect(timeout.type, LikeApiErrorType.timeout);

        LikeConnectivityManager().debugSetStatus(
          internet: false,
          server: false,
        );
        final offline = await LikeErrorHandler.handle(
          DioException(
            requestOptions: req,
            type: DioExceptionType.connectionError,
          ),
        );
        expect(offline.type, LikeApiErrorType.network);
      },
    );

    test(
      '[TC-NET-0044] LikeErrorHandler.handle maps non-Dio Dart exceptions',
      () async {
        expect(
          (await LikeErrorHandler.handle(const FormatException('bad'))).type,
          LikeApiErrorType.parsing,
        );
        expect(
          (await LikeErrorHandler.handle(TimeoutException('late'))).type,
          LikeApiErrorType.timeout,
        );
        expect(
          (await LikeErrorHandler.handle(ArgumentError('bad'))).type,
          LikeApiErrorType.unknown,
        );
      },
    );

    test(
      '[TC-NET-0045] LikeRequestRegistry evicts oldest L1 entries at maxL1CacheItems',
      () {
        final reg = LikeRequestRegistry();
        for (var i = 0; i < 205; i++) {
          reg.addSessionKey(
            'k_$i',
            response: Response<dynamic>(
              requestOptions: RequestOptions(path: '/$i'),
              statusCode: 200,
            ),
          );
        }
        expect(reg.getSessionData('k_0'), isNull);
        expect(reg.getSessionData('k_4'), isNull);
        expect(reg.getSessionData('k_5'), isNotNull);
        expect(reg.getSessionData('k_204'), isNotNull);
      },
    );

    test(
      '[TC-NET-0046] LikeRequestRegistry.removeInFlight identity guard & invalidateKeys',
      () {
        final reg = LikeRequestRegistry();
        final f1 = Future<Response<dynamic>>.value(
          Response<dynamic>(requestOptions: RequestOptions(path: '/a')),
        );
        final f2 = Future<Response<dynamic>>.value(
          Response<dynamic>(requestOptions: RequestOptions(path: '/a')),
        );
        final ct1 = CancelToken();
        final ct2 = CancelToken();

        reg.addInFlight('k', (f1, ct1));
        reg.addInFlight('k', (f2, ct2));

        expect(reg.removeInFlight('k', f1), isFalse);
        expect(reg.getInFlight('k')?.$1, same(f2));

        reg.invalidateKeys(<String>['k']);
        expect(ct2.isCancelled, isTrue);
        expect(reg.getInFlight('k'), isNull);
      },
    );

    test(
      'LikeErrorHandler hides technical errors and applies customErrorMessages',
      () async {
        LikeConstants.apply(
          TestFixtures.defaultTestConfig().copyWith(
            hideTechnicalErrors: true,
            technicalErrorMessage: 'Oops, something went wrong.',
            customErrorMessages: <LikeApiErrorType, String>{
              LikeApiErrorType.rateLimit: 'Slow down please!',
              LikeApiErrorType.offlineQueued: 'Saved for later.',
            },
          ),
        );

        final req = RequestOptions(path: '/chat');

        // 404 -> masked to unknown + technicalErrorMessage + rawResponse cleared
        final err404 = await LikeErrorHandler.parseResponse(
          Response<dynamic>(
            requestOptions: req,
            statusCode: 404,
            data: <String, dynamic>{'message': 'Route /chat not found'},
          ),
        );
        expect(err404.type, LikeApiErrorType.unknown);
        expect(err404.message, 'Oops, something went wrong.');
        expect(err404.rawResponse, isNull);

        // 500 -> masked to unknown
        final err500 = await LikeErrorHandler.parseResponse(
          Response<dynamic>(
            requestOptions: req,
            statusCode: 500,
            data: <String, dynamic>{'message': 'SQL syntax error'},
          ),
        );
        expect(err500.type, LikeApiErrorType.unknown);
        expect(err500.message, 'Oops, something went wrong.');
        expect(err500.rawResponse, isNull);

        // badCertificate -> masked to unknown
        final badCert = await LikeErrorHandler.handle(
          DioException(
            requestOptions: req,
            type: DioExceptionType.badCertificate,
          ),
        );
        expect(badCert.type, LikeApiErrorType.unknown);
        expect(badCert.message, 'Oops, something went wrong.');

        // Actionable types preserved + customErrorMessages applied
        final err429 = await LikeErrorHandler.parseResponse(
          Response<dynamic>(requestOptions: req, statusCode: 429),
        );
        expect(err429.type, LikeApiErrorType.rateLimit);
        expect(err429.message, 'Slow down please!');

        final queued = await LikeErrorHandler.handle(
          DioException(requestOptions: req, error: 'OFFLINE_QUEUED'),
        );
        expect(queued.type, LikeApiErrorType.offlineQueued);
        expect(queued.message, 'Saved for later.');
      },
    );
  });
}
