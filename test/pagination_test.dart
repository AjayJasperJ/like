import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart';

void main() {
  group('PaginationTool (MOD-NET-0034)', () {
    test('[TC-NET-0067] updatePage, updateCursor, and overwritePage', () {
      final p1 = PaginationTool<int>.initial().updatePage(
        page: 1,
        limit: 2,
        pageData: <int>[1, 2],
        append: false,
        totalPages: 3,
        totalContent: 6,
      );
      expect(p1.items, <int>[1, 2]);
      expect(p1.hasMore, isTrue);
      expect(p1.nextPage, 2);

      final p2 = p1.updatePage(
        page: 2,
        limit: 2,
        pageData: <int>[3, 4],
        append: true,
        totalPages: 3,
        totalContent: 6,
      );
      expect(p2.items, <int>[1, 2, 3, 4]);
      expect(p2.nextPage, 3);

      final pCursor = PaginationTool<int>.initial().updateCursor(
        pageData: <int>[10],
        append: false,
        cursor: null,
        nextCursor: 'c2',
        hasNext: true,
      );
      expect(pCursor.isCursorMode, isTrue);
      expect(pCursor.hasMoreByCursor, isTrue);
    });

    test(
      '[TC-NET-0068] overwritePage throws RangeError when pageNumber < 1',
      () {
        expect(
          () => PaginationTool<int>.initial().overwritePage(
            pageNumber: 0,
            limit: 10,
            pageData: const <int>[],
          ),
          throwsRangeError,
        );
      },
    );

    test(
      'hasMore strategies (cursor, totalPages, listData), updateCursor append/loop guard, and overwritePage replaceRange',
      () {
        // 1. hasMore via isCursorMode (hasNextOverride == null)
        final cursorPage1 = PaginationTool<int>.initial().updateCursor(
          pageData: <int>[1, 2],
          append: false,
          cursor: 'c1',
          nextCursor: 'c2',
        );
        expect(cursorPage1.hasMore, isTrue);

        // 2. updateCursor append: true + repeated cursor loop guard
        final cursorPage2 = cursorPage1.updateCursor(
          pageData: <int>[3],
          append: true,
          cursor: 'c2',
          nextCursor: 'c2',
        );
        expect(cursorPage2.resolvedPage, 2);
        expect(cursorPage2.items, <int>[1, 2, 3]);
        expect(cursorPage2.hasNext, isFalse);

        // 3. hasMore via totalPages (no totalContent, no cursor)
        final byPages = PaginationTool<int>.initial().updatePage(
          page: 1,
          limit: 2,
          pageData: <int>[1, 2],
          append: false,
          totalPages: 3,
        );
        expect(byPages.hasMoreByPages, isTrue);
        expect(byPages.hasMore, isTrue);

        // 4. hasMore via listData + contentLimit (no totalContent, no totalPages)
        final byList = PaginationTool<int>.initial().updatePage(
          page: 1,
          limit: 2,
          pageData: <int>[1, 2],
          append: false,
        );
        expect(byList.hasMoreByList, isTrue);
        expect(byList.hasMore, isTrue);

        // 5. overwritePage replacing an existing slice (startIndex < existing.length)
        final twoPages = byList.updatePage(
          page: 2,
          limit: 2,
          pageData: <int>[3, 4],
          append: true,
        );
        final overwritten = twoPages.overwritePage(
          pageNumber: 1,
          limit: 2,
          pageData: <int>[10, 20],
        );
        expect(overwritten.items, <int>[10, 20, 3, 4]);
        expect(overwritten.resolvedPage, 1);
        expect(overwritten.loadedContent, 4);
      },
    );
  });
}
