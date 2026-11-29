import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart';

void main() {
  tearDown(LikeConstants.reset);

  group('Core, Extensions & Pagination Coverage (Batch 1)', () {
    test('[TC-NET-0006] LikeAuthConfig copyWith and toString', () {
      const cfg = LikeAuthConfig();
      final updated = cfg.copyWith(
        getToken: () async => 't',
        refreshToken: () async => 'r',
        onLogout: ({statusCode, force = false}) {},
        getApiKey: () => 'k',
      );
      expect(updated.hasTokenSupplier, isTrue);
      expect(updated.hasRefreshSupplier, isTrue);
      expect(updated.hasLogoutSupplier, isTrue);
      expect(updated.hasApiKeySupplier, isTrue);
      expect(updated.toString(), contains('hasTokenSupplier: true'));
    });

    test('[TC-NET-0017] LikeRequestConfig getters and redacted toString', () {
      const cfg = LikeRequestConfig(
        baseUrl: 'https://api.example.com',
        sslCertSha256: 'aa:bb:cc',
        maxAutoRetries: 2,
      );
      expect(cfg.hasCustomBaseUrl, isTrue);
      expect(cfg.hasSslPin, isTrue);
      expect(cfg.hasInterceptors, isFalse);
      final str = cfg.toString();
      expect(str, contains('sslCertSha256: ***'));
      expect(str, isNot(contains('aa:bb:cc')));
    });

    test('[TC-NET-0010] LikeConstants default flag and timeout getters', () {
      LikeConstants.reset();
      expect(LikeConstants.withAuthByDefault, isTrue);
      expect(LikeConstants.offlineSyncByDefault, isFalse);
      expect(LikeConstants.disableCacheByDefault, isFalse);
      expect(LikeConstants.disableLoggerByDefault, isFalse);
      expect(LikeConstants.resetSingleFetchByDefault, isFalse);
      expect(LikeConstants.resetSessionStaleByDefault, isFalse);
      expect(LikeConstants.suppressErrorsByDefault, isFalse);
      expect(LikeConstants.staleWhileRevalidateByDefault, isFalse);
      expect(LikeConstants.sessionStaleByDefault, isFalse);
      expect(LikeConstants.singleFetchByDefault, isFalse);
      expect(LikeConstants.refreshByDefault, isFalse);
      expect(LikeConstants.bottomRefreshByDefault, isFalse);
      expect(LikeConstants.healthCheckByDefault, isFalse);
      expect(LikeConstants.deduplicateByDefault, isTrue);
      expect(LikeConstants.initTimeout, greaterThan(0));
      expect(LikeConstants.connDebounceMs, greaterThanOrEqualTo(0));
    });

    test(
      '[TC-NET-0064] JsonParse string, number, boolean, dateTime, list, color',
      () {
        expect(JsonParse.string(null, fallback: 'fb'), 'fb');
        expect(JsonParse.string(42), '42');
        expect(JsonParse.number(3.5), 3.5);
        expect(JsonParse.number('7.25'), 7.25);
        expect(JsonParse.number(null, fallback: 9), 9);
        expect(JsonParse.boolean('false'), isFalse);
        expect(JsonParse.boolean('no'), isFalse);
        expect(JsonParse.boolean('unknown', fallback: true), isTrue);

        final fallbackDt = DateTime(2025, 1, 2);
        expect(JsonParse.dateTime('invalid', fallback: fallbackDt), fallbackDt);

        expect(
          JsonParse.list<int>(<dynamic>[
            '1',
            '2',
          ], (v) => int.parse(v as String)),
          <int>[1, 2],
        );
        expect(JsonParse.stringList(<dynamic>[1, null, 'a']), <String>[
          '1',
          '',
          'a',
        ]);
        expect(JsonParse.list<int>(<dynamic>[1, 'x', 2]), <int>[1, 2]);
        expect(JsonParse.color('0xFF112233'), const Color(0xFF112233));
        expect(JsonParse.color('#112233'), const Color(0xFF112233));
      },
    );

    test(
      '[TC-NET-0063] DateTime startOfWeek, endOfWeek, differenceFrom, timeAgo',
      () {
        final wed = DateTime(2026, 4, 8, 14, 30); // Wednesday
        expect(wed.startOfWeek, DateTime(2026, 4, 6));
        expect(wed.endOfWeek, DateTime(2026, 4, 12, 23, 59, 59, 999));
        expect(wed.differenceFrom(DateTime(2026, 4, 7)).inDays, 1);

        final old = DateTime.now().subtract(const Duration(days: 45));
        expect(old.timeAgo, old.toDateString);
      },
    );

    test('[TC-NET-0066] String isNullOrEmpty and capitalizeOr', () {
      const String? nul = null;
      expect(nul.isNullOrEmpty, true);
      expect(''.isNullOrEmpty, true);
      expect('  '.isNullOrEmpty, true);
      expect('abc'.isNullOrEmpty, false);
      expect(nul.capitalizeOr('N/A'), 'N/A');
      expect(''.capitalizeOr('N/A'), 'N/A');
      expect('hello'.capitalizeOr('N/A'), 'Hello');
    });

    test(
      '[TC-NET-0067] PaginationTool limit, total, overwritePage append, copyWith',
      () {
        const tool = PaginationTool<int>(
          contentLimit: 2,
          totalContent: 10,
          listData: <int>[1, 2],
        );
        expect(tool.limit, 2);
        expect(tool.total, 10);

        final appended = tool.overwritePage(
          pageNumber: 3,
          limit: 2,
          pageData: <int>[5, 6],
        );
        expect(appended.items, <int>[1, 2, 5, 6]);
        final copied = appended.copyWith(totalPages: 4);
        expect(copied.totalPages, 4);
        expect(copied.items, <int>[1, 2, 5, 6]);
      },
    );
  });
}
