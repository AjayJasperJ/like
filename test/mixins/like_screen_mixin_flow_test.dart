import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart';
import 'package:like/src/services/like_connectivity_manager.dart';

import '../support/hive_test_harness.dart';

class _DelayedFeedAdapter implements HttpClientAdapter {
  int serverHits = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    serverHits++;
    final hit = serverHits;
    var cancelled = false;
    cancelFuture?.then((_) => cancelled = true);
    await Future<void>.delayed(const Duration(milliseconds: 40));
    if (cancelled) {
      throw DioException.requestCancelled(
        requestOptions: options,
        reason: 'Cancelled in flight',
      );
    }
    return ResponseBody.fromString(
      jsonEncode(<String, dynamic>{'hit': hit}),
      200,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _CallRecord {
  final String phase;
  final String hook;
  final bool success;
  final LikeApiErrorType? errorType;
  final String? errorMessage;

  _CallRecord({
    required this.phase,
    required this.hook,
    required this.success,
    this.errorType,
    this.errorMessage,
  });

  @override
  String toString() =>
      '[$phase] hook=$hook success=$success errorType=$errorType msg=$errorMessage';
}

class _FullHooksScreen extends StatefulWidget {
  final LikeClient client;
  final String Function() currentPhase;
  final List<_CallRecord> records;

  const _FullHooksScreen({
    required this.client,
    required this.currentPhase,
    required this.records,
  });

  @override
  State<_FullHooksScreen> createState() => _FullHooksScreenState();
}

class _FullHooksScreenState extends State<_FullHooksScreen>
    with LikeScreenMixin<_FullHooksScreen> {
  Future<void> _callApi(String hook) async {
    final res = await widget.client.get(
      '/feed',
      ars: const LikeARS(deduplicate: true, disableCache: true),
    );
    widget.records.add(
      _CallRecord(
        phase: widget.currentPhase(),
        hook: hook,
        success: res.isSuccess,
        errorType: res.error?.type,
        errorMessage: res.error?.message,
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    unawaited(_callApi('initState'));
  }

  @override
  void onVisibilityChanged(bool visible) {
    if (visible) {
      unawaited(_callApi('onVisibilityChanged(true)'));
    }
  }

  @override
  void onConnectivityChanged(bool isOnline) {
    if (isOnline) {
      unawaited(_callApi('onConnectivityChanged(true)'));
    }
  }

  @override
  void onOnline() {
    unawaited(_callApi('onOnline'));
  }

  @override
  Future<void> onConnectivityRestored(
    LikeConnectivityTransition transition,
  ) async {
    await _callApi('onConnectivityRestored');
  }

  @override
  Future<void> onRecover() async {
    await _callApi('onRecover');
  }

  @override
  FutureOr<void> onVisibleRestored(bool restored) async {
    if (restored) {
      await _callApi('onVisibleRestored');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: onlineListenable,
      builder: (_, online, _) => Text('online:$online'),
    );
  }
}

void main() {
  final harness = HiveTestHarness();

  tearDown(() async {
    await harness.tearDown();
  });

  testWidgets(
    'LikeScreenMixin full lifecycle: launch -> visibility -> network flickers (same API in all overrides)',
    (tester) async {
      const baseUrl = 'https://screen-mixin-flow.test';
      await tester.runAsync(
        () => harness.setUp(
          config: LikeConfig(
            projectName: 'screen_mixin_flow_test',
            baseUrl: baseUrl,
            enableLogging: false,
            silentConsole: true,
            offlineSyncEnabled: false,
          ),
        ),
      );

      var online = true;
      LikeConnectivityManager().debugConfigure(
        interfaceCheck: () async => online
            ? <ConnectivityResult>[ConnectivityResult.wifi]
            : <ConnectivityResult>[ConnectivityResult.none],
        internetCheck: (_, _) async => online,
        serverCheck: (_, _, _) async => online,
      );
      await tester.runAsync(
        () => LikeConnectivityManager().checkServerReachability(
          baseUrl,
          force: true,
        ),
      );

      final client = LikeClient(baseUrl: baseUrl);
      final adapter = _DelayedFeedAdapter();
      client.dio.httpClientAdapter = adapter;
      addTearDown(client.dispose);

      var phase = '1_launch';
      final records = <_CallRecord>[];
      final navKey = GlobalKey<NavigatorState>();

      // Phase 1: Screen launch
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navKey,
          navigatorObservers: <NavigatorObserver>[likeRouteObserver],
          home: Scaffold(
            body: _FullHooksScreen(
              client: client,
              currentPhase: () => phase,
              records: records,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      // Phase 2: Screen goes offscreen (push route 2) then returns to visibility (pop)
      phase = '2_visibility_return';
      navKey.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('r2')),
        ),
      );
      await tester.pumpAndSettle();
      navKey.currentState!.pop();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 100));

      // Phase 3: Network flickers while screen IS visible:
      // online -> offline -> online -> offline -> online
      phase = '3_flicker_visible';
      online = false;
      await tester.runAsync(
        () => LikeConnectivityManager().checkServerReachability(
          baseUrl,
          force: true,
        ),
      );
      await tester.pump();

      online = true;
      await tester.runAsync(
        () => LikeConnectivityManager().checkServerReachability(
          baseUrl,
          force: true,
        ),
      );
      await tester.pump();

      // Immediate 2nd flicker while first recovery is still in flight
      online = false;
      await tester.runAsync(
        () => LikeConnectivityManager().checkServerReachability(
          baseUrl,
          force: true,
        ),
      );
      await tester.pump();

      online = true;
      await tester.runAsync(
        () => LikeConnectivityManager().checkServerReachability(
          baseUrl,
          force: true,
        ),
      );
      await tester.pump(const Duration(milliseconds: 150));

      // Phase 4: Network flicker while screen is HIDDEN, then return to visibility
      phase = '4_flicker_hidden_then_return';
      navKey.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('r3')),
        ),
      );
      await tester.pumpAndSettle();

      online = false;
      await tester.runAsync(
        () => LikeConnectivityManager().checkServerReachability(
          baseUrl,
          force: true,
        ),
      );
      await tester.pump();

      online = true;
      await tester.runAsync(
        () => LikeConnectivityManager().checkServerReachability(
          baseUrl,
          force: true,
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      // Return to screen -> triggers deferred recovery
      navKey.currentState!.pop();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 150));

      // Print full trace
      // ignore: avoid_print
      print('=== ADAPTER HITS: ${adapter.serverHits} ===');
      // ignore: avoid_print
      print('=== TOTAL API CALLS TRIGGERED: ${records.length} ===');
      for (final r in records) {
        // ignore: avoid_print
        print(r);
      }

      // Phase 1: Launch
      final launchCalls = records.where((r) => r.phase == '1_launch').toList();
      expect(launchCalls.length, 1);
      expect(launchCalls.single.hook, 'initState');
      expect(launchCalls.single.success, isTrue);

      // Phase 2: Visibility return
      final visCalls = records
          .where((r) => r.phase == '2_visibility_return')
          .toList();
      expect(visCalls.length, 1);
      expect(visCalls.single.hook, 'onVisibilityChanged(true)');
      expect(visCalls.single.success, isTrue);

      // Phase 3: Network flickers while visible
      final flickerCalls = records
          .where((r) => r.phase == '3_flicker_visible')
          .toList();
      final flickerCancelled = flickerCalls
          .where((r) => r.errorType == LikeApiErrorType.cancelled)
          .length;
      final flickerSucceeded = flickerCalls.where((r) => r.success).length;
      expect(flickerCalls.length, greaterThanOrEqualTo(5));
      expect(flickerCancelled, greaterThan(0));
      expect(flickerSucceeded, greaterThan(0));

      // Phase 4: Flicker while hidden -> return to visibility
      final hiddenReturnCalls = records
          .where((r) => r.phase == '4_flicker_hidden_then_return')
          .toList();
      expect(hiddenReturnCalls.length, 5);
      expect(
        hiddenReturnCalls
            .where((r) => r.errorType == LikeApiErrorType.cancelled)
            .length,
        greaterThanOrEqualTo(2),
      );
    },
    timeout: const Timeout(Duration(seconds: 15)),
  );
}
