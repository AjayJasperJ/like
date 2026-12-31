import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/testing.dart';

import '../support/hive_test_harness.dart';
import '../support/test_fixtures.dart';

class _RealHttpOverrides extends HttpOverrides {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final harness = HiveTestHarness();

  tearDown(() async => harness.tearDown());

  test('credential query detection normalizes case and common aliases', () {
    for (final name in <String>[
      'access_token',
      'AUTH.TOKEN',
      'x-api-key',
      'X-Amz-Signature',
      'clientSecret',
      'key',
    ]) {
      expect(
        LikeSessionIdentity.hasSensitiveUrlParameter(
          Uri.parse(
            'https://api.example.test/?${Uri.encodeQueryComponent(name)}=secret',
          ),
        ),
        isTrue,
        reason: 'credential query name should be detected: $name',
      );
    }
    expect(
      LikeSessionIdentity.hasSensitiveUrlParameter(
        Uri.parse('https://api.example.test/?page=2&sort=recent'),
      ),
      isFalse,
    );
  });

  test(
    'credential-like GET query is never served from or persisted to cache',
    () async {
      await harness.setUp(
        config: TestFixtures.defaultTestConfig().copyWith(
          cacheEnabled: true,
          offlineSyncEnabled: false,
          backgroundSyncEnabled: false,
        ),
      );
      var hits = 0;
      final (client, adapter) = createMockScopedClient(
        handler: (_, _, _) {
          hits++;
          return MockHttpClientAdapter.jsonResponse({'hit': hits});
        },
      );
      addTearDown(client.dispose);

      for (var i = 0; i < 2; i++) {
        final result = await client.get(
          'https://api.example.test/profile?access_token=secret-value',
        );
        expect(result.isSuccess, isTrue);
      }

      expect(hits, 2, reason: 'secret-bearing URL must bypass L1 and L2 cache');
      expect(LikeService.cacheBox.isEmpty, isTrue);
      expect(
        LikeService.etagBox.values,
        isEmpty,
        reason: 'secret-bearing URL must not create a persistent ETag record',
      );
    },
  );

  test(
    'credential-like mutation query is rejected from offline persistence',
    () async {
      await harness.setUp(
        config: TestFixtures.defaultTestConfig().copyWith(
          cacheEnabled: false,
          offlineSyncEnabled: true,
          backgroundSyncEnabled: false,
        ),
      );
      final (client, _) = createMockScopedClient(
        handler: (options, _, _) => throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
        ),
      );
      addTearDown(client.dispose);

      final result = await client.post(
        '/payments?api_key=secret-value',
        body: {'amount': 10},
        offlineSync: true,
      );

      expect(result.isError, isTrue);
      expect(result.error?.type, isNot(LikeApiErrorType.offlineQueued));
      expect(LikeService.boxOfflineQueue.isEmpty, isTrue);
      expect(
        LikeService.boxOfflineQueue.values.toString(),
        isNot(contains('secret-value')),
      );
    },
  );

  test(
    'real loopback request strips caller and managed credentials across origins',
    () async {
      final previousOverrides = HttpOverrides.current;
      HttpOverrides.global = _RealHttpOverrides();
      addTearDown(() => HttpOverrides.global = previousOverrides);

      await harness.setUp(
        config: TestFixtures.defaultTestConfig().copyWith(
          baseUrl: 'http://api.example.test',
          offlineSyncEnabled: false,
          backgroundSyncEnabled: false,
        ),
      );
      LikeConnectivityManager().debugConfigure(
        interfaceCheck: () async => <ConnectivityResult>[
          ConnectivityResult.wifi,
        ],
        internetCheck: (_, _) async => true,
        serverCheck: (_, _, _) async => true,
      );

      String? receivedAuthorization;
      String? receivedApiKey;
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      unawaited(
        server.forEach((request) async {
          receivedAuthorization = request.headers.value(
            HttpHeaders.authorizationHeader,
          );
          receivedApiKey = request.headers.value('x-api-key');
          request.response.statusCode = HttpStatus.ok;
          request.response.write('ok');
          await request.response.close();
        }),
      );

      final client = LikeClient(
        baseUrl: 'http://api.example.test',
        authConfig: LikeAuthConfig(
          getToken: () => 'managed-secret',
          getApiKey: () => 'managed-api-key',
        ),
      );
      addTearDown(client.dispose);

      final response = await client.dio.get<String>(
        'http://127.0.0.1:${server.port}/capture',
        options: Options(
          extra: <String, dynamic>{'withAuth': true},
          headers: <String, dynamic>{
            HttpHeaders.authorizationHeader: 'Bearer caller-secret',
            'x-api-key': 'caller-api-key',
          },
        ),
      );

      expect(response.statusCode, HttpStatus.ok);
      expect(receivedAuthorization, isNull);
      expect(receivedApiKey, isNull);
    },
  );

  test(
    'real redirect cannot forward credentials to a different origin',
    () async {
      final previousOverrides = HttpOverrides.current;
      HttpOverrides.global = _RealHttpOverrides();
      addTearDown(() => HttpOverrides.global = previousOverrides);
      await harness.setUp(
        config: TestFixtures.defaultTestConfig().copyWith(
          offlineSyncEnabled: false,
          backgroundSyncEnabled: false,
        ),
      );
      LikeConnectivityManager().debugConfigure(
        interfaceCheck: () async => <ConnectivityResult>[
          ConnectivityResult.wifi,
        ],
        internetCheck: (_, _) async => true,
        serverCheck: (_, _, _) async => true,
      );

      String? firstOriginAuthorization;
      String? redirectedAuthorization;
      final target = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => target.close(force: true));
      unawaited(
        target.forEach((request) async {
          redirectedAuthorization = request.headers.value(
            HttpHeaders.authorizationHeader,
          );
          request.response.statusCode = HttpStatus.ok;
          request.response.write('target');
          await request.response.close();
        }),
      );

      final source = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => source.close(force: true));
      unawaited(
        source.forEach((request) async {
          firstOriginAuthorization = request.headers.value(
            HttpHeaders.authorizationHeader,
          );
          request.response.statusCode = HttpStatus.found;
          request.response.headers.set(
            HttpHeaders.locationHeader,
            'http://127.0.0.1:${target.port}/capture',
          );
          await request.response.close();
        }),
      );

      final baseUrl = 'http://127.0.0.1:${source.port}';
      final dio = Dio(BaseOptions(baseUrl: baseUrl));
      addTearDown(() => dio.close(force: true));

      final response = await dio.get<String>(
        '/redirect',
        options: Options(
          headers: <String, dynamic>{
            HttpHeaders.authorizationHeader: 'Bearer redirect-secret',
          },
        ),
      );

      expect(response.statusCode, HttpStatus.ok);
      expect(firstOriginAuthorization, 'Bearer redirect-secret');
      expect(redirectedAuthorization, isNull);
    },
  );
}
