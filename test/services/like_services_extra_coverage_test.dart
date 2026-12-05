import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/src/services/internal/like_io_stub.dart' as io_stub;
import 'package:like/src/services/like_utils.dart';
import 'package:like/testing.dart';

import '../support/hive_test_harness.dart';
import '../support/test_fixtures.dart';

class _Unencodable {
  Object toJson() => throw StateError('cannot encode');
}

class _RealHttpOverrides extends HttpOverrides {}

void main() {
  group('Services Extra Coverage', () {
    test('like_io_stub exercises all web stub symbols', () async {
      final resp = io_stub.HttpClientResponse();
      expect(resp.statusCode, 503);

      final req = io_stub.HttpClientRequest();
      expect((await req.close()).statusCode, 503);

      io_stub.Socket().destroy();

      expect(io_stub.FileMode.write.hashCode, isA<int>());
      expect(io_stub.FileMode.write == io_stub.FileMode.append, isFalse);
      expect(io_stub.FileMode.write == io_stub.FileMode.write, isTrue);

      const f = io_stub.File('stub.txt');
      expect(await f.create(recursive: true), same(f));
      expect(f.lastModifiedSync(), DateTime.fromMillisecondsSinceEpoch(0));
      expect(await f.writeAsString('hi'), same(f));

      final ws = io_stub.WebSocket();
      expect(ws.readyState, io_stub.WebSocket.closed);
      ws.add('msg');
      await ws.close();
      final sub = ws.listen((_) {});
      await sub.cancel();
    });

    testWidgets(
      'LikeUtils showToast submessage & notifyCacheUse/notifySwrUse custom callbacks',
      (tester) async {
        final cacheMsgs = <String>[];
        final swrMsgs = <String>[];

        LikeConstants.apply(
          TestFixtures.defaultTestConfig().copyWith(
            toastConfig: LikeToastConfig(
              cacheUse: cacheMsgs.add,
              swrUse: swrMsgs.add,
            ),
          ),
        );

        late BuildContext captured;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (ctx) {
                  captured = ctx;
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        );

        LikeUtils.showToast(
          message: 'offline data',
          submessage: 'from cache',
          type: LikeToastStyle.info,
          context: captured,
        );
        LikeUtils.notifyCacheUse(captured);
        LikeUtils.notifySwrUse(captured);

        expect(cacheMsgs, [
          'offline data: from cache',
          'You are viewing offline data',
        ]);
        expect(swrMsgs, ['Loading fresh data in background...']);
      },
    );

    test(
      'LikeLogger init debugPrint, silentSyncLogs, shrinkEndpointOnly, encode fallback & global error handlers',
      () async {
        final harness = HiveTestHarness();
        await harness.setUp(
          config: TestFixtures.defaultTestConfig().copyWith(
            silentConsole: false,
            disableFileLogging: false,
            enableLogging: true,
            verboseLogging: true,
            compactApiLogs: true,
            silentSyncLogs: true,
          ),
        );
        final prevFlutterOnError = FlutterError.onError;
        final prevPlatformOnError = PlatformDispatcher.instance.onError;
        try {
          // _ensureInitialized triggers init() on first log
          await LikeLogger.log(
            level: LikeLogLevel.info,
            category: 'sync',
            message: 'suppressed console sync',
          );

          await LikeLogger.logApi(
            '/shrink-test',
            success: true,
            statusCode: 200,
            shrinkEndpointOnly: true,
            response: {'ok': true},
          );

          // Non-JSON-encodable details hits JsonEncoder catch in _printToConsole
          await LikeLogger.log(
            level: LikeLogLevel.warning,
            category: 'bad_json',
            message: 'fallback print',
            details: {'bad': _Unencodable()},
          );

          // Global error handlers with original handlers present
          var flutterCalled = false;
          var platformCalled = false;
          FlutterError.onError = (_) => flutterCalled = true;
          PlatformDispatcher.instance.onError = (_, _) {
            platformCalled = true;
            return true;
          };
          LikeLogger.initGlobalErrorHandling();
          FlutterError.onError!(
            FlutterErrorDetails(exception: StateError('flutter_err')),
          );
          final handled = PlatformDispatcher.instance.onError!(
            StateError('platform_err'),
            StackTrace.current,
          );
          expect(flutterCalled, isTrue);
          expect(platformCalled, isTrue);
          expect(handled, isTrue);

          // Global error handlers with null originals
          FlutterError.onError = null;
          PlatformDispatcher.instance.onError = null;
          LikeLogger.initGlobalErrorHandling();
          FlutterError.onError!(
            FlutterErrorDetails(exception: StateError('flutter_err_null')),
          );
          final handledNull = PlatformDispatcher.instance.onError!(
            StateError('platform_err_null'),
            StackTrace.current,
          );
          expect(handledNull, isTrue);
        } finally {
          FlutterError.onError = prevFlutterOnError;
          PlatformDispatcher.instance.onError = prevPlatformOnError;
          await harness.tearDown();
        }
      },
    );

    test(
      'LikeConnectivityManager getters, real HTTP/TCP probes, stream re-init & flight errors',
      () async {
        final harness = HiveTestHarness();
        await harness.setUp();
        final server = await ServerSocket.bind('127.0.0.1', 0);
        final closedProbe = await ServerSocket.bind('127.0.0.1', 0);
        final closedPort = closedProbe.port;
        await closedProbe.close();
        try {
          final mgr = LikeConnectivityManager();
          expect(mgr.isInternetConnectedListenable.value, isA<bool>());
          expect(mgr.isServerAvailableListenable.value, isA<bool>());
          expect(mgr.isOnline, isA<bool>());
          expect(mgr.statusStream, isNotNull);

          // Real socket / HTTP HEAD probes with overrides cleared
          mgr.debugConfigure(
            isWeb: false,
            interfaceCheck: () async => [ConnectivityResult.wifi],
            internetCheck: (_, _) async => true,
            serverCheck: null,
          );
          // TCP scheme hits _connectSocket directly and succeeds against bound ServerSocket
          final tcpOk = await mgr.checkServerReachability(
            'tcp://127.0.0.1:${server.port}',
            force: true,
          );
          expect(tcpOk.isServerAvailable, isTrue);

          // Closed HTTP origin falls back from HEAD to _connectSocket -> false
          await HttpOverrides.runWithHttpOverrides(() async {
            final httpFail = await mgr.checkServerReachability(
              'http://127.0.0.1:$closedPort',
              force: true,
            );
            expect(httpFail.isServerAvailable, isFalse);
          }, _RealHttpOverrides());

          // Closed TCP origin -> _connectSocket returns false
          final tcpFail = await mgr.checkServerReachability(
            'tcp://127.0.0.1:$closedPort',
            force: true,
          );
          expect(tcpFail.isServerAvailable, isFalse);

          // interfaceCheck error hits _interfaceAndInternet onError handler
          mgr.debugConfigure(
            interfaceCheck: () async => throw StateError('iface_boom'),
          );
          await expectLater(
            () => mgr.checkConnectivity(force: true),
            throwsStateError,
          );

          // serverCheck error hits _serverReachability onError handler
          mgr.debugConfigure(
            interfaceCheck: () async => [ConnectivityResult.wifi],
            internetCheck: (_, _) async => true,
            serverCheck: (_, _, _) async => throw StateError('srv_boom'),
          );
          await expectLater(
            () => mgr.checkServerReachability(
              'https://err.example.com',
              force: true,
            ),
            throwsStateError,
          );

          // dispose() + init() re-creates closed broadcast controllers
          mgr.dispose();
          mgr.debugConfigure(
            interfaceCheck: () async => [ConnectivityResult.wifi],
            internetCheck: (_, _) async => true,
            serverCheck: (_, _, _) async => true,
          );
          await mgr.init(serverUrl: TestFixtures.baseUrl);
          expect(mgr.isOnline, isTrue);
        } finally {
          await server.close();
          await harness.tearDown();
        }
      },
    );

    test(
      'AppCacheManager getFileStream, permission-error delete catch & AppCacheUtils.normalizeUrl',
      () async {
        final harness = HiveTestHarness();
        await harness.setUp();
        final cacheDir = Directory('${harness.path}/${AppCacheManager.key}');
        try {
          // AppCacheUtils.normalizeUrl: preserveParams, strip '?' when empty, catch invalid URI
          expect(
            AppCacheUtils.normalizeUrl(
              'https://cdn.example.com/a.png?utm_source=x&v=2#frag',
              preserveParams: ['v'],
            ),
            'https://cdn.example.com/a.png?v=2',
          );
          expect(
            AppCacheUtils.normalizeUrl(
              'https://cdn.example.com/a.png?utm_source=x',
            ),
            'https://cdn.example.com/a.png',
          );
          expect(AppCacheUtils.normalizeUrl('http://[::1'), 'http://[::1');

          // putFile + getFileStream hits FileInfo -> _updateAccessTime
          const imgUrl = 'https://cdn.example.com/cached.png';
          await AppCacheManager().putFile(
            imgUrl,
            Uint8List.fromList(<int>[137, 80, 78, 71, 13, 10, 26, 10]),
            fileExtension: 'png',
          );
          final events = await AppCacheManager().getFileStream(imgUrl).toList();
          expect(events, isNotEmpty);

          // Read-only directory triggers file.delete() catch in pruneCacheIfExceedsSize & clearAll
          await cacheDir.create(recursive: true);
          final locked = File('${cacheDir.path}/locked.bin')
            ..writeAsBytesSync(List<int>.filled(1024, 7));
          await Process.run('chmod', ['0555', cacheDir.path]);
          await AppCacheManager().pruneCacheIfExceedsSize(
            maxMB: 0.0001,
            minMB: 0.00005,
          );
          await AppCacheManager().clearAll();
          // No-read directory triggers directory.list() outer catch in pruneCacheIfExceedsSize & clearAll
          await Process.run('chmod', ['0000', cacheDir.path]);
          await AppCacheManager().pruneCacheIfExceedsSize(
            maxMB: 0.0001,
            minMB: 0.00005,
          );
          await AppCacheManager().clearAll();

          await Process.run('chmod', ['0755', cacheDir.path]);
          if (await locked.exists()) {
            await locked.delete();
          }
        } finally {
          await Process.run('chmod', ['0755', cacheDir.path]);
          await harness.tearDown();
        }
      },
    );

    test(
      'LikeInvalidationHub/Index, LikeOfflineSyncManager origin restore & LikeService etag/syncing/storage error',
      () async {
        final harness = HiveTestHarness();
        await harness.setUp(
          config: TestFixtures.defaultTestConfig().copyWith(
            backgroundSyncEnabled: true,
          ),
        );
        try {
          // 1. LikeInvalidationHub + LikeResourceIndex
          final hub = LikeInvalidationHub();
          final received = <LikeInvalidationEvent>[];
          final sub = hub.stream.listen(received.add);
          hub.emit(
            LikeInvalidationEvent(['users'], scope: 's1', origin: 'https://a'),
          );
          await Future<void>.delayed(const Duration(milliseconds: 10));
          expect(received, hasLength(1));
          await sub.cancel();
          await hub.dispose();

          final index = LikeResourceIndex();
          index.bind('k1', 'https://a', ['users']);
          index.clear();
          expect(
            index.matching(
              LikeInvalidationEvent(
                ['users'],
                scope: 's1',
                origin: 'https://a',
              ),
            ),
            isEmpty,
          );

          // 2. LikeService etags, syncing, getBox error, storageDurationMs & init error
          LikeService.setSyncing(true);
          expect(LikeService.isSyncing.value, isTrue);
          LikeService.setSyncing(false);

          await LikeService.putEtag('etag_k', '"v1"');
          expect(LikeService.getEtag('etag_k'), '"v1"');
          LikeService.deleteEtag('etag_k');
          expect(LikeService.getEtag('etag_k'), isNull);

          expect(
            () => LikeService.getBox('missing_box_name'),
            throwsStateError,
          );

          final reqOpts = RequestOptions(
            baseUrl: TestFixtures.baseUrl,
            path: '/ttl-ms',
            extra: {'cacheDuration': const Duration(seconds: 30)},
          );
          await LikeService.saveResponseToCache(
            Response<dynamic>(
              requestOptions: reqOpts,
              statusCode: 200,
              data: {'ok': true},
            ),
          );
          final cached = await LikeService.fetchResponseFromCache(reqOpts);
          expect(cached?.data, {'ok': true});

          // 3. LikeOfflineSyncManager origin restoration + failing sync catchError
          LikeClient.reset();
          final client = LikeClient(baseUrl: TestFixtures.baseUrl);
          client.dio.httpClientAdapter = MockHttpClientAdapter((o, _, _) {
            throw Exception('sync_restore_boom');
          });
          await LikeService.boxOfflineQueue.put('failing_restore', {
            'scope': '',
            'origin': LikeConnectivityManager.canonicalOrigin(
              TestFixtures.baseUrl,
            ),
            'path': '/restore-fail',
            'method': 'POST',
            'eligible': true,
            'attempts': 0,
            'maxAttempts': 1,
          });
          LikeOfflineSyncManager().dispose();
          LikeOfflineSyncManager().init();
          LikeConnectivityManager().markServerUnavailable(
            serverUrl: TestFixtures.baseUrl,
          );
          LikeConnectivityManager().markServerAvailable(
            serverUrl: TestFixtures.baseUrl,
          );
          await Future<void>.delayed(const Duration(milliseconds: 50));
          LikeOfflineSyncManager().dispose();
          LikeClient.reset();

          // 4. LikeService.storageError & re-init with offlineSyncEnabled: false
          expect(LikeService.storageError, isNull);
          await LikeService.init(
            config: TestFixtures.defaultTestConfig().copyWith(
              offlineSyncEnabled: false,
            ),
          );
          expect(LikeService.storageAvailable, isTrue);
        } finally {
          await harness.tearDown();
        }
      },
    );

    test('LikePipeline.dispose closes broadcast stream', () async {
      LikePipeline().dispose();
      LikePipeline().emit(
        'after_dispose',
        Response<dynamic>(requestOptions: RequestOptions(path: '/x')),
      );
    });
  });
}
