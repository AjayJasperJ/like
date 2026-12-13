part of 'like_connectivity_manager.dart';

class _InterfaceResult {
  final bool hasNetworkInterface;
  final bool internetReachable;

  const _InterfaceResult(this.hasNetworkInterface, this.internetReachable);
}

extension _LikeConnectivityProbes on LikeConnectivityManager {
  void _onConnectivityChanged(List<ConnectivityResult> results) {
    if (listEquals(results, _lastResults)) return;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(
      Duration(milliseconds: LikeConstants.connDebounceMs),
      () => unawaited(
        _runBackgroundCheck(
          serverUrl: _serverUrl,
          reason: LikeConnectivityCheckReason.connectivityChange,
          knownResults: results,
        ),
      ),
    );
  }

  Future<void> _runBackgroundCheck({
    required String? serverUrl,
    required LikeConnectivityCheckReason reason,
    List<ConnectivityResult>? knownResults,
    bool forceNewFlight = false,
  }) async {
    try {
      await _checkConnectivity(
        serverUrl: serverUrl,
        reason: reason,
        knownResults: knownResults,
        forceNewFlight: forceNewFlight,
      );
    } catch (_) {
      // Background diagnostics must never surface an unhandled asynchronous
      // error or interfere with delivery of the original request failure.
    }
  }

  Future<LikeConnectivityCheckResult> _checkConnectivity({
    required String? serverUrl,
    required LikeConnectivityCheckReason reason,
    List<ConnectivityResult>? knownResults,
    bool forceNewFlight = false,
  }) async {
    final origin = LikeConnectivityManager.canonicalOrigin(serverUrl);
    final epochAtStart = origin == null ? 0 : (_originEpochs[origin] ?? 0);

    final bool requiresNewFlight = forceNewFlight || knownResults != null;

    final interface = await _interfaceAndInternet(
      knownResults: knownResults,
      forceNewFlight: requiresNewFlight,
    );

    bool? serverAvailable;
    if (!interface.hasNetworkInterface) {
      serverAvailable = origin == null ? null : false;
    } else if (origin != null) {
      serverAvailable = await _serverReachability(
        origin,
        forceNewFlight: requiresNewFlight,
      );
    }

    final timestamp = _clock();
    _applyInternetState(interface.internetReachable);
    if (origin != null && (_originEpochs[origin] ?? 0) == epochAtStart) {
      _applyOriginState(origin, serverAvailable);
    }

    return LikeConnectivityCheckResult(
      reason: reason,
      hasNetworkInterface: interface.hasNetworkInterface,
      isInternetReachable: interface.internetReachable,
      isServerAvailable: serverAvailable,
      origin: origin,
      timestamp: timestamp,
    );
  }

  Future<_InterfaceResult> _interfaceAndInternet({
    List<ConnectivityResult>? knownResults,
    bool forceNewFlight = false,
  }) {
    final active = _interfaceFlight;
    if (active != null && !forceNewFlight) return active;
    final future = _runInterfaceAndInternet(knownResults);
    _interfaceFlight = future;
    future.then<void>(
      (_) {
        if (identical(_interfaceFlight, future)) _interfaceFlight = null;
      },
      onError: (Object _, StackTrace _) {
        if (identical(_interfaceFlight, future)) _interfaceFlight = null;
      },
    );
    return future;
  }

  Future<_InterfaceResult> _runInterfaceAndInternet(
    List<ConnectivityResult>? knownResults,
  ) async {
    final results =
        knownResults ??
        await (_interfaceCheckOverride?.call() ??
            _probePlatformInterfaces());
    _lastResults = results;
    final hasInterface = results.any((r) => r != ConnectivityResult.none);
    if (!hasInterface) return const _InterfaceResult(false, false);
    if (_isWeb) {
      return const _InterfaceResult(true, true);
    }
    final reachable =
        await (_internetCheckOverride?.call(
              LikeConstants.connCheckHost,
              Duration(seconds: LikeConstants.connTimeout),
            ) ??
            _lookupHost(
              LikeConstants.connCheckHost,
              Duration(seconds: LikeConstants.connTimeout),
            ));
    return _InterfaceResult(true, reachable);
  }

  Future<bool?> _serverReachability(
    String origin, {
    bool forceNewFlight = false,
  }) {
    final active = _serverFlights[origin];
    if (active != null && !forceNewFlight) return active;
    final future = _runServerReachability(origin);
    _serverFlights[origin] = future;
    future.then<void>(
      (_) {
        if (identical(_serverFlights[origin], future)) {
          _serverFlights.remove(origin);
        }
      },
      onError: (Object _, StackTrace _) {
        if (identical(_serverFlights[origin], future)) {
          _serverFlights.remove(origin);
        }
      },
    );
    return future;
  }

  Future<bool?> _runServerReachability(String origin) async {
    if (_isWeb) return null;
    final uri = Uri.parse(origin);
    if (_serverCheckOverride != null) {
      return _serverCheckOverride!(
        uri.host,
        uri.port,
        Duration(seconds: LikeConstants.connTimeout),
      );
    }

    if (uri.scheme == 'http' || uri.scheme == 'https') {
      try {
        final client = HttpClient()
          ..connectionTimeout = Duration(seconds: LikeConstants.connTimeout);
        final request = await client.openUrl('HEAD', uri);
        request.followRedirects = false;
        final response = await request.close();
        client.close(force: true);
        return response.statusCode < 500 || response.statusCode == 503;
      } catch (_) {
        return _connectSocket(
          uri.host,
          uri.port,
          Duration(seconds: LikeConstants.connTimeout),
        );
      }
    }

    return _connectSocket(
      uri.host,
      uri.port,
      Duration(seconds: LikeConstants.connTimeout),
    );
  }

  static Future<bool> _lookupHost(String host, Duration timeout) async {
    if (host.isEmpty) return false;
    try {
      final result = await InternetAddress.lookup(host).timeout(timeout);
      return result.isNotEmpty && result.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  static Future<bool?> _connectSocket(
    String host,
    int port,
    Duration timeout,
  ) async {
    try {
      final socket = await Socket.connect(host, port, timeout: timeout);
      socket.destroy();
      return true;
    } catch (_) {
      return false;
    }
  }

  void _applyInternetState(bool available) {
    final previous = hasConnection;
    _isInternetConnectedNotifier.value = available;
    _emitIfChanged(previous);
  }

  void _applyOriginState(String origin, bool? available) {
    final previousAvailability = _originAvailability[origin];
    _originAvailability[origin] = available;
    if (previousAvailability != available &&
        !_originTransitionController.isClosed) {
      _originTransitionController.add(
        LikeConnectivityTransition(
          origin: origin,
          previousAvailability: previousAvailability,
          availability: available,
          timestamp: _clock(),
        ),
      );
    }
    if (origin != _primaryOrigin || available == null) return;
    final previous = hasConnection;
    _isServerAvailableNotifier.value = available;
    _emitIfChanged(previous);
  }

  void _emitIfChanged(bool previous) {
    if (previous != hasConnection && !_connectionChangeController.isClosed) {
      _connectionChangeController.add(hasConnection);
    }
  }

  Future<List<ConnectivityResult>> _probePlatformInterfaces() async {
    return [ConnectivityResult.other];
  }
}
