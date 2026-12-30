import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart' as profile;

void main() {
  test('profile entry point exposes a usable client and result API', () {
    expect(profile.LikeApiResult.success(1).isSuccess, isTrue);
    final client = profile.LikeClient.scoped(
      const profile.LikeClientConfig(baseUrl: 'https://example.test'),
    );
    client.dispose();
  });
}
