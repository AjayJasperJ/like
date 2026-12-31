import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart';

void main() {
  group('PaginatedResponseMapper', () {
    test('emits initial loading then page success', () async {
      final states = <LikePaginatedResponse<String>>[];
      final result = await PaginatedResponseMapper.run<String>(
        previousState: LikePaginatedResponse<String>.idle(pageSize: 2),
        request: (page, limit) async {
          expect(page, 1);
          expect(limit, 2);
          return <String>['a', 'b'];
        },
        onStateChanged: states.add,
      );

      expect(states, hasLength(2));
      expect(states.first.isLoading, isTrue);
      expect(states.last.items, ['a', 'b']);
      expect(result.isSuccess, isTrue);
    });

    test('keeps loaded items while refreshing the first page', () async {
      final previous = LikePaginatedResponse<String>.idle(
        pageSize: 2,
      ).applyPayload(payload: <String>['old']);
      final states = <LikePaginatedResponse<String>>[];

      final result = await PaginatedResponseMapper.run<String>(
        previousState: previous,
        refresh: true,
        request: (_, _) async => <String>['fresh'],
        onStateChanged: states.add,
      );

      expect(states.first.isRefreshing, isTrue);
      expect(states.first.items, ['old']);
      expect(result.items, ['fresh']);
    });

    test('appends page data and reports completion', () async {
      final previous = LikePaginatedResponse<String>.idle(pageSize: 2)
          .applyPayload(
            payload: {
              'items': <String>['a', 'b'],
              'limit': 2,
              'hasNext': true,
            },
          );
      final states = <LikePaginatedResponse<String>>[];

      final result = await PaginatedResponseMapper.run<String>(
        previousState: previous,
        page: 2,
        request: (page, limit) async {
          expect(page, 2);
          expect(limit, 2);
          return {
            'items': <String>['c'],
            'limit': 2,
            'hasNext': false,
          };
        },
        onStateChanged: states.add,
      );

      expect(states.first.isLoadingMore, isTrue);
      expect(result.items, ['a', 'b', 'c']);
      expect(result.hasMore, isFalse);
      expect(result.loadMoreResponse.isSuccess, isTrue);
    });

    test(
      'keeps items and puts page-two API errors in loadMoreResponse',
      () async {
        final previous = LikePaginatedResponse<String>.idle(pageSize: 2)
            .applyPayload(
              payload: {
                'items': <String>['a', 'b'],
                'limit': 2,
                'hasNext': true,
              },
            );

        final result = await PaginatedResponseMapper.run<String>(
          previousState: previous,
          page: 2,
          request: (_, _) async => LikeApiResult<List<String>>.error(
            LikeError(
              message: 'server unavailable',
              type: LikeApiErrorType.server,
            ),
          ),
          onStateChanged: (_) {},
        );

        expect(result.items, ['a', 'b']);
        expect(result.isSuccess, isTrue);
        expect(result.loadMoreResponse.isError, isTrue);
        expect(result.loadMoreError?.message, 'server unavailable');
      },
    );

    test('does not overwrite state when request becomes obsolete', () async {
      var current = true;
      final states = <LikePaginatedResponse<String>>[];
      final previous = LikePaginatedResponse<String>.idle(pageSize: 2);

      final result = await PaginatedResponseMapper.run<String>(
        previousState: previous,
        request: (_, _) async {
          current = false;
          return <String>['late'];
        },
        isCurrent: () => current,
        onStateChanged: states.add,
      );

      expect(states, hasLength(1));
      expect(states.single.isLoading, isTrue);
      expect(result, same(previous));
    });

    test('supports cursor append through the same callback contract', () async {
      final previous = LikePaginatedResponse<String>.idle(pageSize: 2)
          .applyCursorPayload(
            payload: {
              'items': <String>['a'],
              'nextCursor': 'cursor-2',
              'hasNext': true,
            },
            refresh: true,
          );
      final states = <LikePaginatedResponse<String>>[];

      final result = await PaginatedResponseMapper.runCursor<String>(
        previousState: previous,
        request: (cursor, limit) async {
          expect(cursor, 'cursor-2');
          expect(limit, 2);
          return {
            'items': <String>['b'],
            'hasNext': false,
          };
        },
        onStateChanged: states.add,
      );

      expect(states.first.isLoadingMore, isTrue);
      expect(result.items, ['a', 'b']);
      expect(result.hasMore, isFalse);
    });
  });
}
