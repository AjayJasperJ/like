import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart';

void main() {
  group('Portable Web/VM Smoke Tests', () {
    test(
      '[TC-NET-0001] Portable LikeConfig and LikeARS work without dart:io',
      () {
        const ars = LikeARS(staleWhileRevalidate: true);
        final cfg = LikeConfig(projectName: 'portable');
        expect(ars.staleWhileRevalidate, isTrue);
        expect(cfg.projectName, 'portable');
      },
    );

    if (kIsWeb) {
      test(
        '[TC-NET-0053] LikeWebSocketClient catches UnsupportedError cleanly on Web',
        () async {
          final client = LikeWebSocketClient(
            url: 'wss://127.0.0.1:1/ws',
            reconnectInterval: const Duration(milliseconds: 20),
            maxReconnectAttempts: 1,
          );
          addTearDown(client.dispose);

          await client.connect();
          await Future<void>.delayed(const Duration(milliseconds: 60));
          expect(client.isConnected, isFalse);
        },
      );
    }
  });
}
