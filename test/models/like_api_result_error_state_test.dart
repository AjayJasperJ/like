import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart';

void main() {
  group(
    'LikeApiResult, LikeError & LikeStateResponse (MOD-NET-0048, 0051, 0060)',
    () {
      test(
        '[TC-NET-0095] LikeApiResult when, maybeWhen, mapSuccess, and mapSuccessAsync',
        () async {
          final errNull = LikeApiResult<String>.error(null);
          expect(
            () => errNull.when(onSuccess: (_) => 1, onError: (_) => 0),
            throwsException,
          );
          expect(errNull.maybeWhen(onSuccess: (_) => 1, orElse: () => 99), 99);

          final ok = LikeApiResult<int>.success(5);
          final mapped = ok.mapSuccess((v) => v * 2);
          expect(mapped.isSuccess, isTrue);
          expect(mapped.data, 10);

          final asyncMapped = await LikeApiResult<Map<String, dynamic>>.success(
            <String, dynamic>{'id': 7},
          ).mapSuccessAsync((dynamic _) => throw StateError('bad parse'));
          expect(asyncMapped.isError, isTrue);
          expect(asyncMapped.error?.type, LikeApiErrorType.parsing);
        },
      );

      test('[TC-NET-0096] LikeApiResult.toStateResponse preserves flags', () {
        final ok = LikeApiResult<String>.success(
          'data',
          isFromCache: true,
          isFrom304: true,
          isResiliencyFallback: true,
        );
        final state = ok.toStateResponse();
        expect(state.isSuccess, isTrue);
        expect(state.data, 'data');
        expect(state.isFromCache, isTrue);
        expect(state.isFrom304, isTrue);
        expect(state.isResiliencyFallback, isTrue);
      });

      test(
        '[TC-NET-0099] LikeError.errors safely handles non-Map rawResponse',
        () {
          final e1 = LikeError(
            message: 'err',
            type: LikeApiErrorType.badRequest,
            rawResponse: 'plain text',
          );
          expect(e1.errors, isEmpty);

          final e2 = LikeError(
            message: 'err',
            type: LikeApiErrorType.badRequest,
            rawResponse: <String, dynamic>{
              'errors': <String, dynamic>{
                'name': <String>['required'],
              },
            },
          );
          expect(e2.errors['name'], <String>['required']);
          expect(e2.toString(), contains('LikeError('));
        },
      );

      test(
        '[TC-NET-0108] LikeStateResponse when, whenSliver, copyWith, and ==',
        () {
          final s1 = LikeStateResponse<String>.success(
            'A',
            revalidation: Future<LikeStateResponse<String>>.value(
              LikeStateResponse<String>.success('B'),
            ),
          );
          final s2 = LikeStateResponse<String>.success('A');
          expect(s1 == s2, isTrue);

          final branch = s1.when(
            onSuccess: (data, isRefreshing, isSwr, isFallback) => data,
            orElse: () => 'other',
          );
          expect(branch, 'A');

          final slivers = s1.whenSliver(onSuccess: (data, _, _, _) => const []);
          expect(slivers, isEmpty);

          final copied = s1.copyWith(message: 'updated', isFrom304: true);
          expect(copied.message, 'updated');
          expect(copied.isFrom304, isTrue);

          final copiedDefault = s1.copyWith();
          expect(copiedDefault.message, s1.message);
          expect(copiedDefault.isFrom304, s1.isFrom304);

          final fromSuccess = LikeStateResponse<String>.fromResult(
            LikeApiResult<String>.success(
              'ok',
              isFromCache: true,
              isFromStaleWhileRevalidate: true,
              isResiliencyFallback: true,
            ),
          );
          expect(fromSuccess.isSuccess, isTrue);
          expect(fromSuccess.isFromCache, isTrue);
          expect(fromSuccess.isFromStaleWhileRevalidate, isTrue);
          expect(fromSuccess.isResiliencyFallback, isTrue);

          final fromError = LikeStateResponse<String>.fromResult(
            LikeApiResult<String>.error(
              LikeError(message: 'fail', type: LikeApiErrorType.server),
              isFromCache: true,
              isFromStaleWhileRevalidate: false,
              isResiliencyFallback: true,
            ),
          );
          expect(fromError.isError, isTrue);
          expect(fromError.message, 'fail');
        },
      );

      test(
        '[TC-NET-0109] LikeStateResponse.fromResult on error with null LikeError throws TypeError (known risk)',
        () {
          final nullErr = LikeApiResult<String>.error(null);
          expect(
            () => LikeStateResponse<String>.fromResult(nullErr),
            throwsA(isA<TypeError>()),
          );
        },
      );
    },
  );
}
