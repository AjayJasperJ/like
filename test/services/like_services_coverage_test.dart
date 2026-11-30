import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart';
import 'package:like/src/models/like_sync_task.dart';
import 'package:like/src/services/like_sync_manager.dart';
import 'package:like/src/services/like_utils.dart';
import 'package:like/testing.dart';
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

      mgr.dispose();
      mgr.reset();
    });

    test(
      'DefaultLikeReplayCodec errors, LikeService legacy cache & invalidation cap, MockRule.copyWith',
      () async {
        const codec = DefaultLikeReplayCodec();
        expect(() => codec.decode({'format': 99}), throwsStateError);
        expect(
          () => codec.decode({'format': 1, 'kind': 'unknown'}),
          throwsStateError,
        );

        final harness = HiveTestHarness();
        await harness.setUp();
        try {
          await LikeService.init(
            config: LikeConfig(
              projectName: 'svc_cov',
              baseUrl: 'https://svc.test',
            ),
          );
          final nowIso = DateTime.now().toIso8601String();

          final reqSmall = RequestOptions(
            baseUrl: 'https://svc.test',
            path: '/leg_small',
          );
          await LikeService.cacheBox.put(
            LikeSessionIdentity.forRequest(reqSmall),
            {'timestamp': nowIso, 'data': '{"a":1}'},
          );
          final smallRes = await LikeService.fetchResponseFromCache(reqSmall);
          expect(smallRes?.data, {'a': 1});

          final reqBig = RequestOptions(
            baseUrl: 'https://svc.test',
            path: '/leg_big',
          );
          await LikeService.cacheBox.put(
            LikeSessionIdentity.forRequest(reqBig),
            {'timestamp': nowIso, 'data': '{"long":"${'x' * 110000}"}'},
          );
          final bigRes = await LikeService.fetchResponseFromCache(reqBig);
          expect(bigRes?.data['long'], 'x' * 110000);

          final reqList = RequestOptions(
            baseUrl: 'https://svc.test',
            path: '/leg_list',
          );
          await LikeService.cacheBox.put(
            LikeSessionIdentity.forRequest(reqList),
            {
              'timestamp': nowIso,
              'data': [1, 2, 3],
            },
          );
          final listRes = await LikeService.fetchResponseFromCache(reqList);
          expect(listRes?.data, [1, 2, 3]);

          final reqMap = RequestOptions(
            baseUrl: 'https://svc.test',
            path: '/leg_map',
          );
          await LikeService.cacheBox.put(
            LikeSessionIdentity.forRequest(reqMap),
            {
              'timestamp': nowIso,
              'data': {'m': 2},
            },
          );
          final mapRes = await LikeService.fetchResponseFromCache(reqMap);
          expect(mapRes?.data, {'m': 2});

          // Eviction cap > 1000 keys
          LikeService.markKeysInvalidated(
            List.generate(1005, (i) => 'inv_key_$i'),
          );
          expect(LikeService.generationForKey('inv_key_1004'), greaterThan(0));

          final rule = MockRule(
            id: 'r1',
            method: 'GET',
            pathPattern: '/p',
            responseBody: '{}',
          );
          final copied = rule.copyWith(statusCode: 201, delayMs: 5);
          expect(copied.statusCode, 201);
          expect(copied.delayMs, 5);
        } finally {
          await harness.tearDown();
        }
      },
    );

    testWidgets(
      'LikeUtils showToast offline config callback & notifyCacheUse/notifySwrUse fallbacks',
      (tester) async {
        String? offlineToast;
        LikeConstants.apply(
          LikeConstants.current.copyWith(
            toastConfig: LikeToastConfig(cacheUse: (m) => offlineToast = m),
          ),
        );
        await tester.pumpWidget(
          const MaterialApp(home: Scaffold(body: SizedBox.shrink())),
        );
        final ctx = tester.element(find.byType(SizedBox));
        LikeUtils.showToast(
          message: 'You are offline',
          type: LikeToastStyle.info,
          context: ctx,
        );
        expect(offlineToast, 'You are offline');

        LikeConstants.apply(
          LikeConstants.current.copyWith(toastConfig: const LikeToastConfig()),
        );
        LikeUtils.notifyCacheUse(ctx);
        LikeUtils.notifySwrUse(ctx);
        await tester.pump();
      },
    );

    test(
      'DefaultLikeReplayCodec errors, LikeService legacy cache & invalidation cap, MockRule.copyWith',
      () async {
        const codec = DefaultLikeReplayCodec();
        expect(() => codec.decode({'format': 99}), throwsStateError);
        expect(
          () => codec.decode({'format': 1, 'kind': 'unknown'}),
          throwsStateError,
        );

        final harness = HiveTestHarness();
        await harness.setUp();
        try {
          await LikeService.init(
            config: LikeConfig(
              projectName: 'svc_cov',
              baseUrl: 'https://svc.test',
            ),
          );
          final nowIso = DateTime.now().toIso8601String();

          final reqSmall = RequestOptions(
            baseUrl: 'https://svc.test',
            path: '/leg_small',
          );
          await LikeService.cacheBox.put(
            LikeSessionIdentity.forRequest(reqSmall),
            {'timestamp': nowIso, 'data': '{"a":1}'},
          );
          final smallRes = await LikeService.fetchResponseFromCache(reqSmall);
          expect(smallRes?.data, {'a': 1});

          final reqBig = RequestOptions(
            baseUrl: 'https://svc.test',
            path: '/leg_big',
          );
          await LikeService.cacheBox.put(
            LikeSessionIdentity.forRequest(reqBig),
            {'timestamp': nowIso, 'data': '{"long":"${'x' * 110000}"}'},
          );
          final bigRes = await LikeService.fetchResponseFromCache(reqBig);
          expect(bigRes?.data['long'], 'x' * 110000);

          final reqList = RequestOptions(
            baseUrl: 'https://svc.test',
            path: '/leg_list',
          );
          await LikeService.cacheBox.put(
            LikeSessionIdentity.forRequest(reqList),
            {
              'timestamp': nowIso,
              'data': [1, 2, 3],
            },
          );
          final listRes = await LikeService.fetchResponseFromCache(reqList);
          expect(listRes?.data, [1, 2, 3]);

          final reqMap = RequestOptions(
            baseUrl: 'https://svc.test',
            path: '/leg_map',
          );
          await LikeService.cacheBox.put(
            LikeSessionIdentity.forRequest(reqMap),
            {
              'timestamp': nowIso,
              'data': {'m': 2},
            },
          );
          final mapRes = await LikeService.fetchResponseFromCache(reqMap);
          expect(mapRes?.data, {'m': 2});

          // Eviction cap > 1000 keys
          LikeService.markKeysInvalidated(
            List.generate(1005, (i) => 'inv_key_$i'),
          );
          expect(LikeService.generationForKey('inv_key_1004'), greaterThan(0));

          final rule = MockRule(
            id: 'r1',
            method: 'GET',
            pathPattern: '/p',
            responseBody: '{}',
          );
          final copied = rule.copyWith(statusCode: 201, delayMs: 5);
          expect(copied.statusCode, 201);
          expect(copied.delayMs, 5);
        } finally {
          await harness.tearDown();
        }
      },
    );

    testWidgets(
      'LikeUtils showToast offline config callback & notifyCacheUse/notifySwrUse fallbacks',
      (tester) async {
        String? offlineToast;
        LikeConstants.apply(
          LikeConstants.current.copyWith(
            toastConfig: LikeToastConfig(cacheUse: (m) => offlineToast = m),
          ),
        );
        await tester.pumpWidget(
          const MaterialApp(home: Scaffold(body: SizedBox.shrink())),
        );
        final ctx = tester.element(find.byType(SizedBox));
        LikeUtils.showToast(
          message: 'You are offline',
          type: LikeToastStyle.info,
          context: ctx,
        );
        expect(offlineToast, 'You are offline');

        LikeConstants.apply(
          LikeConstants.current.copyWith(toastConfig: const LikeToastConfig()),
        );
        LikeUtils.notifyCacheUse(ctx);
        LikeUtils.notifySwrUse(ctx);
        await tester.pump();

        // LikeConnectivityManager forceCheck, checkAfterApiFailure cooldown, dispose + reset
        final cm = LikeConnectivityManager();
        cm.debugConfigure(
          interfaceCheck: () async => [ConnectivityResult.wifi],
          internetCheck: (_, _) async => true,
          serverCheck: (_, _, _) async => true,
        );
        await cm.forceCheck();
        cm.checkAfterApiFailure('https://cm-cov.test/a', force: false);
        cm.checkAfterApiFailure('https://cm-cov.test/a', force: false);
        cm.dispose();
        await cm.reset();
      },
    );
  });
}
