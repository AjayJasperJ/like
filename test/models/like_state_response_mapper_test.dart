import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart';

void main() {
  group('StateResponseMapper', () {
    test('emits loading then success through caller callback', () async {
      final states = <LikeStateResponse<String>>[];
      final response = await StateResponseMapper.run<String>(
        request: () async => LikeApiResult<String>.success('ready'),
        onStateChanged: states.add,
      );

      expect(states.map((state) => state.state), [
        LikeState.loading,
        LikeState.success,
      ]);
      expect(states.last.data, 'ready');
      expect(response.data, 'ready');
    });

    test('keeps prior data while refreshing', () async {
      final states = <LikeStateResponse<String>>[];
      await StateResponseMapper.run<String>(
        previousState: LikeStateResponse<String>.success('old'),
        refresh: true,
        request: () async => LikeApiResult<String>.success('new'),
        onStateChanged: states.add,
      );

      expect(states.first.state, LikeState.refreshing);
      expect(states.first.data, 'old');
      expect(states.last.data, 'new');
    });

    test('emits API error response with error and decoded body data', () async {
      final states = <LikeStateResponse<Map<String, dynamic>>>[];
      final response = await StateResponseMapper.run<Map<String, dynamic>>(
        request: () async => LikeApiResult<Map<String, dynamic>>.error(
          LikeError(
            message: 'invalid',
            type: LikeApiErrorType.badRequest,
            rawResponse: '{"message":"invalid"}',
          ),
        ),
        onStateChanged: states.add,
      );

      expect(response.isError, isTrue);
      expect(response.error, isNotNull);
      expect(response.data?['message'], 'invalid');
      expect(states.last, same(response));
    });

    test('does not emit a stale completion when isCurrent rejects it', () async {
      final states = <LikeStateResponse<String>>[];
      const current = false;
      final response = await StateResponseMapper.run<String>(
        request: () async => LikeApiResult<String>.success('late'),
        onStateChanged: states.add,
        isCurrent: () => current,
      );

      expect(response.data, 'late');
      expect(states, isEmpty);
    });

    test('emits exception state when request throws', () async {
      final states = <LikeStateResponse<String>>[];
      final response = await StateResponseMapper.run<String>(
        request: () => Future<LikeApiResult<String>>.error(StateError('bad')),
        onStateChanged: states.add,
      );

      expect(states.map((state) => state.state), [
        LikeState.loading,
        LikeState.exception,
      ]);
      expect(response.error, isNotNull);
    });
  });
}
