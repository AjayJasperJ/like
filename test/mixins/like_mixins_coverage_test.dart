import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart';

class _TestChangeNotifier extends ChangeNotifier with LikeChangeNotifier {}

void main() {
  group('Mixins Coverage (LikeChangeNotifier)', () {
    test(
      'LikeChangeNotifier keyedResponses, keyedPaginatedResponses, reset',
      () async {
        final cn = _TestChangeNotifier();

        final r1 = cn.stateOf<String>('rk1');
        expect(r1.isIdle, true);
        cn.putState('rk1', LikeStateResponse.success('hello'));
        expect(cn.keyedResponses['rk1']?.data, 'hello');

        final pr1 = cn.pagedOf<int>('prk1', pageSize: 2);
        expect(pr1.isIdle, true);
        cn.putPaged(
          'prk1',
          pr1.applyPayload(payload: [1, 2], page: 1),
        );
        expect(cn.keyedPaginatedResponses['prk1']?.items, [1, 2]);

        // load
        final fetchedRes = await cn.load<String>(
          key: 'rk2',
          action: (ct, ars) async => LikeApiResult.success('ok_result'),
        );
        expect(fetchedRes.data, 'ok_result');
        expect(cn.stateOf<String>('rk2').data, 'ok_result');

        // loadPaged
        final page1 = await cn.loadPaged<int>(
          key: 'prk2',
          pageSize: 2,
          page: 1,
          action: (page, limit, ct) async => LikeApiResult.success(
            const PaginationTool<int>(listData: [1, 2], totalPages: 2),
          ),
        );
        expect(page1.items, [1, 2]);
        expect(page1.hasMore, true);

        final page2 = await cn.loadPaged<int>(
          key: 'prk2',
          pageSize: 2,
          page: 2,
          action: (page, limit, ct) async => LikeStateResponse.success([3]),
        );
        expect(page2.items, [1, 2, 3]);

        // loadCursor
        final c1 = await cn.loadCursor<int>(
          key: 'cursor_k',
          pageSize: 2,
          refresh: true,
          initialCursor: 'c0',
          action: (cursor, limit, ct) async => {
            'items': [10, 20],
            'cursor': cursor,
            'nextCursor': 'c1',
            'hasNext': true,
          },
        );
        expect(c1.items, [10, 20]);
        expect(c1.nextCursor, 'c1');

        // reset(key) and reset()
        cn.reset('rk2', 'cleared_one');
        expect(cn.stateOf<String>('rk2').isIdle, true);
        cn.reset(null, 'cleared_all');
        expect(cn.pagedOf<int>('prk2').isIdle, true);

        // run with SWR revalidation & exception
        LikeStateResponse<String> latest = LikeStateResponse.idle();
        final swrCompleter = Completer<LikeStateResponse<String>>();
        final swrRes = await cn.run<String>(
          key: 'swr_key',
          onUpdate: (s) => latest = s,
          action: (ct, ars) async => LikeApiResult.success(
            'stale',
            isFromStaleWhileRevalidate: true,
            revalidation: Future.value(LikeApiResult.success('fresh_swr')),
          ),
        );
        expect(swrRes.data, 'stale');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(latest.data, 'fresh_swr');
        swrCompleter.complete(latest);

        final excRes = await cn.runState<String>(
          key: 'exc_key',
          onUpdate: (s) => latest = s,
          action: (ct, ars) async => throw StateError('fetcher boom'),
        );
        expect(excRes.isException, true);

        cn.dispose();
      },
    );

    test(
      'LikeChangeNotifier extra branches (paginated errors/overwrite, run)',
      () async {
        final cn = _TestChangeNotifier();
        expect(
          cn.stateOf<int>('k'),
          equals(cn.stateOf<int>('k')),
        );
        expect(
          cn.pagedOf<int>('pk'),
          equals(cn.pagedOf<int>('pk')),
        );

        var directSnap = LikeStateResponse<String>.idle();
        await cn.run<String>(
          state: directSnap,
          onUpdate: (s) => directSnap = s,
          action: (ct, ars) async => LikeApiResult.success('direct_ok'),
        );
        expect(directSnap.data, 'direct_ok');

        // Paginated error & overwrite & !hasMore early return
        var pagSnap = LikePaginatedResponse<int>.idle(pageSize: 2);
        pagSnap = await cn.runPaged<int>(
          state: pagSnap,
          onUpdate: (s) => pagSnap = s,
          action: (p, l, ct) async => LikeApiResult<List<int>>.error(
            LikeError(message: 'pag_err', type: LikeApiErrorType.server),
          ),
        );
        expect(pagSnap.isError, true);

        pagSnap = await cn.runPaged<int>(
          state: pagSnap,
          onUpdate: (s) => pagSnap = s,
          action: (p, l, ct) async => [1, 2],
        );
        // Overwrite page 1
        pagSnap = await cn.runPaged<int>(
          state: pagSnap,
          page: 1,
          overwrite: true,
          onUpdate: (s) => pagSnap = s,
          action: (p, l, ct) async => [10, 20],
        );
        expect(pagSnap.items, [10, 20]);

        // Cursor !hasMore early return
        var cSnap = LikePaginatedResponse<int>.idle(pageSize: 2);
        cSnap = await cn.runCursor<int>(
          state: cSnap,
          onUpdate: (s) => cSnap = s,
          action: (c, l, ct) async => {
            'items': [1],
            'hasNext': false,
          },
        );
        expect(cSnap.hasMore, false);
        await cn.runCursor<int>(
          state: cSnap,
          onUpdate: (s) => cSnap = s,
          action: (c, l, ct) async => throw StateError('should_not_run'),
        );

        cn.dispose();
      },
    );
  });
}
