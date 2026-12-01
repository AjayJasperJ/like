import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/src/client/like_ssl_io.dart' as ssl_io;
import 'package:like/src/client/like_ssl_stub.dart' as ssl_stub;
import 'package:like/testing.dart';

import '../support/loopback_servers.dart';
import '../support/test_fixtures.dart';

void main() {
  group('LikeWebSocketClient & SSL (MOD-NET-0022..0024)', () {
    test(
      '[TC-NET-0047] setupSSL (IO) pins self-signed cert SHA-256 and rejects mismatch',
      () async {
        final tmp = await Directory.systemTemp.createTemp('like_tls_');
        addTearDown(() => tmp.delete(recursive: true));

        final keyPath = '${tmp.path}/key.pem';
        final certPath = '${tmp.path}/cert.pem';
        final gen = await Process.run('openssl', <String>[
          'req',
          '-x509',
          '-newkey',
          'rsa:2048',
          '-keyout',
          keyPath,
          '-out',
          certPath,
          '-days',
          '1',
          '-nodes',
          '-subj',
          '/CN=127.0.0.1',
          '-addext',
          'subjectAltName=IP:127.0.0.1',
        ]);
        expect(gen.exitCode, 0, reason: '${gen.stderr}');

        final context = SecurityContext()
          ..useCertificateChain(certPath)
          ..usePrivateKey(keyPath);
        final server = await HttpServer.bindSecure(
          InternetAddress.loopbackIPv4,
          0,
          context,
        );
        addTearDown(() => server.close(force: true));
        unawaited(
          server.forEach((req) async {
            req.response
              ..statusCode = HttpStatus.ok
              ..write('{"tls":true}');
            await req.response.close();
          }),
        );

        // Compute DER SHA-256 of generated PEM certificate.
        final derRes = await Process.run('openssl', <String>[
          'x509',
          '-in',
          certPath,
          '-outform',
          'DER',
        ], stdoutEncoding: null);
        final digest = sha256.convert(derRes.stdout as List<int>);
        final pin = digest.bytes
            .map((b) => b.toRadixString(16).padLeft(2, '0'))
            .join(':');

        final dioOk = Dio(
          BaseOptions(baseUrl: 'https://127.0.0.1:${server.port}'),
        );
        addTearDown(dioOk.close);
        ssl_io.setupSSL(dioOk, verifySSL: true, sslCertSha256: pin);
        final okResp = await dioOk.get<String>('/');
        expect(okResp.statusCode, 200);

        final dioBad = Dio(
          BaseOptions(baseUrl: 'https://127.0.0.1:${server.port}'),
        );
        addTearDown(dioBad.close);
        ssl_io.setupSSL(
          dioBad,
          verifySSL: true,
          sslCertSha256: '00:' * 31 + '00',
        );
        await expectLater(
          () => dioBad.get<String>('/'),
          throwsA(
            isA<DioException>().having(
              (e) => e.error,
              'error',
              isA<HandshakeException>(),
            ),
          ),
        );

        final dioZoneBad = Dio(
          BaseOptions(baseUrl: 'https://127.0.0.1:${server.port}'),
        );
        addTearDown(dioZoneBad.close);
        ssl_io.setupSSL(dioZoneBad, verifySSL: true, sslCertSha256: pin);
        await expectLater(
          () => runZoned(
            () => dioZoneBad.get<String>('/'),
            zoneValues: <Object?, Object?>{#sslCertSha256: 'ff:' * 31 + 'ff'},
          ),
          throwsA(
            isA<DioException>().having(
              (e) => e.error,
              'error',
              isA<HandshakeException>(),
            ),
          ),
        );

        final dioVerifyFalse = Dio(
          BaseOptions(baseUrl: 'https://127.0.0.1:${server.port}'),
        );
        addTearDown(dioVerifyFalse.close);
        ssl_io.setupSSL(
          dioVerifyFalse,
          verifySSL: false,
          sslCertSha256: '00:' * 31 + '00',
        );
        final unverifiedResp = await dioVerifyFalse.get<String>('/');
        expect(unverifiedResp.statusCode, 200);

        final dioMalformed = Dio(
          BaseOptions(baseUrl: 'https://127.0.0.1:${server.port}'),
        );
        addTearDown(dioMalformed.close);
        ssl_io.setupSSL(
          dioMalformed,
          verifySSL: true,
          sslCertSha256: 'not-a-valid-sha256',
        );
        await expectLater(
          () => dioMalformed.get<String>('/'),
          throwsA(
            isA<DioException>().having(
              (e) => e.error,
              'error',
              isA<HandshakeException>(),
            ),
          ),
        );
        // Incorrect hostname (localhost) even with matching SHA-256 pin MUST fail.
        final dioWrongHost = Dio(
          BaseOptions(baseUrl: 'https://localhost:${server.port}'),
        );
        addTearDown(dioWrongHost.close);
        ssl_io.setupSSL(dioWrongHost, verifySSL: true, sslCertSha256: pin);
        await expectLater(
          () => dioWrongHost.get<String>('/'),
          throwsA(
            isA<DioException>().having(
              (e) => e.error,
              'error',
              isA<HandshakeException>(),
            ),
          ),
        );

        // Certificate rotation: comma-separated backup + active pin succeeds.
        final dioRotate = Dio(
          BaseOptions(baseUrl: 'https://127.0.0.1:${server.port}'),
        );
        addTearDown(dioRotate.close);
        ssl_io.setupSSL(
          dioRotate,
          verifySSL: true,
          sslCertSha256: '${'00:' * 31}00, $pin',
        );
        final rotateResp = await dioRotate.get<String>('/');
        expect(rotateResp.statusCode, 200);

        // Expired certificate (2020-01-01..2020-01-02) must be rejected even when pin matches.
        final expKeyPath = '${tmp.path}/exp_key.pem';
        final expCsrPath = '${tmp.path}/exp.csr';
        final expCertPath = '${tmp.path}/exp_cert.pem';
        final caIndex = File('${tmp.path}/index')..writeAsStringSync('');
        final caSerial = File('${tmp.path}/serial')..writeAsStringSync('01\n');
        final caConf = File('${tmp.path}/ca.cnf')
          ..writeAsStringSync(
            '[ca]\ndefault_ca=CA\n[CA]\ndatabase=${caIndex.path}\n'
            'serial=${caSerial.path}\nnew_certs_dir=${tmp.path}\n'
            'default_md=sha256\npolicy=p\n[p]\ncommonName=supplied\n',
          );
        final expCsr = await Process.run('openssl', <String>[
          'req',
          '-new',
          '-newkey',
          'rsa:2048',
          '-nodes',
          '-keyout',
          expKeyPath,
          '-out',
          expCsrPath,
          '-subj',
          '/CN=127.0.0.1',
          '-addext',
          'subjectAltName=IP:127.0.0.1',
        ]);
        expect(expCsr.exitCode, 0, reason: '${expCsr.stderr}');
        final expGen = await Process.run('openssl', <String>[
          'ca',
          '-batch',
          '-config',
          caConf.path,
          '-selfsign',
          '-keyfile',
          expKeyPath,
          '-in',
          expCsrPath,
          '-out',
          expCertPath,
          '-startdate',
          '20200101000000Z',
          '-enddate',
          '20200102000000Z',
          '-notext',
        ]);
        expect(expGen.exitCode, 0, reason: '${expGen.stderr}');
        final expDerRes = await Process.run('openssl', <String>[
          'x509',
          '-in',
          expCertPath,
          '-outform',
          'DER',
        ], stdoutEncoding: null);
        final expPin = sha256
            .convert(expDerRes.stdout as List<int>)
            .bytes
            .map((b) => b.toRadixString(16).padLeft(2, '0'))
            .join(':');
        final expCtx = SecurityContext()
          ..useCertificateChain(expCertPath)
          ..usePrivateKey(expKeyPath);
        final expServer = await HttpServer.bindSecure(
          InternetAddress.loopbackIPv4,
          0,
          expCtx,
        );
        addTearDown(() => expServer.close(force: true));
        unawaited(
          expServer.forEach((req) async {
            req.response
              ..statusCode = HttpStatus.ok
              ..write('{"exp":true}');
            await req.response.close();
          }),
        );
        await Future<void>.delayed(const Duration(seconds: 2));
        final dioExpired = Dio(
          BaseOptions(baseUrl: 'https://127.0.0.1:${expServer.port}'),
        );
        addTearDown(dioExpired.close);
        ssl_io.setupSSL(dioExpired, verifySSL: true, sslCertSha256: expPin);
        await expectLater(
          () => dioExpired.get<String>('/'),
          throwsA(
            isA<DioException>().having(
              (e) => e.error,
              'error',
              isA<HandshakeException>(),
            ),
          ),
        );
      },
    );
    test(
      '[TC-NET-0048] setupSSL (IO) throws TypeError when adapter is not IOHttpClientAdapter',
      () {
        final dio = Dio()..httpClientAdapter = MockHttpClientAdapter();
        expect(
          () => ssl_io.setupSSL(dio, verifySSL: true, sslCertSha256: ''),
          throwsA(isA<TypeError>()),
        );
      },
    );

    test('[TC-NET-0049] setupSSL (stub) is a safe no-op', () {
      final dio = Dio()..httpClientAdapter = MockHttpClientAdapter();
      ssl_stub.setupSSL(dio, verifySSL: true, sslCertSha256: 'aa:bb');
      expect(dio.httpClientAdapter, isA<MockHttpClientAdapter>());
    });

    test(
      '[TC-NET-0050] LikeWebSocketClient connects with token, sends JSON, and emits to LikePipeline',
      () async {
        final server = await LoopbackWebSocketServer.start();
        addTearDown(server.dispose);

        final client = LikeWebSocketClient(
          url: server.wsUrl,
          getToken: () async => 'ws_tok',
          reconnectInterval: const Duration(milliseconds: 50),
        );
        addTearDown(client.dispose);

        final messages = <dynamic>[];
        final pipelineKeys = <String>[];
        final s1 = client.messages.listen(messages.add);
        final s2 = LikePipeline().stream.listen((e) => pipelineKeys.add(e.key));
        addTearDown(() async {
          await s1.cancel();
          await s2.cancel();
        });

        await client.connect();
        expect(client.isConnected, isTrue);
        expect(server.requestUris.single.queryParameters['token'], 'ws_tok');

        await client.send(<String, dynamic>{'hello': 'world'});
        server.broadcast('{"path":"/posts","data":{"id":1}}');
        server.broadcast('not-json');

        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(server.receivedMessages.single, '{"hello":"world"}');
        expect(messages, hasLength(2));
        expect(pipelineKeys, contains('/posts'));
      },
    );

    test(
      '[TC-NET-0051] LikeWebSocketClient stops after maxReconnectAttempts',
      () async {
        final server = await LoopbackWebSocketServer.start();
        final url = server.wsUrl;
        await server
            .dispose(); // Closed port -> deterministic connection refused.

        final client = LikeWebSocketClient(
          url: url,
          reconnectInterval: const Duration(milliseconds: 20),
          maxReconnectAttempts: 1,
        );
        addTearDown(client.dispose);

        await client.connect();
        await Future<void>.delayed(const Duration(milliseconds: 120));
        expect(client.isConnected, isFalse);

        client.pause();
        client.resume();
      },
    );

    test(
      '[TC-NET-0052] LikeWebSocketClient onConnectedAuth runs on handshake and delivers send() frame without deadlocking',
      () async {
        final server = await LoopbackWebSocketServer.start();
        addTearDown(server.dispose);

        // Independent contract: onConnectedAuth must be able to call send()
        // immediately after handshake without deadlocking on _lock (BUG-NET-0002).
        final client = LikeWebSocketClient(
          url: server.wsUrl,
          getToken: () => 'tok_lock',
          onConnectedAuth: (c, _) => c.send('auth_frame'),
        );
        addTearDown(client.dispose);

        // Concurrent connect() attempts remain serialized and safe.
        await Future.wait(<Future<void>>[
          client.connect().timeout(const Duration(milliseconds: 500)),
          client.connect().timeout(const Duration(milliseconds: 500)),
        ]);
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(client.isConnected, isTrue);
        expect(server.receivedMessages, contains('auth_frame'));

        // Throwing onConnectedAuth is caught cleanly without hanging.
        final throwingClient = LikeWebSocketClient(
          url: server.wsUrl,
          getToken: () => 'tok_err',
          onConnectedAuth: (_, _) => throw StateError('auth_cb_boom'),
        );
        addTearDown(throwingClient.dispose);
        await throwingClient.connect().timeout(
          const Duration(milliseconds: 500),
        );
        expect(throwingClient.isConnected, isTrue);

        // Disconnect during/after connection initialization settles cleanly.
        final closingClient = LikeWebSocketClient(url: server.wsUrl);
        addTearDown(closingClient.dispose);
        final connectFuture = closingClient.connect();
        await closingClient.disconnect();
        await connectFuture.timeout(const Duration(milliseconds: 500));
        expect(closingClient.isConnected, isFalse);
      },
    );

    test(
      'LikeWebSocketClient buffers bounded offline messages, flushes on connect, handles binary frames & pongTimeout',
      () async {
        final server = await LoopbackWebSocketServer.start();
        addTearDown(server.dispose);

        // 1. Offline outbound queueing + maxPendingMessages cap + flush on connect
        final client = LikeWebSocketClient(
          url: server.wsUrl,
          maxPendingMessages: 2,
          pingInterval: const Duration(milliseconds: 40),
          pongTimeout: const Duration(milliseconds: 50),
          reconnectInterval: const Duration(milliseconds: 50),
        );
        addTearDown(client.dispose);

        await client.send({'msg': 1});
        await client.send({'msg': 2});
        await client.send({'msg': 3}); // drops msg 1
        expect(client.pendingMessageCount, 2);

        final connEvents = <bool>[];
        final sConn = client.connectionChanges.listen(connEvents.add);
        addTearDown(sConn.cancel);

        await client.connect();
        await Future<void>.delayed(const Duration(milliseconds: 40));
        expect(client.pendingMessageCount, 0);
        expect(
          server.receivedMessages,
          containsAllInOrder(['{"msg":2}', '{"msg":3}']),
        );

        // 2. Pong timeout triggers disconnect when server stops sending frames
        for (var i = 0; i < 40 && !connEvents.contains(false); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 25));
        }
        expect(connEvents, containsAllInOrder([true, false]));

        // 3. Binary frame passthrough
        final binServer = await HttpServer.bind(
          InternetAddress.loopbackIPv4,
          0,
        );
        binServer.transform(WebSocketTransformer()).listen((ws) {
          ws.add(<int>[1, 2, 3, 4]);
        });
        addTearDown(() => binServer.close(force: true));

        final binClient = LikeWebSocketClient(
          url: 'ws://${binServer.address.address}:${binServer.port}/ws',
        );
        addTearDown(binClient.dispose);
        final received = <dynamic>[];
        final sMsg = binClient.messages.listen(received.add);
        addTearDown(sMsg.cancel);

        await binClient.connect();
        await Future<void>.delayed(const Duration(milliseconds: 40));
        expect(received.any((e) => e is List<int>), isTrue);
      },
    );
  });
}
