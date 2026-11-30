import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart';
import 'package:like/src/services/like_pipeline.dart';
import 'package:like/src/services/like_sync_manager.dart';

class _TestStateNotifier extends ChangeNotifier with LikeStateMixin {
  LikeStateResponse<String> state1 = LikeStateResponse.idle();
  var reconnectCalled = 0;
  var autoRefreshPaths = <String>[];

  @override
  bool get shouldRetry => true;

  @override
  Future<void> onReconnect() async {
    reconnectCalled++;
  }

  @override
  void onAutoRefresh(String path) {
    autoRefreshPaths.add(path);
  }
}

class _TestChangeNotifier extends ChangeNotifier with LikeChangeNotifier {}

class _PlainStateNotifier extends ChangeNotifier with LikeStateMixin {}

void main() {
  group('Mixins Coverage (LikeStateMixin & LikeChangeNotifier)', () {
    test(
      'LikeStateMixin syncWith, pipeline, fetch, cancel, loadOrFetch',
      () async {
        final n = _TestStateNotifier();

        n.syncWith<String>(
          endpoint: '/items',
          state: () => n.state1,
          cancelToken: () => null,
          action: () async {},
        );

        // Fetch with mapper + autoResync + exactQueryMatch
        final res1 = await n.fetch<String>(
          state: n.state1,
          onUpdate: (next) => n.state1 = next,
          autoResync: true,
          exactQueryMatch: true,
          endpointPath: 'https://api.example.com/items?page=1',
          activeQuery: const {'page': 1},
          mapper: (d) => 'mapped:$d',
          action: (ct, ars) async => LikeStateResponse.success('initial'),
        );
        expect(res1.data, 'initial');
        expect(n.state1.isSuccess, true);

        // Skip when ars.skip is true and already success
        final skipped = await n.fetch<String>(
          state: n.state1,
          onUpdate: (next) => n.state1 = next,
          ars: const LikeARS(skip: true),
          action: (ct, ars) async =>
              LikeStateResponse.success('should_not_run'),
        );
        expect(skipped.data, 'initial');

        // Pipeline broadcast updates state1
        LikePipeline().emit(
          'GET|/items',
          Response<dynamic>(
            requestOptions: RequestOptions(
              path: '/items',
              queryParameters: {'page': 1},
            ),
            data: 'from_pipeline',
          ),
          model: 'from_pipeline',
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(n.state1.data, 'mapped:from_pipeline');

        // Sync stream & refresh stream triggers
        LikeClient().notifyRefresh('/items/42');
        LikeClient().notifySync('/items', {'page': 1});
        LikeClient().notifyRefresh('reconnected');
        await Future<void>.delayed(const Duration(milliseconds: 30));
        await LikeSyncManager().processQueue();
        expect(n.autoRefreshPaths, contains('/items/42'));

        // Cancelled result reverts to fallback
        final cancelRes = await n.fetch<String>(
          state: n.state1,
          onUpdate: (next) => n.state1 = next,
          ars: const LikeARS(refresh: true),
          action: (ct, ars) async => LikeStateResponse.error(
            LikeError(message: 'cancelled', type: LikeApiErrorType.cancelled),
          ),
        );
        expect(cancelRes.data, 'mapped:from_pipeline');

        // Dio cancel exception reverts to fallback
        final dioCancelRes = await n.fetch<String>(
          state: n.state1,
          onUpdate: (next) => n.state1 = next,
          ars: const LikeARS(refresh: true),
          action: (ct, ars) async {
            ct.cancel('user');
            throw DioException.requestCancelled(
              requestOptions: RequestOptions(path: '/items'),
              reason: 'user',
            );
          },
        );
        expect(dioCancelRes.data, 'mapped:from_pipeline');

        // Generic exception sets exception state
        final excRes = await n.fetch<String>(
          state: n.state1,
          onUpdate: (next) => n.state1 = next,
          action: (ct, ars) async => throw StateError('fetch boom'),
        );
        expect(excRes.isException, true);

        // loadOrFetch returns data when success or fetches when not
        final existing = await n.loadOrFetch<String>(
          LikeStateResponse.success('cached_val'),
          () async => LikeStateResponse.success('fresh'),
        );
        expect(existing, 'cached_val');

        final fetched = await n.loadOrFetch<String>(
          LikeStateResponse.idle(),
          () async => LikeStateResponse.success('fresh'),
        );
        expect(fetched, 'fresh');

        n.dispose();
      },
    );

    test(
      'LikeChangeNotifier keyedResponses, keyedPaginatedResponses, toInitState',
      () async {
        final cn = _TestChangeNotifier();

        final r1 = cn.getResponseByKey<String>('rk1');
        expect(r1.isIdle, true);
        cn.setResponseByKey('rk1', LikeStateResponse.success('hello'));
        expect(cn.keyedResponses['rk1']?.data, 'hello');

        final pr1 = cn.getPaginatedResponseByKey<int>('prk1', pageSize: 2);
        expect(pr1.isIdle, true);
        cn.setPaginatedResponseByKey(
          'prk1',
          pr1.applyPayload(payload: [1, 2], page: 1),
        );
        expect(cn.keyedPaginatedResponses['prk1']?.items, [1, 2]);

        // fetchResponseByKey & fetchResponseResultByKey
        final fetchedRes = await cn.fetchResponseResultByKey<String>(
          key: 'rk2',
          action: (ct, ars) async => LikeApiResult.success('ok_result'),
        );
        expect(fetchedRes.data, 'ok_result');
        expect(cn.getResponseByKey<String>('rk2').data, 'ok_result');

        // fetchPaginatedResponseByKey
        final page1 = await cn.fetchPaginatedResponseByKey<int>(
          key: 'prk2',
          pageSize: 2,
          page: 1,
          action: (page, limit, ct) async => LikeApiResult.success(
            const PaginationTool<int>(listData: [1, 2], totalPages: 2),
          ),
        );
        expect(page1.items, [1, 2]);
        expect(page1.hasMore, true);

        final page2 = await cn.fetchPaginatedResponseByKey<int>(
          key: 'prk2',
          pageSize: 2,
          page: 2,
          action: (page, limit, ct) async => LikeStateResponse.success([3]),
        );
        expect(page2.items, [1, 2, 3]);

        // fetchPaginatedCursorResponseByKey
        final c1 = await cn.fetchPaginatedCursorResponseByKey<int>(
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

        // toInitState(key) and toInitState()
        cn.toInitState('rk2', 'cleared_one');
        expect(cn.getResponseByKey<String>('rk2').isIdle, true);
        cn.toInitState(null, 'cleared_all');
        expect(cn.getPaginatedResponseByKey<int>('prk2').isIdle, true);

        // fetcherResult with SWR revalidation & cancellation & exception
        LikeStateResponse<String> latest = LikeStateResponse.idle();
        final swrCompleter = Completer<LikeStateResponse<String>>();
        final swrRes = await cn.fetcherResult<String>(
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

        final excRes = await cn.fetcher<String>(
          key: 'exc_key',
          onUpdate: (s) => latest = s,
          action: (ct, ars) async => throw StateError('fetcher boom'),
        );
        expect(excRes.isException, true);

        cn.dispose();
      },
    );

    test(
      'LikeStateMixin & LikeChangeNotifier extra branches (plain mixin, HTTP/colon cleanPath, paginated errors/overwrite, fetchResponseResult)',
      () async {
        final plain = _PlainStateNotifier();
        expect(plain.shouldRetry, false);
        expect(plain.syncPriority, LikeSyncPriority.critical);
        await plain.onReconnect();

        var st = LikeStateResponse<String>.idle();
        await plain.fetch<String>(
          state: st,
          onUpdate: (next) => st = next,
          autoResync: true,
          disableRequestCancellation: true,
          endpointPath: 'https://api.example.test/users?a=1',
          activeQuery: const {'a': 1},
          action: (ct, ars) async => LikeStateResponse.success('ok'),
        );
        LikeClient().notifySync('https://api.example.test/users/1?a=1', {
          'a': 1,
        });
        LikeClient().notifyRefresh('GET:/users/1?a=1');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        plain.dispose();

        final cn = _TestChangeNotifier();
        expect(
          cn.getResponseByKey<int>('k'),
          equals(cn.getResponseByKey<int>('k')),
        );
        expect(
          cn.getPaginatedResponseByKey<int>('pk'),
          equals(cn.getPaginatedResponseByKey<int>('pk')),
        );

        var directSnap = LikeStateResponse<String>.idle();
        await cn.fetchResponseResult<String>(
          state: directSnap,
          onUpdate: (s) => directSnap = s,
          action: (ct, ars) async => LikeApiResult.success('direct_ok'),
        );
        expect(directSnap.data, 'direct_ok');

        // Paginated error & overwrite & !hasMore early return
        var pagSnap = LikePaginatedResponse<int>.idle(pageSize: 2);
        pagSnap = await cn.fetchPaginatedResponse<int>(
          state: pagSnap,
          onUpdate: (s) => pagSnap = s,
          action: (p, l, ct) async => LikeApiResult<List<int>>.error(
            LikeError(message: 'pag_err', type: LikeApiErrorType.server),
          ),
        );
        expect(pagSnap.isError, true);

        pagSnap = await cn.fetchPaginatedResponse<int>(
          state: pagSnap,
          onUpdate: (s) => pagSnap = s,
          action: (p, l, ct) async => [1, 2],
        );
        // Overwrite page 1
        pagSnap = await cn.fetchPaginatedResponse<int>(
          state: pagSnap,
          page: 1,
          overwrite: true,
          onUpdate: (s) => pagSnap = s,
          action: (p, l, ct) async => [10, 20],
        );
        expect(pagSnap.items, [10, 20]);

        // Cursor !hasMore early return
        var cSnap = LikePaginatedResponse<int>.idle(pageSize: 2);
        cSnap = await cn.fetchPaginatedCursorResponse<int>(
          state: cSnap,
          onUpdate: (s) => cSnap = s,
          action: (c, l, ct) async => {
            'items': [1],
            'hasNext': false,
          },
        );
        expect(cSnap.hasMore, false);
        await cn.fetchPaginatedCursorResponse<int>(
          state: cSnap,
          onUpdate: (s) => cSnap = s,
          action: (c, l, ct) async => throw StateError('should_not_run'),
        );

        cn.dispose();
      },
    );
  });
}
