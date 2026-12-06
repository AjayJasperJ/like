import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/testing.dart';

import '../support/hive_test_harness.dart';
import '../support/test_fixtures.dart';

void main() {
  final harness = HiveTestHarness();

  tearDown(() async {
    await harness.tearDown();
  });

  group(
    'LikeCacheImage, LikeInfiniteScroll & Like Root (MOD-NET-0080..0082)',
    () {
      testWidgets(
        '[TC-NET-0135] LikeCacheImage renders error widget on blank URL',
        (tester) async {
          await tester.pumpWidget(
            const MaterialApp(
              home: Scaffold(body: LikeCacheImage(imageUrl: '   ')),
            ),
          );
          expect(find.byIcon(Icons.error_outline), findsOneWidget);
        },
      );

      testWidgets(
        '[TC-NET-0136] LikeInfiniteScroll triggers onLoadMore near bottom when hasMore',
        (tester) async {
          var loads = 0;
          var hasMore = true;

          Widget buildScroll() {
            return MaterialApp(
              home: Scaffold(
                body: LikeInfiniteScroll(
                  hasMore: hasMore,
                  threshold: 200,
                  onLoadMore: () => loads++,
                  child: ListView.builder(
                    itemCount: 30,
                    itemBuilder: (_, i) =>
                        SizedBox(height: 50, child: Text('item_$i')),
                  ),
                ),
              ),
            );
          }

          await tester.pumpWidget(buildScroll());
          await tester.drag(find.byType(ListView), const Offset(0, -1000));
          await tester.pump();
          expect(loads, greaterThan(0));

          final prev = loads;
          hasMore = false;
          await tester.pumpWidget(buildScroll());
          await tester.drag(find.byType(ListView), const Offset(0, -500));
          await tester.pump();
          expect(loads, prev);
        },
      );

      testWidgets(
        'LikeInfiniteScroll supports start and both loadMoreDirection',
        (tester) async {
          var startLoads = 0;
          final controller = ScrollController(initialScrollOffset: 400);
          addTearDown(controller.dispose);

          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: LikeInfiniteScroll(
                  threshold: 200,
                  loadMoreDirection: LikeLoadMoreDirection.start,
                  onLoadMore: () => startLoads++,
                  child: ListView.builder(
                    controller: controller,
                    itemCount: 30,
                    itemBuilder: (_, i) =>
                        SizedBox(height: 50, child: Text('start_item_$i')),
                  ),
                ),
              ),
            ),
          );

          // Scrolling forward toward end should NOT trigger start-only loader
          await tester.drag(find.byType(ListView), const Offset(0, -500));
          await tester.pump();
          expect(startLoads, 0);

          // Scrolling backward toward start within threshold SHOULD trigger
          await tester.drag(find.byType(ListView), const Offset(0, 800));
          await tester.pump();
          expect(startLoads, greaterThan(0));

          // Both direction triggers on both ends
          var bothLoads = 0;
          final bothController = ScrollController(initialScrollOffset: 300);
          addTearDown(bothController.dispose);

          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: LikeInfiniteScroll(
                  threshold: 200,
                  loadMoreDirection: LikeLoadMoreDirection.both,
                  onLoadMore: () => bothLoads++,
                  child: ListView.builder(
                    controller: bothController,
                    itemCount: 30,
                    itemBuilder: (_, i) =>
                        SizedBox(height: 50, child: Text('both_item_$i')),
                  ),
                ),
              ),
            ),
          );

          await tester.drag(find.byType(ListView), const Offset(0, 400));
          await tester.pump();
          final afterStart = bothLoads;
          expect(afterStart, greaterThan(0));

          await tester.drag(find.byType(ListView), const Offset(0, -1000));
          await tester.pump();
          expect(bothLoads, greaterThan(afterStart));
        },
      );

      testWidgets('[TC-NET-0137] Like root widget wraps child and devTool', (
        tester,
      ) async {
        await tester.runAsync(
          () => harness.setUp(
            initLikeService: true,
            config: TestFixtures.defaultTestConfig(offlineSyncEnabled: false),
          ),
        );
        LikeConnectivityManager().debugConfigure(
          interfaceCheck: () async => <ConnectivityResult>[
            ConnectivityResult.wifi,
          ],
          internetCheck: (_, _) async => true,
          serverCheck: (_, _, _) async => true,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Like(
              showConnectivityToasts: false,
              showSlowInternetToasts: false,
              devTool: (child) =>
                  KeyedSubtree(key: const Key('devtool'), child: child),
              child: const Scaffold(body: Text('home')),
            ),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();

        expect(find.byKey(const Key('devtool')), findsOneWidget);
        expect(find.text('home'), findsOneWidget);
      });
    },
  );
}
