import 'package:dio/dio.dart' show CancelToken, ProgressCallback, Response;
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:like/src/client/like_client.dart';
import 'package:like/src/core/like_ars.dart';
import 'package:like/src/core/like_request_config.dart';
import 'package:like/src/models/like_api_result.dart';

LikeClient? _defaultDirectClient;

LikeClient _resolveDirectClient(LikeClient? client) =>
    client ?? (_defaultDirectClient ??= LikeClient());

/// Overrides the shared default [LikeClient] used by top-level `direct_http`
/// helpers (`get`, `post`, `put`, `patch`, `delete`, `multipart`, `query`).
///
/// Pass `null` to reset back to lazy default [LikeClient] creation.
void setDirectHttpClient(LikeClient? client) {
  _defaultDirectClient = client;
}

/// Resets the shared default [LikeClient] used by `direct_http` helpers.
@visibleForTesting
void resetDirectHttpClient() {
  _defaultDirectClient = null;
}

/// Performs a GET request using [client] or the shared default [LikeClient].
Future<LikeApiResult<Response>> get(
  String path, {
  Map<String, dynamic>? query,
  Map<String, String>? headers,
  bool withAuth = false,
  bool disableCache = true,
  bool staleWhileRevalidate = false,
  bool sessionStale = false,
  bool singleFetch = false,
  bool resetSessionStale = false,
  bool resetSingleFetch = false,
  bool deduplicate = true,
  Duration? timeout,
  CancelToken? cancelToken,
  ARS? ars,
  LikeRequestConfig? requestConfig,
  LikeClient? client,
}) => _resolveDirectClient(client).get(
  path,
  query: query,
  headers: headers,
  withAuth: withAuth,
  disableCache: disableCache,
  staleWhileRevalidate: staleWhileRevalidate,
  sessionStale: sessionStale,
  singleFetch: singleFetch,
  resetSessionStale: resetSessionStale,
  resetSingleFetch: resetSingleFetch,
  deduplicate: deduplicate,
  timeout: timeout,
  cancelToken: cancelToken,
  ars: ars,
  requestConfig: requestConfig,
);

/// Performs an HTTP QUERY request (RFC 10008) using [client] or the shared default [LikeClient].
Future<LikeApiResult<Response>> query(
  String path, {
  Object? body,
  Map<String, dynamic>? query,
  Map<String, String>? headers,
  bool withAuth = false,
  bool disableCache = true,
  bool staleWhileRevalidate = false,
  bool sessionStale = false,
  bool singleFetch = false,
  bool resetSessionStale = false,
  bool resetSingleFetch = false,
  bool deduplicate = true,
  Duration? timeout,
  CancelToken? cancelToken,
  ARS? ars,
  LikeRequestConfig? requestConfig,
  LikeClient? client,
}) => _resolveDirectClient(client).query(
  path,
  body: body,
  query: query,
  headers: headers,
  withAuth: withAuth,
  disableCache: disableCache,
  staleWhileRevalidate: staleWhileRevalidate,
  sessionStale: sessionStale,
  singleFetch: singleFetch,
  resetSessionStale: resetSessionStale,
  resetSingleFetch: resetSingleFetch,
  deduplicate: deduplicate,
  timeout: timeout,
  cancelToken: cancelToken,
  ars: ars,
  requestConfig: requestConfig,
);

/// Performs a POST request using [client] or the shared default [LikeClient].
Future<LikeApiResult<Response>> post(
  String path, {
  Object? body,
  Map<String, dynamic>? query,
  Map<String, String>? headers,
  bool withAuth = false,
  bool offlineSync = false,
  bool disableCache = true,
  CancelToken? cancelToken,
  ARS? ars,
  LikeRequestConfig? requestConfig,
  LikeClient? client,
}) => _resolveDirectClient(client).post(
  path,
  body: body,
  query: query,
  headers: headers,
  withAuth: withAuth,
  offlineSync: offlineSync,
  disableCache: disableCache,
  cancelToken: cancelToken,
  ars: ars,
  requestConfig: requestConfig,
);

/// Performs a PUT request using [client] or the shared default [LikeClient].
Future<LikeApiResult<Response>> put(
  String path, {
  Object? body,
  Map<String, dynamic>? query,
  Map<String, String>? headers,
  bool withAuth = false,
  bool offlineSync = false,
  bool disableCache = true,
  CancelToken? cancelToken,
  ARS? ars,
  LikeRequestConfig? requestConfig,
  LikeClient? client,
}) => _resolveDirectClient(client).put(
  path,
  body: body,
  query: query,
  headers: headers,
  withAuth: withAuth,
  offlineSync: offlineSync,
  disableCache: disableCache,
  cancelToken: cancelToken,
  ars: ars,
  requestConfig: requestConfig,
);

/// Performs a PATCH request using [client] or the shared default [LikeClient].
Future<LikeApiResult<Response>> patch(
  String path, {
  Object? body,
  Map<String, dynamic>? query,
  Map<String, String>? headers,
  bool withAuth = false,
  bool offlineSync = false,
  bool disableCache = true,
  CancelToken? cancelToken,
  ARS? ars,
  LikeRequestConfig? requestConfig,
  LikeClient? client,
}) => _resolveDirectClient(client).patch(
  path,
  body: body,
  query: query,
  headers: headers,
  withAuth: withAuth,
  offlineSync: offlineSync,
  disableCache: disableCache,
  cancelToken: cancelToken,
  ars: ars,
  requestConfig: requestConfig,
);

/// Performs a DELETE request using [client] or the shared default [LikeClient].
Future<LikeApiResult<Response>> delete(
  String path, {
  Object? body,
  Map<String, dynamic>? query,
  Map<String, String>? headers,
  bool withAuth = false,
  bool offlineSync = false,
  bool disableCache = true,
  CancelToken? cancelToken,
  ARS? ars,
  LikeRequestConfig? requestConfig,
  LikeClient? client,
}) => _resolveDirectClient(client).delete(
  path,
  body: body,
  query: query,
  headers: headers,
  withAuth: withAuth,
  offlineSync: offlineSync,
  disableCache: disableCache,
  cancelToken: cancelToken,
  ars: ars,
  requestConfig: requestConfig,
);

/// Performs a multipart/form-data request using [client] or the shared default [LikeClient].
Future<LikeApiResult<Response>> multipart(
  String path, {
  String method = 'POST',
  Map<String, String>? fields,
  dynamic filePaths,
  List<MultipartBytesFile>? files,
  Map<String, String>? headers,
  bool withAuth = false,
  bool offlineSync = false,
  CancelToken? cancelToken,
  ProgressCallback? onSendProgress,
  ProgressCallback? onReceiveProgress,
  ARS? ars,
  LikeRequestConfig? requestConfig,
  LikeClient? client,
}) => _resolveDirectClient(client).multipart(
  path,
  method: method,
  fields: fields,
  filePaths: filePaths,
  files: files,
  headers: headers,
  withAuth: withAuth,
  offlineSync: offlineSync,
  cancelToken: cancelToken,
  onSendProgress: onSendProgress,
  onReceiveProgress: onReceiveProgress,
  ars: ars,
  requestConfig: requestConfig,
);
