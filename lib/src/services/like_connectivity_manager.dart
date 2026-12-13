import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:like/src/core/like_constants.dart';
import 'package:like/src/models/like_connectivity_check_result.dart';
import 'package:like/src/models/like_connectivity_transition.dart';
import 'package:like/src/services/internal/like_io_stub.dart'
    if (dart.library.io) 'dart:io';

part 'like_connectivity_probes.dart';

/// Platform-neutral connectivity interface classification.
enum ConnectivityResult { wifi, mobile, ethernet, vpn, bluetooth, other, none }

/// Injectable connectivity interface check used by tests and embedders.
typedef LikeInterfaceCheck = Future<List<ConnectivityResult>> Function();

/// Injectable internet reachability check.
typedef LikeInternetCheck =
    Future<bool> Function(String host, Duration timeout);

/// Injectable origin reachability check.
typedef LikeServerCheck =
    Future<bool?> Function(String host, int port, Duration timeout);

/// Service that monitors interface, internet, and origin-aware server reachability.
class LikeConnectivityManager {
  static final LikeConnectivityManager _instance =
      LikeConnectivityManager._internal();

  factory LikeConnectivityManager() => _instance;

  LikeConnectivityManager._internal();

  StreamController<bool> _connectionChangeController =
      StreamController<bool>.broadcast();
  StreamController<LikeConnectivityTransition> _originTransitionController =
      StreamController<LikeConnectivityTransition>.broadcast();
  final ValueNotifier<bool> _isInternetConnectedNotifier = ValueNotifier(true);
  final ValueNotifier<bool> _isServerAvailableNotifier = ValueNotifier(true);

  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  Timer? _debounceTimer;
  bool _isInitialized = false;
  List<ConnectivityResult>? _lastResults;
  String? _serverUrl;
  String? _primaryOrigin;

  Future<_InterfaceResult>? _interfaceFlight;
  final Map<String, Future<bool?>> _serverFlights = {};
  final Map<String, DateTime> _lastAutomaticChecks = {};
  final Map<String, int> _originEpochs = {};
  final Map<String, bool?> _originAvailability = {};

  LikeInterfaceCheck? _interfaceCheckOverride;
  LikeInternetCheck? _internetCheckOverride;
  LikeServerCheck? _serverCheckOverride;
  DateTime Function() _clock = DateTime.now;
  bool? _isWebOverride;

  /// Whether the device has a usable interface and internet reachability.
  bool get isInternetConnected => _isInternetConnectedNotifier.value;

  /// Legacy primary-origin server status.
  bool get isServerAvailable => _isServerAvailableNotifier.value;

  ValueListenable<bool> get isInternetConnectedListenable =>
      _isInternetConnectedNotifier;
  ValueListenable<bool> get isServerAvailableListenable =>
      _isServerAvailableNotifier;

  /// Legacy combined status for the configured primary origin.
  bool get hasConnection => isInternetConnected && isServerAvailable;

  /// Alias for [hasConnection].
  bool get isOnline => hasConnection;

  /// Emits legacy primary-origin combined status changes.
  Stream<bool> get connectionChange => _connectionChangeController.stream;

  /// Alias for [connectionChange].
  Stream<bool> get statusStream => connectionChange;

  /// Emits meaningful reachability transitions independently for each origin.
  ///
  /// Repeated observations of the same value are suppressed. A restoration is
  /// represented only by an event whose previous value is `false` and whose
  /// new value is `true`.
  Stream<LikeConnectivityTransition> get originTransitions =>
      _originTransitionController.stream;

  /// Convenience stream containing exact unavailable-to-available transitions.
  Stream<LikeConnectivityTransition> get originRestorations =>
      originTransitions.where((event) => event.isRestoration);

  /// Returns a canonical `scheme://host:effectivePort` origin.
  static String? canonicalOrigin(String? serverUrl) {
    if (serverUrl == null || serverUrl.trim().isEmpty) return null;
    final uri = Uri.tryParse(serverUrl.trim());
    if (uri == null || uri.scheme.isEmpty || uri.host.isEmpty) return null;
    final scheme = uri.scheme.toLowerCase();
    final host = uri.host.toLowerCase();
    final port = uri.hasPort ? uri.port : (scheme == 'https' ? 443 : 80);
    return '$scheme://$host:$port';
  }

  /// Initializes monitoring and performs an initial check.
  ///
  /// Repeated calls safely update the primary origin without adding duplicate
  /// subscriptions.
  Future<void> init({String? serverUrl}) async {
    if (_connectionChangeController.isClosed) {
      _connectionChangeController = StreamController<bool>.broadcast();
    }
    if (_originTransitionController.isClosed) {
      _originTransitionController =
          StreamController<LikeConnectivityTransition>.broadcast();
    }
    if (serverUrl != null) {
      _serverUrl = serverUrl;
      _primaryOrigin = canonicalOrigin(serverUrl);
    }
    if (!_isInitialized) {
      _isInitialized = true;
      _connectivitySubscription = const Stream<List<ConnectivityResult>>.empty()
          .listen(_onConnectivityChanged);
    }
    await checkConnectivity(serverUrl: _serverUrl, force: true);
  }

  /// Checks interface/internet state and optionally an origin's reachability.
  Future<LikeConnectivityCheckResult> checkConnectivity({
    String? serverUrl,
    bool force = false,
  }) {
    // Manual calls intentionally bypass the automatic-failure cooldown. The
    // force flag remains part of the public API for backward compatibility;
    // equivalent in-flight work is always joined, including forced calls.
    return _checkConnectivity(
      serverUrl: serverUrl ?? _serverUrl,
      reason: LikeConnectivityCheckReason.manual,
      forceNewFlight: force,
    );
  }

  /// Checks connectivity and reachability for [serverUrl].
  Future<LikeConnectivityCheckResult> checkServerReachability(
    String serverUrl, {
    bool force = false,
  }) {
    return _checkConnectivity(
      serverUrl: serverUrl,
      reason: LikeConnectivityCheckReason.manualServer,
      forceNewFlight: force,
    );
  }

  /// Backward-compatible forced check wrapper.
  Future<void> forceCheck() async {
    await checkConnectivity(force: true);
  }

  /// Starts a non-blocking check after an eligible API failure.
  void checkAfterApiFailure(String serverUrl, {bool force = false}) {
    if (!LikeConstants.automaticConnectivityChecksEnabled) return;
    final origin = canonicalOrigin(serverUrl);
    if (origin == null) return;
    final now = _clock();
    final last = _lastAutomaticChecks[origin];
    if (!force &&
        last != null &&
        now.difference(last) < LikeConstants.automaticFailureCheckCooldown) {
      return;
    }
    _lastAutomaticChecks[origin] = now;
    unawaited(
      _runBackgroundCheck(
        serverUrl: serverUrl,
        reason: LikeConnectivityCheckReason.apiFailure,
        forceNewFlight: force,
      ),
    );
  }

  bool get _isWeb => _isWebOverride ?? kIsWeb;

  /// Records an actual HTTP response as newer success evidence for its origin.
  void markServerAvailable({String? serverUrl}) {
    final origin = canonicalOrigin(serverUrl ?? _serverUrl);
    if (origin == null) return;
    _originEpochs[origin] = (_originEpochs[origin] ?? 0) + 1;
    _applyOriginState(origin, true);
  }

  /// Legacy explicit mutation, scoped to [serverUrl] or the primary origin.
  void markServerUnavailable({String? serverUrl}) {
    final origin = canonicalOrigin(serverUrl ?? _serverUrl);
    if (origin == null) return;
    _originEpochs[origin] = (_originEpochs[origin] ?? 0) + 1;
    _applyOriginState(origin, false);
  }

  /// Returns the last known reachability for [serverUrl].
  bool? serverAvailabilityFor(String serverUrl) =>
      _originAvailability[canonicalOrigin(serverUrl)];

  /// Returns whether network evidence permits contacting [serverUrl].
  ///
  /// Unknown origin reachability is allowed by default, which preserves web's
  /// browser-safe unknown-server semantics. Set [allowUnknown] to `false` when
  /// a caller requires explicit positive origin evidence.
  bool isOriginAvailable(String serverUrl, {bool allowUnknown = true}) {
    if (!isInternetConnected) return false;
    final availability = serverAvailabilityFor(serverUrl);
    return availability ?? allowUnknown;
  }

  /// Manual override retained for existing tests and diagnostics.
  void debugSetStatus({bool? internet, bool? server}) {
    if (internet != null) _isInternetConnectedNotifier.value = internet;
    if (server != null) _isServerAvailableNotifier.value = server;
  }

  /// Installs deterministic platform and probe seams for tests.
  @visibleForTesting
  void debugConfigure({
    LikeInterfaceCheck? interfaceCheck,
    LikeInternetCheck? internetCheck,
    LikeServerCheck? serverCheck,
    DateTime Function()? clock,
    bool? isWeb,
  }) {
    _interfaceCheckOverride = interfaceCheck;
    _internetCheckOverride = internetCheck;
    _serverCheckOverride = serverCheck;
    if (clock != null) _clock = clock;
    _isWebOverride = isWeb;
  }

  /// Resets subscriptions, flights, state, and test seams without closing the
  /// singleton permanently.
  @visibleForTesting
  Future<void> reset() async {
    _debounceTimer?.cancel();
    await _connectivitySubscription?.cancel();
    _connectivitySubscription = null;
    _isInitialized = false;
    _lastResults = null;
    _serverUrl = null;
    _primaryOrigin = null;
    _interfaceFlight = null;
    _serverFlights.clear();
    _lastAutomaticChecks.clear();
    _originEpochs.clear();
    _originAvailability.clear();
    _interfaceCheckOverride = null;
    _internetCheckOverride = null;
    _serverCheckOverride = null;
    _clock = DateTime.now;
    _isWebOverride = null;
    _isInternetConnectedNotifier.value = true;
    _isServerAvailableNotifier.value = true;
    if (_connectionChangeController.isClosed) {
      _connectionChangeController = StreamController<bool>.broadcast();
    }
    if (_originTransitionController.isClosed) {
      _originTransitionController =
          StreamController<LikeConnectivityTransition>.broadcast();
    }
  }

  /// Stops monitoring. A later [init] remains safe.
  void dispose() {
    _debounceTimer?.cancel();
    unawaited(_connectivitySubscription?.cancel());
    _connectivitySubscription = null;
    _isInitialized = false;
    if (!_connectionChangeController.isClosed) {
      unawaited(_connectionChangeController.close());
    }
    if (!_originTransitionController.isClosed) {
      unawaited(_originTransitionController.close());
    }
  }
}
