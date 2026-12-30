import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:like/like.dart';
import 'package:like/src/services/like_connectivity_manager.dart';
import 'package:like/src/services/like_offline_sync_manager.dart';

import '../support/hive_test_harness.dart';
import '../support/test_fixtures.dart';

class _RealHttpOverrides extends HttpOverrides {}

void main() {
  final harness = HiveTestHarness();

  tearDown(() async {
    LikeOfflineSyncManager().dispose();
    await harness.tearDown();
  });

  group('Offline Sync E2E (Chat Queue -> Hive -> Online Replay)', () {
    test(
      '1. Loopback server: offline POST queues in Hive and auto-replays on reconnect',
      () async {
        final receivedPosts = <Map<String, dynamic>>[];
        final delivered = Completer<void>();

        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));
        unawaited(
          server.forEach((HttpRequest request) async {
            final bodyText = await utf8.decoder.bind(request).join();
            receivedPosts.add(<String, dynamic>{
              'method': request.method,
              'path': request.uri.path,
              'idempotencyKey': request.headers.value('idempotency-key'),
              'body': bodyText.isEmpty ? null : jsonDecode(bodyText),
            });
            request.response.statusCode = HttpStatus.ok;
            request.response.headers.contentType = ContentType.json;
            request.response.write(jsonEncode({'status': 'sent', 'id': 'm1'}));
            await request.response.close();
            if (!delivered.isCompleted) {
              delivered.complete();
            }
          }),
        );

        final baseUrl = 'http://127.0.0.1:${server.port}';
        await harness.setUp(
          config: LikeConfig(
            projectName: 'offline_e2e_loopback',
            baseUrl: baseUrl,
            enableLogging: false,
            silentConsole: true,
            offlineSyncEnabled: true,
          ),
        );

        final prevOverrides = HttpOverrides.current;
        HttpOverrides.global = _RealHttpOverrides();
        addTearDown(() => HttpOverrides.global = prevOverrides);

        var online = false;
        LikeConnectivityManager().debugConfigure(
          interfaceCheck: () async => online
              ? <ConnectivityResult>[ConnectivityResult.wifi]
              : <ConnectivityResult>[ConnectivityResult.none],
          internetCheck: (_, _) async => online,
          serverCheck: (_, _, _) async => online,
        );

        final client = LikeClient(baseUrl: baseUrl);
        addTearDown(client.dispose);
        LikeOfflineSyncManager().init();

        // 1. Go offline for this origin.
        LikeConnectivityManager().markServerUnavailable(serverUrl: baseUrl);

        // 2. Send chat message while offline with offlineSync: true.
        final res = await client.post(
          '/chat/messages',
          body: <String, dynamic>{'roomId': 'r1', 'text': 'hello offline'},
          ars: const LikeARS(offlineSync: true),
        );

        expect(res.isSuccess, isFalse);
        expect(receivedPosts, isEmpty);
        expect(LikeService.boxOfflineQueue.length, 1);

        final queued = Map<dynamic, dynamic>.from(
          LikeService.boxOfflineQueue.values.single as Map,
        );
        expect(queued['method'], 'POST');
        expect(queued['url'], '$baseUrl/chat/messages');

        // 3. Come back online -> triggers originRestorations -> LikeOfflineSyncManager.
        online = true;
        await LikeConnectivityManager().checkServerReachability(
          baseUrl,
          force: true,
        );

        await delivered.future.timeout(const Duration(seconds: 5));
        // Allow Hive task deletion to settle after 200 OK.
        await Future<void>.delayed(const Duration(milliseconds: 100));

        expect(receivedPosts.length, 1);
        expect(receivedPosts.single['method'], 'POST');
        expect(receivedPosts.single['path'], '/chat/messages');
        expect(receivedPosts.single['idempotencyKey'], isNotEmpty);
        expect(receivedPosts.single['body'], <String, dynamic>{
          'roomId': 'r1',
          'text': 'hello offline',
        });
        expect(LikeService.boxOfflineQueue.isEmpty, isTrue);
      },
    );

    test(
      '2. Live MealDB: offline POST queues in Hive and auto-replays 200 OK on reconnect',
      () async {
        const mealDbBaseUrl = 'https://www.themealdb.com/api/json/v1/1';
        await harness.setUp(
          config: LikeConfig(
            projectName: 'offline_e2e_mealdb',
            baseUrl: mealDbBaseUrl,
            enableLogging: false,
            silentConsole: true,
            offlineSyncEnabled: true,
          ),
        );

        final prevOverrides = HttpOverrides.current;
        HttpOverrides.global = _RealHttpOverrides();
        addTearDown(() => HttpOverrides.global = prevOverrides);

        var online = false;
        LikeConnectivityManager().debugConfigure(
          interfaceCheck: () async => online
              ? <ConnectivityResult>[ConnectivityResult.wifi]
              : <ConnectivityResult>[ConnectivityResult.none],
          internetCheck: (_, _) async => online,
          serverCheck: (_, _, _) async => online,
        );

        final client = LikeClient(baseUrl: mealDbBaseUrl);
        addTearDown(client.dispose);
        LikeOfflineSyncManager().init();

        // 1. Go offline.
        LikeConnectivityManager().markServerUnavailable(
          serverUrl: mealDbBaseUrl,
        );

        // 2. Send POST while offline with offlineSync: true.
        final res = await client.post(
          '/search.php',
          query: <String, dynamic>{'s': 'Arrabiata'},
          body: <String, dynamic>{'msg': 'hello from offline chat'},
          ars: const LikeARS(offlineSync: true),
        );

        expect(res.isSuccess, isFalse);
        expect(LikeService.boxOfflineQueue.length, 1);

        // 3. Restore connectivity -> LikeOfflineSyncManager replays to live MealDB.
        online = true;
        await LikeConnectivityManager().checkServerReachability(
          mealDbBaseUrl,
          force: true,
        );

        final deadline = DateTime.now().add(const Duration(seconds: 10));
        while (LikeService.boxOfflineQueue.isNotEmpty &&
            DateTime.now().isBefore(deadline)) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }

        expect(LikeService.boxOfflineQueue.isEmpty, isTrue);
      },
    );

    test(
      '3. App restart: Hive-persisted offline POST auto-replays on next startup when online',
      () async {
        final receivedPosts = <Map<String, dynamic>>[];
        final delivered = Completer<void>();

        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));
        unawaited(
          server.forEach((HttpRequest request) async {
            final bodyText = await utf8.decoder.bind(request).join();
            receivedPosts.add(<String, dynamic>{
              'method': request.method,
              'path': request.uri.path,
              'idempotencyKey': request.headers.value('idempotency-key'),
              'body': bodyText.isEmpty ? null : jsonDecode(bodyText),
            });
            request.response.statusCode = HttpStatus.ok;
            request.response.headers.contentType = ContentType.json;
            request.response.write(jsonEncode({'status': 'sent', 'id': 'm2'}));
            await request.response.close();
            if (!delivered.isCompleted) {
              delivered.complete();
            }
          }),
        );

        final baseUrl = 'http://127.0.0.1:${server.port}';
        final config = LikeConfig(
          projectName: 'offline_e2e_restart',
          baseUrl: baseUrl,
          enableLogging: false,
          silentConsole: true,
          offlineSyncEnabled: true,
        );

        await harness.setUp(config: config);

        final prevOverrides = HttpOverrides.current;
        HttpOverrides.global = _RealHttpOverrides();
        addTearDown(() => HttpOverrides.global = prevOverrides);

        // Session 1: offline, send message -> persisted to Hive on disk.
        var online = false;
        LikeConnectivityManager().debugConfigure(
          interfaceCheck: () async => online
              ? <ConnectivityResult>[ConnectivityResult.wifi]
              : <ConnectivityResult>[ConnectivityResult.none],
          internetCheck: (_, _) async => online,
          serverCheck: (_, _, _) async => online,
        );

        final client1 = LikeClient(baseUrl: baseUrl);
        LikeConnectivityManager().markServerUnavailable(serverUrl: baseUrl);

        final res = await client1.post(
          '/chat/messages',
          body: <String, dynamic>{'roomId': 'r1', 'text': 'survives restart'},
          ars: const LikeARS(offlineSync: true),
        );
        expect(res.isSuccess, isFalse);
        expect(LikeService.boxOfflineQueue.length, 1);
        expect(receivedPosts, isEmpty);

        // Simulate full app process restart (clear singletons & close Hive, keep disk dir).
        await resetAllLikeGlobals(closeBoxes: true);
        await Hive.close();

        // Session 2: app restarts while online.
        online = true;
        LikeConnectivityManager().debugConfigure(
          interfaceCheck: () async => <ConnectivityResult>[
            ConnectivityResult.wifi,
          ],
          internetCheck: (_, _) async => true,
          serverCheck: (_, _, _) async => true,
        );

        Hive.init(harness.path);
        await LikeService.init(config: config);

        await delivered.future.timeout(const Duration(seconds: 5));
        await Future<void>.delayed(const Duration(milliseconds: 100));

        expect(receivedPosts.length, 1);
        expect(receivedPosts.single['method'], 'POST');
        expect(receivedPosts.single['path'], '/chat/messages');
        expect(receivedPosts.single['idempotencyKey'], isNotEmpty);
        expect(receivedPosts.single['body'], <String, dynamic>{
          'roomId': 'r1',
          'text': 'survives restart',
        });
        expect(LikeService.boxOfflineQueue.isEmpty, isTrue);
      },
    );

    test(
      'POST, PUT, PATCH, DELETE, and MULTIPART with/without/slow internet',
      () async {
        var mode = 'online'; // 'online' | 'slow' | 'offline'
        final localHarness = HiveTestHarness();
        await localHarness.setUp();
        try {
          LikeConnectivityManager().debugConfigure(
            interfaceCheck: () async => [ConnectivityResult.wifi],
            internetCheck: (_, _) async => true,
            serverCheck: (_, _, _) async => true,
          );
          Hive.init(localHarness.path);
          await LikeService.init(
            config: LikeConfig(
              projectName: 'offline_methods_test',
              baseUrl: 'https://offline.test',
              receiveTimeout: const Duration(milliseconds: 300),
              offlineSyncEnabled: true,
              backgroundSyncEnabled: false,
              maxAutoRetries: 0,
            ),
          );
          await LikeConnectivityManager().checkConnectivity(force: true);

          final client = LikeClient();
          client.dio.httpClientAdapter = MockHttpClientAdapter((options, _, _) {
            if (mode == 'slow') {
              throw DioException(
                requestOptions: options,
                type: DioExceptionType.receiveTimeout,
              );
            }
            if (mode == 'offline') {
              throw DioException(
                requestOptions: options,
                type: DioExceptionType.connectionError,
              );
            }
            return MockHttpClientAdapter.jsonResponse({'ok': true});
          });
          addTearDown(client.dispose);
          const ars = LikeARS(offlineSync: true);
          const base = 'https://offline.test';

          // 1. With internet: succeeds, nothing queued
          final ok = await client.post('$base/m/online', body: {'a': 1}, ars: ars);
          expect(ok.isSuccess, isTrue);
          expect(LikeService.boxOfflineQueue.length, 0);

          // 2. Slow internet (receiveTimeout): queues into offlineSync
          mode = 'slow';
          final slow = await client.post('$base/m/slow', body: {'a': 1}, ars: ars);
          expect(slow.isSuccess, isFalse);
          expect(LikeService.boxOfflineQueue.length, 1);

          // 3. Without internet: all remaining methods queue
          mode = 'offline';
          await client.post('$base/m/post', body: {'a': 1}, ars: ars);
          await client.put('$base/m/put', body: {'a': 2}, ars: ars);
          await client.patch('$base/m/patch', body: {'a': 3}, ars: ars);
          await client.delete('$base/m/delete', ars: ars);
          await client.multipart(
            '$base/m/upload',
            fields: {'name': 'file'},
            ars: ars,
          );

          expect(LikeService.boxOfflineQueue.length, 6);
          final methods = LikeService.boxOfflineQueue.values
              .whereType<Map>()
              .map((m) => m['method'])
              .toList();
          expect(methods, containsAll(['POST', 'PUT', 'PATCH', 'DELETE']));
        } finally {
          await localHarness.tearDown();
        }
      },
    );
  });
}
