import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart';

void main() {
  group('likeNotifier (MOD-NET-0084)', () {
    test(
      '[TC-NET-0139] likeNotifier routes states and callbacks',
      () async {
        String? seen;
        await likeNotifier<String>(
          response: LikeStateResponse<String>.success('done'),
          onSuccess: (d) async => seen = d,
        );
        expect(seen, 'done');
      },
    );
  });
}
