import 'package:flutter_test/flutter_test.dart';
import 'package:like_basic/like_basic.dart' as profile;

void main() {
  test('profile entry point exposes a usable client and result API', () {
    expect(profile.LikeApiResult.success(1).isSuccess, isTrue);
    final client = profile.LikeBasicClient();
    client.dispose();
  });
}
