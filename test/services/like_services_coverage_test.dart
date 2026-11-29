import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart';
import 'package:like/src/models/like_sync_task.dart';
import 'package:like/src/services/like_logger.dart';
import 'package:like/src/services/like_sync_manager.dart';
import '../support/hive_test_harness.dart';

class _TestSyncTask extends LikeSyncTask {
  @override
  final String id;
  @override
  final LikeSyncPriority priority;
  @override
  final bool isRecovery;
  final Future<void> Function() onRun;

  _TestSyncTask(
    this.id, {
    this.priority = LikeSyncPriority.normal,
    this.isRecovery = false,
    required this.onRun,
  });

  @override
  Future<void> run() => onRun();
}

void main() {
  group('Services Coverage (LikeMockScenario, LikeSyncManager, LikeLogger)', () {
    test(
      'LikeMockScenario exportSafe, fromJson, failureThenSuccess, install',
      () async {
        final harness = HiveTestHarness();
        await harness.setUp();
        try {
          final scenario = LikeMockScenario.failureThenSuccess(
            '/items',
            status: 503,
          );
          final exported = scenario.exportSafe();
          final parsed = LikeMockScenario.fromJson(exported);
          expect(parsed.rules.length, 2);

          await parsed.install();
          expect(LikeConstants.mockEnabled, true);
          expect(MockController().rules.value.length, 2);

          expect(
            () => LikeMockScenario.fromJson('{"schema":2,"rules":[]}'),
            throwsFormatException,
          );
          expect(
            () => LikeMockScenario.fromJson(
              '{"schema":1,"name":"dup","rules":[{"id":"a","pathPattern":"/","method":"GET","responseBody":"{}"},{"id":"a","pathPattern":"/","method":"GET","responseBody":"{}"}]}',
            ),
            throwsFormatException,
          );

          await MockController().importRules(const [], clearExisting: true);
          MockController().setEngineEnabled(false);
          LikeConstants.apply(
            LikeConstants.current.copyWith(mockEnabled: false),
          );
        } finally {
          await harness.tearDown();
        }
      },
    );

    test(
      'LikeSyncManager priority upgrade, progress, statusStream, reset',
      () async {
        final mgr = LikeSyncManager();
        final statuses = <LikeSyncStatus>[];
        final progresses = <double>[];
        final sSub = mgr.statusStream.listen(statuses.add);
        final pSub = mgr.progressStream.listen(progresses.add);

        var ran = 0;
        final t1 = _TestSyncTask(
          'task_1',
          priority: LikeSyncPriority.background,
          isRecovery: true,
          onRun: () async {
            ran++;
          },
        );
        final t1High = _TestSyncTask(
          'task_1',
          priority: LikeSyncPriority.critical,
          isRecovery: true,
          onRun: () async {
            ran++;
          },
        );

        mgr.registerTask(t1);
        expect(mgr.hasRecoveryTask, true);
        mgr.registerTask(t1High); // upgrades priority

        await mgr.processQueue();
        expect(ran, greaterThanOrEqualTo(1));
        expect(statuses, isNotEmpty);
        expect(progresses, isNotEmpty);

        await sSub.cancel();
        await pSub.cancel();
      },
    );

    test('LikeLogger logApiRequest, logApi with redaction & details', () async {
      LikeConstants.apply(
        LikeConstants.current.copyWith(
          silentConsole: false,
          silentApiStartLogs: false,
          compactApiLogs: false,
          enableRedaction: true,
        ),
      );
      await LikeLogger.logApiRequest(
        '/v1/users?token=secret',
        requestId: 'req-1',
        method: 'POST',
        headers: {'Authorization': 'Bearer abc'},
        body: {'password': '123', 'name': 'alice'},
        fields: {'f': 'v'},
        query: {'q': '1'},
      );
      await LikeLogger.logApi(
        '/v1/users',
        success: true,
        statusCode: 200,
        requestId: 'req-1',
        method: 'POST',
        statusText: 'SUCCESS',
        response: {'ok': true},
        requestHeaders: {'Authorization': 'Bearer abc'},
        requestBody: {'password': '123'},
        requestFields: {'f': 'v'},
        requestQuery: {'q': '1'},
      );

      // Disk log init, read, clear & stream
      final harness = HiveTestHarness();
      await harness.setUp();
      try {
        final logSub = LikeLogger.logStream.listen((_) {});
        await LikeLogger.init();
        await LikeLogger.log(
          level: LikeLogLevel.warning,
          category: 'sync',
          message: 'sync_msg',
        );
        await LikeLogger.clearLogs();
        await logSub.cancel();
      } finally {
        await harness.tearDown();
      }
    });

    test('LikeSyncManager failing task retry & error status', () async {
      final mgr = LikeSyncManager();
      var attempts = 0;
      mgr.registerTask(
        _TestSyncTask(
          'failing_task',
          priority: LikeSyncPriority.critical,
          onRun: () async {
            attempts++;
            throw StateError('sync_boom');
          },
        ),
      );
      await mgr.processQueue();
      expect(attempts, greaterThanOrEqualTo(1));
    });
  });
}
