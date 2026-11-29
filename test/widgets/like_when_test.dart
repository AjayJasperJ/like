import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart';

import '../support/test_fixtures.dart';

void main() {
  group('LikeWhen & updateNotifier (MOD-NET-0084)', () {
    testWidgets(
      '[TC-NET-0139] updateNotifier checks context.mounted and routes states',
      (tester) async {
        late BuildContext captured;
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) {
                captured = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        );

        String? seen;
        await updateNotifier<String>(
          response: LikeStateResponse<String>.success('done'),
          context: captured,
          enableHaptics: false,
          onSuccess: (d) async => seen = d,
        );
        expect(seen, 'done');

        await tester.pumpWidget(const SizedBox.shrink());
        seen = null;
        await updateNotifier<String>(
          response: LikeStateResponse<String>.success('after_unmount'),
          context: captured,
          enableHaptics: false,
          onSuccess: (d) async => seen = d,
        );
        expect(seen, isNull);
      },
    );

    testWidgets('[TC-NET-0140] LikeWhen routes all 7 LikeState values', (
      tester,
    ) async {
      for (final resp in TestFixtures.widgetStateSequence()) {
        await tester.pumpWidget(
          MaterialApp(
            home: LikeWhen<String>(
              response: resp,
              onIdle: () => const Text('idle'),
              onLoading: () => const Text('loading'),
              onSuccess: (d) => Text('success:$d'),
              onError: (e) => Text('error:${e.message}'),
              onException: (m) => Text('exception:$m'),
            ),
          ),
        );
      }
      expect(find.text('exception:boom'), findsOneWidget);
    });
  });
}
