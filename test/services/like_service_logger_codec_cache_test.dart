import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/src/services/internal/like_io_stub.dart' as io_stub;
import 'package:like/src/services/internal/like_paths_io.dart' as paths_io;
import 'package:like/src/services/internal/like_paths_stub.dart' as paths_stub;
import 'package:like/src/services/like_utils.dart';
import 'package:like/testing.dart';

import '../support/hive_test_harness.dart';
import '../support/test_fixtures.dart';

void main() {
  final harness = HiveTestHarness();

  setUp(() async {
    await harness.setUp();
  });

  tearDown(() async {
    await harness.tearDown();
  });

  group('LikeService, Logger, ReplayCodec, MockScenario, AppCacheManager & Stubs', () {
    test(
      '[TC-NET-0111] AppCacheUtils.normalizeUrl strips tracking params & keeps auth tokens',
      () {
        expect(
          AppCacheUtils.normalizeUrl(
            'HTTPS://CDN.Example.com/img.png?utm_source=x&token=abc#frag',
          ),
          'https://cdn.example.com/img.png?token=abc',
        );
      },
    );

    test(
      '[TC-NET-0113] like_io_stub throws UnsupportedError on network and no-ops File',
      () async {
        await expectLater(
          () => io_stub.Socket.connect('a', 80),
          throwsUnsupportedError,
        );
        await expectLater(
          () => io_stub.WebSocket.connect('ws://a'),
          throwsUnsupportedError,
        );
        expect(await const io_stub.File('x').exists(), isFalse);
      },
    );

    test('[TC-NET-0114] like_paths_io resolves temp and docs paths', () async {
      expect(await paths_io.getTempDirPath(), harness.path);
      expect(await paths_io.getDocsDirPath(), harness.path);
    });

    test('[TC-NET-0115] like_paths_stub returns null', () async {
      expect(await paths_stub.getTempDirPath(), isNull);
      expect(await paths_stub.getDocsDirPath(), isNull);
    });

    test('[TC-NET-0121] LikeLogger emits redacted logs on logStream', () async {
      LikeConstants.apply(
        TestFixtures.defaultTestConfig().copyWith(
          enableLogging: true,
          disableFileLogging: false,
          enableRedaction: true,
        ),
      );
      final emitted = <String>[];
      final sub = LikeLogger.logStream.listen(emitted.add);
      addTearDown(sub.cancel);

      await LikeLogger.logApi(
        'https://api.example.test/users?token=secret',
        success: true,
        requestHeaders: <String, dynamic>{'Authorization': 'Bearer abc'},
        response: <String, dynamic>{'password': '123'},
      );
      await Future<void>.delayed(Duration.zero);

      expect(emitted, isNotEmpty);
      expect(emitted.last, contains('"privacyVersion":2'));
      expect(emitted.last, isNot(contains('Bearer abc')));
      expect(emitted.last, isNot(contains('secret')));
    });

    test(
      '[TC-NET-0123] MockController CRUD & MockRule.fromMap clamping',
      () async {
        final clamped = MockRule.fromMap(<String, dynamic>{
          'id': 'r1',
          'pathPattern': '/x',
          'method': 'GET',
          'responseBody': '{}',
          'delayMs': 999999,
          'maxUses': -5,
        });
        expect(clamped.delayMs, 60000);
        expect(clamped.maxUses, 0);

        await MockController().init();
        await MockController().addRule(clamped);
        expect(MockController().rules.value, hasLength(1));
        await MockController().toggleRule('r1');
        expect(MockController().rules.value.single.isEnabled, isFalse);
        await MockController().deleteRule('r1');
        expect(MockController().rules.value, isEmpty);
      },
    );

    test(
      '[TC-NET-0124] LikeMockScenario exportSafe redacts & fromJson rejects >100 rules',
      () {
        final scenario = LikeMockScenario(
          name: 'sensitive',
          rules: <MockRule>[
            MockRule(
              id: 'r1',
              pathPattern: '/u?token=sec',
              method: 'GET',
              headersPattern: 'Authorization',
              responseBody: jsonEncode(<String, dynamic>{'password': '123'}),
            ),
          ],
        );
        final safeJson = scenario.exportSafe();
        expect(safeJson, isNot(contains('123')));
        expect(safeJson, isNot(contains('Authorization')));

        final tooMany = jsonEncode(<String, dynamic>{
          'schema': 1,
          'name': 'big',
          'rules': List<Map<String, dynamic>>.generate(
            101,
            (i) => MockRule(
              id: 'r_$i',
              pathPattern: '/$i',
              method: 'GET',
              responseBody: '{}',
            ).toMap(),
          ),
        });
        expect(() => LikeMockScenario.fromJson(tooMany), throwsFormatException);
      },
    );

    test(
      '[TC-NET-0126] DefaultLikeReplayCodec round-trips FormData and primitives',
      () async {
        const codec = DefaultLikeReplayCodec();
        final form = FormData.fromMap(<String, dynamic>{
          'name': 'avatar',
          'file': MultipartFile.fromBytes(<int>[1, 2, 3], filename: 'a.bin'),
        });

        final encoded = await codec.encode(form);
        final decoded = codec.decode(encoded) as FormData;
        expect(decoded.fields.single.value, 'avatar');
        expect(decoded.files.single.value.filename, 'a.bin');
      },
    );

    test(
      '[TC-NET-0127] DefaultLikeReplayCodec throws StateError >10 MB & ArgumentError on unsupported type',
      () async {
        const codec = DefaultLikeReplayCodec(maximumBytes: 10);
        final tooBig = FormData.fromMap(<String, dynamic>{
          'file': MultipartFile.fromBytes(Uint8List(11), filename: 'big.bin'),
        });
        await expectLater(() => codec.encode(tooBig), throwsStateError);
        await expectLater(
          () => codec.encode(DateTime.now()),
          throwsArgumentError,
        );
      },
    );

    test(
      '[TC-NET-0128] LikeService.init degrades gracefully when storage times out',
      () async {
        await LikeService.reset(closeBoxes: true);
        await LikeService.init(
          config: TestFixtures.defaultTestConfig(initTimeout: Duration.zero),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(LikeService.storageStatus, isA<LikeStorageStatus>());
      },
    );

    test(
      '[TC-NET-0129] LikeService.markKeysInvalidated blocks stale cache save',
      () async {
        final req = RequestOptions(path: '/race');
        final key = LikeSessionIdentity.forRequest(req);
        final gen = LikeService.generationForKey(key);
        LikeService.markKeysInvalidated(<String>[key]);

        final resp = Response<dynamic>(
          requestOptions: req..extra['like.cacheGeneration'] = gen,
          statusCode: 200,
          data: <String, dynamic>{'stale': true},
        );
        await LikeService.saveResponseToCache(resp);
        expect(await LikeService.fetchResponseFromCache(req), isNull);
      },
    );

    test(
      '[TC-NET-0130] LikeService.invalidateTags removes matching cacheBox and etagBox entries',
      () async {
        final req1 = RequestOptions(
          path: '/posts',
          extra: <String, dynamic>{
            'like.cacheTags': <String>['posts'],
            LikeSessionIdentity.scopeKey: 'default::anonymous',
          },
        );
        final req2 = RequestOptions(
          path: '/users',
          extra: <String, dynamic>{
            'like.cacheTags': <String>['users'],
            LikeSessionIdentity.scopeKey: 'default::anonymous',
          },
        );
        await LikeService.saveResponseToCache(
          Response<dynamic>(
            requestOptions: req1,
            statusCode: 200,
            data: <String, dynamic>{'p': 1},
          ),
        );
        await LikeService.saveResponseToCache(
          Response<dynamic>(
            requestOptions: req2,
            statusCode: 200,
            data: <String, dynamic>{'u': 1},
          ),
        );

        final removed = await LikeService.invalidateTags(
          <String>{'posts'},
          'default::anonymous',
          '',
        );
        expect(removed, isNotEmpty);
        expect(await LikeService.fetchResponseFromCache(req1), isNull);
        expect(await LikeService.fetchResponseFromCache(req2), isNotNull);
      },
    );

    test(
      '[TC-NET-0132] LikeUtils.castToMapStringDynamic casts nested Maps and Lists',
      () {
        final raw = <dynamic, dynamic>{
          'items': <dynamic>[
            <dynamic, dynamic>{'id': 1},
          ],
        };
        final cast =
            LikeUtils.castToMapStringDynamic(raw) as Map<String, dynamic>;
        expect(
          (cast['items'] as List<dynamic>).single,
          isA<Map<String, dynamic>>(),
        );
      },
    );
  });
}
