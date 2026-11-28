import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:like/like.dart';

class _TestProvider extends ChangeNotifier with LikeChangeNotifier {}

class _CallbackAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options) handler;
  final List<RequestOptions> requests = [];

  _CallbackAdapter(this.handler);

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    requests.add(options);
    return handler(options);
  }
}

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('like_cn_full_test');
    Hive.init(tempDir.path);
  });

  tearDownAll(() async {
    await Hive.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('LikeChangeNotifier + LikeARS complete behavior', () {
    test('ARS skip, refresh, and checkAvailability transitions', () async {
      final provider = _TestProvider();
      addTearDown(provider.dispose);

      final state = provider.getByKey<String>('profile');
      final states = <LikeState>[];
      state.addListener(() => states.add(state.value.state));

      // 1. ars.skip: true does NOT skip when idle (no previous success data)
      var calls = 0;
      await provider.fetchResult<String>(
        state: state,
        ars: const LikeARS(skip: true),
        action: (ct, ars) async {
          calls++;
          return LikeApiResult<String>.success('v1');
        },
      );
      expect(calls, 1);
      expect(state.value.data, 'v1');
      expect(states, [LikeState.loading, LikeState.success]);

      // 2. ars.skip: true DOES skip when previous state is success with data
      states.clear();
      final skipped = await provider.fetchResult<String>(
        state: state,
        ars: const LikeARS(skip: true),
        action: (ct, ars) async {
          calls++;
          return LikeApiResult<String>.success('v2');
        },
      );
      expect(calls, 1);
      expect(skipped.data, 'v1');
      expect(states, isEmpty);

      // 3. ars.refresh: true emits refreshing('v1') -> success('v2')
      states.clear();
      await provider.fetchResult<String>(
        state: state,
        ars: const LikeARS(refresh: true),
        action: (ct, ars) async {
          calls++;
          return LikeApiResult<String>.success('v2');
        },
      );
      expect(calls, 2);
      expect(states, [LikeState.refreshing, LikeState.success]);
      expect(state.value.data, 'v2');

      // 4. ars.checkAvailability: true emits refreshing silently when data exists
      states.clear();
      await provider.fetchResult<String>(
        state: state,
        ars: const LikeARS(checkAvailability: true),
        action: (ct, ars) async {
          calls++;
          return LikeApiResult<String>.success('v3');
        },
      );
      expect(calls, 3);
      expect(states, [LikeState.refreshing, LikeState.success]);
      expect(state.value.data, 'v3');

      // 5. ars.refresh: true with no prior data falls back to loading()
      provider.toInitState('profile');
      states.clear();
      await provider.fetchResult<String>(
        state: state,
        ars: const LikeARS(refresh: true),
        action: (ct, ars) async => LikeApiResult<String>.success('fresh'),
      );
      expect(states, [LikeState.loading, LikeState.success]);
    });

    test('ARS swr: true with LikeClient cache updates LikeNotifierState and LikeStateResponse', () async {
      LikeConstants.apply(
        LikeConfig(
          projectName: 'cn_ars_swr_test',
          cacheEnabled: true,
          offlineSyncEnabled: false,
          disableFileLogging: true,
          silentConsole: true,
        ),
      );
      await Hive.openBox(LikeConstants.boxApiCache);
      await Hive.openBox(LikeConstants.boxCacheMetadata);
      await Hive.openBox(LikeConstants.boxEtags);

      final client = LikeClient.scoped(
        const LikeClientConfig(baseUrl: 'https://ars-swr.example'),
      );
      addTearDown(client.dispose);

      var serverVersion = 'A';
      Completer<ResponseBody>? delayed;
      client.dio.httpClientAdapter = _CallbackAdapter((options) async {
        if (delayed != null) {
          final c = delayed!;
          delayed = null;
          return c.future;
        }
        return ResponseBody.fromString(
          '{"v":"$serverVersion"}',
          200,
          headers: {
            Headers.contentTypeHeader: ['application/json'],
          },
        );
      });

      final provider = _TestProvider();
      addTearDown(provider.dispose);

      // Prime cache with A
      await provider.fetchResponseResultByKey<String>(
        key: 'swr_key',
        action: (ct, ars) => client
            .get('/swr', cancelToken: ct, ars: ars)
            .mapSync((d) => (d as Map)['v'] as String),
      );
      expect(provider.getResponseByKey<String>('swr_key').data, 'A');

      // Call B with swr: true -> returns cached A (SWR), then updates to B
      serverVersion = 'B';
      delayed = Completer<ResponseBody>();
      final swrRes = await provider.fetchResponseResultByKey<String>(
        key: 'swr_key',
        ars: const LikeARS(staleWhileRevalidate: true),
        action: (ct, ars) => client
            .get('/swr', cancelToken: ct, ars: ars)
            .mapSync((d) => (d as Map)['v'] as String),
      );
      expect(swrRes.state, LikeState.staleWhileRevalidate);
      expect(provider.getResponseByKey<String>('swr_key').data, 'A');

      delayed!.complete(
        ResponseBody.fromString(
          '{"v":"B"}',
          200,
          headers: {
            Headers.contentTypeHeader: ['application/json'],
          },
        ),
      );
      while (provider.getResponseByKey<String>('swr_key').data != 'B') {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(provider.getResponseByKey<String>('swr_key').isSuccess, isTrue);
      expect(provider.getResponseByKey<String>('swr_key').data, 'B');
    });

    test('CancelToken rotation, silent cancel revert, error/exception, and dispose cleanup', () async {
      final provider = _TestProvider();
      final state = provider.getByKey<String>('search');

      // Initial success data
      await provider.fetchResult<String>(
        state: state,
        action: (ct, ars) async => LikeApiResult<String>.success('initial'),
      );

      // Overlapping call A cancelled by B -> A's stale result ignored
      late CancelToken tokenA;
      final completerA = Completer<LikeApiResult<String>>();
      final futureA = provider.fetchResult<String>(
        state: state,
        ars: const LikeARS(refresh: true),
        action: (ct, ars) {
          tokenA = ct;
          return completerA.future;
        },
      );

      late CancelToken tokenB;
      final completerB = Completer<LikeApiResult<String>>();
      final futureB = provider.fetchResult<String>(
        state: state,
        ars: const LikeARS(refresh: true),
        action: (ct, ars) {
          tokenB = ct;
          return completerB.future;
        },
      );

      expect(tokenA.isCancelled, isTrue);
      completerA.complete(LikeApiResult<String>.success('stale-A'));
      await futureA;
      expect(state.value.isRefreshing, isTrue);

      completerB.complete(LikeApiResult<String>.success('fresh-B'));
      await futureB;
      expect(tokenB.isCancelled, isFalse);
      expect(state.value.data, 'fresh-B');

      // Explicit LikeApiErrorType.cancelled reverts refreshing back to success('fresh-B')
      final reverted = await provider.fetchResult<String>(
        state: state,
        ars: const LikeARS(refresh: true),
        action: (ct, ars) async => LikeApiResult<String>.error(
          LikeError(message: 'Cancelled', type: LikeApiErrorType.cancelled),
        ),
      );
      expect(reverted.isSuccess, isTrue);
      expect(state.value.isSuccess, isTrue);
      expect(state.value.data, 'fresh-B');

      // Unhandled exception produces LikeState.exception
      final exc = await provider.fetch<String>(
        state: state,
        action: (ct, ars) async => throw StateError('boom'),
      );
      expect(exc.isException, isTrue);
      expect(state.value.isException, isTrue);

      // Dispose cancels in-flight tokens and prevents further fetches
      final inFlight = Completer<LikeStateResponse<String>>();
      late CancelToken activeToken;
      final pending = provider.fetch<String>(
        state: state,
        action: (ct, ars) {
          activeToken = ct;
          return inFlight.future;
        },
      );
      expect(activeToken.isCancelled, isFalse);
      provider.dispose();
      expect(activeToken.isCancelled, isTrue);
      inFlight.complete(LikeStateResponse<String>.success('after-dispose'));
      await pending;
    });

    test('All keyed maps (states, responses, paginatedStates, keyedPaginatedResponses) and toInitState', () async {
      final provider = _TestProvider();
      addTearDown(provider.dispose);

      // keyedStates & keyedResponses
      await provider.fetchResult<int>(
        state: provider.getByKey<int>('n1'),
        action: (ct, ars) async => LikeApiResult<int>.success(10),
      );
      await provider.fetchResponseResultByKey<String>(
        key: 'r1',
        action: (ct, ars) async => LikeApiResult<String>.success('hello'),
      );
      provider.setResponseByKey<String>('r2', LikeStateResponse.success('manual'));

      // keyedPaginatedResponses (page + cursor)
      await provider.fetchPaginatedResponseByKey<String>(
        key: 'p1',
        page: 1,
        pageSize: 2,
        action: (page, limit, ct) async => const PaginationTool<String>(
          page: 1,
          contentLimit: 2,
          totalPages: 2,
          totalContent: 3,
          listData: ['a', 'b'],
        ),
      );
      await provider.fetchPaginatedCursorResponseByKey<String>(
        key: 'c1',
        pageSize: 2,
        refresh: true,
        action: (cursor, limit, ct) async => const PaginationTool<String>(
          cursorBased: true,
          nextCursor: 'next-1',
          hasNextOverride: true,
          listData: ['x', 'y'],
        ),
      );

      expect(provider.keyedStates.containsKey('n1'), isTrue);
      expect(provider.keyedResponses.keys, containsAll(['r1', 'r2']));
      expect(provider.keyedPaginatedResponses.keys, containsAll(['p1', 'c1']));

      // Single-key reset leaves other keys untouched
      provider.toInitState('r1');
      expect(provider.getResponseByKey<String>('r1').isIdle, isTrue);
      expect(provider.getResponseByKey<String>('r2').data, 'manual');

      // Global reset resets everything
      provider.toInitState();
      expect(provider.getByKey<int>('n1').value.isIdle, isTrue);
      expect(provider.getResponseByKey<String>('r2').isIdle, isTrue);
      expect(provider.getPaginatedResponseByKey<String>('p1').isIdle, isTrue);
      expect(provider.getPaginatedResponseByKey<String>('c1').isIdle, isTrue);
    });
  });
}
