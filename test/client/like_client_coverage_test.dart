import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart';
import 'package:like/testing.dart';
import 'package:like/src/client/internal/like_helpers.dart';
import 'package:like/src/client/internal/like_mapper.dart';
import 'package:like/src/client/internal/like_registry.dart';
import 'package:like/src/client/like_client_factory.dart';
import 'package:like/src/client/like_error_handler.dart';
import 'package:like/src/client/like_request_registry.dart';
import 'package:like/src/client/like_ssl_io.dart';
import 'package:like/src/services/like_pipeline.dart';
import '../support/hive_test_harness.dart';
import '../support/test_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group(
    'Client Coverage (LikeRegistry, LikeErrorHandler, LikeWebSocketClient, LikeClient)',
    () {
      test(
        'LikeRegistry in-flight, L1 LRU eviction, stale management, dispose',
        () {
          final reg = LikeRegistry();
          reg.clearL1();

          // In-flight > 50 eviction
          for (var i = 0; i < 55; i++) {
            reg.addInFlight(
              'k_$i',
              Future.value(LikeStateResponse.idle()),
              cancelToken: CancelToken(),
            );
          }
          expect(reg.getInFlight('k_0'), isNull);
          expect(reg.getInFlight('k_54'), isNotNull);
          reg.removeInFlight('k_54');
          expect(reg.getInFlight('k_54'), isNull);

          // L1 > 100 LRU eviction
          for (var i = 0; i < 105; i++) {
            reg.setL1('l1_$i', LikeStateResponse.success('v_$i'));
          }
          expect(reg.getL1('l1_0'), isNull);
          expect(reg.getL1('l1_104')?.data, 'v_104');

          // Stale management
          reg.markStale('GET|/users/1');
          expect(reg.isStale('GET|/users/1'), true);
          reg.resetStale(path: '/users/1');
          expect(reg.isStale('GET|/users/1'), false);
          reg.markStale('GET|/posts/1');
          reg.resetStale();
          expect(reg.isStale('GET|/posts/1'), false);

          reg.clearL1();
        },
      );

      test(
        'LikeErrorHandler SocketException, HttpException, TypeError, AssertionError, DioException variants',
        () async {
          final sockOnline = await LikeErrorHandler.handle(
            const SocketException('refused'),
          );
          expect(sockOnline.type, LikeApiErrorType.network);

          final httpErr = await LikeErrorHandler.handle(
            const HttpException('bad header'),
          );
          expect(httpErr.type, LikeApiErrorType.network);
          expect(httpErr.message, contains('HTTP Protocol Error'));

          final assertErr = await LikeErrorHandler.handle(
            AssertionError('bad assert'),
          );
          expect(assertErr.type, LikeApiErrorType.unknown);
          expect(assertErr.message, contains('Assertion Failed'));

          final badCertDio = await LikeErrorHandler.handle(
            DioException(
              requestOptions: RequestOptions(path: '/tls'),
              type: DioExceptionType.badCertificate,
            ),
          );
          expect(badCertDio.type, LikeApiErrorType.network);
          expect(badCertDio.message, contains('SSL'));

          final badRespDio = await LikeErrorHandler.handle(
            DioException(
              requestOptions: RequestOptions(path: '/bad'),
              type: DioExceptionType.badResponse,
            ),
          );
          expect(badRespDio.type, LikeApiErrorType.parsing);

          final connErrDio = await LikeErrorHandler.handle(
            DioException(
              requestOptions: RequestOptions(path: '/conn'),
              type: DioExceptionType.connectionError,
            ),
          );
          expect(connErrDio.type, LikeApiErrorType.network);

          final unknownSockDio = await LikeErrorHandler.handle(
            DioException(
              requestOptions: RequestOptions(path: '/unk'),
              type: DioExceptionType.unknown,
              error: const SocketException('drop'),
            ),
          );
          expect(unknownSockDio.type, LikeApiErrorType.network);
        },
      );

      test(
        'LikeWebSocketClient pause, resume, lifecycle, pipeline emit on message, send & disconnect',
        () async {
          final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
          final wsFuture = server.transform(WebSocketTransformer()).listen((
            ws,
          ) {
            ws.listen((msg) {
              ws.add(
                jsonEncode({
                  'path': '/ws-push',
                  'data': {'echo': msg},
                }),
              );
            });
          });

          final client = LikeWebSocketClient(
            url: 'ws://127.0.0.1:${server.port}/ws',
            pauseWhenBackgrounded: true,
            pingInterval: const Duration(milliseconds: 50),
          );

          final events = <dynamic>[];
          final pipeSub = LikePipeline().stream.listen((e) => events.add(e));
          final msgSub = client.messages.listen((m) => events.add(m));

          await client.connect();
          expect(client.isConnected, true);

          client.send({'hello': 'world'});
          await Future<void>.delayed(const Duration(milliseconds: 60));
          expect(events, isNotEmpty);

          // Pause & resume via methods and AppLifecycleState
          client.pause();
          client.resume();
          TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(
            AppLifecycleState.paused,
          );
          TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          );
          await Future<void>.delayed(const Duration(milliseconds: 20));

          await client.disconnect();
          expect(client.isConnected, false);
          client.send({'dropped': true}); // send while disconnected

          client.dispose();
          await pipeSub.cancel();
          await msgSub.cancel();
          await wsFuture.cancel();
          await server.close(force: true);

          // authTicketSupplier test
          final s2 = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
          final reqUris = <Uri>[];
          final sub2 = s2.listen((req) async {
            reqUris.add(req.uri);
            final ws = await WebSocketTransformer.upgrade(req);
            await ws.close();
          });
          final c2 = LikeWebSocketClient(
            url: 'ws://127.0.0.1:${s2.port}/ws',
            authTicketSupplier: () async => 'ticket_123',
            pauseWhenBackgrounded: false,
          );
          await c2.connect();
          expect(reqUris.single.queryParameters['ticket'], 'ticket_123');
          c2.dispose();
          await sub2.cancel();
          await s2.close(force: true);
        },
      );

      test('LikeClient sessionScope, origin, invalidateTags', () async {
        LikeClient.reset();
        final client = LikeClient();
        expect(client.origin, isA<String>());

        final scopes = <LikeSessionScope>[];
        final sub = client.sessionChanges.listen(scopes.add);
        client.setSessionScope(const LikeSessionScope(accountId: 'u1'));
        client.setSessionScope(
          const LikeSessionScope(accountId: 'u1'),
        ); // same scope no-op
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(scopes.length, 1);

        await client.invalidateTags(['profile']);
        await sub.cancel();
        LikeClient.reset();
      });

      test(
        'LikeClient put, patch, delete, multipart, namedBaseUrl, notifyRefresh',
        () async {
          LikeConnectivityManager().debugConfigure(
            interfaceCheck: () async => <ConnectivityResult>[
              ConnectivityResult.wifi,
            ],
            internetCheck: (_, _) async => true,
            serverCheck: (_, _, _) async => true,
          );
          LikeConstants.apply(
            LikeConfig(
              projectName: 'test',
              baseUrl: 'https://api.example.test',
              extraBaseUrls: {'alt': 'https://alt.example.test'},
              connectTimeout: const Duration(seconds: 5),
              receiveTimeout: const Duration(seconds: 5),
              sendTimeout: const Duration(seconds: 5),
            ),
          );
          final (client, _) = createMockScopedClient(
            handler: (options, _, _) => MockHttpClientAdapter.jsonResponse({
              'ok': true,
              'method': options.method,
              'baseUrl': options.baseUrl,
            }),
          );
          addTearDown(client.dispose);

          final putRes = await client.put('/items/1', body: {'a': 1});
          expect(putRes.isSuccess, true);

          final patchRes = await client.patch(
            '/items/1',
            body: {'a': 2},
            requestConfig: const LikeRequestConfig(namedBaseUrl: 'alt'),
          );
          expect(patchRes.isSuccess, true);

          final delRes = await client.delete(
            '/items/1',
            requestConfig: const LikeRequestConfig(
              baseUrl: 'https://override.example.test',
            ),
          );
          expect(delRes.isSuccess, true);

          final multiRes = await client.multipart(
            '/upload',
            fields: {'name': 'doc'},
            files: [
              MultipartBytesFile(
                field: 'file',
                filename: 'a.txt',
                bytes: utf8.encode('hello'),
              ),
            ],
          );
          expect(multiRes.isSuccess, true);

          client.notifyRefresh('reconnected');
        },
      );

      test(
        'LikeHelpers, LikeMapper, LikeRequestRegistry, LikeWebSocketClient disconnect-by-server & connectionStatus',
        () async {
          expect(
            LikeHelpers.normalizeBaseUrl('https://a.com/'),
            'https://a.com',
          );
          expect(LikeHelpers.parseJson('{"k":1}'), {'k': 1});
          expect(await LikeMapper.map<String>(null, (v) => v ?? 'nil'), 'nil');
          expect(
            await LikeMapper.map<int>(
              '1',
              (v) => int.parse(v as String),
              thresholdKB: -1,
            ),
            1,
          );

          final rr = LikeRequestRegistry();
          rr.addSessionKey(
            'GET|/a',
            response: Response<dynamic>(
              requestOptions: RequestOptions(path: '/a'),
            ),
          );
          expect(rr.isSessionStale('GET|/a'), true);
          rr.resetSessionStale(path: '/a');
          expect(rr.isSessionStale('GET|/a'), false);
          rr.addSessionKey(
            'GET|/b',
            response: Response<dynamic>(
              requestOptions: RequestOptions(path: '/b'),
            ),
          );
          rr.resetSessionStale();
          expect(rr.isSessionStale('GET|/b'), false);

          for (var i = 0; i <= LikeConstants.maxInFlightRequests + 2; i++) {
            rr.addInFlight('f_$i', (
              Future.value(
                Response<dynamic>(requestOptions: RequestOptions(path: '/$i')),
              ),
              CancelToken(),
            ));
          }
          rr.clear();
          rr.dispose();

          // WebSocket server-side close -> _handleDisconnect & connectionChanges stream
          final wsServer = await HttpServer.bind(
            InternetAddress.loopbackIPv4,
            0,
          );
          WebSocket? serverWs;
          final wsSub = wsServer.transform(WebSocketTransformer()).listen((ws) {
            serverWs = ws;
          });
          final wsClient = LikeWebSocketClient(
            url: 'ws://127.0.0.1:${wsServer.port}/ws',
            pauseWhenBackgrounded: false,
            maxReconnectAttempts: 0,
          );
          final statuses = <bool>[];
          final stSub = wsClient.connectionChanges.listen(statuses.add);
          await wsClient.connect();
          await serverWs?.close();
          await Future<void>.delayed(const Duration(milliseconds: 50));
          expect(statuses, containsAllInOrder([true, false]));

          await stSub.cancel();
          wsClient.dispose();
          await wsSub.cancel();
          await wsServer.close(force: true);
        },
      );

      test(
        'LikeClient utilities, sessionStale L1, withAuth, zone activeState, multipart filePaths',
        () async {
          LikeConnectivityManager().debugConfigure(
            interfaceCheck: () async => <ConnectivityResult>[
              ConnectivityResult.wifi,
            ],
            internetCheck: (_, _) async => true,
            serverCheck: (_, _, _) async => true,
          );
          final (client, _) = createMockScopedClient(
            handler: (options, _, _) => MockHttpClientAdapter.jsonResponse({
              'data': {'ok': true},
              'message': 'ok',
              'status': true,
            }),
          );
          addTearDown(client.dispose);

          expect(await client.checkConnectivity(force: true), isNotNull);
          expect(await client.checkServerReachability(force: true), isNotNull);
          client.updateBaseUrl('https://updated.example.test/');
          final cloned = client.copyWith(
            baseUrl: 'https://cloned.example.test',
            timeout: const Duration(seconds: 3),
          );
          cloned.dispose();

          // Anonymous withAuth & authenticated withAuth
          await client.get('/anon-auth', withAuth: true);
          client.setSessionScope(const LikeSessionScope(accountId: 'acc1'));
          await client.get(
            'relative-path',
            withAuth: true,
            requestConfig: LikeRequestConfig(
              unpacker: DefaultLikeUnpacker(),
              retryDelays: const [1],
              idempotencyKey: 'idem_1',
            ),
          );

          // Zone #likeActiveCancelToken + sessionStale L1 + suppressErrors + resetSessionStale
          final activeCancelToken = CancelToken();
          await runZoned(() async {
            await client.get(
              '/zoned',
              ars: const ARS(sessionStale: true, suppressErrors: true),
            );
            // Second call hits L1 cache with suppressErrors
            await client.get(
              '/zoned',
              ars: const ARS(sessionStale: true, suppressErrors: true),
            );
            // Third call hits L1 cache without suppressErrors
            await client.get(
              '/zoned',
              ars: const ARS(sessionStale: true, suppressErrors: false),
            );
            // Reset session stale
            await client.get(
              '/zoned',
              ars: const ARS(resetSessionStale: true, sessionStale: true),
            );
          }, zoneValues: {#likeActiveCancelToken: activeCancelToken});

          // Multipart with filePaths (Map<String, String> and Map<String, List<String>>)
          final tmpDir = await Directory.systemTemp.createTemp('like_mp_');
          final f1 = File('${tmpDir.path}/a.txt');
          await f1.writeAsString('hello');
          final mp1 = await client.multipart(
            '/up1',
            filePaths: {'doc': f1.path},
          );
          expect(mp1.isSuccess, true);
          final mp2 = await client.multipart(
            '/up2',
            filePaths: {
              'docs': [f1.path],
            },
          );
          expect(mp2.isSuccess, true);
          await tmpDir.delete(recursive: true);

          // put with query
          final putQ = await client.put('/q', query: {'k': 'v'});
          expect(putQ.isSuccess, true);
        },
      );

      test('like_ssl_io CN fallback without SAN & verifySSL false', () async {
        final tmpDir = await Directory.systemTemp.createTemp('like_ssl_cn_');
        final keyPath = '${tmpDir.path}/key.pem';
        final certPath = '${tmpDir.path}/cert.pem';
        final derPath = '${tmpDir.path}/cert.der';
        final res = await Process.run('openssl', [
          'req',
          '-x509',
          '-newkey',
          'rsa:2048',
          '-keyout',
          keyPath,
          '-out',
          certPath,
          '-days',
          '2',
          '-nodes',
          '-subj',
          '/CN=127.0.0.1',
        ]);
        expect(res.exitCode, 0);
        await Process.run('openssl', [
          'x509',
          '-in',
          certPath,
          '-outform',
          'DER',
          '-out',
          derPath,
        ]);
        final derBytes = await File(derPath).readAsBytes();
        final pin = sha256
            .convert(derBytes)
            .bytes
            .map((b) => b.toRadixString(16).padLeft(2, '0'))
            .join(':');

        final ctx = SecurityContext()
          ..useCertificateChain(certPath)
          ..usePrivateKey(keyPath);
        final server = await HttpServer.bindSecure(
          InternetAddress.loopbackIPv4,
          0,
          ctx,
        );
        server.listen((req) async {
          req.response.statusCode = 200;
          req.response.write('ok');
          await req.response.close();
        });

        final prevOverrides = HttpOverrides.current;
        HttpOverrides.global = null;
        try {
          // 1. CN fallback with matching pin
          final dioPinned = Dio(
            BaseOptions(baseUrl: 'https://127.0.0.1:${server.port}'),
          );
          dioPinned.httpClientAdapter = IOHttpClientAdapter();
          setupSSL(dioPinned, verifySSL: true, sslCertSha256: pin);
          final r1 = await dioPinned.get<String>('/ping');
          expect(r1.data, 'ok');
          dioPinned.close();

          // 2. verifySSL: false allows self-signed without pin
          final dioUnverified = Dio(
            BaseOptions(baseUrl: 'https://127.0.0.1:${server.port}'),
          );
          dioUnverified.httpClientAdapter = IOHttpClientAdapter();
          setupSSL(dioUnverified, verifySSL: false, sslCertSha256: '');
          final r2 = await dioUnverified.get<String>('/ping');
          expect(r2.data, 'ok');
          dioUnverified.close();
        } finally {
          HttpOverrides.global = prevOverrides;
          await server.close(force: true);
          await tmpDir.delete(recursive: true);
        }
      });

      test(
        'LikeClient dio/registry getters, L2 sessionStale/singleFetch disk cache, SWR revalidation error, LikeErrorHandler TypeError & response',
        () async {
          final harness = HiveTestHarness();
          await harness.setUp(
            config: TestFixtures.defaultTestConfig().copyWith(
              connectTimeout: const Duration(seconds: 5),
              receiveTimeout: const Duration(seconds: 5),
              sendTimeout: const Duration(seconds: 5),
            ),
          );
          try {
            final client = LikeClient();
            expect(client.dio, isNotNull);
            expect(client.registry, isNotNull);

            // Anonymous withAuth: true disables cache/offlineSync
            LikeConnectivityManager().debugConfigure(
              interfaceCheck: () async => <ConnectivityResult>[
                ConnectivityResult.wifi,
              ],
              internetCheck: (_, _) async => true,
              serverCheck: (_, _, _) async => true,
            );
            client.dio.httpClientAdapter = MockHttpClientAdapter(
              (options, _, _) =>
                  MockHttpClientAdapter.jsonResponse({'ok': true}),
            );

            await client.get('/anon-l2', withAuth: true);

            // Populate L2 cache for singleFetch & sessionStale
            await client.get('/disk-item', ars: const ARS(singleFetch: true));
            final l2Single = await client.get(
              '/disk-item',
              ars: const ARS(singleFetch: true),
            );
            expect(l2Single.isFromCache, true);

            // sessionStale L2 fallback after clearing L1
            await client.get('/sess-item', ars: const ARS(sessionStale: true));
            client.registry.resetSessionStale();
            client.registry.addSessionKey('GET|https://example.test/sess-item');
            await client.get('/sess-item', ars: const ARS(sessionStale: true));

            // SWR background revalidation error (DioException)
            var swrCalls = 0;
            client.dio.httpClientAdapter = MockHttpClientAdapter((
              options,
              _,
              _,
            ) {
              swrCalls++;
              if (swrCalls == 1) {
                return MockHttpClientAdapter.jsonResponse({'v': 1});
              }
              throw DioException(
                requestOptions: options,
                type: DioExceptionType.connectionTimeout,
              );
            });
            await client.get(
              '/swr-err',
              ars: const ARS(staleWhileRevalidate: true),
            );
            final swrHit = await client.get(
              '/swr-err',
              ars: const ARS(staleWhileRevalidate: true),
            );
            expect(swrHit.isFromStaleWhileRevalidate, true);
            await swrHit.revalidation;

            // LikeErrorHandler TypeError & DioException with response
            try {
              final dynamic x = 'not_an_int';
              // ignore: unused_local_variable
              final int y = x as int;
            } catch (e) {
              final handled = await LikeErrorHandler.handle(e);
              expect(handled.type, LikeApiErrorType.parsing);
            }
            final respErr = await LikeErrorHandler.handle(
              DioException(
                requestOptions: RequestOptions(path: '/err'),
                response: Response<dynamic>(
                  requestOptions: RequestOptions(path: '/err'),
                  statusCode: 500,
                  data: {'message': 'server_err'},
                ),
              ),
            );
            expect(respErr.code, 500);
          } finally {
            await harness.tearDown();
          }
        },
      );

      test(
        'Push client/ to max coverage: SSL DNS/wildcard/critical/long-ASN1, factory, error 418/offline, dedup, SWR non-Dio, put invalidates, ws pause-during-connect',
        () async {
          // 1. LikeClientFactory without currentSession and without open offlineBox
          LikeClient.reset();
          final tempReg = LikeRequestRegistry();
          final defaultDio = LikeClientFactory.create(
            baseUrl: 'https://factory.example.test',
            registry: tempReg,
          );
          defaultDio.close();
          tempReg.dispose();

          // 2. LikeErrorHandler 599 default case & offline SocketException
          final err599 = await LikeErrorHandler.handle(
            DioException(
              requestOptions: RequestOptions(path: '/unk-status'),
              response: Response<dynamic>(
                requestOptions: RequestOptions(path: '/unk-status'),
                statusCode: 599,
              ),
            ),
          );
          expect(err599.type, LikeApiErrorType.unknown);

          LikeConnectivityManager().debugConfigure(
            interfaceCheck: () async => <ConnectivityResult>[],
            internetCheck: (_, _) async => false,
            serverCheck: (_, _, _) async => false,
          );
          await LikeConnectivityManager().checkConnectivity(force: true);
          final sockOffline = await LikeErrorHandler.handle(
            const SocketException('offline'),
          );
          expect(sockOffline.message, contains('No internet'));
          LikeConnectivityManager().debugConfigure(
            interfaceCheck: () async => <ConnectivityResult>[
              ConnectivityResult.wifi,
            ],
            internetCheck: (_, _) async => true,
            serverCheck: (_, _, _) async => true,
          );
          await LikeConnectivityManager().checkConnectivity(force: true);

          // 3. LikeClient: timeouts from LikeConstants, dedup, SWR non-Dio error, put invalidates, copyWith()
          final harness = HiveTestHarness();
          await harness.setUp(
            config: TestFixtures.defaultTestConfig().copyWith(
              receiveTimeout: const Duration(seconds: 4),
              sendTimeout: const Duration(seconds: 4),
              cacheAuthenticatedGets: false,
            ),
          );
          try {
            LikeClient.reset();
            final client = LikeClient();
            client.setSessionScope(const LikeSessionScope(accountId: 'auth_u'));
            final clonedDefault = client.copyWith();
            clonedDefault.dispose();

            var dedupCalls = 0;
            client.dio.httpClientAdapter = MockHttpClientAdapter((
              options,
              _,
              _,
            ) async {
              dedupCalls++;
              await Future<void>.delayed(const Duration(milliseconds: 25));
              return MockHttpClientAdapter.jsonResponse({'n': dedupCalls});
            });

            // withAuth: true + no cacheAuthenticatedGets -> disableCache
            await client.get('/auth-nocache', withAuth: true);

            // Concurrent deduplication hit (line 639)
            final both = await Future.wait([
              client.get('/dedup-path', ars: const ARS(deduplicate: true)),
              client.get('/dedup-path', ars: const ARS(deduplicate: true)),
            ]);
            expect(both[0].isError && both[1].isSuccess, true);

            // sessionStale L2 disk hit (lines 580-584)
            await client.get('/l2-sess', ars: const ARS(sessionStale: true));
            final key = LikeSessionIdentity.forRequest(
              RequestOptions(
                baseUrl: client.dio.options.baseUrl,
                path: '/l2-sess',
                extra: {LikeSessionIdentity.scopeKey: client.sessionScope.key},
              ),
            );
            client.registry.resetSessionStale();
            client.registry.addSessionKey(key);
            final l2Hit = await client.get(
              '/l2-sess',
              ars: const ARS(sessionStale: true),
            );
            expect(l2Hit.isFromCache, true);

            // SWR non-Dio error in background revalidation (lines 707-709)
            var swrN = 0;
            client.dio.httpClientAdapter = MockHttpClientAdapter((
              options,
              _,
              _,
            ) {
              swrN++;
              if (swrN == 1)
                return MockHttpClientAdapter.jsonResponse({'v': 1});
              throw StateError('non_dio_swr');
            });
            await client.get(
              '/swr-nondio',
              ars: const ARS(staleWhileRevalidate: true),
            );
            final swrRes = await client.get(
              '/swr-nondio',
              ars: const ARS(staleWhileRevalidate: true),
            );
            final reval = await swrRes.revalidation;
            expect(reval?.isError, true);

            // put with invalidates (line 1022)
            await client.put(
              '/put-inv',
              body: {'a': 1},
              requestConfig: const LikeRequestConfig(invalidates: ['tagA']),
            );
          } finally {
            await harness.tearDown();
          }

          // 4. SSL: critical SAN + >127-byte SAN (multi-byte ASN.1 length) + wildcard DNS + CN DNS
          final tmpDir = await Directory.systemTemp.createTemp('like_ssl_san_');
          final keyPath = '${tmpDir.path}/key.pem';
          final certPath = '${tmpDir.path}/cert.pem';
          final derPath = '${tmpDir.path}/cert.der';
          final extPath = '${tmpDir.path}/ext.cnf';
          final extraDns = List.generate(
            10,
            (i) => 'DNS:sub$i.very-long-domain-name.test',
          ).join(',');
          await File(extPath).writeAsString(
            '[req]\ndistinguished_name=dn\nx509_extensions=ext\n[dn]\nCN=localhost\n[ext]\nsubjectAltName=critical,DNS:*.localhost,DNS:localhost,$extraDns\n',
          );
          await Process.run('openssl', [
            'req',
            '-x509',
            '-newkey',
            'rsa:2048',
            '-keyout',
            keyPath,
            '-out',
            certPath,
            '-days',
            '2',
            '-nodes',
            '-subj',
            '/CN=localhost',
            '-config',
            extPath,
            '-extensions',
            'ext',
          ]);
          await Process.run('openssl', [
            'x509',
            '-in',
            certPath,
            '-outform',
            'DER',
            '-out',
            derPath,
          ]);
          final pin = sha256
              .convert(await File(derPath).readAsBytes())
              .bytes
              .map((b) => b.toRadixString(16).padLeft(2, '0'))
              .join(':');

          final ctx = SecurityContext()
            ..useCertificateChain(certPath)
            ..usePrivateKey(keyPath);
          final server = await HttpServer.bindSecure(
            InternetAddress.loopbackIPv4,
            0,
            ctx,
          );
          server.listen((req) async {
            req.response.statusCode = 200;
            req.response.write('san_ok');
            await req.response.close();
          });

          final prevOverrides = HttpOverrides.current;
          HttpOverrides.global = null;
          try {
            final dio = Dio(
              BaseOptions(baseUrl: 'https://localhost:${server.port}'),
            );
            dio.httpClientAdapter = IOHttpClientAdapter();
            setupSSL(dio, verifySSL: true, sslCertSha256: pin);
            final r = await dio.get<String>('/ok');
            expect(r.data, 'san_ok');
            dio.close();
          } finally {
            HttpOverrides.global = prevOverrides;
            await server.close(force: true);
            await tmpDir.delete(recursive: true);
          }

          // 5. WebSocket pause during connect()
          final wsServer = await HttpServer.bind(
            InternetAddress.loopbackIPv4,
            0,
          );
          final wsSub = wsServer.transform(WebSocketTransformer()).listen((ws) {
            ws.close();
          });
          final wsPause = LikeWebSocketClient(
            url: 'ws://127.0.0.1:${wsServer.port}/ws',
            pauseWhenBackgrounded: false,
            getToken: () async {
              await Future<void>.delayed(const Duration(milliseconds: 20));
              return 'tok';
            },
          );
          final connFut = wsPause.connect();
          await Future<void>.delayed(const Duration(milliseconds: 5));
          wsPause.pause();
          await connFut;
          expect(wsPause.isConnected, false);
          wsPause.dispose();
          await wsSub.cancel();
          await wsServer.close(force: true);
        },
      );

      test(
        '100% pass: like_ssl_io CN-DNS + wildcard *.localhost, like_client_factory 102/152, like_client timeouts/enableApiHeaderLog/offlineTasks/clearSession',
        () async {
          // 1. like_ssl_io CN-DNS (line 113) + wildcard *.localhost (lines 122-123)
          final tmpDir = await Directory.systemTemp.createTemp('like_ssl_100_');
          final keyCn = '${tmpDir.path}/k_cn.pem';
          final certCn = '${tmpDir.path}/c_cn.pem';
          final derCn = '${tmpDir.path}/c_cn.der';
          await Process.run('openssl', [
            'req',
            '-x509',
            '-newkey',
            'rsa:2048',
            '-keyout',
            keyCn,
            '-out',
            certCn,
            '-days',
            '2',
            '-nodes',
            '-subj',
            '/CN=localhost',
          ]);
          await Process.run('openssl', [
            'x509',
            '-in',
            certCn,
            '-outform',
            'DER',
            '-out',
            derCn,
          ]);
          final pinCn = sha256
              .convert(await File(derCn).readAsBytes())
              .bytes
              .map((b) => b.toRadixString(16).padLeft(2, '0'))
              .join(':');

          final keyWc = '${tmpDir.path}/k_wc.pem';
          final certWc = '${tmpDir.path}/c_wc.pem';
          final derWc = '${tmpDir.path}/c_wc.der';
          final extWc = '${tmpDir.path}/ext_wc.cnf';
          await File(extWc).writeAsString(
            '[req]\ndistinguished_name=dn\nx509_extensions=ext\n[dn]\nCN=*.localhost\n[ext]\nsubjectAltName=DNS:*.localhost\n',
          );
          await Process.run('openssl', [
            'req',
            '-x509',
            '-newkey',
            'rsa:2048',
            '-keyout',
            keyWc,
            '-out',
            certWc,
            '-days',
            '2',
            '-nodes',
            '-subj',
            '/CN=*.localhost',
            '-config',
            extWc,
            '-extensions',
            'ext',
          ]);
          await Process.run('openssl', [
            'x509',
            '-in',
            certWc,
            '-outform',
            'DER',
            '-out',
            derWc,
          ]);
          final pinWc = sha256
              .convert(await File(derWc).readAsBytes())
              .bytes
              .map((b) => b.toRadixString(16).padLeft(2, '0'))
              .join(':');

          final srvCn = await HttpServer.bindSecure(
            InternetAddress.loopbackIPv4,
            0,
            SecurityContext()
              ..useCertificateChain(certCn)
              ..usePrivateKey(keyCn),
          );
          srvCn.listen((req) async {
            req.response.statusCode = 200;
            req.response.write('cn_ok');
            await req.response.close();
          });

          final srvWc = await HttpServer.bindSecure(
            InternetAddress.loopbackIPv6,
            0,
            SecurityContext()
              ..useCertificateChain(certWc)
              ..usePrivateKey(keyWc),
          );
          srvWc.listen((req) async {
            req.response.statusCode = 200;
            req.response.write('wc_ok');
            await req.response.close();
          });

          final prevOverrides = HttpOverrides.current;
          HttpOverrides.global = null;
          try {
            final d1 = Dio(
              BaseOptions(baseUrl: 'https://localhost:${srvCn.port}'),
            );
            d1.httpClientAdapter = IOHttpClientAdapter();
            setupSSL(d1, verifySSL: true, sslCertSha256: pinCn);
            expect((await d1.get<String>('/p')).data, 'cn_ok');
            d1.close();

            final d2 = Dio(
              BaseOptions(baseUrl: 'https://sub.localhost:${srvWc.port}'),
            );
            d2.httpClientAdapter = IOHttpClientAdapter();
            setupSSL(d2, verifySSL: true, sslCertSha256: pinWc);
            expect((await d2.get<String>('/p')).data, 'wc_ok');
            d2.close();
          } finally {
            HttpOverrides.global = prevOverrides;
            await srvCn.close(force: true);
            await srvWc.close(force: true);
            await tmpDir.delete(recursive: true);
          }

          // 2. LikeClientFactory lines 102 & 152 + LikeClient lines 241, 244, 418, 555, 639, 1330, 1333
          final harness = HiveTestHarness();
          await harness.setUp(
            config: TestFixtures.defaultTestConfig().copyWith(
              receiveTimeout: const Duration(seconds: 4),
              sendTimeout: const Duration(seconds: 4),
              enableApiHeaderLog: true,
              cacheAuthenticatedGets: false,
            ),
          );
          try {
            LikeClient.reset();
            final client = LikeClient();
            client.dio.httpClientAdapter = MockHttpClientAdapter(
              (_, _, _) => MockHttpClientAdapter.jsonResponse({'ok': true}),
            );
            LikeConnectivityManager().debugConfigure(
              interfaceCheck: () async => <ConnectivityResult>[
                ConnectivityResult.wifi,
              ],
              internetCheck: (_, _) async => true,
              serverCheck: (_, _, _) async => true,
            );
            client.setSessionScope(const LikeSessionScope(accountId: 'u_cov'));
            await client.get('/plain-no-ars');
            await client.get('/auth-no-cache', withAuth: true);
            expect(client.offlineTasks, isA<List<LikeOfflineTask>>());
            client.clearSession();

            // Factory line 102 (default currentSession invoked on request)
            final fReg = LikeRequestRegistry();
            final fDio = LikeClientFactory.create(
              baseUrl: 'https://factory-req.test',
              registry: fReg,
            );
            fDio.httpClientAdapter = MockHttpClientAdapter(
              (_, _, _) => MockHttpClientAdapter.jsonResponse({'ok': true}),
            );
            await fDio.get<dynamic>('/ping');
            fDio.close();
            fReg.dispose();

            // Factory line 152 (boxOfflineQueue closed while storageAvailable == true)
            await LikeService.boxOfflineQueue.close();
            final fReg2 = LikeRequestRegistry();
            final fDio2 = LikeClientFactory.create(
              baseUrl: 'https://factory-closedbox.test',
              registry: fReg2,
            );
            fDio2.close();
            fReg2.dispose();
          } finally {
            await harness.tearDown();
          }
        },
      );
    },
  );
}
