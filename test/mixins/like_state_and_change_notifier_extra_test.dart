import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/testing.dart';

import '../support/hive_test_harness.dart';
import '../support/test_fixtures.dart';

class _FullStateMixin extends ChangeNotifier with LikeStateMixin {
  int reconnectCount = 0;
  final List<String> refreshes = <String>[];

  @override
  void onAutoRefresh(String path) {
    refreshes.add(path);
    super.onAutoRefresh(path);
  }

  @override
  Future<void> onReconnect() async {
    reconnectCount++;
    await super.onReconnect();
  }
}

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

  group('LikeStateMixin Expanded Coverage (MOD-NET-0047)', () {
    test(
      '[TC-NET-0094] LikeStateMixin fetch, pipeline binding, syncWith, and dispose',
      () async {
        final vm = _FullStateMixin();
        var state = LikeStateResponse<Map<String, dynamic>>.idle();

        // fetch() success + pipeline update
        final res = await vm.fetch<Map<String, dynamic>>(
          state: state,
          onUpdate: (next) => state = next,
          autoResync: true,
          mapper: (dynamic json) => Map<String, dynamic>.from(json as Map),
          action: (ct, ars) async =>
              LikeStateResponse<Map<String, dynamic>>.success(<String, dynamic>{
                'id': 1,
              }),
        );
        expect(res.isSuccess, isTrue);
        expect(state.data?['id'], 1);

        // fetch() with ars.skip == true
        final skipped = await vm.fetch<Map<String, dynamic>>(
          state: state,
          onUpdate: (next) => state = next,
          ars: const LikeARS(skip: true),
          action: (_, _) async =>
              LikeStateResponse<Map<String, dynamic>>.success(<String, dynamic>{
                'id': 2,
              }),
        );
        expect(skipped.data?['id'], 1);

        // fetch() exception handling
        final exc = await vm.fetch<Map<String, dynamic>>(
          state: state,
          onUpdate: (next) => state = next,
          action: (_, _) async => throw StateError('fetch_boom'),
        );
        expect(exc.isException, isTrue);

        // syncWith
        var synced = 0;
        vm.syncWith<Map<String, dynamic>>(
          endpoint: '/posts',
          action: () async => synced++,
          state: () => state,
          cancelToken: () => null,
        );

        LikeClient().notifyRefresh('/posts');
        LikeClient().notifySync('/posts', const <String, dynamic>{'id': 1});
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(vm.refreshes, contains('/posts'));
        expect(synced, greaterThanOrEqualTo(1));

        await vm.onReconnect();
        expect(vm.reconnectCount, 1);

        vm.dispose();
      },
    );
  });

  group('LikeChangeNotifier Expanded Coverage (MOD-NET-0045)', () {
    test(
      '[TC-NET-0090] LikeChangeNotifier keyed responses, paginated responses, cursor, and fetcher',
      () async {
        final vm = _FullChangeNotifier();
        addTearDown(vm.dispose);

        // Keyed LikeStateResponse
        expect(vm.getResponseByKey<String>('r1').isIdle, isTrue);
        await vm.fetchResponseByKey<String>(
          key: 'r1',
          action: (_, _) async => LikeStateResponse<String>.success('val1'),
        );
        expect(vm.getResponseByKey<String>('r1').data, 'val1');

        await vm.fetchResponseResultByKey<String>(
          key: 'r2',
          action: (_, _) async => LikeApiResult<String>.success('val2'),
        );
        expect(vm.getResponseByKey<String>('r2').data, 'val2');

        // Keyed LikePaginatedResponse (page mode)
        await vm.fetchPaginatedResponseByKey<int>(
          key: 'p1',
          page: 1,
          pageSize: 2,
          action: (page, limit, _) async =>
              TestFixtures.paginatedMap(page: page),
          itemExtractor: (dynamic d) =>
              (d as List<dynamic>).map((e) => (e as Map)['id'] as int).toList(),
        );
        expect(vm.getPaginatedResponseByKey<int>('p1').items, <int>[1, 2]);

        // Keyed LikePaginatedResponse (cursor mode)
        await vm.fetchPaginatedCursorResponseByKey<int>(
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
        expect(vm.getPaginatedResponseByKey<int>('c1').nextCursor, 'cur_2');

        // Error + cancel paths in fetcherResult
        await vm.fetchResponseResult<String>(
          state: vm.getResponseByKey<String>('r3'),
          onUpdate: (next) => vm.setResponseByKey('r3', next),
          action: (_, _) async => throw DioException(
            requestOptions: RequestOptions(path: '/x'),
            type: DioExceptionType.cancel,
          ),
        );
        expect(vm.getResponseByKey<String>('r3').isIdle, isTrue);

        vm.toInitState('r1', 'cleared');
        expect(vm.getResponseByKey<String>('r1').isIdle, isTrue);

        // getPaginatedResponseByKey after toInitState preserves idle message
        vm.toInitState('p1', 'pag_cleared');
        expect(
          vm.getPaginatedResponseByKey<String>('p1').response.message,
          'pag_cleared',
        );

        // Paginated error, cancelled, LikeStateResponse error, Dio cancel, and exception branches
        var pag = LikePaginatedResponse<int>.idle(pageSize: 2);
        pag = await vm.paginatedFetcher<int>(
          state: pag,
          onUpdate: (n) => pag = n,
          key: 'pf_1',
          action: (_) async => LikeApiResult<List<int>>.error(
            LikeError(message: 'stop', type: LikeApiErrorType.cancelled),
          ),
        );
        expect(pag.isIdle, isTrue);

        pag = await vm.paginatedFetcher<int>(
          state: pag,
          onUpdate: (n) => pag = n,
          key: 'pf_1',
          action: (_) async => LikeStateResponse<List<int>>.error(
            LikeError(message: 'sr_err', type: LikeApiErrorType.server),
          ),
        );
        expect(pag.isError, isTrue);

        pag = await vm.paginatedFetcher<int>(
          state: pag,
          onUpdate: (n) => pag = n,
          key: 'pf_1',
          action: (_) async => LikeStateResponse<List<int>>.error(
            LikeError(message: 'sr_cancel', type: LikeApiErrorType.cancelled),
          ),
        );
        expect(pag.isError, isTrue);

        pag = await vm.paginatedFetcher<int>(
          state: pag,
          onUpdate: (n) => pag = n,
          key: 'pf_1',
          action: (_) async => throw DioException.requestCancelled(
            requestOptions: RequestOptions(path: '/pag'),
            reason: 'user',
          ),
        );
        expect(pag.isError, isTrue);

        pag = await vm.paginatedFetcher<int>(
          state: pag,
          onUpdate: (n) => pag = n,
          key: 'pf_1',
          action: (_) async => throw StateError('pag_boom'),
        );
        expect(pag.isException, isTrue);

        // fetcher branches: skip, disableRequestCancellation, refreshing/loading fallback, cancelled result, post-dispose
        var fSnap = LikeStateResponse<String>.success('cached');
        final skipped = await vm.fetcher<String>(
          key: 'f_skip',
          ars: const LikeARS(skip: true),
          previousState: fSnap,
          onUpdate: (n) => fSnap = n,
          action: (_, _) async => LikeStateResponse<String>.success('new'),
        );
        expect(skipped.data, 'cached');

        final cancelledRes = await vm.fetcher<String>(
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

        final loadingCancel = await vm.fetcher<String>(
          key: 'f_lcancel',
          previousState: LikeStateResponse<String>.loading(),
          onUpdate: (n) => fSnap = n,
          action: (_, _) async => LikeStateResponse<String>.error(
            LikeError(message: 'c', type: LikeApiErrorType.cancelled),
          ),
        );
        expect(loadingCancel.isIdle, isTrue);

        vm.dispose();
        final postDispose = await vm.fetcher<String>(
          key: 'after',
          onUpdate: (_) {},
          action: (_, _) async => LikeStateResponse<String>.success('nope'),
        );
        expect(postDispose.isIdle, isTrue);
      },
    );

    test(
      'LikeChangeNotifier connectSocket, sendSocket, isSocketConnected, disconnectSocket & dispose',
      () async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        final receivedOnServer = <dynamic>[];
        server.transform(WebSocketTransformer()).listen((ws) {
          ws.listen((data) {
            receivedOnServer.add(data);
            ws.add('{"type":"chat","text":"echo"}');
          });
        });
        addTearDown(() => server.close(force: true));

        final vm = _FullChangeNotifier();
        final receivedOnClient = <dynamic>[];
        final connEvents = <bool>[];
        final msgCompleter = Completer<void>();

        await vm.connectSocket(
          url: 'ws://${server.address.address}:${server.port}/ws',
          pauseWhenBackgrounded: false,
          onConnectionChange: connEvents.add,
          onMessage: (event) {
            receivedOnClient.add(event);
            if (!msgCompleter.isCompleted) msgCompleter.complete();
          },
        );
        expect(vm.isSocketConnected(), isTrue);
        expect(vm.getSocket(), isNotNull);

        await vm.sendSocket({'type': 'chat', 'text': 'hi'});
        await msgCompleter.future.timeout(const Duration(seconds: 3));
        expect(receivedOnServer, isNotEmpty);
        expect(receivedOnClient.first, {'type': 'chat', 'text': 'echo'});
        expect(connEvents, contains(true));

        await vm.disconnectSocket();
        expect(vm.isSocketConnected(), isFalse);
        expect(vm.getSocket(), isNull);

        vm.dispose();
      },
    );
  });
}
