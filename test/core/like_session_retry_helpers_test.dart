import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart';
import 'package:like/src/core/like_helpers.dart';

import '../support/test_fixtures.dart';

void main() {
  group('Helpers, Multipart, RetryPolicy & SessionScope (MOD-NET-0009..0013)', () {
    test(
      '[TC-NET-0014] LikeHelpers deterministic request key & URL normalization',
      () {
        expect(
          LikeHelpers.normalizeBaseUrl('https://a.test/'),
          'https://a.test',
        );
        final k1 = LikeHelpers.generateRequestKey('/items/', <String, dynamic>{
          'b': 2,
          'a': 1,
        });
        final k2 = LikeHelpers.generateRequestKey('/items', <String, dynamic>{
          'a': 1,
          'b': 2,
        });
        expect(k1, k2);
        expect(LikeHelpers.getPathFromKey(k1), '/items');
      },
    );

    test(
      '[TC-NET-0015] LikeHelpers throws on non-encodable query and invalid JSON',
      () {
        expect(
          () => LikeHelpers.generateRequestKey('/x', <String, dynamic>{
            'bad': Object(),
          }),
          throwsA(isA<JsonUnsupportedObjectError>()),
        );
        expect(() => LikeHelpers.parseJson('{bad'), throwsFormatException);
      },
    );

    test(
      '[TC-NET-0016] MultipartBytesFile retains field, bytes, filename, contentType',
      () {
        final files = TestFixtures.multipartFiles();
        expect(files.single.field, 'avatar');
        expect(files.single.filename, 'a.png');
        expect(files.single.bytes, hasLength(4));
        expect(files.single.contentType?.mimeType, 'image/png');
      },
    );

    test(
      '[TC-NET-0017] LikeRequestConfig capability getters reflect overrides',
      () {
        const empty = LikeRequestConfig();
        expect(empty.hasCustomBaseUrl, isFalse);
        expect(empty.hasInterceptors, isFalse);
        expect(empty.hasSslPin, isFalse);
        expect(empty.hasResiliencyOverrides, isFalse);

        expect(TestFixtures.requestConfigOverride.hasCustomBaseUrl, isTrue);
        expect(
          TestFixtures.requestConfigOverride.hasResiliencyOverrides,
          isTrue,
        );
      },
    );

    test(
      '[TC-NET-0018] LikeRetryPolicy.rateLimit parses seconds, HTTP-date, and caps at 60s',
      () {
        final policy = LikeRetryPolicy(random: () => 0.5);
        final fixedNow = DateTime.utc(2026, 11, 29, 12, 0, 0);

        expect(
          policy.rateLimit('2', 0, now: fixedNow),
          const Duration(milliseconds: 2200),
        );
        expect(policy.rateLimit('0', 0, now: fixedNow), Duration.zero);
        expect(policy.rateLimit('-5', 0, now: fixedNow), Duration.zero);
        expect(policy.rateLimit('120', 0, now: fixedNow), isNull);
        expect(
          policy.rateLimit('Wed, 21 Oct 2015 07:28:00 GMT', 0, now: fixedNow),
          Duration.zero,
        );
        expect(policy.rateLimit(null, 0, now: fixedNow), isNotNull);
      },
    );

    test(
      '[TC-NET-0019] LikeRetryPolicy.jitter stays deterministic and <= maximumDelay',
      () {
        final policy = LikeRetryPolicy(
          maximumDelay: const Duration(seconds: 5),
          random: () => 0.5,
        );
        final d = policy.jitter(const Duration(seconds: 10));
        expect(d, lessThanOrEqualTo(const Duration(seconds: 5)));
        expect(d, greaterThanOrEqualTo(Duration.zero));
      },
    );

    test(
      '[TC-NET-0020] LikeRetryPolicy.rateLimit handles malformed Retry-After without throwing',
      () {
        final policy = LikeRetryPolicy(random: () => 0.25);
        final d = policy.rateLimit('not-a-date', 1);
        expect(d, isNotNull);
        expect(d!, greaterThan(Duration.zero));
      },
    );

    test(
      '[TC-NET-0021] LikeSessionIdentity produces distinct SHA-256 keys per scope',
      () {
        const anon = LikeSessionScope(environment: 'dev');
        const acc1 = LikeSessionScope(environment: 'dev', accountId: 'acc_1');
        const acc2 = LikeSessionScope(environment: 'dev', accountId: 'acc_2');

        expect(anon.isAnonymous, isTrue);
        expect(acc1.isAnonymous, isFalse);

        final kAnon = LikeSessionIdentity.forRequest(
          RequestOptions(
            path: '/me',
            extra: <String, dynamic>{LikeSessionIdentity.scopeKey: anon.key},
          ),
        );
        final k1 = LikeSessionIdentity.forRequest(
          RequestOptions(
            path: '/me',
            extra: <String, dynamic>{LikeSessionIdentity.scopeKey: acc1.key},
          ),
        );
        final k2 = LikeSessionIdentity.forRequest(
          RequestOptions(
            path: '/me',
            extra: <String, dynamic>{LikeSessionIdentity.scopeKey: acc2.key},
          ),
        );

        expect(<String>{kAnon, k1, k2}, hasLength(3));
      },
    );

    test(
      '[TC-NET-0022] LikeSessionInterceptor rejects mid-flight session change',
      () {
        final interceptor = LikeSessionInterceptor(
          () => const LikeSessionScope(environment: 'dev', accountId: 'acc_2'),
        );
        final options = RequestOptions(
          path: '/me',
          extra: <String, dynamic>{
            LikeSessionIdentity.scopeKey: 'dev::acc_1',
            LikeSessionIdentity.currentKey: true,
          },
        );
        final handler = _RecordingRequestHandler();
        interceptor.onRequest(options, handler);

        expect(handler.rejected, isNotNull);
        expect(handler.rejected!.type, DioExceptionType.cancel);
        expect(handler.rejected!.error, 'Session changed');
      },
    );

    test(
      '[TC-NET-0023] LikeSessionInterceptor disables cache & offlineSync for anonymous auth',
      () {
        final interceptor = LikeSessionInterceptor(
          () => const LikeSessionScope(environment: 'dev'),
        );
        final options = RequestOptions(
          path: '/me',
          extra: <String, dynamic>{'withAuth': true},
        );
        final handler = _RecordingRequestHandler();
        interceptor.onRequest(options, handler);

        expect(handler.passed, isNotNull);
        expect(options.extra['disableCache'], isTrue);
        expect(options.extra['offlineSync'], isFalse);
      },
    );
  });
}

class _RecordingRequestHandler extends RequestInterceptorHandler {
  RequestOptions? passed;
  DioException? rejected;

  @override
  void next(RequestOptions requestOptions) {
    passed = requestOptions;
  }

  @override
  void reject(
    DioException error, [
    bool callFollowingErrorInterceptor = false,
  ]) {
    rejected = error;
  }
}
