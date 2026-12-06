import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart';
import 'package:like/testing.dart';

void main() {
  group(
    'Connectivity, Notifier & Sync Models (MOD-NET-0049, 0050, 0053, 0062)',
    () {
      test(
        '[TC-NET-0097] LikeConnectivityCheckResult treats null isServerAvailable as true',
        () {
          final webOnline = LikeConnectivityCheckResult(
            reason: LikeConnectivityCheckReason.manual,
            hasNetworkInterface: true,
            isInternetReachable: true,
            isServerAvailable: null,
            origin: 'https://api.example.test',
            timestamp: DateTime.now(),
          );
          expect(webOnline.hasConnection, isTrue);

          final serverDown = LikeConnectivityCheckResult(
            reason: LikeConnectivityCheckReason.manualServer,
            hasNetworkInterface: true,
            isInternetReachable: true,
            isServerAvailable: false,
            origin: 'https://api.example.test',
            timestamp: DateTime.now(),
          );
          expect(serverDown.hasConnection, isFalse);
        },
      );

      test(
        '[TC-NET-0098] LikeConnectivityTransition.isRestoration requires false -> true',
        () {
          final now = DateTime.now();
          expect(
            LikeConnectivityTransition(
              origin: 'https://a.test',
              previousAvailability: null,
              availability: true,
              timestamp: now,
            ).isRestoration,
            isFalse,
          );
          expect(
            LikeConnectivityTransition(
              origin: 'https://a.test',
              previousAvailability: false,
              availability: true,
              timestamp: now,
            ).isRestoration,
            isTrue,
          );
          final down = LikeConnectivityTransition(
            origin: 'https://a.test',
            previousAvailability: true,
            availability: false,
            timestamp: now,
          );
          expect(down.becameUnavailable, isTrue);
          expect(down.toString(), contains('LikeConnectivityTransition('));
        },
      );
    },
  );
}
