import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/src/client/like_ssl_io.dart' as ssl_io;
import 'package:like/src/client/like_ssl_stub.dart' as ssl_stub;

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
  });
}
