import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:like_lite/src/client/like_ssl_stub.dart'
    if (dart.library.io) 'like_ssl_io.dart';
import 'package:like_core/src/core/like_data_unpacker.dart';
import 'package:like_core/src/core/like_multipart_file.dart';
import 'package:like_core/src/models/like_api_result.dart';
import 'package:like_core/src/models/like_error.dart';

/// Lightweight, Hive-free, connectivity-free HTTP client for `package:like_lite/like_lite.dart`.
class LikeHttpLiteClient {
  final Dio dio;
  final LikeDataUnpacker unpacker;

  LikeHttpLiteClient({
    String baseUrl = '',
    Duration connectTimeout = const Duration(seconds: 30),
    Duration receiveTimeout = const Duration(seconds: 30),
    Duration sendTimeout = const Duration(seconds: 30),
    Map<String, String> defaultHeaders = const {},
    this.unpacker = const DefaultLikeUnpacker(),
    bool verifySSL = true,
    this.allowInsecureHttp = false,
    String sslCertSha256 = '',
    List<Interceptor> interceptors = const [],
    HttpClientAdapter? adapter,
  }) : dio = Dio(
         BaseOptions(
           baseUrl: baseUrl,
           connectTimeout: connectTimeout,
           receiveTimeout: receiveTimeout,
           sendTimeout: sendTimeout,
           headers: defaultHeaders,
           responseType: ResponseType.plain,
         ),
       ) {
    if (adapter != null) {
      dio.httpClientAdapter = adapter;
    } else {
      setupSSL(dio, verifySSL: verifySSL, sslCertSha256: sslCertSha256);
    }
    dio.interceptors.addAll([
      ...interceptors,
      if (!allowInsecureHttp) _HttpsOnlyInterceptor(),
    ]);
  }

  final bool allowInsecureHttp;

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
  }) async {
    if (!allowInsecureHttp) {
      final requestUri = Uri.tryParse(path);
      final baseUri = Uri.tryParse(dio.options.baseUrl);
      final effectiveUri = requestUri == null
          ? null
          : requestUri.hasScheme
          ? requestUri
          : baseUri?.resolveUri(requestUri);
      if (effectiveUri == null ||
          effectiveUri.scheme.toLowerCase() != 'https') {
        return LikeApiResult.error(
          LikeError(
            message: 'LIKE Lite requires HTTPS requests.',
            type: LikeApiErrorType.network,
          ),
        );
      }
    }
    try {
      final response = await dio.request<dynamic>(
        path,
        data: body,
        queryParameters: query,
        cancelToken: cancelToken,
        onSendProgress: onSendProgress,
        onReceiveProgress: onReceiveProgress,
        options: Options(
          method: method,
          headers: headers,
          receiveTimeout: timeout,
          sendTimeout: timeout,
        ),
      );
      var payload = response.data;
      if (payload is String && payload.isNotEmpty) {
        try {
          payload = jsonDecode(payload);
        } catch (_) {}
      }
      final unpacked = unpacker.unpack(payload);
      if (!unpacked.isSuccess) {
        return LikeApiResult.error(
          LikeError(
            message: unpacked.message.isNotEmpty
                ? unpacked.message
                : 'Request failed',
            type: LikeApiErrorType.server,
            code: response.statusCode,
            rawResponse: payload,
          ),
        );
      }
      response.data = unpacked.data;
      return LikeApiResult.success(response);
    } on DioException catch (e) {
      return LikeApiResult.error(_mapDioException(e));
    } catch (e) {
      return LikeApiResult.error(
        LikeError(message: e.toString(), type: LikeApiErrorType.unknown),
      );
    }
  }

  LikeError _mapDioException(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return LikeError(
          message: e.message ?? 'Request timed out',
          type: LikeApiErrorType.timeout,
        );
      case DioExceptionType.cancel:
        return LikeError(
          message: e.message ?? 'Request cancelled',
          type: LikeApiErrorType.cancelled,
        );
      case DioExceptionType.badCertificate:
        return LikeError(
          message: e.message ?? 'Bad SSL certificate',
          type: LikeApiErrorType.network,
        );
      case DioExceptionType.connectionError:
        return LikeError(
          message: e.message ?? 'Connection error',
          type: LikeApiErrorType.network,
        );
      case DioExceptionType.badResponse:
        final code = e.response?.statusCode;
        final type = switch (code) {
          400 => LikeApiErrorType.badRequest,
          401 => LikeApiErrorType.unauthorized,
          403 => LikeApiErrorType.forbidden,
          404 => LikeApiErrorType.notFound,
          _ when code != null && code >= 500 => LikeApiErrorType.server,
          _ => LikeApiErrorType.unknown,
        };
        return LikeError(
          message: e.message ?? 'HTTP ${code ?? "error"}',
          type: type,
          code: code,
          rawResponse: e.response?.data,
        );
      default:
        return LikeError(
          message: e.message ?? 'Unknown error',
          type: LikeApiErrorType.unknown,
        );
    }
  }

  void dispose() => dio.close();
}

class _HttpsOnlyInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (options.uri.scheme.toLowerCase() != 'https') {
      handler.reject(
        DioException(
          requestOptions: options,
          message: 'LIKE Lite requires HTTPS requests.',
        ),
      );
      return;
    }
    handler.next(options);
  }
}

LikeHttpLiteClient? _defaultLiteClient;

LikeHttpLiteClient _resolveLiteClient(LikeHttpLiteClient? client) =>
    client ?? (_defaultLiteClient ??= LikeHttpLiteClient());

/// Overrides the shared default [LikeHttpLiteClient] used by `like_lite.dart`.
void setLikeHttpClient(LikeHttpLiteClient? client) {
  _defaultLiteClient = client;
}

/// Resets the shared default [LikeHttpLiteClient].
@visibleForTesting
void resetLikeHttpClient() {
  _defaultLiteClient = null;
}

/// Performs a lightweight GET request.
Future<LikeApiResult<Response>> get(
  String path, {
  Map<String, dynamic>? query,
  Map<String, String>? headers,
  Duration? timeout,
  CancelToken? cancelToken,
  LikeHttpLiteClient? client,
}) => _resolveLiteClient(client).request(
  'GET',
  path,
  query: query,
  headers: headers,
  timeout: timeout,
  cancelToken: cancelToken,
);

/// Performs a lightweight HTTP QUERY request.
Future<LikeApiResult<Response>> query(
  String path, {
  Object? body,
  Map<String, dynamic>? query,
  Map<String, String>? headers,
  Duration? timeout,
  CancelToken? cancelToken,
  LikeHttpLiteClient? client,
}) => _resolveLiteClient(client).request(
  'QUERY',
  path,
  body: body,
  query: query,
  headers: headers,
  timeout: timeout,
  cancelToken: cancelToken,
);

/// Performs a lightweight POST request.
Future<LikeApiResult<Response>> post(
  String path, {
  Object? body,
  Map<String, dynamic>? query,
  Map<String, String>? headers,
  Duration? timeout,
  CancelToken? cancelToken,
  LikeHttpLiteClient? client,
}) => _resolveLiteClient(client).request(
  'POST',
  path,
  body: body,
  query: query,
  headers: headers,
  timeout: timeout,
  cancelToken: cancelToken,
);

/// Performs a lightweight PUT request.
Future<LikeApiResult<Response>> put(
  String path, {
  Object? body,
  Map<String, dynamic>? query,
  Map<String, String>? headers,
  Duration? timeout,
  CancelToken? cancelToken,
  LikeHttpLiteClient? client,
}) => _resolveLiteClient(client).request(
  'PUT',
  path,
  body: body,
  query: query,
  headers: headers,
  timeout: timeout,
  cancelToken: cancelToken,
);

/// Performs a lightweight PATCH request.
Future<LikeApiResult<Response>> patch(
  String path, {
  Object? body,
  Map<String, dynamic>? query,
  Map<String, String>? headers,
  Duration? timeout,
  CancelToken? cancelToken,
  LikeHttpLiteClient? client,
}) => _resolveLiteClient(client).request(
  'PATCH',
  path,
  body: body,
  query: query,
  headers: headers,
  timeout: timeout,
  cancelToken: cancelToken,
);

/// Performs a lightweight DELETE request.
Future<LikeApiResult<Response>> delete(
  String path, {
  Object? body,
  Map<String, dynamic>? query,
  Map<String, String>? headers,
  Duration? timeout,
  CancelToken? cancelToken,
  LikeHttpLiteClient? client,
}) => _resolveLiteClient(client).request(
  'DELETE',
  path,
  body: body,
  query: query,
  headers: headers,
  timeout: timeout,
  cancelToken: cancelToken,
);

/// Performs a lightweight multipart/form-data request.
Future<LikeApiResult<Response>> multipart(
  String path, {
  String method = 'POST',
  Map<String, String>? fields,
  List<MultipartBytesFile>? files,
  Map<String, String>? headers,
  Duration? timeout,
  CancelToken? cancelToken,
  ProgressCallback? onSendProgress,
  ProgressCallback? onReceiveProgress,
  LikeHttpLiteClient? client,
}) {
  final formData = FormData();
  if (fields != null) {
    formData.fields.addAll(fields.entries.map((e) => MapEntry(e.key, e.value)));
  }
  if (files != null) {
    for (final f in files) {
      formData.files.add(
        MapEntry(
          f.field,
          MultipartFile.fromBytes(
            f.bytes,
            filename: f.filename,
            contentType: f.contentType,
          ),
        ),
      );
    }
  }
  return _resolveLiteClient(client).request(
    method,
    path,
    body: formData,
    headers: headers,
    timeout: timeout,
    cancelToken: cancelToken,
    onSendProgress: onSendProgress,
    onReceiveProgress: onReceiveProgress,
  );
}
