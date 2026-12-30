import 'dart:async';
import 'package:dio/dio.dart';
import 'package:like_lite/like_lite.dart';

typedef LikeAccessTokenReader = FutureOr<String?> Function();

/// Basic profile: direct HTTP plus optional access-token injection and custom interceptors.
/// Refresh, logout, caching, persistence, and offline replay remain application/full-profile concerns.
class LikeBasicClient {
  final LikeHttpLiteClient _http;
  Dio get dio => _http.dio;

  LikeBasicClient({
    String baseUrl = '',
    Duration connectTimeout = const Duration(seconds: 30),
    Duration receiveTimeout = const Duration(seconds: 30),
    Duration sendTimeout = const Duration(seconds: 30),
    Map<String, String> defaultHeaders = const {},
    LikeDataUnpacker unpacker = const DefaultLikeUnpacker(),
    bool verifySSL = true,
    bool allowInsecureHttp = false,
    String sslCertSha256 = '',
    LikeAccessTokenReader? getAccessToken,

    /// Additional API origins allowed to receive the bearer token.
    Set<String> trustedOrigins = const {},
    List<Interceptor> interceptors = const [],
    HttpClientAdapter? adapter,
  }) : _http = LikeHttpLiteClient(
         baseUrl: baseUrl,
         connectTimeout: connectTimeout,
         receiveTimeout: receiveTimeout,
         sendTimeout: sendTimeout,
         defaultHeaders: defaultHeaders,
         unpacker: unpacker,
         verifySSL: verifySSL,
         allowInsecureHttp: allowInsecureHttp,
         sslCertSha256: sslCertSha256,
         adapter: adapter,
         interceptors: [
           if (getAccessToken != null)
             _BearerTokenInterceptor(getAccessToken, baseUrl, trustedOrigins),
           ...interceptors,
           _BasicTrustedOriginInterceptor(baseUrl, trustedOrigins),
         ],
       );

  Future<LikeApiResult<Response>> request(
    String method,
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
    Duration? timeout,
    CancelToken? cancelToken,
    ProgressCallback? onSendProgress,
    ProgressCallback? onReceiveProgress,
  }) => _http.request(
    method,
    path,
    body: body,
    query: query,
    headers: headers,
    timeout: timeout,
    cancelToken: cancelToken,
    onSendProgress: onSendProgress,
    onReceiveProgress: onReceiveProgress,
  );

  Future<LikeApiResult<Response>> get(
    String path, {
    Map<String, dynamic>? query,
    Map<String, String>? headers,
    Duration? timeout,
    CancelToken? cancelToken,
  }) => request(
    'GET',
    path,
    query: query,
    headers: headers,
    timeout: timeout,
    cancelToken: cancelToken,
  );

  Future<LikeApiResult<Response>> post(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
    Duration? timeout,
    CancelToken? cancelToken,
  }) => request(
    'POST',
    path,
    body: body,
    query: query,
    headers: headers,
    timeout: timeout,
    cancelToken: cancelToken,
  );

  Future<LikeApiResult<Response>> put(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
    Duration? timeout,
    CancelToken? cancelToken,
  }) => request(
    'PUT',
    path,
    body: body,
    query: query,
    headers: headers,
    timeout: timeout,
    cancelToken: cancelToken,
  );

  Future<LikeApiResult<Response>> patch(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
    Duration? timeout,
    CancelToken? cancelToken,
  }) => request(
    'PATCH',
    path,
    body: body,
    query: query,
    headers: headers,
    timeout: timeout,
    cancelToken: cancelToken,
  );

  Future<LikeApiResult<Response>> delete(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
    Duration? timeout,
    CancelToken? cancelToken,
  }) => request(
    'DELETE',
    path,
    body: body,
    query: query,
    headers: headers,
    timeout: timeout,
    cancelToken: cancelToken,
  );

  void dispose() => _http.dispose();
}

class _BearerTokenInterceptor extends Interceptor {
  final LikeAccessTokenReader readToken;
  final String baseUrl;
  final Set<String> trustedOrigins;
  _BearerTokenInterceptor(this.readToken, this.baseUrl, this.trustedOrigins);
  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final target = _origin(options.uri.toString());
    final configured = <String>{};
    final baseOrigin = _origin(baseUrl);
    if (baseOrigin != null) configured.add(baseOrigin);
    for (final value in trustedOrigins) {
      final origin = _origin(value);
      if (origin != null) configured.add(origin);
    }
    if (target == null || !configured.contains(target)) {
      options.headers.removeWhere(
        (key, _) => key.toLowerCase() == 'authorization',
      );
      handler.next(options);
      return;
    }
    final token = await readToken();
    if (token != null && token.isNotEmpty)
      options.headers['Authorization'] = 'Bearer $token';
    handler.next(options);
  }
}

String? _origin(String value) {
  final uri = Uri.tryParse(value);
  if (uri == null || !uri.hasScheme || uri.host.isEmpty) return null;
  final port = uri.hasPort ? uri.port : (uri.scheme == 'https' ? 443 : 80);
  return '${uri.scheme.toLowerCase()}://${uri.host.toLowerCase()}:$port';
}

class _BasicTrustedOriginInterceptor extends Interceptor {
  final String baseUrl;
  final Set<String> trustedOrigins;
  _BasicTrustedOriginInterceptor(this.baseUrl, this.trustedOrigins);

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final target = _origin(options.uri.toString());
    final configured = <String>{};
    final baseOrigin = _origin(baseUrl);
    if (baseOrigin != null) configured.add(baseOrigin);
    for (final value in trustedOrigins) {
      final origin = _origin(value);
      if (origin != null) configured.add(origin);
    }
    if (target == null || !configured.contains(target)) {
      options.headers.removeWhere((key, _) {
        final normalized = key.toLowerCase();
        return normalized == 'authorization' || normalized == 'x-api-key';
      });
    }
    handler.next(options);
  }
}
