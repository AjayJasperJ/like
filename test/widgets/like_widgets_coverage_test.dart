import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart';
import 'package:like/src/services/like_utils.dart';

void main() {
  group(
    'Widgets Coverage (LikeBuilder, LikeSliverBuilder, LikeWhen, updateNotifier, LikeRoot)',
    () {
      testWidgets(
        'LikeBuilder with buildWhen, selector, error, exception, idle, loading, SWR',
        (tester) async {
          final state = ValueNotifier<LikeStateResponse<String>>(
            LikeStateResponse.idle(),
          );
          var builds = 0;

          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: ValueListenableBuilder<LikeStateResponse<String>>(
                  valueListenable: state,
                  builder: (_, value, _) => LikeBuilder<String>(
                    observe: () => value,
                    onIdle: () => const Text('idle'),
                    onLoading: () => const Text('loading'),
                    onSuccess: (data, isRefreshing, isSwr) {
                      builds++;
                      return Text('$data:$isRefreshing:$isSwr');
                    },
                    onError: (err) => Text('err:${err.message}'),
                    onException: (msg, err) => Text('exc:$msg'),
                  ),
                ),
              ),
            ),
          );

          expect(find.text('idle'), findsOneWidget);

          state.value = LikeStateResponse.loading();
          await tester.pump();
          expect(find.text('loading'), findsOneWidget);

          state.value = LikeStateResponse.staleWhileRevalidate('cached');
          await tester.pump();
          expect(find.text('cached:false:true'), findsOneWidget);

          state.value = LikeStateResponse.refreshing('cached');
          await tester.pump();
          expect(find.text('cached:true:false'), findsOneWidget);

          state.value = LikeStateResponse.success('done');
          await tester.pump();
          expect(find.text('done:false:false'), findsOneWidget);

          state.value = LikeStateResponse.error(
            LikeError(message: 'bad', type: LikeApiErrorType.server),
          );
          await tester.pump();
          expect(find.text('err:bad'), findsOneWidget);

          state.value = LikeStateResponse.exception('crash');
          await tester.pump();
          expect(find.text('exc:crash'), findsOneWidget);

          expect(builds, greaterThanOrEqualTo(3));
          state.dispose();
        },
      );

      testWidgets(
        'LikeSliverBuilder idle, loading, success, error, exception',
        (tester) async {
          final state = ValueNotifier<LikeStateResponse<List<String>>>(
            LikeStateResponse.idle(),
          );

          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: ValueListenableBuilder<LikeStateResponse<List<String>>>(
                  valueListenable: state,
                  builder: (_, value, _) => CustomScrollView(
                    slivers: [
                      LikeSliverBuilder<List<String>>(
                        observe: () => value,
                        onIdle: () => [
                          const SliverToBoxAdapter(child: Text('s_idle')),
                        ],
                        onLoading: () => [
                          const SliverToBoxAdapter(child: Text('s_loading')),
                        ],
                        onSuccess: (items, isRefreshing, isSwr) => [
                          SliverToBoxAdapter(
                            child: Text(
                              's_ok:${items.length}:$isRefreshing:$isSwr',
                            ),
                          ),
                        ],
                        onError: (err) => [
                          SliverToBoxAdapter(
                            child: Text('s_err:${err.message}'),
                          ),
                        ],
                        onException: (msg, err) => [
                          SliverToBoxAdapter(child: Text('s_exc:$msg')),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );

          expect(find.text('s_idle'), findsOneWidget);

          state.value = LikeStateResponse.loading();
          await tester.pump();
          expect(find.text('s_loading'), findsOneWidget);

          state.value = LikeStateResponse.success(['a', 'b']);
          await tester.pump();
          expect(find.text('s_ok:2:false:false'), findsOneWidget);

          state.value = LikeStateResponse.error(
            LikeError(message: 'fail', type: LikeApiErrorType.server),
          );
          await tester.pump();
          expect(find.text('s_err:fail'), findsOneWidget);

          state.value = LikeStateResponse.exception('boom');
          await tester.pump();
          expect(find.text('s_exc:boom'), findsOneWidget);

          state.dispose();
        },
      );

      testWidgets('LikeWhen, updateNotifier, likeWhenNotifier', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  LikeWhen<String>(
                    response: LikeStateResponse.idle(),
                    onIdle: () => const Text('w_idle'),
                    onSuccess: (d) => Text(d),
                  ),
                  LikeWhen<String>(
                    response: LikeStateResponse.loading(),
                    onLoading: () => const Text('w_loading'),
                    onSuccess: (d) => Text(d),
                  ),
                  LikeWhen<String>(
                    response: LikeStateResponse.success('w_ok'),
                    onSuccess: (d) => Text(d),
                  ),
                  LikeWhen<String>(
                    response: LikeStateResponse.error(
                      LikeError(
                        message: 'w_err',
                        type: LikeApiErrorType.server,
                      ),
                    ),
                    onError: (e) => Text(e.message),
                    onSuccess: (d) => Text(d),
                  ),
                  LikeWhen<String>(
                    response: LikeStateResponse.exception('w_exc'),
                    onException: (m) => Text(m),
                    onSuccess: (d) => Text(d),
                  ),
                ],
              ),
            ),
          ),
        );

        expect(find.text('w_idle'), findsOneWidget);
        expect(find.text('w_loading'), findsOneWidget);
        expect(find.text('w_ok'), findsOneWidget);
        expect(find.text('w_err'), findsOneWidget);
        expect(find.text('w_exc'), findsOneWidget);

        var successCalled = false;
        var errorCalled = false;
        var excCalled = false;

        await updateNotifier<String>(
          response: LikeStateResponse.success('hi'),
          enableHaptics: false,
          onInit: (_) async {},
          onSuccess: (_) async => successCalled = true,
        );
        await updateNotifier<String>(
          response: LikeStateResponse.error(
            LikeError(message: 'e', type: LikeApiErrorType.server),
          ),
          enableHaptics: false,
          onError: (_) async => errorCalled = true,
        );
        await updateNotifier<String>(
          response: LikeStateResponse.exception('ex'),
          enableHaptics: false,
          onException: (_) async => excCalled = true,
        );
        expect(successCalled && errorCalled && excCalled, true);

        var silentSuccess = false;
        await likeWhenNotifier<String>(
          response: LikeStateResponse.success('silent'),
          onSuccess: (_) async => silentSuccess = true,
        );
        expect(silentSuccess, true);
      });

      testWidgets('Like root widget with devTool, toastConfig, slow quality', (
        tester,
      ) async {
        final slowMsgs = <String>[];
        await tester.pumpWidget(
          Like(
            showConnectivityToasts: true,
            showSlowInternetToasts: true,
            toastConfig: LikeToastConfig(slowInternet: slowMsgs.add),
            devTool: (child) => Directionality(
              textDirection: TextDirection.ltr,
              child: Banner(
                message: 'DEV',
                location: BannerLocation.topStart,
                child: child,
              ),
            ),
            child: const MaterialApp(home: Scaffold(body: Text('root_child'))),
          ),
        );
        await tester.pump();
        expect(find.text('root_child'), findsOneWidget);

        LikeNetworkQualityMonitor.shared.record(
          uri: Uri.parse('https://api.example.com/slow'),
          elapsed: const Duration(seconds: 5),
        );
        await tester.pump(const Duration(milliseconds: 20));
      });

      testWidgets(
        'LikeCacheImage empty URL, IO path with borderRadius, LikeBuilder selector & didUpdateWidget, LikeUtils toasts',
        (tester) async {
          Like.help();
          Like.printRandomSuggestion();

          final s1 = ValueNotifier<LikeStateResponse<String>>(
            LikeStateResponse.idle(),
          );
          final s2 = ValueNotifier<LikeStateResponse<String>>(
            LikeStateResponse.success('from_s2'),
          );
          var useS2 = false;

          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Builder(
                  builder: (context) {
                    return Column(
                      children: [
                        const LikeCacheImage(
                          imageUrl: '   ',
                          width: 40,
                          height: 40,
                        ),
                        LikeCacheImage(
                          imageUrl: 'http://127.0.0.1:1/avatar.png',
                          width: 50,
                          height: 50,
                          memCacheWidth: 100,
                          memCacheHeight: 100,
                          borderRadius: BorderRadius.circular(8),
                          color: Colors.red,
                          placeholder: (_, _) => const Text('img_loading'),
                          errorWidget: (_, _, _) => const Text('img_err'),
                        ),
                        ValueListenableBuilder<LikeStateResponse<String>>(
                          valueListenable: useS2 ? s2 : s1,
                          builder: (_, value, _) => LikeBuilder<String>(
                            observe: () => value,
                            onSuccess: (d, _, _) => Text('b:$d'),
                            onError: (e) => Text('b_err:${e.message}'),
                          ),
                        ),
                        LikeBuilder<String>(
                          observe: () => LikeStateResponse.success('direct'),
                          onSuccess: (d, _, _) => Text('direct:$d'),
                        ),
                        ElevatedButton(
                          onPressed: () {
                            LikeUtils.showToast(
                              message: 'hi',
                              submessage: 'sub',
                              type: LikeToastStyle.info,
                              context: context,
                            );
                            LikeUtils.notifyCacheUse(context);
                            LikeUtils.notifySwrUse(context);
                          },
                          child: const Text('toast_btn'),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          );

          expect(find.byIcon(Icons.error_outline), findsOneWidget);
          expect(find.text('direct:direct'), findsOneWidget);

          await tester.tap(find.text('toast_btn'));
          await tester.pump();

          s1.value = LikeStateResponse.success('abc');
          await tester.pump();
          expect(find.text('b:abc'), findsOneWidget);

          s1.value = LikeStateResponse.success('xyz');
          await tester.pump();
          expect(find.text('b:xyz'), findsOneWidget);

          // Switch observed state via didUpdateWidget
          useS2 = true;
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: LikeBuilder<String>(
                  observe: () => s2.value,
                  onSuccess: (d, _, _) => Text('b:$d'),
                ),
              ),
            ),
          );
          await tester.pump();
          expect(find.text('b:from_s2'), findsOneWidget);

          s1.dispose();
          s2.dispose();
        },
      );

      testWidgets('LikeBuilder, LikeSliverBuilder & Like(authConfig)', (
        tester,
      ) async {
        final ns = ValueNotifier<LikeStateResponse<String>>(
          LikeStateResponse.success('init_ns'),
        );
        final sl = ValueNotifier<LikeStateResponse<String>>(
          LikeStateResponse.success('abc'),
        );
        final listenerEvents = <LikeStateResponse<dynamic>>[];

        await tester.pumpWidget(
          Like(
            showConnectivityToasts: true,
            toastConfig: LikeToastConfig(
              connected: (_) {},
              disconnected: (_) {},
            ),
            authConfig: LikeAuthConfig(
              getToken: () async => 'tok',
              refreshToken: () async => 'tok2',
              onLogout: ({bool force = false, int? statusCode}) async {},
              getApiKey: () async => 'key',
            ),
            child: MaterialApp(
              home: Scaffold(
                body: ListenableBuilder(
                  listenable: Listenable.merge([ns, sl]),
                  builder: (_, _) => CustomScrollView(
                    slivers: [
                      SliverToBoxAdapter(
                        child: Column(
                          children: [
                            LikeBuilder<String>(
                              observe: () => ns.value,
                              onSuccess: (d, _, _) => Text('nb:$d'),
                            ),
                            LikeBuilder<String>(
                              observe: () => ns.value,
                              listener: listenerEvents.add,
                              onSuccess: (d, _, _) => Text('nbf:$d'),
                            ),
                            LikeBuilder<String>(
                              observe: () => LikeStateResponse.success('rb_ok'),
                              onSuccess: (d, _, _) => Text('rb:$d'),
                            ),
                          ],
                        ),
                      ),
                      LikeSliverBuilder<String>(
                        observe: () => sl.value,
                        onSuccess: (d, _, _) => [
                          SliverToBoxAdapter(child: Text('nsl:$d')),
                        ],
                      ),
                      LikeSliverBuilder<String>(
                        observe: () => sl.value,
                        listener: listenerEvents.add,
                        onSuccess: (d, _, _) => [
                          SliverToBoxAdapter(child: Text('nslf:$d')),
                        ],
                      ),
                      LikeSliverBuilder<String>(
                        observe: () => LikeStateResponse.success('rsl_ok'),
                        onSuccess: (d, _, _) => [
                          SliverToBoxAdapter(child: Text('rsl:$d')),
                        ],
                      ),
                      LikeSliverBuilder<String>(
                        observe: () => LikeStateResponse.success('direct_sl'),
                        onSuccess: (d, _, _) => [
                          SliverToBoxAdapter(child: Text('dsl:$d')),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.text('nb:init_ns'), findsOneWidget);
        expect(find.text('nbf:init_ns'), findsOneWidget);
        expect(find.text('rb:rb_ok'), findsOneWidget);
        expect(find.text('nsl:abc'), findsOneWidget);
        expect(find.text('nslf:abc'), findsOneWidget);
        expect(find.text('rsl:rsl_ok'), findsOneWidget);
        expect(find.text('dsl:direct_sl'), findsOneWidget);

        sl.value = LikeStateResponse.success('xyz');
        await tester.pump();
        expect(find.text('nsl:xyz'), findsOneWidget);
        expect(find.text('nslf:xyz'), findsOneWidget);

        sl.value = LikeStateResponse.success('wxyz');
        await tester.pump();
        expect(find.text('nslf:wxyz'), findsOneWidget);

        ns.dispose();
        sl.dispose();
      });
    },
  );
}
