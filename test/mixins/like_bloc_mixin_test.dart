import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart';

class _TestBlocHolder with LikeBlocMixin {}

void main() {
  test('LikeBlocMixin supports injectable client, runLikeState, skip, and cancelAllLikeRequests', () async {
    final holder = _TestBlocHolder();
    final states = <LikeStateResponse<String>>[];

    final first = await holder.runLikeState<String>(
      key: 'orders',
      currentState: LikeStateResponse.idle(),
      onUpdate: states.add,
      action: (ct, ars) async => LikeApiResult.success('ok'),
    );

    expect(first.isSuccess, isTrue);
    expect(first.data, 'ok');
    expect(states.length, 2);
    expect(states.first.isLoading, isTrue);
    expect(states.last.isSuccess, isTrue);

    // skip: true when already success and refresh: false
    final skipped = await holder.runLikeState<String>(
      key: 'orders',
      currentState: first,
      ars: const LikeARS(skip: true),
      onUpdate: states.add,
      action: (ct, ars) async => LikeApiResult.success('should_not_run'),
    );
    expect(skipped.data, 'ok');
    expect(states.length, 2);

    // CancelToken rotation and cleanup
    final t1 = holder.rotateCancelToken('k');
    final t2 = holder.rotateCancelToken('k');
    expect(t1.isCancelled, isTrue);
    expect(t2.isCancelled, isFalse);

    holder.cancelAllLikeRequests();
    expect(t2.isCancelled, isTrue);
  });
}
