import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart';

void main() {
  group('LikeSliverBuilder (MOD-NET-0083)', () {
    testWidgets(
      '[TC-NET-0138] LikeSliverBuilder renders SliverMainAxisGroup across states',
      (tester) async {
        final state = ValueNotifier<LikeStateResponse<String>>(
          LikeStateResponse<String>.loading(),
        );
        addTearDown(state.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ValueListenableBuilder<LikeStateResponse<String>>(
                valueListenable: state,
                builder: (_, value, _) => CustomScrollView(
                  slivers: <Widget>[
                    LikeSliverBuilder<String>(
                      observe: () => value,
                      onLoading: () => const <Widget>[
                        SliverToBoxAdapter(child: Text('loading_sliver')),
                      ],
                      onSuccess: (data, _, _) => <Widget>[
                        SliverToBoxAdapter(child: Text('ok:$data')),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        expect(find.text('loading_sliver'), findsOneWidget);

        state.value = LikeStateResponse<String>.success('ready');
        await tester.pump();
        expect(find.text('ok:ready'), findsOneWidget);
      },
    );
  });
}
