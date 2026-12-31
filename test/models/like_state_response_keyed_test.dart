import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart';

void main() {
  group('LikeStateResponse.keyed', () {
    test('maps each keyed value into a success response', () {
      final states = LikeStateResponse.keyed<int, String>({
        10: 'first',
        20: 'second',
      }, message: 'Loaded users', isFromCache: true);

      expect(states.keys, [10, 20]);
      expect(states[10]?.isSuccess, isTrue);
      expect(states[10]?.data, 'first');
      expect(states[10]?.message, 'Loaded users');
      expect(states[10]?.isFromCache, isTrue);
      expect(states[20]?.isSuccess, isTrue);
      expect(states[20]?.data, 'second');
    });

    test('returns an empty map for empty input', () {
      expect(LikeStateResponse.keyed<int, String>({}), isEmpty);
    });
  });
}
