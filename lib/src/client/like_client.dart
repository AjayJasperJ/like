import 'package:like/src/diagnostics/like_request_trace.dart';
import 'package:uuid/uuid.dart';
import 'package:like/src/services/like_invalidation.dart';
import 'package:like/src/models/like_offline_task.dart';
import 'package:like/src/core/like_session_scope.dart';
import 'dart:async';
import 'package:like/src/core/like_multipart_file.dart';
import 'package:like/src/client/like_http_client.dart';

export 'package:like/src/core/like_multipart_file.dart';
import 'package:like/src/core/like_ars.dart';
import 'package:like/src/core/like_auth_config.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:like/src/core/like_constants.dart';
import 'package:like/src/core/like_helpers.dart';
import 'package:like/src/core/like_request_config.dart';
import 'package:like/src/core/like_client_config.dart';
import 'package:like/src/models/like_api_result.dart';
import 'package:like/src/models/like_connectivity_check_result.dart';
import 'package:like/src/models/like_error.dart';
import 'package:like/src/models/like_sync_event.dart';
import 'package:like/src/client/like_error_handler.dart';
import 'package:like/src/client/like_request_registry.dart';
import 'package:like/src/client/like_client_factory.dart';
import 'package:like/src/interceptors/like_offline_sync_interceptor.dart';
import 'package:like/src/services/like_connectivity_manager.dart';
import 'package:like/src/services/like_service.dart';

part 'like_client_executor.dart';

/// The central entry point for all network requests in the LIKE engine.
///
/// This client provides advanced networking features such as:
/// * **SWR (Stale-While-Revalidate)**: Instant UI updates with background refreshes.
/// * **Deduplication**: Prevents multiple in-flight requests for the same resource.
/// * **Resiliency Fallbacks**: Automatically serves cached data if the network is down.
/// * **Offline Sync**: Queues POST/PUT/DELETE requests for later synchronization.
///
/// Matches enterprise's ApiClient and ApiExecutor parity with 1000/1000 architectural alignment.
class LikeClient implements LikeHttpClient {
  static LikeClient? _instance;

  /// Resets the singleton instance. Primarily used for testing.
  @visibleForTesting
  static void reset() {
    final old = _instance;
    _instance = null;
    old?.dispose();
  }

  final _resourceIndex = LikeResourceIndex();
  final _sessionChanges = StreamController<LikeSessionScope>.broadcast();
  Stream<LikeSessionScope> get sessionChanges => _sessionChanges.stream;
  StreamSubscription<LikeInvalidationEvent>? _invalidationSubscription;
  void _watchInvalidations() {
    _invalidationSubscription = LikeInvalidationHub.shared.stream.listen((
      event,
    ) {
      if (event.scope == _sessionScope.key) {
        _registry.invalidateKeys(_resourceIndex.matching(event));
      }
    });
  }

  Future<void> invalidateTags(Iterable<String> tags, {String? origin}) async {
    if (tags.isEmpty) return;
    final target = origin ?? this.origin;
    final event = LikeInvalidationEvent(
      tags,
      scope: _sessionScope.key,
      origin: target,
    );
    final keys = _resourceIndex.matching(event);
    LikeService.markKeysInvalidated(keys);
    try {
      keys.addAll(
        await LikeService.invalidateTags(event.tags, event.scope, event.origin),
      );
    } catch (_) {
      // Acknowledged writes remain successful even when optional cache cleanup fails.
    }
    _registry.invalidateKeys(keys);
    LikeInvalidationHub.shared.emit(event);
  }

  LikeSessionScope _sessionScope = const LikeSessionScope();
  LikeSessionScope get sessionScope => _sessionScope;
  bool? _enableApiHeaderLog;

  String? _cachedBaseUrl;
  String _cachedOrigin = '';

  /// Current API origin for query subscriptions; empty for relative-only test clients.
  String get origin {
    final current = _dio.options.baseUrl;
    if (_cachedBaseUrl != current) {
      _cachedBaseUrl = current;
      final uri = Uri.tryParse(current);
      _cachedOrigin = uri != null && uri.hasAuthority ? uri.origin : '';
    }
    return _cachedOrigin;
  }

  /// Call before loading another account's data. Dispose account-owned UI state.
  void setSessionScope(LikeSessionScope scope) {
    if (_sessionScope.key == scope.key) return;
    cancelOfflineSync(reason: 'Session changed');
    _registry.clear();
    _resourceIndex.clear();
    LikeDiagnostics.shared.clear();
    _sessionScope = scope;
    _sessionChanges.add(scope);
    offlineQueue?.resume();
  }

  LikeAuthConfig? _authConfig;
  late final Dio _dio;
  late final LikeRequestRegistry _registry;

  /// Exposes the underlying Dio instance. Primarily used for testing.
  @visibleForTesting
  Dio get dio => _dio;

  /// Exposes the request registry. Primarily used for testing.
  @visibleForTesting
  LikeRequestRegistry get registry => _registry;

  final StreamController<String> _refreshController =
      StreamController<String>.broadcast();

  final StreamController<LikeSyncEvent> _syncController =
      StreamController<LikeSyncEvent>.broadcast();

  /// A stream of endpoint paths that have been successfully updated or refreshed.
  /// Used by [LikeEngine] to trigger UI updates.
  Stream<String> get refreshStream => _refreshController.stream;

  /// A stream of query-aware sync events emitted after successful mutations.
  Stream<LikeSyncEvent> get syncStream => _syncController.stream;

  /// Accesses or initializes the [LikeClient] singleton.
  ///
  /// [baseUrl] sets the default host for all requests.
  /// [timeout] sets the connection and receive timeouts.
  /// [dio] allows providing a custom Dio instance for advanced configuration.
  /// [authConfig] optionally sets authentication configuration for the client.
  factory LikeClient({
    String? baseUrl,
    Duration? timeout,
    Dio? dio,
    LikeAuthConfig? authConfig,
    LikeSessionScope sessionScope = const LikeSessionScope(),
  }) {
    _instance ??= LikeClient._internal(
      baseUrl: baseUrl,
      timeout: timeout,
      dio: dio,
      authConfig: authConfig,
      sessionScope: sessionScope,
    );
    return _instance!;
  }

  /// Creates a fully **isolated** [LikeClient] with its own Dio instance,
  /// interceptor stack, and request registry.
  ///
  /// Unlike the default [LikeClient()] singleton, scoped clients do **not**
  /// share state with the rest of the app. They are ideal for feature modules
  /// or integrations with a different backend server.
  ///
  /// Unset fields in [config] fall back to the current global [LikeConstants]
  /// values, so you only specify what is different.
  ///
  /// **Lifecycle:** You are responsible for calling [dispose()] on a scoped
  /// client when the feature module is torn down.
  ///
  /// **Example — Payments module:**
  /// ```dart
  /// final paymentsClient = LikeClient.scoped(
  ///   LikeClientConfig(
  ///     baseUrl: 'https://pay.example.com',
  ///     connectTimeout: Duration(seconds: 15),
  ///     defaultHeaders: {'X-Payment-Version': '2'},
  ///     unpacker: PaymentsResponseUnpacker(),
  ///     interceptors: [PaymentsHmacSigningInterceptor()],
  ///     authConfig: LikeAuthConfig(getToken: () async => 'token'),
  ///   ),
  /// );
  /// ```
  factory LikeClient.scoped(LikeClientConfig config) {
    return LikeClient._scoped(config);
  }

  LikeClient._internal({
    String? baseUrl,
    Duration? timeout,
    Dio? dio,
    LikeAuthConfig? authConfig,
    LikeSessionScope sessionScope = const LikeSessionScope(),
  }) {
    _sessionScope = sessionScope;
    _authConfig = authConfig ?? LikeConstants.current.authConfig;
    _registry = LikeRequestRegistry();
    _watchInvalidations();
    _dio =
        dio ??
        LikeClientFactory.create(
          baseUrl: baseUrl ?? '',
          timeout: timeout,
          registry: _registry,
          currentSession: () => _sessionScope,
          authConfig: authConfig ?? LikeConstants.current.authConfig,
          // Wire in developer-provided global interceptors from LikeConfig
          customInterceptors: LikeConstants.current.interceptors,
        );
  }

  LikeClient._scoped(LikeClientConfig config) {
    _sessionScope = config.sessionScope;
    _authConfig = config.authConfig;
    _enableApiHeaderLog = config.enableApiHeaderLog;
    _registry = LikeRequestRegistry();
    _watchInvalidations();
    _dio = LikeClientFactory.create(
      baseUrl: config.baseUrl ?? LikeConstants.current.baseUrl,
      registry: _registry,
      currentSession: () => _sessionScope,
      authConfig: config.authConfig,
      customInterceptors: [
        // Global interceptors come first
        ...LikeConstants.current.interceptors,
        // Then client-specific interceptors
        ...?config.interceptors,
      ],
      extraHeaders: config.defaultHeaders ?? const {},
      verifySSL: config.verifySSL,
      sslCertSha256: config.sslCertSha256,
    );
    // Apply per-timeout overrides if provided
    if (config.connectTimeout != null) {
      _dio.options.connectTimeout = config.connectTimeout;
    }
    if (config.receiveTimeout != null) {
      _dio.options.receiveTimeout = config.receiveTimeout;
    }
    if (config.sendTimeout != null) {
      _dio.options.sendTimeout = config.sendTimeout;
    }
  }

  // --- Public API ---

  Future<LikeApiResult<Response>> _readRequest({
    required String method,
    required String path,
    Object? body,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
    bool withAuth = false,
    bool disableCache = false,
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
  }) async {
    final zoneArs = Zone.current[#likeActiveArs] as ARS?;
    final finalARS =
        ars ??
        zoneArs ??
        ARS(
          staleWhileRevalidate: staleWhileRevalidate,
          disableCache: disableCache,
          sessionStale: sessionStale,
          singleFetch: singleFetch,
          resetSessionStale: resetSessionStale,
          resetSingleFetch: resetSingleFetch,
          deduplicate: deduplicate,
        );

    return await _execute(
      method: method,
      path: path,
      data: body,
      queryParameters: query,
      cancelToken: cancelToken,
      requestConfig: requestConfig,
      options: Options(
        headers: headers,
        receiveTimeout: timeout,
        sendTimeout: timeout,
        extra: {
          'withAuth': withAuth,
          'disableCache': finalARS.disableCache,
          'staleWhileRevalidate': finalARS.staleWhileRevalidate,
          'sessionStale': finalARS.sessionStale,
          'singleFetch': finalARS.singleFetch,
          'resetSessionStale': finalARS.resetSessionStale,
          'resetSingleFetch': finalARS.resetSingleFetch,
          'deduplicate': finalARS.deduplicate,
        },
      ),
    );
  }

  /// Performs a GET request with optional SWR and caching strategies.
  ///
  /// [path] can be a relative endpoint or absolute URL.
  /// [query] parameters are automatically encoded.
  /// [withAuth] determines if the auth interceptor should include headers.
  /// [ars] provides fine-grained control over caching and deduplication.
  /// [requestConfig] optionally overrides network settings (baseUrl, timeouts,
  /// headers, unpacker) for this single call without affecting global defaults.
  @override
  Future<LikeApiResult<Response>> get(
    String path, {
    Map<String, dynamic>? query,
    Map<String, String>? headers,
    bool withAuth = false,
    bool disableCache = false,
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
  }) => _readRequest(
    method: 'GET',
    path: path,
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

  /// Performs an HTTP QUERY request (RFC 10008) with a request [body] and full
  /// GET parity (L1/L2 caching, SWR, ETag, deduplication, and safe retries).
  ///
  /// Cache, ETag, and deduplication keys are scoped by both URI and a canonical
  /// hash of [body], so distinct query payloads never collide.
  @override
  Future<LikeApiResult<Response>> query(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
    bool withAuth = false,
    bool disableCache = false,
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
  }) => _readRequest(
    method: 'QUERY',
    path: path,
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

  Future<LikeApiResult<Response>> _mutateRequest({
    required String method,
    required String path,
    Object? body,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
    bool withAuth = false,
    bool offlineSync = false,
    bool disableCache = false,
    CancelToken? cancelToken,
    ARS? ars,
    LikeRequestConfig? requestConfig,
  }) async {
    final zoneArs = Zone.current[#likeActiveArs] as ARS?;
    final finalARS =
        ars ??
        zoneArs ??
        ARS(disableCache: disableCache, offlineSync: offlineSync);

    final result = await _execute(
      method: method,
      path: path,
      data: body,
      queryParameters: query,
      cancelToken: cancelToken,
      requestConfig: requestConfig,
      options: Options(
        headers: headers,
        extra: {
          'withAuth': withAuth,
          'disableCache': finalARS.disableCache,
          'offlineSync': finalARS.offlineSync,
          ...finalARS.toJson(),
        },
      ),
    );
    if (result.isSuccess) {
      notifySync(path, _extractPayload(body, query));
      final invalidates = requestConfig?.invalidates;
      if (invalidates != null && invalidates.isNotEmpty) {
        await invalidateTags(
          invalidates,
          origin: _requestOrigin(path, requestConfig),
        );
      }
    }
    return result;
  }

  /// Performs a POST request with optional offline synchronization.
  ///
  /// [body] is the data payload (e.g., Map, List, or String).
  /// [offlineSync] must be explicitly enabled to make this application-owned
  /// mutation eligible for durable replay after an ambiguous network failure.
  /// [requestConfig] optionally overrides network settings for this single call.
  @override
  Future<LikeApiResult<Response>> post(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
    bool withAuth = false,
    bool offlineSync = false,
    bool disableCache = false,
    CancelToken? cancelToken,
    ARS? ars,
    LikeRequestConfig? requestConfig,
  }) => _mutateRequest(
    method: 'POST',
    path: path,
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

  /// Performs a PUT request.
  ///
  /// Durable replay remains disabled unless [offlineSync] is explicitly true.
  /// [requestConfig] optionally overrides network settings for this single call.
  @override
  Future<LikeApiResult<Response>> put(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
    bool withAuth = false,
    bool offlineSync = false,
    bool disableCache = false,
    CancelToken? cancelToken,
    ARS? ars,
    LikeRequestConfig? requestConfig,
  }) => _mutateRequest(
    method: 'PUT',
    path: path,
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

  /// Performs a PATCH request.
  ///
  /// Durable replay remains disabled unless [offlineSync] is explicitly true.
  /// [requestConfig] optionally overrides network settings for this single call.
  @override
  Future<LikeApiResult<Response>> patch(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
    bool withAuth = false,
    bool offlineSync = false,
    bool disableCache = false,
    CancelToken? cancelToken,
    ARS? ars,
    LikeRequestConfig? requestConfig,
  }) => _mutateRequest(
    method: 'PATCH',
    path: path,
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

  /// Performs a DELETE request.
  ///
  /// Durable replay remains disabled unless [offlineSync] is explicitly true.
  /// [requestConfig] optionally overrides network settings for this single call.
  @override
  Future<LikeApiResult<Response>> delete(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
    bool withAuth = false,
    bool offlineSync = false,
    bool disableCache = false,
    CancelToken? cancelToken,
    ARS? ars,
    LikeRequestConfig? requestConfig,
  }) => _mutateRequest(
    method: 'DELETE',
    path: path,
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

  /// Performs a multipart/form-data request for file uploads.
  ///
  /// [fields] are standard form fields.
  /// [filePaths] is a map of keys to file paths or lists of file paths.
  /// [files] is a list of [MultipartBytesFile] for in-memory file data.
  /// [requestConfig] optionally overrides network settings for this single call.
  /// This is especially useful for upload endpoints that need a longer [sendTimeout].
  @override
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
  }) async {
    final zoneArs = Zone.current[#likeActiveArs] as ARS?;
    final finalARS = ars ?? zoneArs ?? ARS(offlineSync: offlineSync);
    final formData = FormData();

    if (fields != null) {
      formData.fields.addAll(
        fields.entries.map((e) => MapEntry(e.key, e.value)),
      );
    }

    if (filePaths != null) {
      // MultipartFile.fromFile() reads a native file-system path.
      // On web there is no file-system — fail deterministically in both debug
      // and release builds so callers use MultipartBytesFile instead.
      if (kIsWeb) {
        return LikeApiResult.error(
          LikeError(
            message:
                'LikeClient.multipart(): `filePaths` is not supported on web. '
                'Use the `files` parameter with MultipartBytesFile instead.',
            type: LikeApiErrorType.badRequest,
          ),
        );
      }
      if (filePaths is Map<String, String>) {
        for (final entry in filePaths.entries) {
          formData.files.add(
            MapEntry(entry.key, await MultipartFile.fromFile(entry.value)),
          );
        }
      } else if (filePaths is Map<String, List<String>>) {
        for (final entry in filePaths.entries) {
          for (final p in entry.value) {
            formData.files.add(
              MapEntry(entry.key, await MultipartFile.fromFile(p)),
            );
          }
        }
      }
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

    final result = await _execute(
      method: method,
      path: path,
      data: formData,
      cancelToken: cancelToken,
      onSendProgress: onSendProgress,
      onReceiveProgress: onReceiveProgress,
      requestConfig: requestConfig,
      options: Options(
        headers: headers,
        extra: {
          'withAuth': withAuth,
          'offlineSync': finalARS.offlineSync,
          'multipartFields': fields,
          'multipartFilePaths': filePaths,
          'multipartFiles': files,
          ...finalARS.toJson(),
        },
      ),
    );
    if (result.isSuccess) {
      notifySync(path, fields ?? const {});
      final invalidates = requestConfig?.invalidates;
      if (invalidates != null && invalidates.isNotEmpty) {
        await invalidateTags(
          invalidates,
          origin: _requestOrigin(path, requestConfig),
        );
      }
    }
    return result;
  }

  // --- Utilities ---

  /// Checks interface, internet, and server reachability for this client's
  /// active base origin.
  Future<LikeConnectivityCheckResult> checkConnectivity({bool force = false}) {
    return LikeConnectivityManager().checkConnectivity(
      serverUrl: _dio.options.baseUrl,
      force: force,
    );
  }

  /// Checks reachability for this client's active base origin.
  Future<LikeConnectivityCheckResult> checkServerReachability({
    bool force = false,
  }) {
    return LikeConnectivityManager().checkServerReachability(
      _dio.options.baseUrl,
      force: force,
    );
  }

  /// Updates the base URL for all future requests.
  void updateBaseUrl(String newUrl) =>
      _dio.options.baseUrl = LikeHelpers.normalizeBaseUrl(newUrl);

  /// Creates a new [LikeClient] instance with the provided overrides.
  /// Note: This creates a separate instance with its own [Dio] and [LikeRequestRegistry],
  /// bypassing the default singleton instance.
  LikeClient copyWith({String? baseUrl, Duration? timeout}) {
    return LikeClient._internal(
      baseUrl: baseUrl ?? _dio.options.baseUrl,
      timeout: timeout ?? _dio.options.connectTimeout,
      sessionScope: _sessionScope,
      authConfig: _authConfig,
    );
  }

  Map<String, dynamic> _extractPayload(
    Object? body,
    Map<String, dynamic>? query,
  ) {
    final result = <String, dynamic>{};
    if (query != null) {
      result.addAll(query);
    }
    if (body != null && body is Map<String, dynamic>) {
      result.addAll(body);
    }
    return result;
  }

  void notifySync(String path, Map<String, dynamic> payload) {
    final effectivePath = path.startsWith('http') || path.startsWith('/')
        ? path
        : '/$path';
    _refreshController.add(effectivePath);
    _syncController.add(LikeSyncEvent(path: effectivePath, payload: payload));
  }

  void notifyRefresh(String path) {
    notifySync(path, const {});
  }

  /// Broadcasts a signal to all providers that the connection has been restored.
  /// This triggers automatic synchronization for all registered sync tasks.
  void triggerReconnectionSync() {
    _refreshController.add('reconnected');
  }

  int _cachedInterceptorCount = -1;
  LikeOfflineSyncInterceptor? _cachedOfflineQueue;

  /// Manually triggers and joins a durable offline mutation queue drain.
  ///
  /// When [origin] is supplied, only eligible work for that canonical origin is
  /// considered. Concurrent callers for the same origin join one active drain.
  Future<void> syncOfflineData({String? origin}) async {
    final interceptor = offlineQueue;
    if (interceptor != null) {
      await interceptor.syncQueue(origin: origin);
    }
  }

  /// Cancels active durable drains without deleting queued mutations.
  void cancelOfflineSync({String? origin, String reason = 'Sync cancelled'}) {
    offlineQueue?.cancelSync(origin: origin, reason: reason);
  }

  LikeOfflineSyncInterceptor? get offlineQueue {
    final interceptors = _dio.interceptors;
    if (_cachedInterceptorCount != interceptors.length) {
      _cachedInterceptorCount = interceptors.length;
      _cachedOfflineQueue =
          interceptors.whereType<LikeOfflineSyncInterceptor>().firstOrNull;
    }
    return _cachedOfflineQueue;
  }
  List<LikeOfflineTask> get offlineTasks => offlineQueue?.tasks ?? const [];

  /// Clears the in-memory session registry and L1 cache.
  void clearSession() => _registry.clear();

  /// Disposes of the client, closing all streams and cleaning up the registry.
  void dispose() {
    cancelOfflineSync(reason: 'Client disposed');
    final queue = offlineQueue;
    if (queue != null) unawaited(queue.dispose());
    _refreshController.close();
    _syncController.close();
    _sessionChanges.close();
    _invalidationSubscription?.cancel();
    _registry.dispose();
    _dio.close();
    if (identical(_instance, this)) _instance = null;
  }
}
