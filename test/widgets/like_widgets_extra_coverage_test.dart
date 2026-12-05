import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart';
import 'package:like/src/services/like_connectivity_manager.dart';

import '../support/hive_test_harness.dart';
import '../support/test_fixtures.dart';

class _RealHttpOverrides extends HttpOverrides {}

const List<int> _k1x1Png = <int>[
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1F,
  0x15,
  0xC4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0A,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x63,
  0x00,
  0x01,
  0x00,
  0x00,
  0x05,
  0x00,
  0x01,
  0x0D,
  0x0A,
  0x2D,
  0xB4,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
];

void main() {
  group('Widgets Extra Coverage (LikeCacheImage & Like Root)', () {
    testWidgets(
      'LikeCacheImage web fallback covers Image.network, imageBuilder, placeholder, errorWidget & borderRadius',
      (tester) async {
        LikeConstants.apply(
          TestFixtures.defaultTestConfig().copyWith(supportWeb: true),
        );
        LikeCacheImage.debugIsWebOverride = true;
        try {
          // 1. Web path without imageBuilder (Image.network + placeholder + errorWidget + borderRadius)
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: LikeCacheImage(
                  imageUrl: 'https://example.com/a.png',
                  width: 100,
                  height: 80,
                  borderRadius: BorderRadius.circular(8),
                  color: Colors.red,
                  placeholder: (_, _) => const Text('loading_web'),
                  errorWidget: (_, _, _) => const Text('err_web'),
                ),
              ),
            ),
          );
          await tester.pump();
          // TestWidgetsFlutterBinding's HttpOverrides returns 400 -> triggers errorWidget
          await tester.pump();
          expect(find.text('err_web'), findsOneWidget);

          // 2. Web path with imageBuilder (ResizeImage + Image + frameBuilder + errorBuilder)
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: LikeCacheImage(
                  imageUrl: 'https://example.com/b.png',
                  width: 120,
                  height: 90,
                  borderRadius: BorderRadius.circular(12),
                  placeholder: (_, _) => const Text('loading_builder'),
                  errorWidget: (_, _, _) => const Text('err_builder'),
                  imageBuilder: (_, provider) => Image(image: provider),
                ),
              ),
            ),
          );
          await tester.pump();
          await tester.pump();
          expect(find.text('err_builder'), findsOneWidget);

          // 3. Web path with real 1x1 PNG server -> hits frameBuilder(frame != null) & loadingBuilder
          final server = await tester.runAsync(
            () => HttpServer.bind('127.0.0.1', 0),
          );
          server!.listen((req) {
            req.response
              ..statusCode = 200
              ..headers.contentType = ContentType('image', 'png')
              ..headers.contentLength = _k1x1Png.length
              ..add(_k1x1Png)
              ..close();
          });
          try {
            await HttpOverrides.runWithHttpOverrides(() async {
              await tester.pumpWidget(
                MaterialApp(
                  home: Scaffold(
                    body: Column(
                      children: [
                        LikeCacheImage(
                          imageUrl: 'http://127.0.0.1:${server.port}/1.png',
                          width: 40,
                          height: 40,
                          placeholder: (_, _) => const Text('load_1'),
                        ),
                        LikeCacheImage(
                          imageUrl: 'http://127.0.0.1:${server.port}/2.png',
                          width: 40,
                          height: 40,
                          placeholder: (_, _) => const Text('load_2'),
                          imageBuilder: (_, provider) => const Text('built_ok'),
                        ),
                      ],
                    ),
                  ),
                ),
              );
              await tester.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 100)),
              );
              await tester.pump();
              await tester.pump();
            }, _RealHttpOverrides());
          } finally {
            await tester.runAsync(() => server.close(force: true));
          }
        } finally {
          LikeCacheImage.debugIsWebOverride = null;
        }
      },
    );

    testWidgets(
      'Like root covers slow-quality toasts, >100 origin cap & connectivity toasts (callbacks + fallback)',
      (tester) async {
        final harness = HiveTestHarness();
        await tester.runAsync(
          () => harness.setUp(
            initLikeService: true,
            config: TestFixtures.defaultTestConfig(offlineSyncEnabled: false),
          ),
        );
        try {
          LikeConnectivityManager().debugConfigure(
            interfaceCheck: () async => [ConnectivityResult.wifi],
            internetCheck: (_, _) async => true,
            serverCheck: (_, _, _) async => true,
          );
          LikeConstants.apply(
            TestFixtures.defaultTestConfig().copyWith(
              verboseLogging: true,
              silentConsole: false,
            ),
          );

          final connectedMsgs = <String>[];
          final disconnectedMsgs = <String>[];

          // 1. Custom toastConfig callbacks for connected/disconnected
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Like(
                  showConnectivityToasts: true,
                  showSlowInternetToasts: true,
                  toastConfig: LikeToastConfig(
                    connected: connectedMsgs.add,
                    disconnected: disconnectedMsgs.add,
                  ),
                  child: const Text('app_root'),
                ),
              ),
            ),
          );
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();

          // Emit slow quality > 100 origins to exercise cap + ScaffoldMessenger fallback toast
          for (var i = 0; i < 102; i++) {
            final uri = Uri.parse('https://slow-$i.test/a');
            LikeNetworkQualityMonitor.shared.record(
              uri: uri,
              elapsed: const Duration(seconds: 3),
              timedOut: true,
            );
            LikeNetworkQualityMonitor.shared.record(
              uri: uri,
              elapsed: const Duration(seconds: 3),
              timedOut: true,
            );
          }
          // Recovery sample clears origin
          LikeNetworkQualityMonitor.shared.record(
            uri: Uri.parse('https://slow-0.test/a'),
            elapsed: const Duration(milliseconds: 20),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(find.text('Slow Internet Connection'), findsWidgets);

          // Drop then restore connectivity -> custom callbacks
          LikeConnectivityManager().markServerUnavailable(
            serverUrl: TestFixtures.baseUrl,
          );
          await tester.pump();
          await tester.pump();
          LikeConnectivityManager().markServerAvailable(
            serverUrl: TestFixtures.baseUrl,
          );
          await tester.pump();
          await tester.pump();
          expect(disconnectedMsgs, ['No Internet Connection']);
          expect(connectedMsgs, ['Internet Connection Restored']);

          // 2. Default LikeUtils.showToast fallback when toastConfig callbacks are null
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
          LikeConstants.apply(
            TestFixtures.defaultTestConfig().copyWith(
              toastConfig: const LikeToastConfig(),
            ),
          );
          await tester.pumpWidget(
            const MaterialApp(
              home: Scaffold(
                body: Like(
                  showConnectivityToasts: true,
                  showSlowInternetToasts: false,
                  toastConfig: LikeToastConfig(),
                  child: Text('app_fallback'),
                ),
              ),
            ),
          );
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();

          LikeConnectivityManager().markServerUnavailable(
            serverUrl: TestFixtures.baseUrl,
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(find.text('No Internet Connection'), findsOneWidget);

          ScaffoldMessenger.of(
            tester.element(find.text('app_fallback')),
          ).clearSnackBars();
          await tester.pump();

          LikeConnectivityManager().markServerAvailable(
            serverUrl: TestFixtures.baseUrl,
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(find.text('Internet Connection Restored'), findsOneWidget);
        } finally {
          await tester.runAsync(() => harness.tearDown());
        }
      },
    );
  });
}
