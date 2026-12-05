import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:like/src/models/like_connectivity_check_result.dart';
import 'package:like/src/models/like_connectivity_transition.dart';
import 'package:like/src/services/like_connectivity_manager.dart';

typedef LikeScreen = LikeScreenMixin;

/// Global route observer for [LikeScreenMixin].
/// Must be added to `MaterialApp.navigatorObservers`.
final RouteObserver<ModalRoute<void>> likeRouteObserver =
    RouteObserver<ModalRoute<void>>();

/// Public contract exposing only the allowed screen-level controls and
/// connectivity state of [LikeScreenMixin], hiding [RouteAware] and lifecycle
/// internals from external callers.
abstract interface class LikeScreenController {
  /// A [ValueListenable] that emits the latest [isOnline] state whenever
  /// connectivity changes.
  ValueListenable<bool> get onlineListenable;

  /// Whether both internet and the primary server origin are currently reachable.
  bool get isOnline;

  /// Whether the device currently has an active interface and internet reachability.
  bool get isInternetConnected;

  /// Whether the primary configured server origin is currently reachable.
  bool get isServerAvailable;

  /// Whether this widget is currently visible on screen (respecting navigation
  /// routes, [TickerMode], layout size, and [Offstage]).
  bool get isCurrentlyVisible;

  /// Explicit visibility signal for containers such as [IndexedStack] or
  /// [TabBarView] that do not emit [RouteAware] transitions.
  void notifyVisibility(bool visible);

  /// Triggers a connectivity check on [LikeConnectivityManager].
  Future<LikeConnectivityCheckResult> checkConnectivity({bool force = false});

  /// Triggers a server reachability check on [LikeConnectivityManager].
  Future<LikeConnectivityCheckResult> checkServerReachability(
    String serverUrl, {
    bool force = false,
  });
}

/// Unified screen-level [State] mixin combining route/tab visibility tracking
/// with connectivity and origin-reachability callbacks.
///
/// Register [likeRouteObserver] in `MaterialApp.navigatorObservers` for route
/// transitions, and call [notifyVisibility] for tab containers such as
/// [IndexedStack].
///
/// When connectivity is restored while the screen is offscreen, recovery is
/// deferred until the screen becomes visible again (controlled by
/// [deferRecoveryUntilVisible]).
mixin LikeScreenMixin<T extends StatefulWidget> on State<T>
    implements RouteAware, LikeScreenController {
  bool _isVisible = false;
  bool _routeVisible = true;
  bool _manualVisible = true;
  bool _dependenciesReady = false;
  ModalRoute<void>? _subscribedRoute;
  bool _isRecovering = false;
  final ValueNotifier<bool> _onlineNotifier = ValueNotifier<bool>(
    LikeConnectivityManager().isOnline,
  );
  LikeConnectivityTransition? _pendingRestoration;

  StreamSubscription<bool>? _connectionSubscription;
  StreamSubscription<LikeConnectivityTransition>? _transitionSubscription;

  /// A [ValueListenable] that emits the latest [isOnline] state whenever
  /// connectivity changes.
  ///
  /// Use with [ValueListenableBuilder] to rebuild only the
  /// connectivity-dependent subtree without calling `setState` on the screen.
  @override
  ValueListenable<bool> get onlineListenable => _onlineNotifier;

  /// Whether origin restorations that occur while this screen is hidden should
  /// be deferred and executed when the screen becomes visible again.
  bool get deferRecoveryUntilVisible => true;

  /// Whether both internet and the primary server origin are currently reachable.
  @override
  bool get isOnline => LikeConnectivityManager().isOnline;

  /// Whether the device currently has an active interface and internet reachability.
  @override
  bool get isInternetConnected => LikeConnectivityManager().isInternetConnected;

  /// Whether the primary configured server origin is currently reachable.
  @override
  bool get isServerAvailable => LikeConnectivityManager().isServerAvailable;

  /// Whether this widget is currently visible on screen (respecting navigation
  /// routes, [TickerMode], layout size, and [Offstage]).
  @override
  bool get isCurrentlyVisible {
    if (!_isVisible || !mounted) return false;

    // ignore: deprecated_member_use
    if (!TickerMode.of(context)) return false;

    final renderObject = context.findRenderObject();
    if (renderObject == null || !renderObject.attached) return false;
    if (renderObject is RenderBox) {
      if (!renderObject.hasSize || renderObject.size.isEmpty) return false;
    }

    final offstage = context.findAncestorWidgetOfExactType<Offstage>();
    if (offstage != null && offstage.offstage) return false;

    return true;
  }

  /// Called when route or explicit tab visibility changes.
  void onVisibilityChanged(bool visible) {}

  /// Called whenever the combined [isOnline] status changes.
  void onConnectivityChanged(bool isOnline) {}

  /// Called when connectivity transitions from offline to online.
  void onOnline() {}

  /// Called when connectivity transitions from online to offline.
  void onOffline() {}

  /// Called on any origin reachability transition emitted by
  /// [LikeConnectivityManager.originTransitions].
  void onOriginTransition(LikeConnectivityTransition transition) {}

  /// Called when a previously unavailable origin becomes reachable again
  /// (immediately if visible, or upon becoming visible when
  /// [deferRecoveryUntilVisible] is `true`).
  Future<void> onConnectivityRestored(
    LikeConnectivityTransition transition,
  ) async {}

  /// Custom recovery hook (e.g. re-executing screen API calls) invoked on
  /// origin restoration when the screen is visible.
  Future<void> onRecover() async {}

  /// Invoked when connectivity is restored while this screen is visible (or
  /// upon returning to this screen if restored while offscreen).
  ///
  /// Mutually exclusive with [onVisibilityChanged] (`true`): when a pending
  /// restoration runs on screen return, [onVisibleRestored] fires instead of
  /// [onVisibilityChanged].
  FutureOr<void> onVisibleRestored(bool restored) {}

  /// Called when a recovery callback ([onConnectivityRestored], [onRecover],
  /// or [onVisibleRestored]) throws an error during recovery.
  void onRecoveryError(Object error, StackTrace stackTrace) {
    debugPrint('[LikeScreenMixin] Recovery callback error: $error');
  }

  /// Explicit visibility signal for containers such as [IndexedStack] or
  /// [TabBarView] that do not emit [RouteAware] transitions.
  @override
  void notifyVisibility(bool visible) {
    _manualVisible = visible;
    _syncVisibility();
  }

  /// Triggers a connectivity check on [LikeConnectivityManager].
  @override
  Future<LikeConnectivityCheckResult> checkConnectivity({bool force = false}) {
    return LikeConnectivityManager().checkConnectivity(force: force);
  }

  /// Triggers a server reachability check on [LikeConnectivityManager].
  @override
  Future<LikeConnectivityCheckResult> checkServerReachability(
    String serverUrl, {
    bool force = false,
  }) {
    return LikeConnectivityManager().checkServerReachability(
      serverUrl,
      force: force,
    );
  }

  @override
  void initState() {
    super.initState();
    final manager = LikeConnectivityManager();
    _onlineNotifier.value = manager.isOnline;

    _connectionSubscription = manager.connectionChange.listen((online) {
      if (!mounted) return;
      final changed = _onlineNotifier.value != online;
      _onlineNotifier.value = online;
      onConnectivityChanged(online);
      if (changed) {
        if (online) {
          onOnline();
        } else {
          onOffline();
        }
      }
    });

    _transitionSubscription = manager.originTransitions.listen((transition) {
      if (!mounted) return;
      onOriginTransition(transition);
      if (transition.becameUnavailable && !deferRecoveryUntilVisible) {
        _pendingRestoration = null;
      }
      if (transition.isRestoration) {
        if (isCurrentlyVisible) {
          _runRecovery(transition);
        } else if (deferRecoveryUntilVisible) {
          _pendingRestoration = transition;
        }
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null && !identical(route, _subscribedRoute)) {
      if (_subscribedRoute != null) {
        likeRouteObserver.unsubscribe(this);
      }
      _subscribedRoute = route;
      likeRouteObserver.subscribe(this, route);
    }
    if (!_dependenciesReady) {
      _dependenciesReady = true;
      // Sync initial visibility without firing onVisibilityChanged so
      // initState() and onVisibilityChanged() do not duplicate initial API calls.
      // ignore: deprecated_member_use
      _isVisible = _routeVisible && _manualVisible && TickerMode.of(context);
      return;
    }
    _syncVisibility();
  }

  @override
  void dispose() {
    _connectionSubscription?.cancel();
    _transitionSubscription?.cancel();
    likeRouteObserver.unsubscribe(this);
    _subscribedRoute = null;
    _onlineNotifier.dispose();
    super.dispose();
  }

  @override
  void didPush() {
    _routeVisible = true;
    _syncVisibility();
  }

  @override
  void didPopNext() {
    _routeVisible = true;
    _syncVisibility();
  }

  @override
  void didPushNext() {
    _routeVisible = false;
    _syncVisibility();
  }

  @override
  void didPop() {
    _routeVisible = false;
    _syncVisibility();
  }

  void _syncVisibility() {
    if (!mounted || !_dependenciesReady) return;
    // ignore: deprecated_member_use
    final tickerVisible = TickerMode.of(context);
    _updateVisibility(_routeVisible && _manualVisible && tickerVisible);
  }

  void _updateVisibility(bool visible) {
    if (_isVisible == visible) return;
    _isVisible = visible;
    scheduleMicrotask(() {
      if (!mounted) return;
      if (visible && _pendingRestoration != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          final pending = _pendingRestoration;
          if (pending != null && isCurrentlyVisible) {
            _pendingRestoration = null;
            _runRecovery(pending);
          }
        });
        return;
      }
      onVisibilityChanged(visible);
    });
  }

  Future<void> _guardedRecover(FutureOr<void> Function() fn) async {
    try {
      await fn();
    } catch (error, stackTrace) {
      try {
        onRecoveryError(error, stackTrace);
      } catch (handlerError) {
        debugPrint('[LikeScreenMixin] onRecoveryError threw: $handlerError');
      }
    }
  }

  void _runRecovery(LikeConnectivityTransition transition) {
    if (_isRecovering || !mounted) return;
    _isRecovering = true;
    unawaited(
      Future.wait<void>([
        _guardedRecover(() => onConnectivityRestored(transition)),
        _guardedRecover(onRecover),
        _guardedRecover(() => onVisibleRestored(true)),
      ]).whenComplete(() {
        _isRecovering = false;
      }),
    );
  }
}
