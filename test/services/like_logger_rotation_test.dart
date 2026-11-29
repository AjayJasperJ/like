import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/testing.dart';

import '../support/hive_test_harness.dart';
import '../support/test_fixtures.dart';

class _TestApiService extends LikeBaseApiService {
  _TestApiService(LikeHttpClient client) : super(client: client);
}

void main() {
  final harness = HiveTestHarness();

  setUp(() async {
    await harness.setUp(
      config: TestFixtures.defaultTestConfig().copyWith(
        disableFileLogging: false,
        enableLogging: true,
        backgroundSyncEnabled: false,
      ),
    );
    LikeConnectivityManager().debugConfigure(
      interfaceCheck: () async => <ConnectivityResult>[ConnectivityResult.wifi],
      internetCheck: (_, _) async => true,
      serverCheck: (_, _, _) async => true,
    );
  });

  tearDown(() async {
    await harness.tearDown();
  });

  group(
    'Logger Rotation, AppCacheManager Pruning, BaseApiService & OfflineSyncManager',
    () {
      test(
        '[TC-NET-0122] LikeLogger truncates log file when exceeding 5 MB and clears logs',
        () async {
          await LikeLogger.init();
          final logFile = File('${harness.path}/like_test_app__api_log.txt');
          // Pre-fill > 5 MB to trigger rotation on next _writeLine.
          await logFile.writeAsString(
            'x' * (5 * 1024 * 1024 + 64),
            flush: true,
          );
          expect(await logFile.length(), greaterThan(5 * 1024 * 1024));

          await LikeLogger.log(
            level: LikeLogLevel.info,
            category: 'rotation',
            message: 'after_rotate',
          );
          expect(await logFile.length(), lessThan(1024 * 1024));
          final contents = await LikeLogger.readLogs();
          expect(contents, contains('after_rotate'));

          await LikeLogger.clearLogs();
          expect(await LikeLogger.readLogs(), isEmpty);
        },
      );

      test(
        '[TC-NET-0112] AppCacheManager.pruneCacheIfExceedsSize deletes oldest files down to minMB',
        () async {
          final cacheDir = Directory('${harness.path}/${AppCacheManager.key}');
          await cacheDir.create(recursive: true);

          final f1 = File('${cacheDir.path}/old.bin')
            ..writeAsBytesSync(List<int>.filled(700, 1));
          final f2 = File('${cacheDir.path}/mid.bin')
            ..writeAsBytesSync(List<int>.filled(700, 2));
          final f3 = File('${cacheDir.path}/new.bin')
            ..writeAsBytesSync(List<int>.filled(700, 3));
          await f1.setLastModified(DateTime.utc(2024, 1, 1));
          await f2.setLastModified(DateTime.utc(2025, 1, 1));
          await f3.setLastModified(DateTime.utc(2026, 1, 1));

          await AppCacheManager().pruneCacheIfExceedsSize(
            maxMB: 0.0015,
            minMB: 0.0008,
          );

          expect(await f1.exists(), isFalse);
          expect(await f3.exists(), isTrue);

          await AppCacheManager().clearAll();
          expect(await f3.exists(), isFalse);
        },
      );

      test(
        '[TC-NET-0116] LikeBaseApiService delegates all 6 HTTP methods to LikeHttpClient',
        () async {
          final (client, adapter) = createMockScopedClient();
          addTearDown(client.dispose);
          final svc = _TestApiService(client);

          await svc.get('/g', withAuth: false, disableCache: true);
          await svc.post(
            '/p',
            body: const <String, dynamic>{'a': 1},
            withAuth: false,
          );
          await svc.put(
            '/u',
            body: const <String, dynamic>{'a': 2},
            withAuth: false,
          );
          await svc.patch(
            '/pa',
            body: const <String, dynamic>{'a': 3},
            withAuth: false,
          );
          await svc.delete('/d', withAuth: false);
          await svc.multipart(
            '/m',
            files: TestFixtures.multipartFiles(),
            withAuth: false,
          );

          expect(adapter.requests.map((r) => r.method).toList(), <String>[
            'GET',
            'POST',
            'PUT',
            'PATCH',
            'DELETE',
            'POST',
          ]);
        },
      );

      test(
        '[TC-NET-0125] LikeOfflineSyncManager reacts to originRestorations transitions',
        () async {
          final mgr = LikeOfflineSyncManager();
          mgr.init();

          // Drop then restore origin availability to trigger originRestorations.
          LikeConnectivityManager().markServerAvailable(
            serverUrl: TestFixtures.baseUrl,
          );
          LikeConnectivityManager().markServerUnavailable(
            serverUrl: TestFixtures.baseUrl,
          );
          LikeConnectivityManager().markServerAvailable(
            serverUrl: TestFixtures.baseUrl,
          );
          await Future<void>.delayed(const Duration(milliseconds: 30));

          mgr.dispose();
        },
      );
    },
  );
}
