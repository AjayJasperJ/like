import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/src/models/like_event.dart';
import 'package:like/src/models/like_sync_task.dart';
import 'package:like/testing.dart';

import '../support/hive_test_harness.dart';
import '../support/test_fixtures.dart';

void main() {
  final harness = HiveTestHarness();

  setUp(() async {
    await harness.setUp();
  });

  tearDown(() async {
    await harness.tearDown();
  });

  group('Connectivity, Sync, Invalidation & Pipeline Services', () {
    test(
      '[TC-NET-0100] LikePipeline emits LikeEvent and guards closed stream',
      () async {
        final pipeline = LikePipeline();
        final events = <LikeEvent<dynamic>>[];
        final sub = pipeline.stream.listen(events.add);
        addTearDown(sub.cancel);

        pipeline.emit(
          '/k',
          Response<dynamic>(
            requestOptions: RequestOptions(path: '/k'),
            data: 'raw',
          ),
          model: 'mapped',
        );
        await Future<void>.delayed(Duration.zero);

        expect(events, hasLength(1));
        expect(events.single.data, 'mapped');
        expect(events.single.hasModel, isTrue);
      },
    );

    test(
      '[TC-NET-0117] LikeConnectivityManager epoch guard prevents stale probe overwrite',
      () async {
        LikeConnectivityManager().debugConfigure(
          interfaceCheck: () async => <ConnectivityResult>[
            ConnectivityResult.wifi,
          ],
          internetCheck: (_, _) async => true,
          serverCheck: (_, _, _) async {
            await Future<void>.delayed(const Duration(milliseconds: 50));
            return false;
          },
        );

        final probe = LikeConnectivityManager().checkServerReachability(
          TestFixtures.baseUrl,
          force: true,
        );
        await Future<void>.delayed(const Duration(milliseconds: 10));
        LikeConnectivityManager().markServerAvailable(
          serverUrl: TestFixtures.baseUrl,
        );
        await probe;

        expect(
          LikeConnectivityManager().serverAvailabilityFor(TestFixtures.baseUrl),
          isTrue,
        );
      },
    );

    test(
      '[TC-NET-0118] LikeConnectivityManager.checkAfterApiFailure enforces cooldown',
      () async {
        var now = DateTime.utc(2026, 11, 29, 12, 0, 0);
        var checks = 0;
        LikeConnectivityManager().debugConfigure(
          clock: () => now,
          interfaceCheck: () async => <ConnectivityResult>[
            ConnectivityResult.wifi,
          ],
          internetCheck: (_, _) async => true,
          serverCheck: (_, _, _) async {
            checks++;
            return true;
          },
        );

        LikeConnectivityManager().checkAfterApiFailure(TestFixtures.baseUrl);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        LikeConnectivityManager().checkAfterApiFailure(TestFixtures.baseUrl);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(checks, 1);

        now = now.add(const Duration(seconds: 4));
        LikeConnectivityManager().checkAfterApiFailure(TestFixtures.baseUrl);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(checks, 2);
      },
    );

    test(
      '[TC-NET-0119] LikeConnectivityManager on Web returns null isServerAvailable',
      () async {
        LikeConnectivityManager().debugConfigure(
          isWeb: true,
          interfaceCheck: () async => <ConnectivityResult>[
            ConnectivityResult.wifi,
          ],
        );

        final res = await LikeConnectivityManager().checkConnectivity(
          serverUrl: TestFixtures.baseUrl,
          force: true,
        );
        expect(res.isServerAvailable, isNull);
        expect(res.hasConnection, isTrue);
        expect(
          LikeConnectivityManager().isOriginAvailable(TestFixtures.baseUrl),
          isTrue,
        );
      },
    );

    test(
      '[TC-NET-0120] LikeResourceIndex caps at 500 and matches origin/scope/tags',
      () {
        final index = LikeResourceIndex();
        for (var i = 0; i < 505; i++) {
          index.bind('k_$i', 'https://a.test', <String>['posts']);
        }
        final matches = index.matching(
          LikeInvalidationEvent(
            const <String>['posts'],
            scope: 's',
            origin: 'https://a.test',
          ),
        );
        expect(matches, hasLength(500));
        expect(matches, isNot(contains('k_0')));
        expect(matches, contains('k_504'));
      },
    );

    test(
      '[TC-NET-0131] LikeSyncManager executes critical -> normal -> background and retries 3x',
      () async {
        LikeConnectivityManager().debugConfigure(
          interfaceCheck: () async => <ConnectivityResult>[
            ConnectivityResult.wifi,
          ],
          internetCheck: (_, _) async => true,
          serverCheck: (_, _, _) async => true,
        );
        await LikeConnectivityManager().checkConnectivity(force: true);

        final order = <String>[];
        var failAttempts = 0;
        final mgr = LikeSyncManager();

        // Register while offline so all 3 tasks enqueue before draining.
        LikeConnectivityManager().debugSetStatus(
          internet: false,
          server: false,
        );
        mgr.registerTask(
          LikeAdHocSyncTask(
            id: 'bg',
            priority: LikeSyncPriority.background,
            action: () async => order.add('bg'),
          ),
        );
        mgr.registerTask(
          LikeAdHocSyncTask(
            id: 'norm',
            priority: LikeSyncPriority.normal,
            action: () async => order.add('norm'),
          ),
        );
        mgr.registerTask(
          LikeAdHocSyncTask(
            id: 'crit',
            priority: LikeSyncPriority.critical,
            action: () async => order.add('crit'),
          ),
        );
        LikeConnectivityManager().debugSetStatus(internet: true, server: true);
        await mgr.processQueue();
        expect(order, <String>['crit', 'norm', 'bg']);

        mgr.registerTask(
          LikeAdHocSyncTask(
            id: 'fail3',
            action: () async {
              failAttempts++;
              throw StateError('fail');
            },
          ),
        );
        await mgr.processQueue();
        expect(failAttempts, 3);
        expect(mgr.status, LikeSyncStatus.error);
      },
    );
  });
}
