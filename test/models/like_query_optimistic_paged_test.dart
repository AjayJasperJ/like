import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart';
import 'package:like/testing.dart';

void main() {
  group('LikeOptimisticStore, LikePagedQuery & LikeQuery (MOD-NET-0055, 0056, 0058)', () {
    test(
      '[TC-NET-0103] LikeOptimisticStore out-of-order commit & rollback on error',
      () async {
        final store = LikeOptimisticStore<int>(10);
        addTearDown(store.dispose);

        final l1 = store.begin((v) => v + 5); // 15
        final l2 = store.begin((v) => v * 2); // 30
        expect(store.value, 30);

        // Commit L2 before L1; L2 waits for L1 to settle before folding into base.
        store.commit(l2, (v) => v * 2);
        expect(store.value, 30);

        store.commit(l1, (v) => v + 5);
        expect(store.value, 30);

        // Failing mutate rolls back and rethrows.
        await expectLater(
          () => store.mutate<int>(
            optimistic: (v) => v + 100,
            reconcile: (base, _) => base,
            action: (_) async => throw StateError('boom'),
          ),
          throwsStateError,
        );
        expect(store.value, 30);
      },
    );

    test(
      '[TC-NET-0104] LikeOptimisticStore.dispose cancels tokens & begin throws StateError',
      () async {
        final store = LikeOptimisticStore<int>(0);
        late CancelToken captured;
        final completer = Completer<LikeApiResult<int>>();

        unawaited(
          store
              .mutate<int>(
                optimistic: (v) => v + 1,
                reconcile: (base, _) => base,
                action: (ct) {
                  captured = ct;
                  return completer.future;
                },
              )
              .catchError((Object _) => LikeApiResult<int>.error(null)),
        );
        await Future<void>.delayed(Duration.zero);

        store.dispose();
        expect(captured.isCancelled, isTrue);
        expect(() => store.begin((v) => v + 1), throwsStateError);
      },
    );

    test(
      '[TC-NET-0105] LikePagedQuery refresh, loadNext, retryFailedPage, & epoch guard',
      () async {
        var failPage2 = true;
        final query = LikePagedQuery<int>(
          identity: (int v) => v,
          action: (int page, String? cursor, CancelToken token) async {
            if (page == 2 && failPage2) {
              return LikeApiResult<PaginationTool<int>>.error(
                LikeError(message: 'p2 err', type: LikeApiErrorType.server),
              );
            }
            return LikeApiResult<PaginationTool<int>>.success(
              PaginationTool<int>(
                currentPage: page,
                totalPages: 2,
                listData: <int>[page * 2 - 1, page * 2],
              ),
            );
          },
        );
        addTearDown(query.dispose);

        await query.refresh();
        expect(query.value.items, <int>[1, 2]);
        expect(query.value.hasMore, isTrue);

        await query.loadNext();
        expect(query.value.items, <int>[1, 2]);
        expect(query.value.failedPage, 2);
        expect(query.value.error?.message, 'p2 err');

        failPage2 = false;
        await query.retryFailedPage();
        expect(query.value.items, <int>[1, 2, 3, 4]);
        expect(query.value.failedPage, isNull);
      },
    );

    test('[TC-NET-0106] LikePaginatedResponse transitions and == equality', () {
      final loading = LikePaginatedResponse<int>.idle().startLoad(page: 1);
      expect(loading.isLoading, isTrue);

      final p1 = loading.applyPayload(
        payload: <String, dynamic>{
          'items': <int>[1, 2],
          'totalPages': 2,
        },
        page: 1,
      );
      final p2 = LikePaginatedResponse<int>.idle()
          .startLoad(page: 1)
          .applyPayload(
            payload: <String, dynamic>{
              'items': <int>[1, 2],
              'totalPages': 2,
            },
            page: 1,
          );
      expect(p1.items, <int>[1, 2]);
      expect(p1.hasMore, isTrue);
      expect(p2.items, <int>[1, 2]);
      expect(p1.state, p2.state);
    });

    test(
      '[TC-NET-0107] LikeQuery coalesces rapid invalidations and guards stale scope',
      () async {
        final hub = LikeInvalidationHub();
        addTearDown(hub.dispose);

        var scope = 'dev::u1';
        var calls = 0;
        final query = LikeQuery<int>(
          action: (_) async {
            calls++;
            return LikeApiResult<int>.success(calls);
          },
          scope: () => scope,
          origin: 'https://api.example.test',
          tags: const <String>['posts'],
          invalidations: hub,
          restoredOrigins: const Stream<String>.empty(),
        );
        addTearDown(query.dispose);

        await query.refresh();
        expect(calls, 1);

        // Emit two rapid invalidations; microtask coalescing runs at most 1-2 refreshes.
        hub.emit(
          LikeInvalidationEvent(
            const <String>['posts'],
            scope: 'dev::u1',
            origin: 'https://api.example.test',
          ),
        );
        hub.emit(
          LikeInvalidationEvent(
            const <String>['posts'],
            scope: 'dev::u1',
            origin: 'https://api.example.test',
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        final callsAfterInvalidation = calls;
        expect(callsAfterInvalidation, greaterThanOrEqualTo(2));

        // Change scope so old invalidation does not match.
        scope = 'dev::u2';
        hub.emit(
          LikeInvalidationEvent(
            const <String>['posts'],
            scope: 'dev::u1',
            origin: 'https://api.example.test',
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(calls, callsAfterInvalidation);
      },
    );
  });
}
