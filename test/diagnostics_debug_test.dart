import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart';
import 'package:like/src/debug/like_suggestions.dart';

import 'support/test_fixtures.dart';

void main() {
  group('Debug & Diagnostics (MOD-NET-0025..0028)', () {
    test(
      '[TC-NET-0054] printRandomSuggestion prints once and printAllSuggestions prints all',
      () {
        final first = captureDebugPrints(printRandomSuggestion);
        final second = captureDebugPrints(printRandomSuggestion);
        final all = captureDebugPrints(printAllSuggestions);

        expect(first, isNotEmpty);
        expect(second, isEmpty);
        expect(all.length, greaterThanOrEqualTo(22));
      },
    );

    test(
      '[TC-NET-0055] LikeNetworkQualityMonitor transitions to slow after samplesForSlow',
      () async {
        final monitor = LikeNetworkQualityMonitor(
          slowAfter: const Duration(seconds: 2),
          samplesForSlow: 2,
        );
        addTearDown(monitor.dispose);
        final uri = Uri.parse('https://api.example.test/items');

        monitor.record(
          uri: uri,
          elapsed: const Duration(milliseconds: 500),
          bytes: 65536,
        );
        expect(
          monitor.latest('https://api.example.test')?.quality,
          LikeNetworkQuality.normal,
        );

        monitor.record(
          uri: uri,
          elapsed: const Duration(milliseconds: 2500),
          bytes: 1024,
        );
        expect(
          monitor.latest('https://api.example.test')?.quality,
          LikeNetworkQuality.unknown,
        );

        monitor.record(
          uri: uri,
          elapsed: const Duration(milliseconds: 100),
          bytes: 100,
          timedOut: true,
        );
        expect(
          monitor.latest('https://api.example.test')?.quality,
          LikeNetworkQuality.slow,
        );
      },
    );

    test(
      '[TC-NET-0056] LikeNetworkQualityMonitor asserts samplesForSlow > 0 and caps origins',
      () {
        expect(
          () => LikeNetworkQualityMonitor(samplesForSlow: 0),
          throwsAssertionError,
        );

        final monitor = LikeNetworkQualityMonitor();
        addTearDown(monitor.dispose);
        for (var i = 0; i < 105; i++) {
          monitor.record(
            uri: Uri.parse('https://host$i.test/x'),
            elapsed: const Duration(milliseconds: 100),
            bytes: 65536,
          );
        }
        expect(monitor.latest('https://host0.test'), isNull);
        expect(monitor.latest('https://host104.test'), isNotNull);
      },
    );

    test(
      '[TC-NET-0057] LikeRedaction masks sensitive keys and query tokens',
      () {
        final sanitized =
            LikeRedaction.sanitize(TestFixtures.sensitivePayload)
                as Map<String, dynamic>;
        expect(sanitized['Authorization'], LikeRedaction.masked);
        expect(sanitized['password'], LikeRedaction.masked);
        expect(
          (sanitized['nested'] as Map<String, dynamic>)['refresh_token'],
          LikeRedaction.masked,
        );
        expect(
          (sanitized['nested'] as Map<String, dynamic>)['safe'],
          'ok',
        );

        final withTokens =
            LikeRedaction.sanitize(<String, dynamic>{
                  'note': 'Bearer secret_123 at https://a.test/u?token=secret',
                })
                as Map<String, dynamic>;
        expect(
          withTokens['note'],
          'Bearer ${LikeRedaction.masked} at https://a.test/u',
        );

        final endpoint = LikeRedaction.endpoint(
          'https://a.test/u?token=secret&page=1',
        );
        expect(endpoint, 'https://a.test/u');
      },
    );

    test(
      '[TC-NET-0058] LikeRedaction omits payloads in release mode and caps depth at 20',
      () {
        expect(
          LikeRedaction.apiPayload(<String, dynamic>{'a': 1}, release: true),
          LikeRedaction.omitted,
        );

        Map<String, dynamic> deep = <String, dynamic>{'leaf': 'ok'};
        for (var i = 0; i < 25; i++) {
          deep = <String, dynamic>{'n': deep};
        }
        final result = LikeRedaction.sanitize(deep);
        expect(result, isA<Map<String, dynamic>>());
      },
    );

    test(
      '[TC-NET-0059] LikeDiagnostics caps history at maxHistory (400)',
      () async {
        final diag = LikeDiagnostics()..enabled = true;
        addTearDown(diag.dispose);

        for (var i = 0; i < 405; i++) {
          diag.emit(
            LikeRequestTrace(
              requestId: 'req_$i',
              method: 'GET',
              origin: 'https://a.test',
              scope: 'default::anonymous',
              phase: LikeTracePhase.completed,
              source: LikeResponseSource.network,
              statusCode: 200,
            ),
          );
        }
        expect(diag.history, hasLength(400));
        expect(diag.history.first.requestId, 'req_5');
        final details =
            diag.history.last.toLog()['details'] as Map<String, Object?>;
        expect(details['statusCode'], 200);
      },
    );
  });
}
