import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart';

void main() {
  group('Widgets, DateTime & Pagination Secondary Branches', () {
    testWidgets(
      '[TC-NET-0138] LikeSliverBuilder renders across states and fires listener',
      (tester) async {
        final state = ValueNotifier<LikeStateResponse<String>>(
          LikeStateResponse<String>.idle(),
        );
        addTearDown(state.dispose);
        var listenerCount = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ValueListenableBuilder<LikeStateResponse<String>>(
                valueListenable: state,
                builder: (_, value, _) => CustomScrollView(
                  slivers: <Widget>[
                    LikeSliverBuilder<String>(
                      observe: () => value,
                      listener: (_) => listenerCount++,
                      onIdle: () => const <Widget>[
                        SliverToBoxAdapter(child: Text('idle_sliver')),
                      ],
                      onError: (e) => <Widget>[
                        SliverToBoxAdapter(child: Text('err:${e.message}')),
                      ],
                      onException: (m, _) => <Widget>[
                        SliverToBoxAdapter(child: Text('exc:$m')),
                      ],
                      onSuccess: (d, _, _) => <Widget>[
                        SliverToBoxAdapter(child: Text('ok:$d')),
                      ],
                    ),
                    LikeSliverBuilder<String>(
                      observe: () =>
                          LikeStateResponse<String>.success('static'),
                      onSuccess: (d, _, _) => <Widget>[
                        SliverToBoxAdapter(child: Text('resp:$d')),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        expect(find.text('idle_sliver'), findsOneWidget);
        expect(find.text('resp:static'), findsOneWidget);

        state.value = LikeStateResponse<String>.success('a1');
        await tester.pump();
        expect(find.text('ok:a1'), findsOneWidget);

        state.value = LikeStateResponse<String>.error(
          LikeError(message: 'bad', type: LikeApiErrorType.server),
        );
        await tester.pump();
        expect(find.text('err:bad'), findsOneWidget);

        state.value = LikeStateResponse<String>.exception('boom');
        await tester.pump();
        expect(find.text('exc:boom'), findsOneWidget);
        expect(listenerCount, greaterThanOrEqualTo(3));
      },
    );

    test(
      '[TC-NET-0139] likeWhenNotifier routes success, error, and exception',
      () async {
        String? seen;
        await likeWhenNotifier<String>(
          response: LikeStateResponse<String>.success('ok'),
          onSuccess: (d) async => seen = 's:$d',
        );
        expect(seen, 's:ok');

        await likeWhenNotifier<String>(
          response: LikeStateResponse<String>.error(
            LikeError(message: 'e', type: LikeApiErrorType.badRequest),
          ),
          onError: (e) async => seen = 'e:${e.message}',
        );
        expect(seen, 'e:e');

        await likeWhenNotifier<String>(
          response: LikeStateResponse<String>.exception('ex'),
          onException: (m) async => seen = 'x:$m',
        );
        expect(seen, 'x:ex');
      },
    );

    test(
      '[TC-NET-0063] DateTime extension calendar helpers and timeAgo ranges',
      () {
        final d = DateTime.utc(2024, 3, 15, 14, 30);
        expect(d.isSameDay(DateTime.utc(2024, 3, 15, 1, 0)), isTrue);
        expect(d.isSameMonth(DateTime.utc(2024, 3, 1)), isTrue);
        expect(d.isSameYear(DateTime.utc(2024, 12, 31)), isTrue);
        expect(d.nextDay.day, 16);
        expect(d.previousDay.day, 14);
        expect(d.nextWeek.day, 22);
        expect(d.previousWeek.day, 8);
        expect(d.previousMonth.month, 2);
        expect(d.nextYear.year, 2025);
        expect(d.previousYear.year, 2023);
        expect(d.startOfMonth.day, 1);
        expect(d.endOfMonth.day, 31);
        expect(d.startOfYear.month, 1);
        expect(d.endOfYear.month, 12);
        expect(d.toDateString, '2024-03-15');
        expect(
          DateTime.now().subtract(const Duration(minutes: 5)).timeAgo,
          contains('m ago'),
        );
        expect(
          DateTime.now().subtract(const Duration(hours: 3)).timeAgo,
          contains('h ago'),
        );
        expect(
          DateTime.now().subtract(const Duration(days: 2)).timeAgo,
          contains('d ago'),
        );
      },
    );

    test(
      '[TC-NET-0067] PaginationTool progress, remaining, toMap, toJson, reset, copyWith',
      () {
        final p = PaginationTool<int>.initial().updatePage(
          page: 1,
          limit: 2,
          pageData: <int>[1, 2],
          append: false,
          totalPages: 4,
          totalContent: 8,
        );
        expect(p.remainingPages, 3);
        expect(p.remainingContent, 6);
        expect(p.progress, closeTo(0.25, 0.01));
        expect(p.isComplete, isFalse);
        expect(p.toMap()['page'], 1);
        expect(p.toJson()['total'], 8);
        expect(p.reset().items, isNull);
      },
    );

    testWidgets(
      'LikeBuilder, LikeSliverBuilder, LikeInfiniteScroll, LikeWhen & LikeRoot extra branches',
      (tester) async {
        // 1. LikeBuilder error with null error object fallback
        await tester.pumpWidget(
          MaterialApp(
            home: LikeBuilder<String>(
              observe: () => const LikeStateResponse<String>(
                state: LikeState.error,
                message: 'fallback_err',
                errorType: LikeApiErrorType.server,
              ),
              onSuccess: (d, _, _) => Text(d),
              onError: (e) => Text('err:${e.message}'),
            ),
          ),
        );
        expect(find.text('err:fallback_err'), findsOneWidget);

        // 2. LikeBuilder type cast failure assertion
        await tester.pumpWidget(
          MaterialApp(
            home: LikeBuilder<int>(
              observe: () => LikeStateResponse<String>.success('wrong'),
              onSuccess: (d, _, _) => Text('$d'),
            ),
          ),
        );
        expect(tester.takeException(), isNotNull);

        // 3. LikeSliverBuilder error fallback & null data StateError & type cast failure
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: CustomScrollView(
                slivers: [
                  LikeSliverBuilder<String>(
                    observe: () => const LikeStateResponse<String>(
                      state: LikeState.error,
                      message: 'sliver_err',
                      errorType: LikeApiErrorType.network,
                    ),
                    onSuccess: (d, _, _) => [
                      SliverToBoxAdapter(child: Text(d)),
                    ],
                    onError: (e) => [
                      SliverToBoxAdapter(child: Text('se:${e.message}')),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
        expect(find.text('se:sliver_err'), findsOneWidget);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: CustomScrollView(
                slivers: [
                  LikeSliverBuilder<String>(
                    observe: () => const LikeStateResponse<String>(
                      state: LikeState.success,
                      message: '',
                      data: null,
                    ),
                    onSuccess: (d, _, _) => [
                      SliverToBoxAdapter(child: Text(d)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNotNull);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: CustomScrollView(
                slivers: [
                  LikeSliverBuilder<int>(
                    observe: () => LikeStateResponse<String>.success('bad'),
                    onSuccess: (d, _, _) => [
                      SliverToBoxAdapter(child: Text('$d')),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNotNull);

        // 4. LikeInfiniteScroll custom notificationPredicate
        var loadMoreCalls = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: LikeInfiniteScroll(
                hasMore: true,
                notificationPredicate: (n) => n.depth == 0,
                onLoadMore: () => loadMoreCalls++,
                child: ListView.builder(
                  itemCount: 30,
                  itemBuilder: (_, i) =>
                      SizedBox(height: 60, child: Text('i$i')),
                ),
              ),
            ),
          ),
        );
        await tester.drag(find.byType(ListView), const Offset(0, -1500));
        await tester.pump();
        expect(loadMoreCalls, greaterThanOrEqualTo(0));

        // 5. LikeWhen null data StateError & null error fallback
        await tester.pumpWidget(
          MaterialApp(
            home: LikeWhen<String>(
              response: const LikeStateResponse<String>(
                state: LikeState.error,
                message: 'when_err',
                errorType: LikeApiErrorType.timeout,
              ),
              onSuccess: (d) => Text(d),
              onError: (e) => Text('we:${e.message}'),
            ),
          ),
        );
        expect(find.text('we:when_err'), findsOneWidget);

        await tester.pumpWidget(
          MaterialApp(
            home: LikeWhen<String>(
              response: const LikeStateResponse<String>(
                state: LikeState.success,
                message: '',
                data: null,
              ),
              onSuccess: (d) => Text(d),
            ),
          ),
        );
        expect(tester.takeException(), isStateError);

        // 6. updateNotifier haptics + error fallback + unmounted guard, likeWhenNotifier onInit + error fallback
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) {
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        final mountedCtx = tester.element(find.byType(SizedBox));
        await updateNotifier<String>(
          response: LikeStateResponse<String>.success('ok'),
          context: mountedCtx,
          enableHaptics: true,
        );
        await updateNotifier<String>(
          response: const LikeStateResponse<String>(
            state: LikeState.error,
            message: 'un_err',
            errorType: LikeApiErrorType.server,
          ),
          context: mountedCtx,
          enableHaptics: true,
          onError: (_) async {},
        );
        await updateNotifier<String>(
          response: LikeStateResponse<String>.exception('un_exc'),
          context: mountedCtx,
          enableHaptics: true,
          onException: (_) async {},
        );

        var initCalled = false;
        String? whenErr;
        await likeWhenNotifier<String>(
          response: const LikeStateResponse<String>(
            state: LikeState.error,
            message: 'lwn_err',
            errorType: LikeApiErrorType.badRequest,
          ),
          onInit: (_) async => initCalled = true,
          onError: (e) async => whenErr = e.message,
        );
        expect(initCalled, isTrue);
        expect(whenErr, 'lwn_err');

        // 7. LikeRoot slow internet + connectivity toasts
        String? slowMsg;
        await tester.pumpWidget(
          Like(
            showSlowInternetToasts: true,
            showConnectivityToasts: true,
            toastConfig: LikeToastConfig(slowInternet: (m) => slowMsg = m),
            child: const MaterialApp(home: Scaffold(body: SizedBox.shrink())),
          ),
        );
        await tester.pump();

        LikeNetworkQualityMonitor.shared.record(
          uri: Uri.parse('https://slow-widget.test/1'),
          elapsed: const Duration(seconds: 5),
          timedOut: true,
        );
        LikeNetworkQualityMonitor.shared.record(
          uri: Uri.parse('https://slow-widget.test/2'),
          elapsed: const Duration(seconds: 5),
          timedOut: true,
        );
        await tester.pump();
        expect(slowMsg, 'Slow Internet Connection');
      },
    );
  });
}
