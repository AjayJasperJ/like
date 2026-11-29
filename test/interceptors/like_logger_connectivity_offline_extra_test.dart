import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:like/src/interceptors/like_logger_interceptor.dart';
import 'package:like/testing.dart';

import '../support/hive_test_harness.dart';
import '../support/test_fixtures.dart';

void main() {
  final harness = HiveTestHarness();

  setUp(() async {
    await harness.setUp(
      config: TestFixtures.defaultTestConfig().copyWith(
        enableLogging: true,
        verboseLogging: true,
        compactApiLogs: true,
        disableFileLogging: true,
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

  group(
    'Logger, Connectivity onError & OfflineSync Extra (TC-NET-0076, 0079, 0084, 0085)',
    () {
      test(
        '[TC-NET-0076] LikeConnectivityInterceptor.onError triggers probe on real socket error and skips synthetic',
        () async {
          var probeCalls = 0;
          LikeConnectivityManager().debugConfigure(
            interfaceCheck: () async => <ConnectivityResult>[
              ConnectivityResult.wifi,
            ],
            internetCheck: (_, _) async => true,
            serverCheck: (_, _, _) async {
              probeCalls++;
              return false;
            },
          );

          final interceptor = LikeConnectivityInterceptor();
          final syntheticErr = DioException(
            requestOptions: RequestOptions(
              path: '/syn',
              extra: <String, dynamic>{'like.synthetic': true},
            ),
            type: DioExceptionType.connectionError,
          );
          final h1 = _PassErrorHandler();
          interceptor.onError(syntheticErr, h1);
          await Future<void>.delayed(const Duration(milliseconds: 20));
          expect(probeCalls, 0);

          final realErr = DioException(
            requestOptions: RequestOptions(
              path: 'https://api.example.test/real',
            ),
            type: DioExceptionType.connectionError,
          );
          final h2 = _PassErrorHandler();
          interceptor.onError(realErr, h2);
          await Future<void>.delayed(const Duration(milliseconds: 20));
          expect(probeCalls, 1);
          expect(h2.nextCalled, isTrue);
        },
      );

      test(
        '[TC-NET-0079] LikeLoggerInterceptor logs request, response, FormData, error, and respects disableLogger',
        () async {
          final emitted = <String>[];
          final sub = LikeLogger.logStream.listen(emitted.add);
          addTearDown(sub.cancel);

          final dio = Dio(BaseOptions(baseUrl: TestFixtures.baseUrl));
          dio.httpClientAdapter = MockHttpClientAdapter((options, _, _) {
            if (options.uri.path == '/err') {
              return MockHttpClientAdapter.jsonResponse(<String, dynamic>{
                'err': true,
              }, statusCode: 500);
            }
            return MockHttpClientAdapter.jsonResponse(<String, dynamic>{
              'ok': true,
            });
          });
          dio.interceptors.add(LikeLoggerInterceptor());

          await dio.post<dynamic>(
            '/form',
            data: FormData.fromMap(<String, dynamic>{'field': 'val'}),
          );
          await Future<void>.delayed(Duration.zero);
          expect(emitted, isNotEmpty);

          final beforeDisabled = emitted.length;
          await dio.get<dynamic>(
            '/quiet',
            options: Options(extra: <String, dynamic>{'disableLogger': true}),
          );
          await Future<void>.delayed(Duration.zero);
          expect(emitted.length, beforeDisabled);

          await expectLater(
            () => dio.get<dynamic>('/err'),
            throwsA(isA<DioException>()),
          );
          await Future<void>.delayed(Duration.zero);
          expect(emitted.length, greaterThan(beforeDisabled));
        },
      );

      test(
        '[TC-NET-0084] LikeOfflineSyncInterceptor.syncQueue coalesces concurrent per-origin drains',
        () async {
          var fail = true;
          var sentCount = 0;
          final gate = Completer<void>();
          final dio = Dio(BaseOptions(baseUrl: TestFixtures.baseUrl));
          dio.httpClientAdapter = MockHttpClientAdapter((options, _, _) async {
            if (fail) {
              throw DioException(
                requestOptions: options,
                type: DioExceptionType.connectionError,
              );
            }
            sentCount++;
            await gate.future;
            return MockHttpClientAdapter.jsonResponse(<String, dynamic>{
              'ok': true,
            });
          });

          final box = await Hive.openBox<dynamic>('tc_0084_queue');
          final offlineSync = LikeOfflineSyncInterceptor(
            dio: dio,
            queueBox: box,
          );
          dio.interceptors.add(offlineSync);

          await expectLater(
            () => dio.post<dynamic>(
              '/coalesce',
              options: Options(extra: <String, dynamic>{'offlineSync': true}),
            ),
            throwsA(isA<DioException>()),
          );

          fail = false;
          LikeConnectivityManager().markServerAvailable(
            serverUrl: TestFixtures.baseUrl,
          );
          final d1 = offlineSync.syncQueue(origin: TestFixtures.baseUrl);
          final d2 = offlineSync.syncQueue(origin: TestFixtures.baseUrl);
          await Future<void>.delayed(const Duration(milliseconds: 20));
          gate.complete();
          await Future.wait(<Future<void>>[d1, d2]);
          await Future<void>.delayed(const Duration(milliseconds: 50));

          expect(sentCount, 1);
          await offlineSync.dispose();
          await box.close();
        },
      );

      test(
        '[TC-NET-0085] LikeOfflineSyncInterceptor retryTask/cancelTask throw StateError on session mismatch',
        () async {
          var scope = const LikeSessionScope(
            environment: 'dev',
            accountId: 'acc_1',
          );
          final dio = Dio(BaseOptions(baseUrl: TestFixtures.baseUrl));
          dio.httpClientAdapter = MockHttpClientAdapter((options, _, _) {
            throw DioException(
              requestOptions: options,
              type: DioExceptionType.connectionError,
            );
          });
          final offlineSync = LikeOfflineSyncInterceptor(
            dio: dio,
            queueBox: LikeService.boxOfflineQueue,
            currentSession: () => scope,
          );
          dio.interceptors.add(offlineSync);

          await expectLater(
            () => dio.post<dynamic>(
              '/m1',
              options: Options(extra: <String, dynamic>{'offlineSync': true}),
            ),
            throwsA(isA<DioException>()),
          );

          final key = offlineSync.queueKeys.single;
          scope = const LikeSessionScope(
            environment: 'dev',
            accountId: 'acc_2',
          );

          await expectLater(() => offlineSync.retryTask(key), throwsStateError);
          await expectLater(
            () => offlineSync.cancelTask(key),
            throwsStateError,
          );
          await offlineSync.dispose();
        },
      );
    },
  );
}

class _PassErrorHandler extends ErrorInterceptorHandler {
  bool nextCalled = false;

  @override
  void next(DioException err) {
    nextCalled = true;
  }
}
