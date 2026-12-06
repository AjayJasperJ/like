import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart';

void main() {
  group('LikeBuilder (MOD-NET-0079)', () {
    testWidgets(
      '[TC-NET-0133] LikeBuilder rebuilds on state changes and fires listener post-frame',
      (tester) async {
        final state = ValueNotifier<LikeStateResponse<String>>(
          LikeStateResponse<String>.success('a1'),
        );
        addTearDown(state.dispose);

        var builds = 0;
        var listenerCalls = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: ValueListenableBuilder<LikeStateResponse<String>>(
              valueListenable: state,
              builder: (_, value, _) => LikeBuilder<String>.listener(
                observe: () => value,
                listener: (_) => listenerCalls++,
                onSuccess: (data, _, _) {
                  builds++;
                  return Text(data);
                },
              ),
            ),
          ),
        );
        expect(builds, 1);
        expect(find.text('a1'), findsOneWidget);

        state.value = LikeStateResponse<String>.success('a2');
        await tester.pump();
        expect(builds, 2);
        expect(listenerCalls, greaterThanOrEqualTo(1));

        state.value = LikeStateResponse<String>.success('b1');
        await tester.pump();
        expect(builds, 3);
        expect(find.text('b1'), findsOneWidget);
      },
    );

    testWidgets(
      '[TC-NET-0134] LikeBuilder throws StateError on null success data',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: LikeBuilder<String>(
              observe: () => const LikeStateResponse<String>(
                state: LikeState.success,
                message: '',
                data: null,
              ),
              onSuccess: (data, _, _) => Text(data),
            ),
          ),
        );
        expect(tester.takeException(), isA<StateError>());
      },
    );
  });
}
