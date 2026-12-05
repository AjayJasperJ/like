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
  });
}
