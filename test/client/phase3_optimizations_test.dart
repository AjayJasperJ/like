import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/like_http.dart' as http_lite;
import 'package:like/src/interceptors/like_perf_interceptors.dart';
import 'package:like/testing.dart';

class _StubLiteAdapter implements HttpClientAdapter {
  final List<(String, String)> recorded = <(String, String)>[];
  final List<Map<String, dynamic>> recordedHeaders = <Map<String, dynamic>>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    recorded.add((options.method, options.path));
    recordedHeaders.add(Map<String, dynamic>.from(options.headers));
    if (options.path == '/err404') {
      return ResponseBody.fromString('{"message":"not found"}', 404);
    }
    return ResponseBody.fromString(
      jsonEncode(<String, dynamic>{
        'success': true,
        'data': <String, dynamic>{
          'method': options.method,
          'path': options.path,
        },
      }),
      200,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  tearDown(() {
    LikeConstants.reset();
    http_lite.resetLikeHttpClient();
  });

  group('Phase 3 Optimizations (P0, P1, P2, P3)', () {
    test('P0/P2: LikeClientFactory omits disabled optional interceptors', () {
      LikeConstants.apply(
        LikeConfig(
          projectName: 'p0_disabled',
          cacheEnabled: false,
          mockEnabled: false,
          automaticConnectivityChecksEnabled: false,
          offlineSyncEnabled: false,
          maxAutoRetries: 0,
          perfTrackingEnabled: false,
          throttleEnabled: false,
          rateLimitEnabled: false,
          withAuthByDefault: false,
          enableLogging: false,
        ),
      );
      final client = LikeClient();
      addTearDown(client.dispose);
      final types = client.dio.interceptors.map((i) => i.runtimeType).toList();
      expect(types, isNot(contains(LikeMockInterceptor)));
      expect(types, isNot(contains(LikeEtagInterceptor)));
      expect(types, isNot(contains(LikeCacheInterceptor)));
      expect(types, isNot(contains(LikeConnectivityInterceptor)));
      expect(types, isNot(contains(LikeRetryInterceptor)));
      expect(types, isNot(contains(LikePerformanceInterceptor)));
      expect(types, isNot(contains(LikeThrottlingInterceptor)));
      expect(types, isNot(contains(LikeAuthInterceptor)));
    });

    test('origin guard strips credentials when auth is disabled', () async {
      LikeConstants.apply(
        LikeConfig(
          projectName: 'origin_guard_only',
          baseUrl: 'https://api.example.test',
          cacheEnabled: false,
          mockEnabled: false,
          automaticConnectivityChecksEnabled: false,
          offlineSyncEnabled: false,
          maxAutoRetries: 0,
          perfTrackingEnabled: false,
          throttleEnabled: false,
          rateLimitEnabled: false,
          withAuthByDefault: false,
          enableLogging: false,
        ),
      );
      final client = LikeClient.scoped(
        const LikeClientConfig(baseUrl: 'https://api.example.test'),
      );
      addTearDown(client.dispose);
      final adapter = _StubLiteAdapter();
      client.dio.httpClientAdapter = adapter;
      await client.dio.get<dynamic>(
        'https://outside.example.test/private',
        options: Options(
          headers: <String, String>{
            'Authorization': 'Bearer caller-token',
            'x-api-key': 'caller-key',
          },
        ),
      );
      expect(
        adapter.recordedHeaders.single.containsKey('Authorization'),
        isFalse,
      );
      expect(adapter.recordedHeaders.single.containsKey('x-api-key'), isFalse);
    });

    test(
      'P0/P2: LikeClientFactory preserves interceptor order when enabled',
      () {
        LikeConstants.apply(
          LikeConfig(
            projectName: 'p0_enabled',
            cacheEnabled: true,
            mockEnabled: true,
            automaticConnectivityChecksEnabled: true,
            maxAutoRetries: 2,
            perfTrackingEnabled: true,
            throttleEnabled: true,
            rateLimitEnabled: true,
            withAuthByDefault: true,
          ),
        );
        final client = LikeClient();
        addTearDown(client.dispose);
        final types = client.dio.interceptors
            .map((i) => i.runtimeType)
            .toList();
        expect(
          types.indexOf(LikeMockInterceptor) <
              types.indexOf(LikeEtagInterceptor),
          isTrue,
        );
        expect(
          types.indexOf(LikeEtagInterceptor) <
              types.indexOf(LikeCacheInterceptor),
          isTrue,
        );
        expect(
          types.indexOf(LikeCacheInterceptor) <
              types.indexOf(LikeRetryInterceptor),
          isTrue,
        );
        expect(
          types.indexOf(LikeRetryInterceptor) <
              types.indexOf(LikeThrottlingInterceptor),
          isTrue,
        );
        expect(
          types.indexOf(LikeThrottlingInterceptor) <
              types.indexOf(LikeAuthInterceptor),
          isTrue,
        );
      },
    );

    test(
      'P1: package:like/like_http.dart works without LikeService.init or Hive',
      () async {
        final adapter = _StubLiteAdapter();
        final client = http_lite.LikeHttpLiteClient(
          baseUrl: 'https://lite.example.test',
          adapter: adapter,
        );
        addTearDown(client.dispose);
        http_lite.setLikeHttpClient(client);

        expect((await http_lite.get('/g')).isSuccess, isTrue);
        expect((await http_lite.query('/q', body: {'a': 1})).isSuccess, isTrue);
        expect((await http_lite.post('/p', body: {'a': 1})).isSuccess, isTrue);
        expect((await http_lite.put('/u', body: {'a': 1})).isSuccess, isTrue);
        expect(
          (await http_lite.patch('/pa', body: {'a': 1})).isSuccess,
          isTrue,
        );
        expect((await http_lite.delete('/d')).isSuccess, isTrue);
        expect(
          (await http_lite.multipart(
            '/m',
            fields: const {'k': 'v'},
            files: [
              http_lite.MultipartBytesFile(
                field: 'f',
                bytes: Uint8List.fromList([1, 2]),
                filename: 'a.bin',
              ),
            ],
          )).isSuccess,
          isTrue,
        );

        final errRes = await http_lite.get('/err404');
        expect(errRes.isError, isTrue);
        expect(errRes.error?.type, http_lite.LikeApiErrorType.notFound);
        expect(adapter.recorded.length, 8);
      },
    );
  });
}
