import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like_basic/like_basic.dart';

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
  test(
    'Basic injects token only for base origin and strips caller token elsewhere',
    () async {
      var reads = 0;
      final adapter = RecordingAdapter();
      final client = LikeBasicClient(
        baseUrl: 'https://api.example.test',
        getAccessToken: () {
          reads++;
          return 'secret';
        },
        interceptors: [
          InterceptorsWrapper(
            onRequest: (options, handler) {
              options.headers['X-App-Interceptor'] = 'present';
              if (options.uri.host == 'outside.example.test') {
                options.headers['Authorization'] = 'Bearer app-custom';
              }
              handler.next(options);
            },
          ),
        ],
        adapter: adapter,
      );
      await client.request('GET', '/private');
      await client.request(
        'GET',
        'https://outside.example.test/private',
        headers: {'Authorization': 'Bearer caller'},
      );
      expect(adapter.requests[0].headers['Authorization'], 'Bearer secret');
      expect(adapter.requests[1].headers.containsKey('Authorization'), isFalse);
      expect(adapter.requests[0].headers['X-App-Interceptor'], 'present');
      expect(adapter.requests[1].headers['X-App-Interceptor'], 'present');
      expect(reads, 1);
      client.dispose();
    },
  );
}
