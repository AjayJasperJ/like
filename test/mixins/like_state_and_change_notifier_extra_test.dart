import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/testing.dart';

import '../support/hive_test_harness.dart';
import '../support/test_fixtures.dart';

class _FullChangeNotifier extends ChangeNotifier with LikeChangeNotifier {}

void main() {
  final harness = HiveTestHarness();

  setUp(() async {
    await harness.setUp();
    LikeConnectivityManager().debugConfigure(
      interfaceCheck: () async => <ConnectivityResult>[ConnectivityResult.wifi],
      internetCheck: (_, _) async => true,
      serverCheck: (_, _, _) async => true,
    );
  });

  tearDown(() async {
    await harness.tearDown();
  });

  group('LikeChangeNotifier Expanded Coverage (MOD-NET-0045)', () {
    test(
      '[TC-NET-0090] LikeChangeNotifier keyed responses, paginated responses, cursor, and run/runState',
      () async {
        final vm = _FullChangeNotifier();
        addTearDown(vm.dispose);

        // Keyed LikeStateResponse
        expect(vm.stateOf<String>('r1').isIdle, isTrue);
        await vm.loadState<String>(
          key: 'r1',
          action: (_, _) async => LikeStateResponse<String>.success('val1'),
        );
        expect(vm.stateOf<String>('r1').data, 'val1');

        await vm.load<String>(
          key: 'r2',
          action: (_, _) async => LikeApiResult<String>.success('val2'),
        );
        expect(vm.stateOf<String>('r2').data, 'val2');

        // Keyed LikePaginatedResponse (page mode)
        await vm.loadPaged<int>(
          key: 'p1',
          page: 1,
          pageSize: 2,
          action: (page, limit, _) async =>
              TestFixtures.paginatedMap(page: page),
          itemExtractor: (dynamic d) =>
              (d as List<dynamic>).map((e) => (e as Map)['id'] as int).toList(),
        );
        expect(vm.pagedOf<int>('p1').items, <int>[1, 2]);

        // Keyed LikePaginatedResponse (cursor mode)
        await vm.loadCursor<int>(
          key: 'c1',
          pageSize: 2,
          action: (cursor, limit, _) async => TestFixtures.paginatedMap(
            page: 1,
            nextCursor: 'cur_2',
            hasNext: true,
          ),
          itemExtractor: (dynamic d) =>
              (d as List<dynamic>).map((e) => (e as Map)['id'] as int).toList(),
        );
        expect(vm.pagedOf<int>('c1').nextCursor, 'cur_2');

        // Error + cancel paths in run
        await vm.run<String>(
          state: vm.stateOf<String>('r3'),
          onUpdate: (next) => vm.putState('r3', next),
          action: (_, _) async => throw DioException(
            requestOptions: RequestOptions(path: '/x'),
            type: DioExceptionType.cancel,
          ),
        );
        expect(vm.stateOf<String>('r3').isIdle, isTrue);

        vm.reset('r1', 'cleared');
        expect(vm.stateOf<String>('r1').isIdle, isTrue);

        // pagedOf after reset preserves idle message
        vm.reset('p1', 'pag_cleared');
        expect(
          vm.pagedOf<String>('p1').response.message,
          'pag_cleared',
        );

        // Paginated error, cancelled, LikeStateResponse error, Dio cancel, and exception branches
        var pag = LikePaginatedResponse<int>.idle(pageSize: 2);
        pag = await vm.runPaged<int>(
          state: pag,
          onUpdate: (n) => pag = n,
          key: 'pf_1',
          action: (_, _, _) async => LikeApiResult<List<int>>.error(
            LikeError(message: 'stop', type: LikeApiErrorType.cancelled),
          ),
        );
        expect(pag.isIdle, isTrue);

        pag = await vm.runPaged<int>(
          state: pag,
          onUpdate: (n) => pag = n,
          key: 'pf_1',
          action: (_, _, _) async => LikeStateResponse<List<int>>.error(
            LikeError(message: 'sr_err', type: LikeApiErrorType.server),
          ),
        );
        expect(pag.isError, isTrue);

        pag = await vm.runPaged<int>(
          state: pag,
          onUpdate: (n) => pag = n,
          key: 'pf_1',
          action: (_, _, _) async => LikeStateResponse<List<int>>.error(
            LikeError(message: 'sr_cancel', type: LikeApiErrorType.cancelled),
          ),
        );
        expect(pag.isError, isTrue);

        pag = await vm.runPaged<int>(
          state: pag,
          onUpdate: (n) => pag = n,
          key: 'pf_1',
          action: (_, _, _) async => throw DioException.requestCancelled(
            requestOptions: RequestOptions(path: '/pag'),
            reason: 'user',
          ),
        );
        expect(pag.isError, isTrue);

        pag = await vm.runPaged<int>(
          state: pag,
          onUpdate: (n) => pag = n,
          key: 'pf_1',
          action: (_, _, _) async => throw StateError('pag_boom'),
        );
        expect(pag.isException, isTrue);

        // runState branches: skip, disableRequestCancellation, refreshing/loading fallback, cancelled result, post-dispose
        var fSnap = LikeStateResponse<String>.success('cached');
        final skipped = await vm.runState<String>(
          key: 'f_skip',
          ars: const LikeARS(skip: true),
          previousState: fSnap,
          onUpdate: (n) => fSnap = n,
          action: (_, _) async => LikeStateResponse<String>.success('new'),
        );
        expect(skipped.data, 'cached');

        final cancelledRes = await vm.runState<String>(
          key: 'f_cancel',
          ars: const LikeARS(refresh: true),
          disableRequestCancellation: true,
          previousState: LikeStateResponse<String>.refreshing('prev_ref'),
          onUpdate: (n) => fSnap = n,
          action: (_, _) async => LikeStateResponse<String>.error(
            LikeError(message: 'c', type: LikeApiErrorType.cancelled),
          ),
        );
        expect(cancelledRes.data, 'prev_ref');

        final loadingCancel = await vm.runState<String>(
          key: 'f_lcancel',
          previousState: LikeStateResponse<String>.loading(),
          onUpdate: (n) => fSnap = n,
          action: (_, _) async => LikeStateResponse<String>.error(
            LikeError(message: 'c', type: LikeApiErrorType.cancelled),
          ),
        );
        expect(loadingCancel.isIdle, isTrue);

        vm.dispose();
        final postDispose = await vm.runState<String>(
          key: 'after',
          onUpdate: (_) {},
          action: (_, _) async => LikeStateResponse<String>.success('nope'),
        );
        expect(postDispose.isIdle, isTrue);
      },
    );
  });
}
