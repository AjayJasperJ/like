import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:file/local.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart';
import 'package:like/src/services/like_connectivity_manager.dart';

import '../support/hive_test_harness.dart';
import '../support/test_fixtures.dart';

class _RealHttpOverrides extends HttpOverrides {}

class _FakeCacheManager extends Fake implements BaseCacheManager {
  final _fs = const LocalFileSystem();
  final String _filePath;

  _FakeCacheManager(this._filePath);

  @override
  Stream<FileResponse> getFileStream(
    String url, {
    String? key,
    Map<String, String>? headers,
    bool withProgress = false,
  }) async* {
    yield FileInfo(
      _fs.file(_filePath),
      FileSource.Cache,
      DateTime.now().add(const Duration(days: 1)),
      url,
    );
  }
}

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
      'LikeCacheImage Native auto-downsamples memCacheWidth/Height, forwards headers/visuals, preserves empty bounds & evict',
      (tester) async {
        final harness = HiveTestHarness();
        await tester.runAsync(
          () => harness.setUp(
            initLikeService: true,
            config: TestFixtures.defaultTestConfig(offlineSyncEnabled: false),
          ),
        );
        try {
          LikeCacheImage.debugIsWebOverride = false;
          await tester.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: const MediaQueryData(devicePixelRatio: 2.0),
                child: Scaffold(
                  body: Column(
                    children: [
                      LikeCacheImage(
                        imageUrl: 'https://example.com/avatar.png',
                        cacheKey: 'custom-avatar-key',
                        width: 48,
                        height: 60,
                        httpHeaders: const <String, String>{
                          'Authorization': 'Bearer tok',
                        },
                        maxWidthDiskCache: 200,
                        maxHeightDiskCache: 200,
                        alignment: Alignment.topLeft,
                        repeat: ImageRepeat.repeatX,
                        matchTextDirection: true,
                        fadeInCurve: Curves.linear,
                        fadeOutCurve: Curves.easeInOut,
                        placeholderFadeInDuration: const Duration(
                          milliseconds: 120,
                        ),
                        color: Colors.red,
                        colorBlendMode: BlendMode.modulate,
                        filterQuality: FilterQuality.medium,
                        useOldImageOnUrlChange: true,
                        progressIndicatorBuilder: (_, _, _) =>
                            const Text('loading'),
                      ),
                      const LikeCacheImage(
                        imageUrl: '   ',
                        width: 32,
                        height: 32,
                        borderRadius: BorderRadius.all(Radius.circular(8)),
                      ),
                      const LikeCacheImage(
                        imageUrl:
                            'https://cdn.example.com/p.png?token=abc&sig=123',
                        ignoreQueryParams: true,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );

          final allCached = tester
              .widgetList<CachedNetworkImage>(find.byType(CachedNetworkImage))
              .toList();
          final cached = allCached[0];
          expect(allCached[1].cacheKey, 'https://cdn.example.com/p.png');
          expect(cached.cacheKey, 'custom-avatar-key');
          expect(cached.memCacheWidth, 96);
          expect(cached.memCacheHeight, 120);
          expect(cached.httpHeaders, <String, String>{
            'Authorization': 'Bearer tok',
          });
          expect(cached.maxWidthDiskCache, 200);
          expect(cached.maxHeightDiskCache, 200);
          expect(cached.alignment, Alignment.topLeft);
          expect(cached.repeat, ImageRepeat.repeatX);
          expect(cached.matchTextDirection, isTrue);
          expect(cached.fadeInCurve, Curves.linear);
          expect(cached.fadeOutCurve, Curves.easeInOut);
          expect(
            cached.placeholderFadeInDuration,
            const Duration(milliseconds: 120),
          );
          expect(cached.colorBlendMode, BlendMode.modulate);
          expect(cached.filterQuality, FilterQuality.medium);
          expect(cached.useOldImageOnUrlChange, isTrue);

          final emptySize = tester.getSize(find.byType(ClipRRect));
          expect(emptySize, const Size(32, 32));

          await tester.runAsync(
            () => LikeCacheImage.evict('https://example.com/avatar.png'),
          );
        } finally {
          LikeCacheImage.debugIsWebOverride = null;
          await tester.runAsync(() => harness.tearDown());
        }
      },
    );

    testWidgets(
      'LikeCacheImage preload, web evict, loadingBuilder & imageBuilder frame resolution',
      (tester) async {
        final harness = HiveTestHarness();
        await tester.runAsync(
          () => harness.setUp(
            initLikeService: true,
            config: TestFixtures.defaultTestConfig(
              offlineSyncEnabled: false,
            ).copyWith(supportWeb: true),
          ),
        );
        final tempDir = await tester.runAsync(
          () => Directory.systemTemp.createTemp('like_cache_img_test_'),
        );
        final pngFile = File('${tempDir!.path}/1x1.png');
        await tester.runAsync(() => pngFile.writeAsBytes(_k1x1Png));
        final fakeCacheManager = _FakeCacheManager(pngFile.path);

        try {
          await tester.pumpWidget(
            const MaterialApp(home: Scaffold(body: SizedBox.shrink())),
          );
          final context = tester.element(find.byType(Scaffold));

          // 1. preload with empty URL returns early
          await tester.runAsync(
            () => LikeCacheImage.preload(context, '   '),
          );

          // 2. preload & evict on Web (swallow expected 400 from TestWidgetsFlutterBinding)
          LikeCacheImage.debugIsWebOverride = true;
          const webUrl = 'https://example.com/web_preload.png';
          final prevOnError = FlutterError.onError;
          FlutterError.onError = (_) {};
          try {
            await tester.runAsync(
              () => LikeCacheImage.preload(
                context,
                webUrl,
                width: 20,
                height: 20,
              ),
            );
          } finally {
            FlutterError.onError = prevOnError;
          }
          await tester.runAsync(() => LikeCacheImage.evict(webUrl));

          // 3. preload on Native with FakeCacheManager & default AppCacheManager
          LikeCacheImage.debugIsWebOverride = false;
          await tester.runAsync(
            () => LikeCacheImage.preload(
              context,
              'https://example.com/native_preload.png',
              width: 20,
              height: 20,
              cacheManager: fakeCacheManager,
            ),
          );
          final prevNativeOnError = FlutterError.onError;
          FlutterError.onError = (_) {};
          try {
            await tester.runAsync(
              () => LikeCacheImage.preload(
                context,
                'https://example.com/native_default_cm.png',
              ),
            );
          } finally {
            FlutterError.onError = prevNativeOnError;
          }

          // 4. Web loadingBuilder (loadingProgress != null) & imageBuilder (frame != null)
          LikeCacheImage.debugIsWebOverride = true;
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Column(
                  children: [
                    LikeCacheImage(
                      imageUrl: 'https://example.com/web_loading.png',
                      width: 40,
                      height: 40,
                      placeholder: (_, _) => const Text('web_loading_chunk'),
                    ),
                    LikeCacheImage(
                      imageUrl: 'https://example.com/web_builder.png',
                      width: 20,
                      height: 20,
                      imageBuilder: (_, _) => const Text('web_built_ok'),
                    ),
                  ],
                ),
              ),
            ),
          );

          final images = tester.widgetList<Image>(find.byType(Image)).toList();
          final loadingBuilt = images[0].loadingBuilder!(
            context,
            const SizedBox.shrink(),
            const ImageChunkEvent(
              cumulativeBytesLoaded: 5,
              expectedTotalBytes: 10,
            ),
          );
          expect((loadingBuilt as Text).data, 'web_loading_chunk');

          final frameBuilt = images[1].frameBuilder!(
            context,
            const SizedBox.shrink(),
            0,
            true,
          );
          expect((frameBuilt as Text).data, 'web_built_ok');
        } finally {
          LikeCacheImage.debugIsWebOverride = null;
          await tester.runAsync(() => tempDir.delete(recursive: true));
          await tester.runAsync(() => harness.tearDown());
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
