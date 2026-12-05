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
