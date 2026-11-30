import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart';

class _MsgData {
  final String message;
  const _MsgData(this.message);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('Models Coverage (Batch)', () {
    test(
      'LikeStateResponse factories, getters, resolvedMessage, equality, when, whenSliver',
      () {
        final idle = LikeStateResponse<String>.idle();
        final loading = LikeStateResponse<String>.loading();
        final swr = LikeStateResponse<String>.staleWhileRevalidate('cached');
        final refreshing = LikeStateResponse<String>.refreshing(
          'old',
          isFromCache: true,
        );
        final errWithRaw = LikeStateResponse<String>.error(
          LikeError(
            message: 'fail',
            type: LikeApiErrorType.server,
            code: 500,
            rawResponse: 'raw_body',
          ),
        );
        expect(errWithRaw.data, 'raw_body');
        expect(errWithRaw.code, 500);
        expect(errWithRaw.errorType, LikeApiErrorType.server);

        final excEmpty = LikeStateResponse<String>.exception(
          '   ',
          error: 'boom',
        );
        expect(excEmpty.isException, true);
        expect(
          excEmpty.message,
          'Something went wrong. Please try again later.',
        );
        expect(excEmpty.error?.rawResponse, 'boom');

        final excLikeErr = LikeStateResponse<String>.exception(
          'custom',
          error: LikeError(message: 'inner', type: LikeApiErrorType.timeout),
        );
        expect(excLikeErr.error?.type, LikeApiErrorType.timeout);

        expect(LikeStateResponse.parseError().type, LikeApiErrorType.parsing);
        expect(LikeStateResponse<String>.unknown().isException, true);
        expect(
          LikeStateResponse<String>.missingData('missing').error?.message,
          'missing',
        );

        final mapSuccess = LikeStateResponse<Map<String, dynamic>>.success({
          'message': 'from_map',
        });
        expect(mapSuccess.resolvedMessage, 'from_map');

        final objSuccess = LikeStateResponse<_MsgData>.success(
          const _MsgData('from_obj'),
        );
        expect(objSuccess.resolvedMessage, 'from_obj');

        final copied = swr.copyWith(message: 'updated', isFrom304: true);
        expect(copied.message, 'updated');
        expect(copied.isFrom304, true);
        expect(
          copied == swr.copyWith(message: 'updated', isFrom304: true),
          true,
        );
        expect(
          copied.hashCode,
          swr.copyWith(message: 'updated', isFrom304: true).hashCode,
        );
        expect(copied == idle, false);

        expect(
          idle.when(
            onSuccess: (d, r, s, f) => 's',
            onIdle: () => 'idle',
            orElse: () => 'else',
          ),
          'idle',
        );
        expect(
          loading.when(
            onSuccess: (d, r, s, f) => 's',
            onLoading: () => 'loading',
            orElse: () => 'else',
          ),
          'loading',
        );
        expect(
          errWithRaw.when(
            onSuccess: (d, r, s, f) => 's',
            onError: (e) => e.message,
            orElse: () => 'else',
          ),
          'fail',
        );
        expect(
          excEmpty.when(
            onSuccess: (d, r, s, f) => 's',
            onException: (m) => m,
            orElse: () => 'else',
          ),
          excEmpty.message,
        );
        expect(
          refreshing.when(
            onSuccess: (d, r, s, f) => '$d:$r:$s:$f',
            orElse: () => 'else',
          ),
          'old:true:false:false',
        );
        expect(
          swr.when(
            onSuccess: (d, r, s, f) => '$d:$r:$s:$f',
            orElse: () => 'else',
          ),
          'cached:false:true:false',
        );

        const nullDataSuccess = LikeStateResponse<String>(
          state: LikeState.success,
          message: 'ok',
        );
        expect(
          nullDataSuccess.when(
            onSuccess: (d, r, s, f) => 's',
            orElse: () => 'else',
          ),
          'else',
        );

        final slivers = swr.whenSliver(
          onSuccess: (d, r, s, f) => [const SizedBox()],
          onLoading: () => [const SizedBox()],
        );
        expect(slivers.length, 1);
        expect(
          idle.whenSliver(onSuccess: (d, r, s, f) => [const SizedBox()]),
          isEmpty,
        );
      },
    );

    test(
      'LikeApiResult when, maybeWhen, mapSuccess, mapSuccessAsync, ApiResultFutureX, toStateResponse',
      () async {
        final ok = LikeApiResult<int>.success(42, isFromCache: true);
        final err = LikeApiResult<int>.error(
          LikeError(message: 'bad', type: LikeApiErrorType.server),
        );
        final errNull = LikeApiResult<int>.error(null);

        expect(ok.when(onSuccess: (d) => d + 1, onError: (e) => -1), 43);
        expect(err.when(onSuccess: (d) => d, onError: (e) => -1), -1);
        expect(
          () => errNull.when(onSuccess: (d) => d, onError: (e) => -1),
          throwsException,
        );

        expect(ok.maybeWhen(onSuccess: (d) => d, orElse: () => 0), 42);
        expect(err.maybeWhen(onError: (e) => 99, orElse: () => 0), 99);
        expect(errNull.maybeWhen(onError: (e) => 99, orElse: () => 0), 0);

        final mappedErr = ok.mapSuccess<String>(
          (d) => throw StateError('map boom'),
        );
        expect(mappedErr.isError, true);
        expect(mappedErr.error?.message, contains('map boom'));

        final mappedFromErr = err.mapSuccess<String>((d) => '$d');
        expect(mappedFromErr.isError, true);

        final asyncOk = await ok.mapSuccessAsync<String>((d) => 'v:$d');
        expect(asyncOk.data, 'v:42');

        final resp = Response<dynamic>(
          requestOptions: RequestOptions(path: '/x'),
          data: {'k': 'v'},
        );
        final respResult = LikeApiResult<Response<dynamic>>.success(resp);
        final mappedSync = await Future.value(
          respResult,
        ).mapSync((d) => (d as Map)['k'] as String);
        expect(mappedSync.data, 'v');

        final mappedAsync = await Future.value(
          respResult,
        ).mapAsync((d) => (d as Map)['k'] as String);
        expect(mappedAsync.data, 'v');

        final asyncErr = await err.mapSuccessAsync<String>((d) => '$d');
        expect(asyncErr.isError, true);

        final swrRes = LikeApiResult<int>.success(
          1,
          isFromStaleWhileRevalidate: true,
          revalidation: Future.value(LikeApiResult<int>.success(2)),
        );
        final swrState = swrRes.toStateResponse();
        expect(swrState.isStaleWhileRevalidate, true);
        final nextState = await swrState.revalidation;
        expect(nextState?.data, 2);

        final errNullState = errNull.toStateResponse();
        expect(errNullState.isError, true);
        expect(errNullState.message, 'Unknown error');
      },
    );

    test(
      'LikePaginatedResponse lifecycle, cursor, overwrite, errors, equality',
      () {
        final init = LikePaginatedResponse<int>.loading(pageSize: 2);
        expect(init.isLoading, true);
        expect(init.toInitState().isIdle, true);

        final p1 = init.applyPayload(
          payload: {
            'items': [1, 2],
            'totalPages': 3,
            'totalContent': 6,
            'hasNext': true,
          },
          page: 1,
        );
        expect(p1.isSuccess, true);
        expect(p1.hasMore, true);
        expect(p1.hasData, true);
        expect(p1.currentPage, 1);
        expect(p1.totalPages, 3);
        expect(p1.totalContent, 6);

        final refreshing = p1.startLoad(page: 1, refresh: true);
        expect(refreshing.isRefreshing, true);

        final loadMore = p1.startLoad(page: 2);
        expect(loadMore.isLoadingMore, true);

        final p2 = loadMore.applyPayload(payload: <int>[3, 4], page: 2);
        expect(p2.items, <int>[1, 2, 3, 4]);

        final overwrote = p2.applyPayload(
          payload: <dynamic>[10, 20],
          page: 1,
          overwrite: true,
          itemExtractor: (d) => (d as List).cast<int>(),
        );
        expect(overwrote.items, <int>[10, 20, 3, 4]);

        final cursor1 = LikePaginatedResponse<int>.idle(pageSize: 2)
            .applyCursorPayload(
              payload: const PaginationTool<int>(
                listData: [1, 2],
                cursor: 'c0',
                nextCursor: 'c1',
                hasNextOverride: true,
              ),
              refresh: true,
            );
        expect(cursor1.isCursorMode, true);
        expect(cursor1.currentCursor, 'c0');
        expect(cursor1.nextCursor, 'c1');

        final cursor2 = cursor1.applyCursorPayload(
          payload: {
            'data': [3],
            'cursor': 'c1',
            'next_cursor': null,
            'has_next': false,
          },
        );
        expect(cursor2.items, <int>[1, 2, 3]);
        expect(cursor2.hasMore, false);

        final p1Err = p1.applyError(
          LikeError(message: 'p1 fail', type: LikeApiErrorType.server),
          page: 1,
        );
        expect(p1Err.isError, true);
        expect(p1Err.error?.message, 'p1 fail');

        final p2Err = p1.applyError(
          LikeError(message: 'p2 fail', type: LikeApiErrorType.server),
          page: 2,
        );
        expect(p2Err.loadMoreError?.message, 'p2 fail');
        expect(p2Err.items, <int>[1, 2]);

        final p1Exc = p1.applyException('boom1', page: 1);
        expect(p1Exc.isException, true);
        final p2Exc = p1.applyException('boom2', page: 2);
        expect(p2Exc.loadMoreResponse.isException, true);

        final customExtracted = p1.applyPayload(
          payload: 'custom',
          itemExtractor: (_) => <int>[9],
        );
        expect(customExtracted.items, <int>[9]);
        final unknownPayload = p1.applyPayload(payload: 12345);
        expect(unknownPayload.items, isEmpty);

        expect(p1 == p1.copyWith(), true);
        expect(p1.hashCode, p1.copyWith().hashCode);
      },
    );

    test(
      'LikeQuery, LikeQueryNotifier, LikePagedQuery, LikeOptimisticStore',
      () async {
        final sessionCtrl = StreamController<Object?>.broadcast();
        final restoredCtrl = StreamController<String>.broadcast();
        var calls = 0;

        final query = LikeQuery<int>(
          action: (token) async {
            calls++;
            if (calls == 2) throw StateError('query fail');
            return LikeApiResult.success(calls);
          },
          scope: () => 'user-1',
          origin: 'https://api.example.com',
          tags: ['items'],
          sessionChanges: sessionCtrl.stream,
          restoredOrigins: restoredCtrl.stream,
        );

        final notifier = LikeQueryNotifier<int>(query);
        expect(notifier.state.isIdle, true);

        await notifier.refresh();
        expect(notifier.state.data, 1);

        restoredCtrl.add('https://api.example.com/ping');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(notifier.state.isError, true);

        sessionCtrl.add('user-2');
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(notifier.state.isIdle, true);

        notifier.dispose();
        await sessionCtrl.close();
        await restoredCtrl.close();

        // LikePagedQuery
        var failPage2 = true;
        final pagedQuery = LikePagedQuery<int>(
          pageSize: 2,
          identity: (i) => i,
          action: (page, cursor, token) async {
            if (page == 2 && failPage2) {
              throw StateError('page 2 boom');
            }
            return LikeApiResult.success(
              PaginationTool<int>(
                listData: page == 1 ? [1, 2] : [3],
                totalContent: 3,
              ),
            );
          },
        );

        await pagedQuery.refresh();
        expect(pagedQuery.value.items, [1, 2]);
        expect(pagedQuery.value.hasMore, true);

        await pagedQuery.loadNext();
        expect(pagedQuery.value.failedPage, 2);

        failPage2 = false;
        await pagedQuery.retryFailedPage();
        expect(pagedQuery.value.items, [1, 2, 3]);
        expect(pagedQuery.value.hasMore, false);

        // no-op loadNext when !hasMore
        await pagedQuery.loadNext();
        pagedQuery.dispose();

        // LikeOptimisticStore
        final store = LikeOptimisticStore<List<int>>([1]);
        store.replaceBase([1, 2]);
        expect(store.value, [1, 2]);

        final errMut = await store.mutate<int>(
          optimistic: (s) => [...s, 99],
          reconcile: (b, r) => [...b, r ?? 0],
          action: (_) async => LikeApiResult.error(
            LikeError(message: 'nope', type: LikeApiErrorType.server),
          ),
        );
        expect(errMut.isError, true);
        expect(store.value, [1, 2]);
        store.dispose();
      },
    );
  });
}
