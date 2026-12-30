import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like_lite/like_lite.dart';

class RecordingAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? body,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      '{\"data\":{\"ok\":true}}',
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('Lite rejects HTTP and sends HTTPS requests', () async {
    final adapter = RecordingAdapter();
    final client = LikeHttpLiteClient(
      baseUrl: 'https://api.example.test',
      adapter: adapter,
    );
    final rejected = await client.request(
      'GET',
      'http://outside.example.test/data',
    );
    expect(rejected.isError, isTrue);
    expect(rejected.error?.message, contains('requires HTTPS'));
    expect(adapter.requests, isEmpty);
    final accepted = await client.request('GET', '/data');
    expect(accepted.isSuccess, isTrue);
    expect(adapter.requests.single.uri.scheme, 'https');
    client.dispose();

    final rewriteAdapter = RecordingAdapter();
    final rewrittenClient = LikeHttpLiteClient(
      baseUrl: 'https://api.example.test',
      adapter: rewriteAdapter,
      interceptors: [
        InterceptorsWrapper(
          onRequest: (options, handler) {
            options.path = 'http://outside.example.test/rewritten';
            handler.next(options);
          },
        ),
      ],
    );
    final rewritten = await rewrittenClient.request('GET', '/safe');
    expect(rewritten.isError, isTrue);
    expect(rewritten.error?.message, contains('requires HTTPS'));
    expect(rewriteAdapter.requests, isEmpty);
    rewrittenClient.dispose();
  });
}
