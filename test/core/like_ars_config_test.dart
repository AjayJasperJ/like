import 'package:flutter_test/flutter_test.dart';
import 'package:like/testing.dart';

import '../support/test_fixtures.dart';

void main() {
  tearDown(() {
    LikeConstants.reset();
  });

  group('Entrypoints & Core Config (MOD-NET-0001..0008)', () {
    test('[TC-NET-0001] like.dart exports primary public symbols', () {
      const ars = LikeARS();
      final cfg = LikeConfig(projectName: 'smoke');
      final err = LikeError(message: 'm', type: LikeApiErrorType.unknown);
      final resp = LikeStateResponse<String>.idle();

      expect(ars.deduplicate, isTrue);
      expect(cfg.projectName, 'smoke');
      expect(err.type, LikeApiErrorType.unknown);
      expect(resp.isIdle, isTrue);
    });

    test('[TC-NET-0002] testing.dart exports internal testing surface', () {
      final registry = LikeRequestRegistry();
      final pipeline = LikePipeline();
      expect(registry, isA<LikeRequestRegistry>());
      expect(pipeline.stream, isA<Stream<dynamic>>());
      expect(LikeClientFactory.create, isA<Function>());
    });

    test('[TC-NET-0003] LikeARS defaults and copyWith immutability', () {
      const ars = LikeARS();
      expect(ars.verifySSL, isTrue);
      expect(ars.deduplicate, isTrue);
      expect(ars.suppressErrors, isTrue);
      expect(ars.refresh, isFalse);
      expect(ars.staleWhileRevalidate, isFalse);

      final copy = ars.copyWith(refresh: true, disableCache: true);
      expect(ars.refresh, isFalse);
      expect(copy.refresh, isTrue);
      expect(copy.disableCache, isTrue);
      expect(copy.deduplicate, isTrue);
    });

    test('[TC-NET-0004] LikeARS toJson and fromJson round-trip', () {
      final parsed = LikeARS.fromJson(TestFixtures.validArsJson);
      expect(parsed.staleWhileRevalidate, isTrue);
      expect(parsed.refresh, isFalse);
      expect(parsed.verifySSL, isFalse);
      expect(parsed.suppressErrors, isFalse);

      final json = parsed.toJson();
      expect(json['staleWhileRevalidate'], isTrue);
      expect(json['verifySSL'], isFalse);
      expect(json['suppressErrors'], isFalse);
    });

    test(
      '[TC-NET-0005] LikeARS.fromJson throws TypeError on non-bool values',
      () {
        expect(
          () => LikeARS.fromJson(TestFixtures.malformedArsJson),
          throwsA(isA<TypeError>()),
        );
      },
    );

    test(
      '[TC-NET-0006] LikeAuthConfig capability getters and copyWith',
      () async {
        const empty = LikeAuthConfig();
        expect(empty.hasTokenSupplier, isFalse);
        expect(empty.hasRefreshSupplier, isFalse);
        expect(empty.hasLogoutSupplier, isFalse);
        expect(empty.hasApiKeySupplier, isFalse);

        final full = empty.copyWith(
          getToken: () async => 'tok_1',
          refreshToken: () async => 'tok_2',
          onLogout: ({int? statusCode, bool force = false}) {},
          getApiKey: () => 'key_1',
        );
        expect(full.hasTokenSupplier, isTrue);
        expect(full.hasRefreshSupplier, isTrue);
        expect(full.hasLogoutSupplier, isTrue);
        expect(full.hasApiKeySupplier, isTrue);
        expect(await full.getToken!(), 'tok_1');
      },
    );

    test('[TC-NET-0007] LikeClientConfig defaults and toString safety', () {
      final cfg = TestFixtures.scopedClientConfig(sslCertSha256: 'aa:bb:cc');
      expect(cfg.sessionScope.environment, 'prod');
      expect(cfg.sessionScope.accountId, 'u_42');
      expect(cfg.sessionScope.key, hasLength(64));
      expect(cfg.baseUrl, TestFixtures.baseUrl);
      expect(cfg.connectTimeout, const Duration(seconds: 5));
      expect(cfg.toString(), isNot(contains('aa:bb:cc')));
    });

    test(
      '[TC-NET-0008] LikeConfig copyWith recomputes box names on projectName change',
      () {
        final cfg = TestFixtures.defaultTestConfig();
        expect(cfg.boxApiCache, 'like_test_app__api_cache');
        expect(cfg.boxOfflineQueue, 'like_test_app__offline_queue');

        final updated = cfg.copyWith(projectName: 'New App');
        expect(updated.boxApiCache, 'new_app_api_cache');
        expect(updated.boxOfflineQueue, 'new_app_offline_queue');
        expect(updated.boxCacheMetadata, 'new_app_cache_metadata');
        expect(updated.boxEtags, 'new_app_etags');
      },
    );

    test(
      '[TC-NET-0009] LikeConfig.sessionStaleTTL boundary (seconds in LikeRequestRegistry)',
      () async {
        LikeConstants.apply(TestFixtures.boundaryConfig());
        expect(LikeConstants.sessionStaleTTL, 0);

        final reg = LikeRequestRegistry();
        reg.addSessionKey(
          'GET:/ttl',
          response: Response<dynamic>(
            requestOptions: RequestOptions(path: '/ttl'),
            data: 'v1',
          ),
        );
        expect(reg.isFresh('GET:/ttl'), isFalse);

        LikeConstants.apply(
          TestFixtures.defaultTestConfig().copyWith(sessionStaleTTL: 1),
        );
        expect(LikeConstants.sessionStaleTTL, 1);
        reg.addSessionKey(
          'GET:/ttl',
          response: Response<dynamic>(
            requestOptions: RequestOptions(path: '/ttl'),
            data: 'v2',
          ),
        );
        expect(reg.isFresh('GET:/ttl'), isTrue);

        await Future<void>.delayed(const Duration(milliseconds: 1050));
        expect(reg.isFresh('GET:/ttl'), isFalse);
      },
    );

    test('[TC-NET-0010] LikeConstants apply and reset restore defaults', () {
      LikeConstants.apply(TestFixtures.defaultTestConfig());
      expect(LikeConstants.projectName, 'Like Test App!');
      expect(LikeConstants.computeThreshold, 100 * 1024);

      LikeConstants.reset();
      expect(LikeConstants.projectName, 'default_project');
    });

    test(
      '[TC-NET-0011] LikeConstants.computeThreshold converts KB to bytes',
      () {
        LikeConstants.apply(TestFixtures.boundaryConfig());
        expect(LikeConstants.computeThreshold, 0);
      },
    );

    test(
      '[TC-NET-0012] DefaultLikeUnpacker unpacks success, ok, and integer status',
      () {
        const unpacker = DefaultLikeUnpacker();

        final r1 = unpacker.unpack(<String, dynamic>{
          'success': true,
          'data': <String, dynamic>{'id': 1},
          'message': 'ok',
        });
        expect(r1.isSuccess, isTrue);
        expect(r1.data, <String, dynamic>{'id': 1});

        final r2 = unpacker.unpack(<String, dynamic>{
          'status': 'ok',
          'data': <int>[1, 2],
        });
        expect(r2.isSuccess, isTrue);

        final r3 = unpacker.unpack(<String, dynamic>{
          'status': 200,
          'data': <String, dynamic>{'id': 1},
        });
        expect(r3.isSuccess, isTrue);

        final r4 = unpacker.unpack(<String, dynamic>{
          'status': 500,
          'data': <String, dynamic>{'id': 1},
        });
        expect(r4.isSuccess, isFalse);
      },
    );

    test(
      '[TC-NET-0013] DefaultLikeUnpacker handles error envelopes and non-Map inputs',
      () {
        const unpacker = DefaultLikeUnpacker();

        final err = unpacker.unpack(<String, dynamic>{
          'success': false,
          'message': 'Validation failed',
          'errors': <String, dynamic>{
            'email': <String>['invalid'],
          },
        });
        expect(err.isSuccess, isFalse);
        expect(err.message, 'Validation failed');
        expect(err.errors, isNotNull);

        final plain = unpacker.unpack('plain text');
        expect(plain.isSuccess, isTrue);
        expect(plain.data, 'plain text');

        final nul = unpacker.unpack(null);
        expect(nul.isSuccess, isTrue);
        expect(nul.data, isNull);
      },
    );
  });
}
