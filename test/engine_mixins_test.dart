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
      'LikeScreenMixin visibility, connectivity checks, rebuildOnConnectivityChange & deferRecoveryUntilVisible=false',
      (tester) async {
        final key = GlobalKey<_DefaultScreenState>();
        await tester.pumpWidget(
          MaterialApp(
            navigatorObservers: <NavigatorObserver>[likeRouteObserver],
            home: _DefaultScreen(key: key),
          ),
        );
        final st = key.currentState!;
        expect(st.isOnline, isTrue);
        expect(st.isInternetConnected, isTrue);
        expect(st.isServerAvailable, isTrue);

        st.notifyVisibility(false);
        await tester.pump();
        st.notifyVisibility(true);
        await tester.pump();

        await st.checkConnectivity(force: true);
        await st.checkServerReachability(TestFixtures.baseUrl, force: true);

        LikeConnectivityManager().debugConfigure(
          interfaceCheck: () async => <ConnectivityResult>[
            ConnectivityResult.none,
          ],
          internetCheck: (_, _) async => false,
          serverCheck: (_, _, _) async => false,
        );
        await st.checkServerReachability(TestFixtures.baseUrl, force: true);
        await tester.pump();

        LikeConnectivityManager().debugConfigure(
          interfaceCheck: () async => <ConnectivityResult>[
            ConnectivityResult.wifi,
          ],
          internetCheck: (_, _) async => true,
          serverCheck: (_, _, _) async => true,
        );
        await st.checkServerReachability(TestFixtures.baseUrl, force: true);
        await tester.pump();

        st.didPop();
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  });
}

class _DefaultScreen extends StatefulWidget {
  const _DefaultScreen({super.key});

  @override
  State<_DefaultScreen> createState() => _DefaultScreenState();
}

class _DefaultScreenState extends State<_DefaultScreen>
    with LikeScreenMixin<_DefaultScreen> {
  @override
  bool get rebuildOnConnectivityChange => true;

  @override
  bool get deferRecoveryUntilVisible => false;

  @override
  Widget build(BuildContext context) => const SizedBox(width: 10, height: 10);
}
