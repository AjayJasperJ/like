import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart' hide AppCacheManager;
import 'package:like/src/services/app_cache_manager_io.dart';

import '../support/hive_test_harness.dart';

class _RealHttpOverrides extends HttpOverrides {}

// Minimal valid 1x1 transparent PNG.
final Uint8List _samplePng = Uint8List.fromList(<int>[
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
]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final harness = HiveTestHarness();

  tearDown(() async {
    AppCacheManager.reset();
    await harness.tearDown();
  });

  group('AppCacheManager (Cache Serving, Stale Period, LRU Size Pruning)', () {
    test(
      '1. Serves from disk cache (FileSource.Cache) on repeat requests and even after server shuts down',
      () async {
        var hits = 0;
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));
        unawaited(
          server.forEach((HttpRequest request) async {
            if (request.uri.path == '/avatar.png') hits++;
            request.response.statusCode = HttpStatus.ok;
            request.response.headers.set('content-type', 'image/png');
            request.response.headers.set('cache-control', 'max-age=3600');
            request.response.add(_samplePng);
            await request.response.close();
          }),
        );

        final prevOverrides = HttpOverrides.current;
        HttpOverrides.global = _RealHttpOverrides();
        addTearDown(() => HttpOverrides.global = prevOverrides);

        await harness.setUp(
          config: LikeConfig(
            projectName: 'acm_serve_test',
            baseUrl: 'http://127.0.0.1:${server.port}',
            enableLogging: false,
            silentConsole: true,
            imageStalePeriod: 7,
          ),
        );

        final url = 'http://127.0.0.1:${server.port}/avatar.png';
        final manager = AppCacheManager();

        // First fetch -> hits network (FileSource.Online)
        final firstEvents = await manager
            .getFileStream(url)
            .where((e) => e is FileInfo)
            .cast<FileInfo>()
            .toList();
        expect(firstEvents.length, 1);
        expect(firstEvents.single.source, FileSource.Online);
        expect(hits, 1);

        // Shut down server completely to prove second read is served purely from cache
        await server.close(force: true);

        final secondEvents = await manager
            .getFileStream(url)
            .where((e) => e is FileInfo)
            .cast<FileInfo>()
            .toList();
        expect(secondEvents.length, 1);
        expect(secondEvents.single.source, FileSource.Cache);
        expect(await secondEvents.single.file.readAsBytes(), _samplePng);
        expect(hits, 1);
      },
    );

    test(
      '2. Respects cache expiration (Cache-Control: no-cache / maxAge: 0): expired entry triggers fresh network fetch (FileSource.Online)',
      () async {
        var hits = 0;
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));
        unawaited(
          server.forEach((HttpRequest request) async {
            if (request.uri.path == '/stale.png') hits++;
            request.response.statusCode = HttpStatus.ok;
            request.response.headers.set('content-type', 'image/png');
            request.response.headers.set('cache-control', 'no-cache');
            request.response.add(_samplePng);
            await request.response.close();
          }),
        );

        final prevOverrides = HttpOverrides.current;
        HttpOverrides.global = _RealHttpOverrides();
        addTearDown(() => HttpOverrides.global = prevOverrides);

        await harness.setUp(
          config: LikeConfig(
            projectName: 'acm_stale_period_test',
            baseUrl: 'http://127.0.0.1:${server.port}',
            enableLogging: false,
            silentConsole: true,
            imageStalePeriod: 0,
          ),
        );

        final url = 'http://127.0.0.1:${server.port}/stale.png';
        final manager = AppCacheManager();

        final first = await manager
            .getFileStream(url)
            .where((e) => e is FileInfo)
            .cast<FileInfo>()
            .toList();
        expect(first.last.source, FileSource.Online);
        expect(hits, 1);

        await Future<void>.delayed(const Duration(milliseconds: 20));

        final second = await manager
            .getFileStream(url)
            .where((e) => e is FileInfo)
            .cast<FileInfo>()
            .toList();
        expect(second.any((e) => e.source == FileSource.Online), isTrue);
        expect(hits, 2);
      },
    );

    test(
      '3. pruneCacheIfExceedsSize deletes oldest LRU files down to minMB and skips when under maxMB',
      () async {
        await harness.setUp(
          config: LikeConfig(
            projectName: 'acm_prune_test',
            baseUrl: 'https://example.test',
            enableLogging: false,
            silentConsole: true,
          ),
        );

        final cacheDir = Directory('${harness.path}/${AppCacheManager.key}');
        await cacheDir.create(recursive: true);

        // Create 3 files of 600 KB each (~1.76 MB total) with distinct lastModified times.
        const chunkBytes = 600 * 1024;
        final oldest = File('${cacheDir.path}/oldest.bin')
          ..writeAsBytesSync(Uint8List(chunkBytes));
        final middle = File('${cacheDir.path}/middle.bin')
          ..writeAsBytesSync(Uint8List(chunkBytes));
        final newest = File('${cacheDir.path}/newest.bin')
          ..writeAsBytesSync(Uint8List(chunkBytes));

        final now = DateTime.now();
        oldest.setLastModifiedSync(now.subtract(const Duration(hours: 3)));
        middle.setLastModifiedSync(now.subtract(const Duration(hours: 2)));
        newest.setLastModifiedSync(now.subtract(const Duration(hours: 1)));

        final manager = AppCacheManager();

        // Under maxMB (2.5 MB > 1.76 MB) -> nothing deleted.
        await manager.pruneCacheIfExceedsSize(maxMB: 2.5, minMB: 1.0);
        expect(oldest.existsSync(), isTrue);
        expect(middle.existsSync(), isTrue);
        expect(newest.existsSync(), isTrue);

        // Over maxMB (1.0 MB < 1.76 MB) -> deletes oldest & middle to reach <= 0.7 MB.
        await manager.pruneCacheIfExceedsSize(maxMB: 1.0, minMB: 0.7);
        expect(oldest.existsSync(), isFalse);
        expect(middle.existsSync(), isFalse);
        expect(newest.existsSync(), isTrue);
      },
    );

    test(
      '4. clearAll deletes image binaries while preserving metadata files (.json/.db/.sqlite)',
      () async {
        await harness.setUp(
          config: LikeConfig(
            projectName: 'acm_clear_test',
            baseUrl: 'https://example.test',
            enableLogging: false,
            silentConsole: true,
          ),
        );

        final cacheDir = Directory('${harness.path}/${AppCacheManager.key}');
        await cacheDir.create(recursive: true);

        final img = File('${cacheDir.path}/cached_img.png')
          ..writeAsBytesSync(_samplePng);
        final metaJson = File('${cacheDir.path}/meta.json')
          ..writeAsStringSync('{}');
        final metaDb = File('${cacheDir.path}/meta.db')
          ..writeAsBytesSync(const <int>[1, 2, 3]);

        await AppCacheManager().clearAll();

        expect(img.existsSync(), isFalse);
        expect(metaJson.existsSync(), isTrue);
        expect(metaDb.existsSync(), isTrue);
      },
    );

    test(
      '5. AppCacheUtils.normalizeUrl normalizes scheme/host, strips cache-busters & keeps auth params',
      () {
        expect(AppCacheUtils.normalizeUrl(''), '');
        expect(
          AppCacheUtils.normalizeUrl(
            'HTTPS://CDN.Example.com/img/a.png?v=123&token=abc&_ts=999#frag',
          ),
          'https://cdn.example.com/img/a.png?token=abc',
        );
        expect(
          AppCacheUtils.normalizeUrl(
            'https://cdn.example.com/img/a.png?width=400&cb=1',
            preserveParams: const <String>['width'],
          ),
          'https://cdn.example.com/img/a.png?width=400',
        );
        expect(
          AppCacheUtils.normalizeUrl('https://cdn.example.com/img/a.png?cb=1'),
          'https://cdn.example.com/img/a.png',
        );
        expect(
          AppCacheUtils.normalizeUrl(
            'https://cdn.example.com/img/a.png?token=AAA&sig=BBB&width=400',
            ignoreQueryParams: true,
          ),
          'https://cdn.example.com/img/a.png',
        );
      },
    );

    test(
      '6. ignoreQueryParams: true serves same cached image when signed URL token rotates',
      () async {
        var hits = 0;
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));
        unawaited(
          server.forEach((HttpRequest request) async {
            if (request.uri.path == '/signed.png') {
              hits++;
              request.response.statusCode = HttpStatus.ok;
              request.response.headers.set('content-type', 'image/png');
              request.response.headers.set('cache-control', 'max-age=3600');
              request.response.add(_samplePng);
            } else {
              request.response.statusCode = HttpStatus.ok;
            }
            await request.response.close();
          }),
        );

        final prevOverrides = HttpOverrides.current;
        HttpOverrides.global = _RealHttpOverrides();
        addTearDown(() => HttpOverrides.global = prevOverrides);

        await harness.setUp(
          config: LikeConfig(
            projectName: 'acm_signed_url_test',
            baseUrl: 'http://127.0.0.1:${server.port}',
            enableLogging: false,
            silentConsole: true,
          ),
        );

        final url1 =
            'http://127.0.0.1:${server.port}/signed.png?token=AAA&sig=1';
        final url2 =
            'http://127.0.0.1:${server.port}/signed.png?token=BBB&sig=2';
        final key1 = AppCacheUtils.normalizeUrl(url1, ignoreQueryParams: true);
        final key2 = AppCacheUtils.normalizeUrl(url2, ignoreQueryParams: true);
        expect(key1, key2);

        final manager = AppCacheManager();
        final first = await manager
            .getFileStream(url1, key: key1)
            .where((e) => e is FileInfo)
            .cast<FileInfo>()
            .toList();
        expect(first.single.source, FileSource.Online);
        expect(hits, 1);

        final second = await manager
            .getFileStream(url2, key: key2)
            .where((e) => e is FileInfo)
            .cast<FileInfo>()
            .toList();
        expect(second.single.source, FileSource.Cache);
        expect(await second.single.file.readAsBytes(), _samplePng);
        expect(hits, 1);
      },
    );

    test(
      '7. ETag + If-None-Match + 304 Not Modified works across rotating signed URLs',
      () async {
        var bytesServedCount = 0;
        final seenIfNoneMatch = <String?>[];
        final seenTokens = <String?>[];

        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));
        unawaited(
          server.forEach((HttpRequest request) async {
            if (request.uri.path == '/etag-img.png') {
              final ifNoneMatch = request.headers.value('if-none-match');
              seenIfNoneMatch.add(ifNoneMatch);
              seenTokens.add(request.uri.queryParameters['token']);
              if (ifNoneMatch == '"img-etag-v1"') {
                request.response.statusCode = HttpStatus.notModified;
                request.response.headers.set('etag', '"img-etag-v1"');
                request.response.headers.set('cache-control', 'no-cache');
                await request.response.close();
                return;
              }
              bytesServedCount++;
              request.response.statusCode = HttpStatus.ok;
              request.response.headers.set('content-type', 'image/png');
              request.response.headers.set('etag', '"img-etag-v1"');
              request.response.headers.set('cache-control', 'no-cache');
              request.response.add(_samplePng);
            } else {
              request.response.statusCode = HttpStatus.ok;
            }
            await request.response.close();
          }),
        );

        final prevOverrides = HttpOverrides.current;
        HttpOverrides.global = _RealHttpOverrides();
        addTearDown(() => HttpOverrides.global = prevOverrides);

        await harness.setUp(
          config: LikeConfig(
            projectName: 'acm_etag_304_test',
            baseUrl: 'http://127.0.0.1:${server.port}',
            enableLogging: false,
            silentConsole: true,
          ),
        );

        final url1 = 'http://127.0.0.1:${server.port}/etag-img.png?token=T1';
        final url2 = 'http://127.0.0.1:${server.port}/etag-img.png?token=T2';
        final cacheKey = AppCacheUtils.normalizeUrl(
          url1,
          ignoreQueryParams: true,
        );

        final manager = AppCacheManager();
        final first = await manager
            .getFileStream(url1, key: cacheKey)
            .where((e) => e is FileInfo)
            .cast<FileInfo>()
            .toList();
        expect(first.last.statusCode, 200);
        expect(bytesServedCount, 1);

        await Future<void>.delayed(const Duration(milliseconds: 20));

        final second = await manager
            .getFileStream(url2, key: cacheKey)
            .where((e) => e is FileInfo)
            .cast<FileInfo>()
            .toList();
        expect(second.any((f) => f.statusCode == 304), isTrue);
        expect(await second.last.file.readAsBytes(), _samplePng);
        expect(bytesServedCount, 1); // No image bytes re-downloaded!
        expect(seenIfNoneMatch, <String?>[null, '"img-etag-v1"']);
        expect(seenTokens, <String?>['T1', 'T2']);
      },
    );
  });
}
