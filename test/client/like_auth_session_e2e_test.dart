import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart';
import 'package:like/src/services/like_connectivity_manager.dart';

import '../support/hive_test_harness.dart';

class _RealHttpOverrides extends HttpOverrides {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final harness = HiveTestHarness();

  tearDown(() async {
    await harness.tearDown();
  });

  group('Auth, Session Scope, Auto-Refresh & Logout E2E', () {
    test(
      '1. Login (401 does not refresh/logout) -> Coalesced 401 refresh -> Retry 401 triggers onLogout -> User B cache isolation',
      () async {
        var activeValidToken = 'tok_1';
        var refreshCount = 0;
        var logoutCount = 0;
        int? lastLogoutCode;
        bool? lastLogoutForce;

        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));
        unawaited(
          server.forEach((HttpRequest request) async {
            final path = request.uri.path;
            final auth = request.headers.value('authorization');

            if (path == '/login') {
              final body = await utf8.decoder.bind(request).join();
              final json = jsonDecode(body) as Map<String, dynamic>;
              if (json['password'] != 'secret') {
                request.response.statusCode = HttpStatus.unauthorized;
              } else {
                request.response.statusCode = HttpStatus.ok;
                request.response.headers.contentType = ContentType.json;
                request.response.write(jsonEncode({'token': 'tok_1'}));
              }
              await request.response.close();
              return;
            }

            if (auth != 'Bearer $activeValidToken') {
              await request.drain<void>();
              request.response.statusCode = HttpStatus.unauthorized;
              await request.response.close();
              return;
            }
            await request.drain<void>();

            request.response.statusCode = HttpStatus.ok;
            request.response.headers.contentType = ContentType.json;
            request.response.write(
              jsonEncode({'path': path, 'tokenUsed': auth}),
            );
            await request.response.close();
          }),
        );

        final prevOverrides = HttpOverrides.current;
        HttpOverrides.global = _RealHttpOverrides();
        addTearDown(() => HttpOverrides.global = prevOverrides);

        var clientToken = 'tok_1';
        var nextRefreshToken = 'tok_2';

        final baseUrl = 'http://127.0.0.1:${server.port}';
        await harness.setUp(
          config: LikeConfig(
            projectName: 'auth_session_e2e',
            baseUrl: baseUrl,
            enableLogging: false,
            silentConsole: true,
            offlineSyncEnabled: false,
            authConfig: LikeAuthConfig(
              getToken: () => clientToken,
              refreshToken: () async {
                refreshCount++;
                await Future<void>.delayed(const Duration(milliseconds: 30));
                clientToken = nextRefreshToken;
                return clientToken;
              },
              onLogout: ({int? statusCode, bool force = false}) {
                logoutCount++;
                lastLogoutCode = statusCode;
                lastLogoutForce = force;
              },
            ),
          ),
        );

        LikeConnectivityManager().debugConfigure(
          interfaceCheck: () async => <ConnectivityResult>[
            ConnectivityResult.wifi,
          ],
          internetCheck: (_, _) async => true,
          serverCheck: (_, _, _) async => true,
        );

        final client = LikeClient(baseUrl: baseUrl);
        addTearDown(client.dispose);

        // 1. Failed login (withAuth: false) -> 401 must NOT refresh or logout
        final badLogin = await client.post(
          '/login',
          body: {'password': 'wrong'},
          withAuth: false,
        );
        expect(badLogin.isSuccess, isFalse);
        expect(badLogin.error?.type, LikeApiErrorType.unauthorized);
        expect(refreshCount, 0);
        expect(logoutCount, 0);

        // 2. Successful login -> switch to user_A session scope
        final okLogin = await client.post(
          '/login',
          body: {'password': 'secret'},
          withAuth: false,
        );
        expect(okLogin.isSuccess, isTrue);
        client.setSessionScope(const LikeSessionScope(accountId: 'user_A'));

        // 3. Server rotates expected token to tok_2 while client still holds expired tok_1.
        // Fire 3 concurrent withAuth requests -> only 1 refreshToken() call, all 3 succeed!
        activeValidToken = 'tok_2';
        final concurrent = await Future.wait([
          client.get(
            '/profile',
            withAuth: true,
            ars: const LikeARS(sessionStale: true),
          ),
          client.get('/feed', withAuth: true),
          client.post(
            '/messages',
            body: {'text': 'hi'},
            withAuth: true,
            requestConfig: const LikeRequestConfig(idempotencyKey: 'msg-1'),
          ),
        ]);
        expect(
          concurrent.every((r) => r.isSuccess),
          isTrue,
          reason: concurrent
              .map((r) => '${r.isSuccess}:${r.error}')
              .join(' | '),
        );
        expect(refreshCount, 1);
        expect(logoutCount, 0);

        // 4. Refresh returns a token that STILL fails 401 -> triggers coalesced onLogout
        activeValidToken = 'tok_server_revoked';
        nextRefreshToken = 'tok_rejected';
        final revoked = await client.get(
          '/feed',
          withAuth: true,
          ars: const LikeARS(disableCache: true),
        );
        expect(revoked.isSuccess, isFalse);
        expect(revoked.error?.type, LikeApiErrorType.unauthorized);
        expect(refreshCount, 2);
        expect(logoutCount, 1);
        expect(lastLogoutCode, 401);
        expect(lastLogoutForce, isTrue);

        // 5. Logout -> switch to user_B -> must NOT get user_A's cached /profile
        client.setSessionScope(const LikeSessionScope());
        clientToken = 'tok_user_b';
        activeValidToken = 'tok_user_b';
        client.setSessionScope(const LikeSessionScope(accountId: 'user_B'));

        final userBProfile = await client.get(
          '/profile',
          withAuth: true,
          ars: const LikeARS(sessionStale: true),
        );
        expect(userBProfile.isSuccess, isTrue);
        expect(userBProfile.isFromCache, isFalse);
        expect(userBProfile.data?.data['tokenUsed'], 'Bearer tok_user_b');
      },
    );

    test(
      '2. Session switch mid-flight cancels old session refresh/response without leaking',
      () async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));
        unawaited(
          server.forEach((HttpRequest request) async {
            await Future<void>.delayed(const Duration(milliseconds: 60));
            request.response.statusCode = HttpStatus.unauthorized;
            await request.response.close();
          }),
        );

        final prevOverrides = HttpOverrides.current;
        HttpOverrides.global = _RealHttpOverrides();
        addTearDown(() => HttpOverrides.global = prevOverrides);

        final baseUrl = 'http://127.0.0.1:${server.port}';
        await harness.setUp(
          config: LikeConfig(
            projectName: 'auth_midflight_switch',
            baseUrl: baseUrl,
            enableLogging: false,
            silentConsole: true,
            offlineSyncEnabled: false,
          ),
        );

        LikeConnectivityManager().debugConfigure(
          interfaceCheck: () async => <ConnectivityResult>[
            ConnectivityResult.wifi,
          ],
          internetCheck: (_, _) async => true,
          serverCheck: (_, _, _) async => true,
        );

        var refreshCalled = 0;
        var logoutCalled = 0;
        final client = LikeClient(
          baseUrl: baseUrl,
          authConfig: LikeAuthConfig(
            getToken: () => 'tok_a',
            refreshToken: () async {
              refreshCalled++;
              return 'tok_a2';
            },
            onLogout: ({int? statusCode, bool force = false}) {
              logoutCalled++;
            },
          ),
        );
        addTearDown(client.dispose);

        client.setSessionScope(const LikeSessionScope(accountId: 'user_A'));
        final inflight = client.get('/me', withAuth: true);
        await Future<void>.delayed(const Duration(milliseconds: 15));
        // User logs out / switches before 401 arrives
        client.setSessionScope(const LikeSessionScope(accountId: 'user_B'));

        final res = await inflight;
        expect(res.isSuccess, isFalse);
        expect(res.error?.type, LikeApiErrorType.cancelled);
        expect(refreshCalled, 0);
        expect(logoutCalled, 0);
      },
    );
  });
}
