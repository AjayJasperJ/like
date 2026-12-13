import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/like_http.dart' as http_lite;

class _ValidationAdapter implements HttpClientAdapter {
  final List<RequestOptions> requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (options.path == '/timeout') {
      throw DioException.connectionTimeout(
        timeout: const Duration(milliseconds: 10),
        requestOptions: options,
      );
    }
    if (options.path == '/cancel') {
      throw DioException.requestCancelled(
        requestOptions: options,
        reason: 'user_cancelled',
      );
    }
    if (options.path == '/network') {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'offline',
      );
    }
    if (options.path == '/500') {
      return ResponseBody.fromString('server error', 500);
    }
    if (options.path == '/401') {
      return ResponseBody.fromString('unauthorized', 401);
    }
    return ResponseBody.fromString(
      jsonEncode(<String, dynamic>{
        'success': true,
        'data': <String, dynamic>{
          'path': options.path,
          'headers': options.headers,
          'query': options.queryParameters,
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
  tearDown(http_lite.resetLikeHttpClient);

  group('Phase 4: LikeHttpLiteClient API & Lifecycle Validation', () {
    test(
      'custom headers, query params, custom interceptor, and error mapping',
      () async {
        final adapter = _ValidationAdapter();
        var interceptorHits = 0;
        final client = http_lite.LikeHttpLiteClient(
          baseUrl: 'https://api.example.test',
          defaultHeaders: const <String, String>{'X-App': 'lite'},
          connectTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 5),
          interceptors: <Interceptor>[
            InterceptorsWrapper(
              onRequest: (options, handler) {
                interceptorHits++;
                handler.next(options);
              },
            ),
          ],
          adapter: adapter,
        );
        addTearDown(client.dispose);

        final res = await http_lite.get(
          '/items',
          query: const <String, dynamic>{'page': 2},
          headers: const <String, String>{'X-Req': '1'},
          client: client,
        );
        expect(res.isSuccess, isTrue);
        expect(interceptorHits, 1);
        expect(adapter.requests.last.headers['X-App'], 'lite');
        expect(adapter.requests.last.headers['X-Req'], '1');
        expect(adapter.requests.last.queryParameters['page'], 2);

        expect(
          (await http_lite.get('/timeout', client: client)).error?.type,
          http_lite.LikeApiErrorType.timeout,
        );
        expect(
          (await http_lite.get('/cancel', client: client)).error?.type,
          http_lite.LikeApiErrorType.cancelled,
        );
        expect(
          (await http_lite.get('/network', client: client)).error?.type,
          http_lite.LikeApiErrorType.network,
        );
        expect(
          (await http_lite.get('/500', client: client)).error?.type,
          http_lite.LikeApiErrorType.server,
        );
        expect(
          (await http_lite.get('/401', client: client)).error?.type,
          http_lite.LikeApiErrorType.unauthorized,
        );
      },
    );

    test('multiple independent clients and concurrent requests', () async {
      final a1 = _ValidationAdapter();
      final a2 = _ValidationAdapter();
      final c1 = http_lite.LikeHttpLiteClient(
        baseUrl: 'https://one.test',
        adapter: a1,
      );
      final c2 = http_lite.LikeHttpLiteClient(
        baseUrl: 'https://two.test',
        adapter: a2,
      );
      addTearDown(() {
        c1.dispose();
        c2.dispose();
      });

      final results = await Future.wait([
        http_lite.get('/a', client: c1),
        http_lite.get('/b', client: c2),
        http_lite.post('/c', body: const {'x': 1}, client: c1),
      ]);
      expect(results.every((r) => r.isSuccess), isTrue);
      expect(a1.requests.length, 2);
      expect(a2.requests.length, 1);
    });
  });
}
