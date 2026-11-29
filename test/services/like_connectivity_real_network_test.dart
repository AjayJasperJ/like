import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/src/services/internal/like_io_stub.dart' as io_stub;
import 'package:like/testing.dart';

import '../support/test_fixtures.dart';

void main() {
  tearDown(() async {
    await resetAllLikeGlobals(closeBoxes: true);
  });

  group(
    'LikeConnectivityManager Real Local Socket & HTTP Probes (MOD-NET-0068, 0064)',
    () {
      test(
        '[TC-NET-0117] LikeConnectivityManager probes real loopback HttpServer HEAD and closed port',
        () async {
          final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
          addTearDown(() => server.close(force: true));
          unawaited(
            server.forEach((req) async {
              req.response.statusCode = HttpStatus.ok;
              await req.response.close();
            }),
          );

          final origin = 'http://127.0.0.1:${server.port}';
          LikeConnectivityManager().debugConfigure(
            interfaceCheck: () async => <ConnectivityResult>[
              ConnectivityResult.wifi,
            ],
            internetCheck: (_, _) async => true,
            // Leave serverCheck null so real _runServerReachability (HttpClient HEAD) runs!
          );

          final up = await LikeConnectivityManager().checkServerReachability(
            origin,
            force: true,
          );
          expect(up.isServerAvailable, isTrue);

          await server.close(force: true);
          final down = await LikeConnectivityManager().checkServerReachability(
            origin,
            force: true,
          );
          expect(down.isServerAvailable, isFalse);
        },
      );

      test('[TC-NET-0113] like_io_stub full surface behaves safely', () async {
        expect(const io_stub.SocketException('m').message, 'm');
        expect(const io_stub.HandshakeException('m').message, 'm');
        expect(const io_stub.HttpException('m').message, 'm');
        expect(const io_stub.OSError('m', 1).errorCode, 1);
        expect(const io_stub.InternetAddress('127.0.0.1').rawAddress, isEmpty);
        expect(await io_stub.InternetAddress.lookup('localhost'), isEmpty);

        final client = io_stub.HttpClient();
        await expectLater(
          () => client.openUrl('GET', Uri.parse('https://a.test')),
          throwsUnsupportedError,
        );
        client.close(force: true);

        const file = io_stub.File('x.txt');
        expect(await file.length(), 0);
        expect(file.lengthSync(), 0);
        expect(await file.readAsLines(), isEmpty);
        expect(await file.readAsBytes(), isEmpty);
        await file.setLastModified(DateTime.now());
        await file.delete();

        const dir = io_stub.Directory('.');
        expect(await dir.exists(), isFalse);
        expect(await dir.list().toList(), isEmpty);
      });
    },
  );
}
