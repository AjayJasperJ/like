import 'dart:async';
import 'dart:io';

/// Local loopback HTTP and WebSocket servers for deterministic IO tests.
class LoopbackWebSocketServer {
  LoopbackWebSocketServer._(this._server);

  final HttpServer _server;
  final List<WebSocket> _sockets = <WebSocket>[];
  final List<Uri> requestUris = <Uri>[];
  final List<dynamic> receivedMessages = <dynamic>[];

  int get port => _server.port;
  String get wsUrl => 'ws://127.0.0.1:${_server.port}/ws';

  static Future<LoopbackWebSocketServer> start({
    void Function(WebSocket socket)? onConnect,
  }) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final wrapper = LoopbackWebSocketServer._(server);
    unawaited(
      server.forEach((HttpRequest request) async {
        wrapper.requestUris.add(request.uri);
        if (WebSocketTransformer.isUpgradeRequest(request)) {
          final socket = await WebSocketTransformer.upgrade(request);
          wrapper._sockets.add(socket);
          socket.listen(
            (dynamic data) {
              wrapper.receivedMessages.add(data);
            },
            onDone: () {
              wrapper._sockets.remove(socket);
            },
          );
          onConnect?.call(socket);
        } else {
          request.response.statusCode = HttpStatus.ok;
          await request.response.close();
        }
      }),
    );
    return wrapper;
  }

  void broadcast(String message) {
    for (final socket in List<WebSocket>.from(_sockets)) {
      socket.add(message);
    }
  }

  Future<void> closeAllClients() async {
    for (final socket in List<WebSocket>.from(_sockets)) {
      try {
        await socket.close().timeout(const Duration(milliseconds: 50));
      } catch (_) {}
    }
    _sockets.clear();
  }

  Future<void> dispose() async {
    await closeAllClients();
    await _server.close(force: true);
  }
}
