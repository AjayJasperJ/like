import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/testing.dart';

import 'support/test_fixtures.dart';

class _TestChangeNotifier extends ChangeNotifier with LikeChangeNotifier {}

class _TestStateMixin extends ChangeNotifier with LikeStateMixin {}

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

        await vm.fetchResponseResultByKey<String>(
          key: 'profile',
          action: (_, _) async => LikeApiResult<String>.success(
            'stale',
            isFromStaleWhileRevalidate: true,
            revalidation: reval.future,
          ),
        );
        expect(vm.getResponseByKey<String>('profile').data, 'stale');
        expect(
          vm.getResponseByKey<String>('profile').isStaleWhileRevalidate,
          isTrue,
        );

        reval.complete(LikeApiResult<String>.success('fresh'));
        await Future<void>.delayed(Duration.zero);
        expect(vm.getResponseByKey<String>('profile').data, 'fresh');
        expect(vm.getResponseByKey<String>('profile').isSuccess, isTrue);
      },
    );

    test(
      '[TC-NET-0091] LikeChangeNotifier.dispose clears keyed responses and paginated responses',
      () {
        final vm = _TestChangeNotifier();
        vm.setResponseByKey<int>('k', LikeStateResponse<int>.success(1));
        vm.setPaginatedResponseByKey<int>(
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

    test(
      '[TC-NET-0094] LikeStateMixin.loadOrFetch throws LikeError when data is null',
      () {
        final mixin = _TestStateMixin();
        addTearDown(mixin.dispose);

        expect(
          () => mixin.loadOrFetch<String>(
            LikeStateResponse<String>.error(
              LikeError(message: 'boom_msg', type: LikeApiErrorType.server),
            ),
            () async => LikeStateResponse<String>.error(
              LikeError(message: 'boom_msg', type: LikeApiErrorType.server),
            ),
          ),
          throwsA(
            isA<LikeError>().having((e) => e.message, 'message', 'boom_msg'),
          ),
        );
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
