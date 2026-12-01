include n

# Real-Time Chat & WebSocket Guide (`LikeWebSocketClient` + `LikeChangeNotifier`)

`like` provides [`LikeWebSocketClient`](../lib/src/client/like_websocket_client.dart) and built-in socket helpers on [`LikeChangeNotifier`](../lib/src/mixins/like_change_notifier.dart) (`connectSocket`, `sendSocket`, `disconnectSocket`, `isSocketConnected`, `getSocket`) so real-time features follow the same **Service → Repository → Provider → Reactive Widget** architecture as HTTP requests.

> **Platform note:** `LikeWebSocketClient` uses `dart:io` `WebSocket` and supports Android, iOS, macOS, Windows, and Linux. On Web it throws `UnsupportedError`.

---

## Built-in Optimizations

- **Bounded Offline Outbound Queue (`queueOfflineMessages`, `maxPendingMessages`):** Calling `send()` / `sendSocket()` while disconnected or during an in-flight `connect()` buffers payloads immediately (up to `maxPendingMessages`, default `50`, dropping oldest when full) without blocking on the handshake lock, and flushes them in order after `connect()` and `onConnectedAuth` succeed.
- **Dead-Socket Detection (`pongTimeout`):** When `pongTimeout` is set, if no incoming frame arrives within `pongTimeout` after a heartbeat ping, the socket is closed and reconnected automatically with exponential backoff + jitter.
- **Fast Binary & JSON Decoding:** Non-string (`Uint8List`) frames pass straight to `messages` without invoking `jsonDecode`; string frames decode JSON and emit `{path, data}` payloads to `LikePipeline`.
- **Lifecycle Awareness & Cleanup:** Pauses reconnects when backgrounded (`pauseWhenBackgrounded: true`) and cancels all subscriptions/sockets automatically in `LikeChangeNotifier.dispose()`.

---

## Layered Architecture Example

### 1. Model (`ChatMessage`)

```dart
class ChatMessage {
  final String id;
  final String sender;
  final String text;
  final DateTime sentAt;

  const ChatMessage({
    required this.id,
    required this.sender,
    required this.text,
    required this.sentAt,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id']?.toString() ?? '',
      sender: json['sender']?.toString() ?? '',
      text: json['text']?.toString() ?? '',
      sentAt:
          DateTime.tryParse(json['sentAt']?.toString() ?? '') ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'sender': sender,
        'text': text,
        'sentAt': sentAt.toIso8601String(),
      };
}
```

### 2. Service Layer (`ChatApiService`)

```dart
import 'package:dio/dio.dart';
import 'package:like/like.dart';

class ChatApiService {
  final LikeClient _client;
  ChatApiService({LikeClient? client}) : _client = client ?? LikeClient();

  Future<LikeApiResult<Response<dynamic>>> fetchMessagesRaw(
    String roomId, {
    LikeARS ars = const LikeARS(),
  }) {
    return _client.get('/rooms/$roomId/messages', ars: ars);
  }
}
```

### 3. Repository Layer (`ChatRepository`)

```dart
import 'package:like/like.dart';

class ChatRepository {
  final ChatApiService _service;
  ChatRepository({ChatApiService? service})
      : _service = service ?? ChatApiService();

  Future<LikeApiResult<List<ChatMessage>>> getMessages(
    String roomId, {
    LikeARS ars = const LikeARS(),
  }) async {
    final res = await _service.fetchMessagesRaw(roomId, ars: ars);
    if (!res.isSuccess) return LikeApiResult.error(res.error);

    final rawList = res.data?.data as List<dynamic>? ?? const [];
    final messages = rawList
        .map((e) => ChatMessage.fromJson(e as Map<String, dynamic>))
        .toList();
    return LikeApiResult.success(messages);
  }

  ChatMessage? parseSocketMessage(dynamic event) {
    if (event is! Map<String, dynamic>) return null;
    if (event['type'] != 'chat_message') return null;
    final payload = event['data'];
    if (payload is! Map<String, dynamic>) return null;
    return ChatMessage.fromJson(payload);
  }
}
```

### 4. Provider Layer (`ChatProvider` with `LikeChangeNotifier`)

```dart
import 'package:flutter/foundation.dart';
import 'package:like/like.dart';

class ChatProvider extends ChangeNotifier with LikeChangeNotifier {
  final ChatRepository _repo;
  ChatProvider({ChatRepository? repo}) : _repo = repo ?? ChatRepository();

  LikeStateResponse<List<ChatMessage>> get messagesState =>
      getResponseByKey<List<ChatMessage>>('chat_messages');

  Future<void> initChat(String roomId, {bool refresh = false}) async {
    await fetchResponseResultByKey<List<ChatMessage>>(
      key: 'chat_messages',
      ars: LikeARS(refresh: refresh),
      action: (_, ars) => _repo.getMessages(roomId, ars: ars),
    );

    await connectSocket(
      url: 'wss://api.example.com/ws/rooms/$roomId',
      useQueryToken: false,
      onConnectedAuth: (client, token) =>
          client.send({'type': 'auth', 'token': token}),
      pingInterval: const Duration(seconds: 25),
      pongTimeout: const Duration(seconds: 10),
      queueOfflineMessages: true,
      maxPendingMessages: 50,
      onMessage: (event) {
        final incoming = _repo.parseSocketMessage(event);
        if (incoming == null) return;
        final current = messagesState.data ?? const <ChatMessage>[];
        setResponseByKey<List<ChatMessage>>(
          'chat_messages',
          LikeStateResponse.success([...current, incoming]),
        );
      },
    );
  }

  Future<void> sendMessage(String text) => sendSocket({
        'type': 'chat_message',
        'text': text,
      });
}
```

### 5. Reactive Widget (`ListenableBuilder` + `LikeBuilder`)

```dart
import 'package:flutter/material.dart';
import 'package:like/like.dart';

class ChatPage extends StatefulWidget {
  final String roomId;
  const ChatPage({super.key, required this.roomId});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _provider = ChatProvider();
  final _input = TextEditingController();

  @override
  void initState() {
    super.initState();
    _provider.initChat(widget.roomId);
  }

  @override
  void dispose() {
    _input.dispose();
    _provider.dispose(); // Cancels subscriptions and disposes socket
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _provider,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: Text(
            _provider.isSocketConnected() ? 'Chat (Live)' : 'Reconnecting...',
          ),
        ),
        body: Column(
          children: [
            Expanded(
              child: LikeBuilder<List<ChatMessage>>(
                observe: () => _provider.messagesState,
                onLoading: () =>
                    const Center(child: CircularProgressIndicator()),
                onError: (err) => Center(child: Text(err.message)),
                onSuccess: (messages, isRefreshing, _) => ListView.builder(
                  itemCount: messages.length,
                  itemBuilder: (_, i) {
                    final msg = messages[i];
                    return ListTile(
                      title: Text(msg.sender),
                      subtitle: Text(msg.text),
                    );
                  },
                ),
              ),
            ),
            Row(
              children: [
                Expanded(child: TextField(controller: _input)),
                IconButton(
                  icon: const Icon(Icons.send),
                  onPressed: () {
                    final text = _input.text.trim();
                    if (text.isEmpty) return;
                    _provider.sendMessage(text);
                    _input.clear();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
```

### 6. Lifecycle Notes (`Provider` & Switching Rooms)

- **When using `Provider` (`context.read<ChatProvider>()`):** Wrap `initChat` in `WidgetsBinding.instance.addPostFrameCallback` inside `initState()` so the synchronous `loading` notification from `fetchResponseResultByKey` does not fire during build, and call `disconnectSocket()` on leave instead of disposing a shared provider:

  ```dart
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ChatProvider>().initChat(widget.roomId);
    });
  }
  ```

- **When `roomId` can change without recreating `ChatPage`:** Re-run `initChat` in `didUpdateWidget` (`connectSocket` automatically disconnects the previous socket first):

  ```dart
  @override
  void didUpdateWidget(covariant ChatPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.roomId != widget.roomId) {
      _provider.initChat(widget.roomId);
    }
  }
  ```
