import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/testing.dart';

import 'support/hive_test_harness.dart';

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

  group('LikePaginatedResponse Expanded Coverage', () {
    test(
      '[TC-NET-0106] LikePaginatedResponse applyCursorPayload, applyError, applyException, copyWith, toInitState',
      () {
        final loading = LikePaginatedResponse<int>.loading(pageSize: 2);
        expect(loading.isLoading, isTrue);

        final c1 = loading.applyCursorPayload(
          payload: <String, dynamic>{
            'items': <int>[1, 2],
            'nextCursor': 'n2',
            'hasNext': true,
          },
          refresh: true,
        );
        expect(c1.isCursorMode, isTrue);
        expect(c1.nextCursor, 'n2');

        final err = c1.applyError(
          LikeError(message: 'fail', type: LikeApiErrorType.server),
          page: 2,
        );
        expect(err.loadMoreResponse.isError, isTrue);

        final exc = c1.applyException('boom', page: 2);
        expect(exc.loadMoreResponse.isException, isTrue);

        final reset = c1.toInitState();
        expect(reset.isIdle, isTrue);
      },
    );
  });
}
