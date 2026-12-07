import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/testing.dart';

import 'support/test_fixtures.dart';

class _TestChangeNotifier extends ChangeNotifier with LikeChangeNotifier {}

class _TestScreen extends StatefulWidget {
  final VoidCallback onRecovered;
  final bool throwOnRecover;

  const _TestScreen({required this.onRecovered, this.throwOnRecover = false});

  @override
  State<_TestScreen> createState() => _TestScreenState();
}

class _TestScreenState extends State<_TestScreen>
    with LikeScreenMixin<_TestScreen> {
  @override
  Future<void> onConnectivityRestored(
    LikeConnectivityTransition transition,
  ) async {
    widget.onRecovered();
  }

  @override
  Future<void> onRecover() async {
    if (widget.throwOnRecover) {
      throw StateError('recover_boom');
    }
  }

  @override
  void onRecoveryError(Object error, StackTrace stackTrace) {
    super.onRecoveryError(error, stackTrace);
    if (widget.throwOnRecover) {
      throw StateError('error_handler_boom');
    }
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

void main() {
  setUp(() async {
    await resetAllLikeGlobals(closeBoxes: true);
    LikeConnectivityManager().debugConfigure(
      interfaceCheck: () async => <ConnectivityResult>[ConnectivityResult.wifi],
      internetCheck: (_, _) async => true,
      serverCheck: (_, _, _) async => true,
    );
  });

  tearDown(() async {
    await resetAllLikeGlobals(closeBoxes: true);
  });

  group('Mixins (MOD-NET-0045..0047)', () {
    test(
      '[TC-NET-0090] LikeChangeNotifier getResponseByKey & fetchResponseResultByKey with SWR revalidation',
      () async {
        final vm = _TestChangeNotifier();
        addTearDown(vm.dispose);

        final reval = Completer<LikeApiResult<String>>();

        await vm.load<String>(
          key: 'profile',
          action: (_, _) async => LikeApiResult<String>.success(
            'stale',
            isFromStaleWhileRevalidate: true,
            revalidation: reval.future,
          ),
        );
        expect(vm.stateOf<String>('profile').data, 'stale');
        expect(
          vm.stateOf<String>('profile').isStaleWhileRevalidate,
          isTrue,
        );

        reval.complete(LikeApiResult<String>.success('fresh'));
        await Future<void>.delayed(Duration.zero);
        expect(vm.stateOf<String>('profile').data, 'fresh');
        expect(vm.stateOf<String>('profile').isSuccess, isTrue);
      },
    );

    test(
      '[TC-NET-0091] LikeChangeNotifier.dispose clears keyed responses and paginated responses',
      () {
        final vm = _TestChangeNotifier();
        vm.putState<int>('k', LikeStateResponse<int>.success(1));
        vm.putPaged<int>(
          'p',
          LikePaginatedResponse<int>.idle(),
        );
        expect(vm.keyedResponses.containsKey('k'), isTrue);
        expect(vm.keyedPaginatedResponses.containsKey('p'), isTrue);

        vm.dispose();
        expect(vm.keyedResponses, isEmpty);
        expect(vm.keyedPaginatedResponses, isEmpty);
      },
    );

    testWidgets(
      '[TC-NET-0092] LikeScreenMixin defers recovery until route is visible',
      (tester) async {
        var recovered = 0;

        await tester.pumpWidget(
          MaterialApp(
            navigatorObservers: <NavigatorObserver>[likeRouteObserver],
            home: _TestScreen(onRecovered: () => recovered++),
          ),
        );

        final navigator = tester.state<NavigatorState>(find.byType(Navigator));
        unawaited(
          navigator.push<void>(
            MaterialPageRoute<void>(builder: (_) => const SizedBox.shrink()),
          ),
        );
        await tester.pumpAndSettle();

        // Simulate connectivity drop -> restoration while screen is covered.
        LikeConnectivityManager().debugConfigure(
          interfaceCheck: () async => <ConnectivityResult>[
            ConnectivityResult.none,
          ],
          internetCheck: (_, _) async => false,
          serverCheck: (_, _, _) async => false,
        );
        await LikeConnectivityManager().checkServerReachability(
          TestFixtures.baseUrl,
          force: true,
        );

        LikeConnectivityManager().debugConfigure(
          interfaceCheck: () async => <ConnectivityResult>[
            ConnectivityResult.wifi,
          ],
          internetCheck: (_, _) async => true,
          serverCheck: (_, _, _) async => true,
        );
        await LikeConnectivityManager().checkServerReachability(
          TestFixtures.baseUrl,
          force: true,
        );
        expect(recovered, 0);

        navigator.pop();
        await tester.pumpAndSettle();
        expect(recovered, 1);
      },
    );

    testWidgets(
      '[TC-NET-0093] LikeScreenMixin resets _isRecovering when onRecover throws',
      (tester) async {
        var recovered = 0;

        await tester.pumpWidget(
          MaterialApp(
            navigatorObservers: <NavigatorObserver>[likeRouteObserver],
            home: _TestScreen(
              throwOnRecover: true,
              onRecovered: () => recovered++,
            ),
          ),
        );

        LikeConnectivityManager().debugConfigure(
          interfaceCheck: () async => <ConnectivityResult>[
            ConnectivityResult.none,
          ],
          internetCheck: (_, _) async => false,
          serverCheck: (_, _, _) async => false,
        );
        await LikeConnectivityManager().checkServerReachability(
          TestFixtures.baseUrl,
          force: true,
        );

        LikeConnectivityManager().debugConfigure(
          interfaceCheck: () async => <ConnectivityResult>[
            ConnectivityResult.wifi,
          ],
          internetCheck: (_, _) async => true,
          serverCheck: (_, _, _) async => true,
        );
        await LikeConnectivityManager().checkServerReachability(
          TestFixtures.baseUrl,
          force: true,
        );
        await tester.pump();
        expect(recovered, 1);

        // Second offline -> online transition must still recover, proving
        // _isRecovering was reset after the onRecover error (BUG-NET-0006).
        LikeConnectivityManager().debugConfigure(
          interfaceCheck: () async => <ConnectivityResult>[
            ConnectivityResult.none,
          ],
          internetCheck: (_, _) async => false,
          serverCheck: (_, _, _) async => false,
        );
        await LikeConnectivityManager().checkServerReachability(
          TestFixtures.baseUrl,
          force: true,
        );

        LikeConnectivityManager().debugConfigure(
          interfaceCheck: () async => <ConnectivityResult>[
            ConnectivityResult.wifi,
          ],
          internetCheck: (_, _) async => true,
          serverCheck: (_, _, _) async => true,
        );
        await LikeConnectivityManager().checkServerReachability(
          TestFixtures.baseUrl,
          force: true,
        );
        await tester.pump();
        expect(recovered, 2);

        // Disposal during/after recovery settles cleanly without throwing.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );

    testWidgets(
      'LikeScreenMixin visibility, connectivity checks, onlineListenable & deferRecoveryUntilVisible=false',
      (tester) async {
        final key = GlobalKey<_DefaultScreenState>();
        await tester.pumpWidget(
          MaterialApp(
            navigatorObservers: <NavigatorObserver>[likeRouteObserver],
            home: _DefaultScreen(key: key),
          ),
        );
        final st = key.currentState!;
        final LikeScreenController controller = st;
        expect(controller.isOnline, isTrue);
        expect(controller.isInternetConnected, isTrue);
        expect(controller.isServerAvailable, isTrue);
        expect(controller.onlineListenable.value, isTrue);
        expect(find.text('online'), findsOneWidget);

        controller.notifyVisibility(false);
        await tester.pump();
        controller.notifyVisibility(true);
        await tester.pump();

        await controller.checkConnectivity(force: true);
        await controller.checkServerReachability(
          TestFixtures.baseUrl,
          force: true,
        );

        LikeConnectivityManager().debugConfigure(
          interfaceCheck: () async => <ConnectivityResult>[
            ConnectivityResult.none,
          ],
          internetCheck: (_, _) async => false,
          serverCheck: (_, _, _) async => false,
        );
        await st.checkServerReachability(TestFixtures.baseUrl, force: true);
        await tester.pump();
        await tester.pump();
        expect(st.onlineListenable.value, isFalse);
        expect(find.text('offline'), findsOneWidget);

        LikeConnectivityManager().debugConfigure(
          interfaceCheck: () async => <ConnectivityResult>[
            ConnectivityResult.wifi,
          ],
          internetCheck: (_, _) async => true,
          serverCheck: (_, _, _) async => true,
        );
        await st.checkServerReachability(TestFixtures.baseUrl, force: true);
        await tester.pump();
        await tester.pump();
        expect(st.onlineListenable.value, isTrue);
        expect(find.text('online'), findsOneWidget);

        st.didPop();
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets(
      'LikeScreenMixin tracks IndexedStack + TickerMode tab switches automatically',
      (tester) async {
        final tab0Events = <bool>[];
        final tab1Events = <bool>[];
        var activeIndex = 0;

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              return MaterialApp(
                home: Scaffold(
                  body: Column(
                    children: [
                      TextButton(
                        onPressed: () => setState(() => activeIndex = 1),
                        child: const Text('go_tab_1'),
                      ),
                      TextButton(
                        onPressed: () => setState(() => activeIndex = 0),
                        child: const Text('go_tab_0'),
                      ),
                      Expanded(
                        child: IndexedStack(
                          index: activeIndex,
                          children: [
                            TickerMode(
                              enabled: activeIndex == 0,
                              child: _TabScreen(onVis: tab0Events.add),
                            ),
                            TickerMode(
                              enabled: activeIndex == 1,
                              child: _TabScreen(onVis: tab1Events.add),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
        await tester.pump();
        // Initial mount does not fire onVisibilityChanged(true) so initState()
        // and onVisibilityChanged() do not trigger duplicate initial API calls.
        expect(tab0Events, isEmpty);
        expect(tab1Events, isEmpty);

        await tester.tap(find.text('go_tab_1'));
        await tester.pump();
        await tester.pump();
        expect(tab0Events, [false]);
        expect(tab1Events, [true]);

        await tester.tap(find.text('go_tab_0'));
        await tester.pump();
        await tester.pump();
        expect(tab0Events, [false, true]);
        expect(tab1Events, [true, false]);
      },
    );

    testWidgets(
      'LikeScreenMixin tracks AppLifecycleState (paused/hidden/resumed), deferred recovery, route push on IndexedStack, and rapid visibility flips',
      (tester) async {
        final tab0Vis = <bool>[];
        final tab1Vis = <bool>[];
        final tab0Lifecycle = <AppLifecycleState>[];
        var tab0Recovers = 0;
        var tab1Recovers = 0;
        var activeIndex = 0;

        final tab0Key = GlobalKey<_DeepScreenState>();
        final tab1Key = GlobalKey<_DeepScreenState>();

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              return MaterialApp(
                navigatorObservers: [likeRouteObserver],
                home: Scaffold(
                  body: Builder(
                    builder: (navCtx) => Column(
                      children: [
                        TextButton(
                          onPressed: () => setState(() => activeIndex = 1),
                          child: const Text('switch_1'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(navCtx).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const Scaffold(body: Text('top')),
                            ),
                          ),
                          child: const Text('push_top'),
                        ),
                        Expanded(
                          child: IndexedStack(
                            index: activeIndex,
                            children: [
                              _DeepScreen(
                                key: tab0Key,
                                onVis: tab0Vis.add,
                                onLifecycle: tab0Lifecycle.add,
                                onRecoverCb: () => tab0Recovers++,
                              ),
                              _DeepScreen(
                                key: tab1Key,
                                onVis: tab1Vis.add,
                                onRecoverCb: () => tab1Recovers++,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        );
        await tester.pump();
        expect(tab0Key.currentState!.isCurrentlyVisible, isTrue);
        expect(tab1Key.currentState!.isCurrentlyVisible, isFalse);

        // 1. Rapid synchronous flip false -> true stays no-op
        tab0Key.currentState!.notifyVisibility(false);
        tab0Key.currentState!.notifyVisibility(true);
        await tester.pump();
        expect(tab0Vis, isEmpty);

        // 2. AppLifecycleState.paused hides active tab 0, leaves inactive tab 1 silent
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        expect(tab0Vis, [false]);
        expect(tab1Vis, isEmpty);
        expect(tab0Lifecycle, [AppLifecycleState.paused]);
        expect(tab0Key.currentState!.isCurrentlyVisible, isFalse);

        // 3. Offline -> Online while paused defers recovery until resumed
        LikeConnectivityManager().debugConfigure(
          interfaceCheck: () async => <ConnectivityResult>[
            ConnectivityResult.none,
          ],
          internetCheck: (_, _) async => false,
          serverCheck: (_, _, _) async => false,
        );
        await LikeConnectivityManager().checkServerReachability(
          TestFixtures.baseUrl,
          force: true,
        );
        LikeConnectivityManager().debugConfigure(
          interfaceCheck: () async => <ConnectivityResult>[
            ConnectivityResult.wifi,
          ],
          internetCheck: (_, _) async => true,
          serverCheck: (_, _, _) async => true,
        );
        await LikeConnectivityManager().checkServerReachability(
          TestFixtures.baseUrl,
          force: true,
        );
        await tester.pump();
        expect(tab0Recovers, 0);
        expect(tab1Recovers, 0);

        // 4. AppLifecycleState.resumed triggers deferred recovery on active tab 0 only
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
        await tester.pump();
        expect(tab0Lifecycle, [
          AppLifecycleState.paused,
          AppLifecycleState.resumed,
        ]);
        expect(tab0Recovers, 1);
        expect(tab1Recovers, 0);
        expect(tab0Key.currentState!.isCurrentlyVisible, isTrue);

        // 5. AppLifecycleState.hidden / detached also hide active tab
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        await tester.pump();
        expect(tab0Key.currentState!.isCurrentlyVisible, isFalse);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
        expect(tab0Key.currentState!.isCurrentlyVisible, isTrue);

        // 6. Pushing a route over IndexedStack hides tab 0; popping restores tab 0 (tab 1 stays silent)
        tab0Vis.clear();
        tab1Vis.clear();
        await tester.tap(find.text('push_top'));
        await tester.pumpAndSettle();
        expect(tab0Vis, [false]);
        expect(tab1Vis, isEmpty);

        Navigator.of(tester.element(find.text('top'))).pop();
        await tester.pumpAndSettle();
        expect(tab0Vis, [false, true]);
        expect(tab1Vis, isEmpty);

        // 7. Switching to tab 1 delivers its deferred recovery
        await tester.tap(find.text('switch_1'));
        await tester.pump();
        await tester.pump();
        expect(tab1Recovers, 1);
        expect(tab1Key.currentState!.isCurrentlyVisible, isTrue);
        expect(tab0Key.currentState!.isCurrentlyVisible, isFalse);
      },
    );

    testWidgets(
      'LikeScreenMixin onVisibility and onAutoReconnect run with expected Zone LikeARS and conditions',
      (tester) async {
        final visArs = <LikeARS?>[];
        final reconnectArs = <LikeARS?>[];
        final key = GlobalKey<_ArsHooksScreenState>();

        await tester.pumpWidget(
          MaterialApp(
            navigatorObservers: [likeRouteObserver],
            home: _ArsHooksScreen(
              key: key,
              onVisArs: visArs.add,
              onReconnectArs: reconnectArs.add,
            ),
          ),
        );
        await tester.pump();
        expect(visArs, isEmpty);
        expect(reconnectArs, isEmpty);

        // Hide -> onVisibility must NOT fire when visible == false
        key.currentState!.notifyVisibility(false);
        await tester.pump();
        expect(visArs, isEmpty);

        // Show (no reconnection) -> onVisibility fires with skip: true, checkAvailability: true
        key.currentState!.notifyVisibility(true);
        await tester.pump();
        expect(visArs.length, 1);
        expect(visArs.single?.skip, isTrue);
        expect(visArs.single?.checkAvailability, isTrue);
        expect(reconnectArs, isEmpty);

        // Reconnect while visible -> onAutoReconnect fires with checkAvailability: true, skip: false
        LikeConnectivityManager().debugConfigure(
          interfaceCheck: () async => <ConnectivityResult>[
            ConnectivityResult.none,
          ],
          internetCheck: (_, _) async => false,
          serverCheck: (_, _, _) async => false,
        );
        await LikeConnectivityManager().checkServerReachability(
          TestFixtures.baseUrl,
          force: true,
        );
        LikeConnectivityManager().debugConfigure(
          interfaceCheck: () async => <ConnectivityResult>[
            ConnectivityResult.wifi,
          ],
          internetCheck: (_, _) async => true,
          serverCheck: (_, _, _) async => true,
        );
        await LikeConnectivityManager().checkServerReachability(
          TestFixtures.baseUrl,
          force: true,
        );
        await tester.pump();
        expect(reconnectArs.length, 1);
        expect(reconnectArs.single?.checkAvailability, isTrue);
        expect(reconnectArs.single?.skip, isFalse);

        // Reconnect while hidden -> deferred until visible, then onAutoReconnect fires
        key.currentState!.notifyVisibility(false);
        await tester.pump();
        LikeConnectivityManager().debugConfigure(
          interfaceCheck: () async => <ConnectivityResult>[
            ConnectivityResult.none,
          ],
          internetCheck: (_, _) async => false,
          serverCheck: (_, _, _) async => false,
        );
        await LikeConnectivityManager().checkServerReachability(
          TestFixtures.baseUrl,
          force: true,
        );
        LikeConnectivityManager().debugConfigure(
          interfaceCheck: () async => <ConnectivityResult>[
            ConnectivityResult.wifi,
          ],
          internetCheck: (_, _) async => true,
          serverCheck: (_, _, _) async => true,
        );
        await LikeConnectivityManager().checkServerReachability(
          TestFixtures.baseUrl,
          force: true,
        );
        await tester.pump();
        expect(reconnectArs.length, 1);

        key.currentState!.notifyVisibility(true);
        await tester.pumpAndSettle();
        expect(reconnectArs.length, 2);
        expect(reconnectArs.last?.checkAvailability, isTrue);
        expect(reconnectArs.last?.skip, isFalse);
      },
    );
  });
}

class _TabScreen extends StatefulWidget {
  final ValueChanged<bool> onVis;
  const _TabScreen({required this.onVis});

  @override
  State<_TabScreen> createState() => _TabScreenState();
}

class _TabScreenState extends State<_TabScreen>
    with LikeScreenMixin<_TabScreen> {
  @override
  void onVisibilityChanged(bool visible) => widget.onVis(visible);

  @override
  Widget build(BuildContext context) => const SizedBox(width: 20, height: 20);
}

class _DefaultScreen extends StatefulWidget {
  const _DefaultScreen({super.key});

  @override
  State<_DefaultScreen> createState() => _DefaultScreenState();
}

class _DefaultScreenState extends State<_DefaultScreen>
    with LikeScreenMixin<_DefaultScreen> {
  @override
  bool get deferRecoveryUntilVisible => false;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: onlineListenable,
      builder: (context, online, _) {
        return Text(online ? 'online' : 'offline');
      },
    );
  }
}

class _DeepScreen extends StatefulWidget {
  final ValueChanged<bool> onVis;
  final ValueChanged<AppLifecycleState>? onLifecycle;
  final VoidCallback onRecoverCb;

  const _DeepScreen({
    super.key,
    required this.onVis,
    this.onLifecycle,
    required this.onRecoverCb,
  });

  @override
  State<_DeepScreen> createState() => _DeepScreenState();
}

class _DeepScreenState extends State<_DeepScreen>
    with LikeScreenMixin<_DeepScreen> {
  @override
  void onVisibilityChanged(bool visible) => widget.onVis(visible);

  @override
  void onAppLifecycleChanged(AppLifecycleState state) =>
      widget.onLifecycle?.call(state);

  @override
  Future<void> onRecover() async => widget.onRecoverCb();

  @override
  Widget build(BuildContext context) => const SizedBox(width: 20, height: 20);
}

class _ArsHooksScreen extends StatefulWidget {
  final ValueChanged<LikeARS?> onVisArs;
  final ValueChanged<LikeARS?> onReconnectArs;

  const _ArsHooksScreen({
    super.key,
    required this.onVisArs,
    required this.onReconnectArs,
  });

  @override
  State<_ArsHooksScreen> createState() => _ArsHooksScreenState();
}

class _ArsHooksScreenState extends State<_ArsHooksScreen>
    with LikeScreenMixin<_ArsHooksScreen> {
  @override
  FutureOr<void> onVisibility(LikeARS ars) {
    expectSync(Zone.current[#likeActiveArs], same(ars));
    widget.onVisArs(ars);
  }

  @override
  FutureOr<void> onAutoReconnect(LikeARS ars) {
    expectSync(Zone.current[#likeActiveArs], same(ars));
    widget.onReconnectArs(ars);
  }

  @override
  Widget build(BuildContext context) => const SizedBox(width: 20, height: 20);
}
