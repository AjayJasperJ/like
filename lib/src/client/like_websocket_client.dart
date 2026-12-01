import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:like/src/core/like_auth_config.dart';
import 'package:like/src/core/like_constants.dart';
import 'package:like/src/diagnostics/like_redaction.dart';
import 'package:like/src/interceptors/like_auth_interceptor.dart';
import 'package:synchronized/synchronized.dart';
import 'package:like/src/services/internal/like_io_stub.dart'
    if (dart.library.io) 'dart:io';
import 'package:like/src/services/like_pipeline.dart';

class _WsLifecycleObserver with WidgetsBindingObserver {
  _WsLifecycleObserver(this.onState);
  final ValueChanged<AppLifecycleState> onState;
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => onState(state);
}

/// Managed WebSocket client for the LIKE package.
///
/// Features auto-reconnect with exponential backoff and jitter, lifecycle pause/resume,
/// token synchronization, ping-pong heartbeats, and automatic dispatch of incoming
/// events to the [LikePipeline].
class LikeWebSocketClient {
  final String url;
  final FutureOr<String?> Function()? getToken;

  /// Optional supplier for a short-lived one-time WebSocket ticket instead of
  /// placing long-lived bearer tokens in query parameters.
  final FutureOr<String?> Function()? authTicketSupplier;

  /// Optional callback invoked right after the socket connects so callers can
  /// send an in-band auth frame rather than passing credentials in the URL.
  final FutureOr<void> Function(LikeWebSocketClient client, String token)?
  onConnectedAuth;

  /// Whether to append the resolved token to `?token=...` on the WebSocket URL.
  ///
  /// Prefer `useQueryToken: false` with [onConnectedAuth] or [authTicketSupplier]
  /// so bearer credentials do not appear in proxy/server URL logs.
  final bool useQueryToken;

  final LikeAuthConfig? authConfig;
  final Duration reconnectInterval;
  final Duration maxReconnectInterval;
  final int? maxReconnectAttempts;
  final Duration pingInterval;
  final String pingPayload;
  final bool pauseWhenBackgrounded;

  /// Whether outbound [send] calls while disconnected/connecting are buffered
  /// and flushed once connected.
  final bool queueOfflineMessages;

  /// Maximum number of buffered outbound messages when [queueOfflineMessages] is `true`.
  final int maxPendingMessages;

  /// Optional timeout after sending a ping; if no frame arrives within this
  /// duration, the socket is treated as dead and reconnected.
  final Duration? pongTimeout;

  WebSocket? _socket;
  StreamSubscription<dynamic>? _socketSubscription;
  bool _isDisposed = false;
  bool _isPaused = false;
  Timer? _reconnectTimer;
  Timer? _pingTimer;
  Timer? _pongTimer;
  DateTime? _lastFrameAt;
  bool _isConnecting = false;
  int _reconnectAttempts = 0;
  _WsLifecycleObserver? _lifecycleObserver;
  final Random _random = Random();
  final List<dynamic> _pendingMessages = <dynamic>[];

  /// Number of outbound messages currently buffered for send on reconnect.
  int get pendingMessageCount => _pendingMessages.length;

  final Lock _lock = Lock();
  final _connectionController = StreamController<bool>.broadcast();

  /// Connection transitions; subscribers never receive tokens or message data.
  Stream<bool> get connectionChanges => _connectionController.stream;

  final StreamController<dynamic> _messageController =
      StreamController<dynamic>.broadcast();

  LikeWebSocketClient({
    required this.url,
    this.getToken,
    this.authTicketSupplier,
    this.onConnectedAuth,
    this.useQueryToken = true,
    this.authConfig,
    this.reconnectInterval = const Duration(seconds: 5),
    this.maxReconnectInterval = const Duration(seconds: 60),
    this.maxReconnectAttempts,
    this.pingInterval = const Duration(seconds: 30),
    this.pingPayload = '{"type":"ping"}',
    this.pauseWhenBackgrounded = true,
    this.queueOfflineMessages = true,
    this.maxPendingMessages = 50,
    this.pongTimeout,
  }) {
    if (pauseWhenBackgrounded) {
      try {
        _lifecycleObserver = _WsLifecycleObserver(_handleAppLifecycle);
        WidgetsBinding.instance.addObserver(_lifecycleObserver!);
      } catch (_) {
        // WidgetsBinding may be uninitialized in pure Dart VM tests.
      }
    }
  }

  void _handleAppLifecycle(AppLifecycleState state) {
    if (_isDisposed) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      pause();
    } else if (state == AppLifecycleState.resumed && _isPaused) {
      resume();
    }
  }

  /// Pauses automatic reconnects while the app/tab is backgrounded.
  void pause() {
    _isPaused = true;
    _reconnectTimer?.cancel();
  }

  /// Resumes reconnects and connects immediately if not already connected.
  void resume() {
    if (_isDisposed) return;
    _isPaused = false;
    _reconnectAttempts = 0;
    if (!isConnected && !_isConnecting) {
      unawaited(connect());
    }
  }

  /// Stream of decoded JSON/string messages received from the server.
  Stream<dynamic> get messages => _messageController.stream;

  /// Returns true if the WebSocket is currently open.
  bool get isConnected =>
      _socket != null && _socket!.readyState == WebSocket.open;

  /// Connects to the WebSocket server sequentially.
  Future<void> connect() async {
    String? pendingAuthToken;
    WebSocket? connectedSocket;

    await _lock.synchronized(() async {
      if (_isDisposed || _isPaused || _isConnecting || isConnected) return;
      _isConnecting = true;

      try {
        var connectionUrl = url;
        final tokenSupplier =
            authConfig?.getToken ??
            getToken ??
            LikeConstants.current.authConfig?.getToken ??
            LikeAuthInterceptor.getToken;

        String? resolvedToken;
        if (authTicketSupplier != null) {
          final ticket = await authTicketSupplier!();
          if (ticket != null && ticket.isNotEmpty) {
            final uri = Uri.parse(url);
            final params = Map<String, dynamic>.from(uri.queryParameters);
            params['ticket'] = ticket;
            connectionUrl = uri.replace(queryParameters: params).toString();
          }
        } else if (tokenSupplier != null) {
          resolvedToken = await tokenSupplier();
          if (useQueryToken &&
              resolvedToken != null &&
              resolvedToken.isNotEmpty) {
            final uri = Uri.parse(url);
            final params = Map<String, dynamic>.from(uri.queryParameters);
            params['token'] = resolvedToken;
            connectionUrl = uri.replace(queryParameters: params).toString();
          }
        }

        final safeUrl = LikeRedaction.endpoint(connectionUrl);
        debugPrint('[LIKE WebSocket] Connecting to $safeUrl...');
        final socket = await WebSocket.connect(connectionUrl);
        if (_isDisposed || _isPaused) {
          await socket.close();
          _isConnecting = false;
          return;
        }
        _socket = socket;
        connectedSocket = socket;
        _isConnecting = false;
        _reconnectAttempts = 0;

        _onConnected(socket);
        if (onConnectedAuth != null &&
            resolvedToken != null &&
            resolvedToken.isNotEmpty) {
          pendingAuthToken = resolvedToken;
        }
      } catch (_) {
        _isConnecting = false;
        debugPrint('[LIKE WebSocket] Connection failed.');
        _scheduleReconnect();
      }
    });

    // Invoke onConnectedAuth outside _lock so callbacks can safely call send()
    // without deadlocking on the non-reentrant lock (BUG-NET-0002).
    if (pendingAuthToken != null &&
        connectedSocket != null &&
        !_isDisposed &&
        _socket == connectedSocket) {
      try {
        await onConnectedAuth!(this, pendingAuthToken!);
      } catch (e) {
        debugPrint('[LIKE WebSocket] onConnectedAuth failed: $e');
      }
    }

    if (!_isDisposed && isConnected && _pendingMessages.isNotEmpty) {
      await _flushPendingMessages();
    }
  }

  /// Disconnects from the WebSocket server sequentially.
  Future<void> disconnect() async {
    await _lock.synchronized(() async {
      _pingTimer?.cancel();
      _pongTimer?.cancel();
      _reconnectTimer?.cancel();
      if (_socket != null) {
        debugPrint('[LIKE WebSocket] Closing connection...');
        final socket = _socket!;
        _socket = null;
        await _socketSubscription?.cancel();
        _socketSubscription = null;
        await socket.close();
        if (!_connectionController.isClosed) {
          _connectionController.add(false);
        }
      }
    });
  }

  void _onConnected(WebSocket socket) {
    debugPrint('[LIKE WebSocket] Connected successfully.');
    if (!_isDisposed && !_connectionController.isClosed) {
      _connectionController.add(true);
    }
    _startHeartbeat();

    _socketSubscription?.cancel();
    _socketSubscription = socket.listen(
      (rawData) {
        _handleIncomingMessage(rawData);
      },
      onError: (err) {
        debugPrint('[LIKE WebSocket] Socket error occurred.');
        _handleDisconnect(socket);
      },
      onDone: () {
        debugPrint('[LIKE WebSocket] Socket closed by remote host.');
        _handleDisconnect(socket);
      },
    );
  }

  void _handleIncomingMessage(dynamic rawData) {
    if (_isDisposed || _messageController.isClosed) return;
    _lastFrameAt = DateTime.now();
    _pongTimer?.cancel();

    if (rawData is! String) {
      _messageController.add(rawData);
      return;
    }

    try {
      final decoded = jsonDecode(rawData);
      if (_isDisposed || _messageController.isClosed) return;
      _messageController.add(decoded);

      // Extract endpoint path and data to publish to the LikePipeline
      if (decoded is Map<String, dynamic>) {
        final String? path = decoded['path'] as String?;
        final dynamic data = decoded['data'];

        if (path != null && data != null) {
          // Emit a simulated HTTP response to the LikePipeline
          LikePipeline().emit(
            path,
            Response(
              requestOptions: RequestOptions(path: path),
              data: data,
              statusCode: 200,
            ),
          );
        }
      }
    } catch (e) {
      // If it's not JSON, broadcast raw data
      if (!_isDisposed && !_messageController.isClosed) {
        _messageController.add(rawData);
      }
    }
  }

  void _startHeartbeat() {
    _pingTimer?.cancel();
    _pongTimer?.cancel();
    if (pingInterval <= Duration.zero) return;
    _lastFrameAt = DateTime.now();
    _pingTimer = Timer.periodic(pingInterval, (timer) {
      final activeSocket = _socket;
      if (activeSocket == null || !isConnected) return;
      final sentAt = DateTime.now();
      activeSocket.add(pingPayload);
      final timeout = pongTimeout;
      if (timeout != null &&
          timeout > Duration.zero &&
          !(_pongTimer?.isActive ?? false)) {
        _pongTimer = Timer(timeout, () {
          if (_isDisposed || _socket != activeSocket || !isConnected) return;
          final last = _lastFrameAt;
          if (last == null || last.isBefore(sentAt)) {
            debugPrint('[LIKE WebSocket] Heartbeat timeout; reconnecting...');
            unawaited(activeSocket.close().catchError((Object _) {}));
            _handleDisconnect(activeSocket);
          }
        });
      }
    });
  }

  void _handleDisconnect(WebSocket socket) {
    _lock.synchronized(() async {
      if (_socket == socket) {
        _socket = null;
        _pingTimer?.cancel();
        _pongTimer?.cancel();
        if (!_isDisposed && !_connectionController.isClosed) {
          _connectionController.add(false);
        }
        _scheduleReconnect();
      }
    });
  }

  void _scheduleReconnect() {
    if (_isDisposed || _isPaused) return;
    if (maxReconnectAttempts != null &&
        _reconnectAttempts >= maxReconnectAttempts!) {
      return;
    }
    _reconnectTimer?.cancel();
    final exponent = _reconnectAttempts.clamp(0, 5);
    _reconnectAttempts++;
    final baseMs = reconnectInterval.inMilliseconds * (1 << exponent);
    final cappedMs = min(baseMs, maxReconnectInterval.inMilliseconds);
    final jitterMs = cappedMs > 0
        ? _random.nextInt((cappedMs * 0.2).round() + 1)
        : 0;
    _reconnectTimer = Timer(Duration(milliseconds: cappedMs + jitterMs), () {
      connect();
    });
  }

  void _enqueuePending(dynamic payload) {
    if (!queueOfflineMessages || maxPendingMessages <= 0) {
      debugPrint('[LIKE WebSocket] Cannot send message: client is offline.');
      return;
    }
    if (_pendingMessages.length >= maxPendingMessages) {
      _pendingMessages.removeAt(0);
    }
    _pendingMessages.add(payload);
  }

  Future<void> _flushPendingMessages() async {
    await _lock.synchronized(() async {
      while (_pendingMessages.isNotEmpty && isConnected && !_isDisposed) {
        final next = _pendingMessages.removeAt(0);
        _socket!.add(next);
      }
    });
  }

  /// Sends a message down the socket channel sequentially.
  ///
  /// When [queueOfflineMessages] is `true` and the socket is offline or
  /// currently connecting, the payload is buffered (up to [maxPendingMessages])
  /// without blocking on the connection handshake and flushed on connect.
  Future<void> send(dynamic message) async {
    if (_isDisposed) return;
    final payload = message is String || message is List<int>
        ? message
        : jsonEncode(message);

    // Avoid stalling callers behind an in-flight WebSocket.connect() handshake.
    if (_isConnecting || !isConnected) {
      _enqueuePending(payload);
      return;
    }

    await _lock.synchronized(() async {
      if (_isDisposed) return;
      if (!isConnected) {
        _enqueuePending(payload);
        return;
      }
      _socket!.add(payload);
    });
  }

  /// Disposes of the client and cleans up resources sequentially.
  Future<void> dispose() async {
    await _lock.synchronized(() async {
      _isDisposed = true;
      _pendingMessages.clear();
      if (_lifecycleObserver != null) {
        try {
          WidgetsBinding.instance.removeObserver(_lifecycleObserver!);
        } catch (_) {}
        _lifecycleObserver = null;
      }
      _reconnectTimer?.cancel();
      _pingTimer?.cancel();
      _pongTimer?.cancel();
      await _socketSubscription?.cancel();
      _socketSubscription = null;
      if (_socket != null) {
        final socket = _socket!;
        _socket = null;
        await socket.close();
        if (!_connectionController.isClosed) {
          _connectionController.add(false);
        }
      }
      await _messageController.close();
      await _connectionController.close();
      debugPrint('[LIKE WebSocket] Disposed client.');
    });
  }
}
