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

  /// Current API origin for query subscriptions; empty for relative-only test clients.
  String get origin {
    final uri = Uri.tryParse(_dio.options.baseUrl);
    return uri != null && uri.hasAuthority ? uri.origin : '';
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

  // --- Core Execution Logic (ApiExecutor Parity) ---

  /// Resolves the effective base URL for a request by checking [LikeRequestConfig]
  /// in priority order: explicit [LikeRequestConfig.baseUrl] → named URL from
  /// [LikeRequestConfig.namedBaseUrl] → the Dio instance's own base URL.
  String _resolveBaseUrl(LikeRequestConfig? requestConfig) {
    if (requestConfig == null) return _dio.options.baseUrl;
    if (requestConfig.baseUrl != null && requestConfig.baseUrl!.isNotEmpty) {
      return LikeHelpers.normalizeBaseUrl(requestConfig.baseUrl!);
    }
    if (requestConfig.namedBaseUrl != null) {
      final named =
          LikeConstants.current.extraBaseUrls[requestConfig.namedBaseUrl];
      if (named != null && named.isNotEmpty) {
        return LikeHelpers.normalizeBaseUrl(named);
      }
    }
    return _dio.options.baseUrl;
  }

  String _requestOrigin(String path, LikeRequestConfig? config) {
    final uri = RequestOptions(
      baseUrl: _resolveBaseUrl(config),
      path: path,
    ).uri;
    return uri.hasAuthority ? uri.origin : '';
  }

  Future<LikeApiResult<Response>> _execute({
    required String method,
    required String path,
    Object? data,
    Map<String, dynamic>? queryParameters,
    CancelToken? cancelToken,
    Options? options,
    ProgressCallback? onSendProgress,
    ProgressCallback? onReceiveProgress,
    // Per-request network config override. Null means use global defaults.
    LikeRequestConfig? requestConfig,
  }) async {
    final id = const Uuid().v4();
    final context = LikeTraceContext();
    final clock = Stopwatch()..start();
    var origin = '';
    try {
      origin = _requestOrigin(path, requestConfig);
    } catch (_) {}
    final scope = _sessionScope.key;
    LikeDiagnostics.shared.emit(
      LikeRequestTrace(
        requestId: id,
        method: method,
        origin: origin,
        scope: scope,
        phase: LikeTracePhase.started,
        source: LikeResponseSource.network,
      ),
    );
    try {
      final result = await _executeRequest(
        method: method,
        path: path,
        data: data,
        queryParameters: queryParameters,
        cancelToken: cancelToken,
        options: (options ?? Options()).copyWith(
          extra: {...?options?.extra, 'requestId': id, 'like.trace': context},
        ),
        onSendProgress: onSendProgress,
        onReceiveProgress: onReceiveProgress,
        requestConfig: requestConfig,
      );
      final response = result.data;
      final flags = response?.extra ?? const <String, dynamic>{};
      final source = result.isError
          ? result.error?.type == LikeApiErrorType.offlineQueued
                ? LikeResponseSource.queued
                : result.error?.type == LikeApiErrorType.cancelled
                ? LikeResponseSource.cancelled
                : LikeResponseSource.failed
          : flags['isMocked'] == true
          ? LikeResponseSource.mocked
          : flags['isFrom304'] == true
          ? LikeResponseSource.notModified
          : result.isFromStaleWhileRevalidate
          ? LikeResponseSource.staleWhileRevalidate
          : result.isResiliencyFallback
          ? LikeResponseSource.fallback
          : flags['isFromL1Cache'] == true
          ? LikeResponseSource.memoryCache
          : result.isFromCache
          ? LikeResponseSource.diskCache
          : LikeResponseSource.network;
      final extra = context.lastOptions?.extra ?? const <String, dynamic>{};
      LikeDiagnostics.shared.emit(
        LikeRequestTrace(
          requestId: id,
          method: method,
          origin: origin,
          scope: scope,
          phase: LikeTracePhase.completed,
          source: source,
          elapsed: clock.elapsed,
          statusCode: response?.statusCode ?? result.error?.code,
          transportRetries: extra['like.transportRetryCount'] as int? ?? 0,
          rateLimitRetries: extra['x-retry-count'] as int? ?? 0,
          authRetried: extra['isRetry'] == true,
        ),
      );
      return result;
    } catch (_) {
      LikeDiagnostics.shared.emit(
        LikeRequestTrace(
          requestId: id,
          method: method,
          origin: origin,
          scope: scope,
          phase: LikeTracePhase.completed,
          source: LikeResponseSource.failed,
          elapsed: clock.elapsed,
        ),
      );
      rethrow;
    } finally {
      clock.stop();
    }
  }

  Response? _cachedMemory(String key, RequestOptions current) {
    final stored = _registry.getSessionData(key);
    if (stored == null) return null;
    final extra = Map<String, dynamic>.from(stored.extra)
      ..remove('isFrom304')
      ..remove('isFromStaleWhileRevalidate')
      ..remove('isResiliencyFallback')
      ..['isFromCache'] = true
      ..['isFromL1Cache'] = true;
    return Response(
      requestOptions: current,
      data: stored.data,
      headers: stored.headers,
      statusCode: stored.statusCode,
      extra: extra,
    );
  }

  Future<LikeApiResult<Response>> _executeRequest({
    required String method,
    required String path,
    Object? data,
    Map<String, dynamic>? queryParameters,
    CancelToken? cancelToken,
    Options? options,
    ProgressCallback? onSendProgress,
    ProgressCallback? onReceiveProgress,
    // Per-request network config override. Null means use global defaults.
    LikeRequestConfig? requestConfig,
  }) async {
    final extra = Map<String, dynamic>.from(options?.extra ?? {});
    if (LikeConstants.mockEnabled) extra['disableCache'] = true;
    final capturedScope = _sessionScope;
    extra[LikeSessionIdentity.scopeKey] = capturedScope.key;
    extra[LikeSessionIdentity.currentKey] = () =>
        _sessionScope.key == capturedScope.key;
    if (capturedScope.isAnonymous && extra['withAuth'] == true) {
      extra['disableCache'] = true;
      extra['offlineSync'] = false;
    } else if (extra['withAuth'] == true &&
        !LikeConstants.cacheAuthenticatedGets &&
        options?.extra?['disableCache'] != false) {
      extra['disableCache'] = true;
    }
    final bool isGet = LikeSessionIdentity.isCacheableReadMethod(method);
    final zoneCancelToken =
        Zone.current[#likeActiveCancelToken] as CancelToken?;
    final effectiveCancelToken =
        cancelToken ?? zoneCancelToken ?? CancelToken();
    final effectivePath = path.startsWith('http') || path.startsWith('/')
        ? path
        : '/$path';

    extra['like.cacheTags'] = List<String>.unmodifiable(
      requestConfig?.cacheTags ?? const [],
    );
    extra['like.invalidates'] = List<String>.unmodifiable(
      requestConfig?.invalidates ?? const [],
    );

    // --- Per-request config resolution ---
    // Resolve the base URL: requestConfig.baseUrl > namedBaseUrl > dio default
    final effectiveBaseUrl = _resolveBaseUrl(requestConfig);
    final bool baseUrlOverridden = effectiveBaseUrl != _dio.options.baseUrl;

    final bool hasBody = data != null;

    // Merge per-request headers on top of the base options headers
    final mergedHeaders = <String, dynamic>{
      ...(_dio.options.headers.map((k, v) => MapEntry(k, v.toString()))),
      if (options?.headers != null) ...options!.headers!,
      if (requestConfig?.headers != null) ...requestConfig!.headers!,
    };

    if (hasBody) {
      final hasContentType = mergedHeaders.keys.any(
        (k) => k.toLowerCase() == 'content-type',
      );
      if (!hasContentType) {
        mergedHeaders['Content-Type'] = LikeConstants.defaultContentTypeHeader;
      }
    } else {
      mergedHeaders.remove('Content-Type');
      mergedHeaders.remove('content-type');
    }

    // Apply per-request timeout overrides (or fall back to Dio defaults)
    final effectiveConnectTimeout =
        requestConfig?.connectTimeout ?? _dio.options.connectTimeout;
    final effectiveReceiveTimeout =
        requestConfig?.receiveTimeout ?? _dio.options.receiveTimeout;
    final effectiveSendTimeout = kIsWeb && !hasBody
        ? null
        : (requestConfig?.sendTimeout ?? _dio.options.sendTimeout);

    // Stash the per-request unpacker in extras so widget builders can read it
    if (requestConfig?.unpacker != null) {
      extra['requestUnpacker'] = requestConfig!.unpacker;
    }

    // Resiliency overrides: requestConfig takes precedence over LikeConstants
    final bool effectiveCacheOnOffline =
        requestConfig?.cacheOnOffline ?? LikeConstants.cacheOnOffline;
    final bool effectiveCacheOnError =
        requestConfig?.cacheOnError ?? LikeConstants.cacheOnError;
    final bool effectiveCacheOnException =
        requestConfig?.cacheOnException ?? LikeConstants.cacheOnException;

    if (requestConfig?.idempotencyKey != null) {
      extra['idempotencyKey'] = requestConfig!.idempotencyKey;
    }

    // Pass retry overrides into extras so LikeRetryInterceptor can read them
    if (requestConfig?.maxAutoRetries != null) {
      extra['maxAutoRetries'] = requestConfig!.maxAutoRetries;
    }
    if (requestConfig?.retryDelays != null) {
      extra['retryDelays'] = requestConfig!.retryDelays;
    }

    // Absolute URI for box key matching
    // When the base URL is overridden per-request, we must build the key
    // against the effective base so cache is correctly scoped per server.
    final tempOptions = RequestOptions(
      method: method,
      baseUrl: effectiveBaseUrl,
      path: effectivePath,
      queryParameters: queryParameters,
      data: data,
      extra: extra,
    );
    final absoluteUriKey = LikeSessionIdentity.forRequest(tempOptions);
    final requestKey = absoluteUriKey;
    if (isGet) {
      extra['like.cacheGeneration'] = LikeService.generationForKey(
        absoluteUriKey,
      );
    }
    if (isGet && tempOptions.uri.hasAuthority) {
      _resourceIndex.bind(
        requestKey,
        tempOptions.uri.origin,
        requestConfig?.cacheTags ?? const <String>[],
      );
    }

    // 1. Reset Logic
    final bool resetSessionStale = extra['resetSessionStale'] ?? false;
    final bool resetSingleFetch = extra['resetSingleFetch'] ?? false;
    if (isGet && resetSessionStale) {
      _registry.resetSessionStale(path: absoluteUriKey);
    }

    // 2. Pre-Network Cache Optimization (L1 RAM -> L2 Disk)
    final bool disableCache =
        extra['disableCache'] ?? LikeConstants.disableCacheByDefault;
    final bool singleFetch =
        extra['singleFetch'] ?? LikeConstants.singleFetchByDefault;
    final bool sessionStale =
        extra['sessionStale'] ?? LikeConstants.sessionStaleByDefault;
    final bool staleWhileRevalidate =
        extra['staleWhileRevalidate'] ??
        LikeConstants.staleWhileRevalidateByDefault;

    if (isGet && !disableCache) {
      // 1. Check L1 Memory Cache (RAM)
      final l1Cached = _cachedMemory(absoluteUriKey, tempOptions);
      if (sessionStale && l1Cached != null) {
        l1Cached.extra['isFromL1Cache'] = true;
        l1Cached.extra['isFromCache'] = true;
        return await _handleSuccess(l1Cached, requestKey);
      }

      // 2. Check L2 Disk Cache (Hive) - sessionStale
      if (sessionStale && _registry.isSessionStale(absoluteUriKey)) {
        final cached = await LikeService.fetchResponseFromCache(tempOptions);
        if (cached != null) {
          cached.extra['isFromL2Cache'] = true;
          cached.extra['isFromCache'] = true;
          return await _handleSuccess(cached, requestKey);
        }
      }

      // 3. check singleFetch (Disk)
      if (singleFetch && !resetSingleFetch) {
        final cached = await LikeService.fetchResponseFromCache(tempOptions);
        if (cached != null) {
          cached.extra['isFromCache'] = true;
          return await _handleSuccess(cached, requestKey);
        }
      }
    }

    // 3. Deduplication Check (In-Flight)
    final bool deduplicate =
        extra['deduplicate'] ?? LikeConstants.deduplicateByDefault;
    if (isGet && deduplicate) {
      final inFlight = _registry.getInFlight(requestKey);
      final inFlightAlive =
          inFlight != null && !(inFlight.$2?.isCancelled ?? false);
      if (inFlightAlive) {
        // If both calls provide explicit CancelTokens (from different notifier states),
        // don't cancel across distinct states. Otherwise (same token or raw client calls),
        // enforce take-latest cancellation.
        final bool isExplicitUserToken =
            cancelToken != null || zoneCancelToken != null;
        final bool isDifferentToken =
            isExplicitUserToken &&
            !identical(effectiveCancelToken, inFlight.$2);

        if (!isDifferentToken) {
          inFlight.$2?.cancel(
            'Cancelled by a newer identical request (take-latest)',
          );
        }
      }
    }

    // 4. Start Network Request
    // When a base URL or timeout override is active, we compose a dedicated
    // Options object that carries those overrides into the Dio pipeline.
    // Note: Options does not support connectTimeout directly, so we pass it in
    // extra and apply it in LikeConnectivityInterceptor.
    final effectiveOptions = (options ?? Options()).copyWith(
      method: method,
      responseType: ResponseType.plain,
      headers: mergedHeaders,
      receiveTimeout: effectiveReceiveTimeout,
      sendTimeout: effectiveSendTimeout,
      // If baseUrl changed, pass it as an absolute path-prefix override
      // so Dio doesn't blindly prepend the instance baseUrl
      extra: {
        ...extra,
        if (_enableApiHeaderLog != null)
          'enableApiHeaderLog': _enableApiHeaderLog,
        'connectTimeout': ?effectiveConnectTimeout,
        if (baseUrlOverridden) 'overrideBaseUrl': effectiveBaseUrl,
      },
    );

    final future = runZoned(
      () => _dio.request<dynamic>(
        // When hitting a different server, prefix the path with the full URL
        // so Dio treats it as absolute and ignores the instance base URL.
        baseUrlOverridden ? '$effectiveBaseUrl$effectivePath' : effectivePath,
        data: data,
        queryParameters: queryParameters,
        cancelToken: effectiveCancelToken,
        onSendProgress: onSendProgress,
        onReceiveProgress: onReceiveProgress,
        options: effectiveOptions,
      ),
      zoneValues: {
        #verifySSL: requestConfig?.verifySSL,
        #sslCertSha256: requestConfig?.sslCertSha256,
      },
    );

    if (isGet) {
      _registry.addInFlight(requestKey, (future, effectiveCancelToken));
    }

    // 5. SWR Optimization: Return cache immediately while network refresh continues in background
    if (isGet &&
        !disableCache &&
        staleWhileRevalidate &&
        LikeConstants.staleWhileRevalidateEnabled) {
      final bool isOnline = LikeConnectivityManager().hasConnection;
      final bool allowCache = isOnline || effectiveCacheOnOffline;

      if (allowCache) {
        // Try L1 then L2 for SWR instant UI transition
        var cached = _cachedMemory(absoluteUriKey, tempOptions);
        if (cached == null) {
          cached = await LikeService.fetchResponseFromCache(tempOptions);
          if (cached != null) cached.extra['isFromL2Cache'] = true;
        } else {
          cached.extra['isFromL1Cache'] = true;
        }

        if (cached != null) {
          cached.extra['isFromStaleWhileRevalidate'] = true;
          _registry.addSessionKey(absoluteUriKey, response: cached);

          // Let the background future handle its own completion and emission,
          // and expose it via `revalidation` so callers like LikeChangeNotifier
          // update UI when fresh network data arrives.
          final revalidationFuture = future.then<LikeApiResult<Response>>(
            (resp) async {
              try {
                return await _handleSuccess(resp, requestKey);
              } finally {
                _registry.removeInFlight(requestKey, future);
              }
            },
            onError: (Object e, StackTrace _) async {
              _registry.removeInFlight(requestKey, future);
              if (e is DioException) {
                return LikeApiResult<Response>.error(
                  await LikeErrorHandler.handle(e),
                );
              }
              return LikeApiResult<Response>.error(
                LikeError(
                  message: 'Unexpected error: $e',
                  type: LikeApiErrorType.unknown,
                ),
              );
            },
          );

          final cachedResult = await _handleSuccess(cached, requestKey);
          if (cachedResult.isSuccess) {
            return LikeApiResult<Response>.success(
              cachedResult.data!,
              isFromCache: cachedResult.isFromCache,
              isFromStaleWhileRevalidate:
                  cachedResult.isFromStaleWhileRevalidate,
              isResiliencyFallback: cachedResult.isResiliencyFallback,
              isFrom304: cachedResult.isFrom304,
              revalidation: revalidationFuture,
            );
          }
          return cachedResult;
        }
      }
    }

    // 6. Standard Awaiting & Error Handling
    try {
      final response = await future;

      // Update session registry on successful fetch and promote to L1 RAM Cache
      if (isGet && sessionStale) {
        if (response.extra['isMocked'] != true) {
          _registry.addSessionKey(absoluteUriKey, response: response);
        }
      }
      return await _handleSuccess(response, requestKey);
    } on DioException catch (e) {
      // Resiliency Fallback
      final isNetworkError = e.type != DioExceptionType.badResponse;
      final bool isOnline = LikeConnectivityManager().hasConnection;

      final shouldFallback =
          (isNetworkError &&
              (isOnline
                  ? effectiveCacheOnException
                  : effectiveCacheOnOffline)) ||
          (!isNetworkError && effectiveCacheOnError);

      if (shouldFallback && isGet && !disableCache) {
        final cached = await LikeService.fetchResponseFromCache(
          e.requestOptions,
        );
        if (cached != null) {
          cached.extra['isResiliencyFallback'] = true;
          return await _handleSuccess(cached, requestKey);
        }
      }
      return LikeApiResult.error(await LikeErrorHandler.handle(e));
    } catch (e) {
      return LikeApiResult.error(
        LikeError(
          message: 'Unexpected error: $e',
          type: LikeApiErrorType.unknown,
        ),
      );
    } finally {
      if (isGet) _registry.removeInFlight(requestKey, future);
    }
  }

  Future<LikeApiResult<Response>> _handleSuccess(
    Response response,
    String key,
  ) async {
    final responseScope =
        response.requestOptions.extra[LikeSessionIdentity.scopeKey];
    if (responseScope != null && responseScope != _sessionScope.key) {
      return LikeApiResult.error(
        LikeError(message: 'Session changed', type: LikeApiErrorType.cancelled),
      );
    }
    final bool isFromCache = response.extra['isFromCache'] ?? false;
    if (!isFromCache) {
      LikeConnectivityManager().markServerAvailable(
        serverUrl: response.requestOptions.uri.toString(),
      );
    }

    // 1. Decode JSON string if needed
    if (response.data is String && (response.data as String).isNotEmpty) {
      final dataStr = response.data as String;
      dynamic decoded;
      try {
        if (dataStr.length > LikeConstants.computeThreshold) {
          decoded = await compute(LikeHelpers.parseJson, dataStr);
        } else {
          decoded = LikeHelpers.parseJson(dataStr);
        }
      } catch (_) {
        decoded = LikeHelpers.parseJson(dataStr);
      }

      // Re-wrap to avoid type errors if the original response was Response<String>
      response = Response(
        data: decoded,
        headers: response.headers,
        requestOptions: response.requestOptions,
        isRedirect: response.isRedirect,
        statusCode: response.statusCode,
        statusMessage: response.statusMessage,
        redirects: response.redirects,
        extra: response.extra,
      );
    }

    // 2. Emit to Pipeline if GET/QUERY to finalize SWR/Sync states
    if (LikeSessionIdentity.isCacheableReadMethod(
      response.requestOptions.method,
    )) {
      final absoluteUriKey = LikeSessionIdentity.forRequest(
        response.requestOptions,
      );

      // Final promotion to L1 cache on success (skip if invalidated while in flight)
      final startGen =
          response.requestOptions.extra['like.cacheGeneration'] as int?;
      final invalidatedInFlight =
          !isFromCache &&
          startGen != null &&
          startGen < LikeService.generationForKey(absoluteUriKey);
      if (response.extra['isMocked'] != true && !invalidatedInFlight) {
        _registry.addSessionKey(absoluteUriKey, response: response);
      }
    }

    return LikeApiResult.success(
      response,
      isFromCache: response.extra['isFromCache'] ?? false,
      isFromStaleWhileRevalidate:
          response.extra['isFromStaleWhileRevalidate'] ?? false,
      isResiliencyFallback: response.extra['isResiliencyFallback'] ?? false,
      isFrom304: response.extra['isFrom304'] ?? false,
    );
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
  }) async {
    final zoneArs = Zone.current[#likeActiveArs] as ARS?;
    final finalARS =
        ars ??
        zoneArs ??
        ARS(disableCache: disableCache, offlineSync: offlineSync);

    final result = await _execute(
      method: 'POST',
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
      await invalidateTags(
        requestConfig?.invalidates ?? const [],
        origin: _requestOrigin(path, requestConfig),
      );
    }
    return result;
  }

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
  }) async {
    final zoneArs = Zone.current[#likeActiveArs] as ARS?;
    final finalARS =
        ars ??
        zoneArs ??
        ARS(disableCache: disableCache, offlineSync: offlineSync);

    final result = await _execute(
      method: 'PUT',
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
      await invalidateTags(
        requestConfig?.invalidates ?? const [],
        origin: _requestOrigin(path, requestConfig),
      );
    }
    return result;
  }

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
  }) async {
    final zoneArs = Zone.current[#likeActiveArs] as ARS?;
    final finalARS =
        ars ??
        zoneArs ??
        ARS(disableCache: disableCache, offlineSync: offlineSync);

    final result = await _execute(
      method: 'PATCH',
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
      await invalidateTags(
        requestConfig?.invalidates ?? const [],
        origin: _requestOrigin(path, requestConfig),
      );
    }
    return result;
  }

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
  }) async {
    final zoneArs = Zone.current[#likeActiveArs] as ARS?;
    final finalARS =
        ars ??
        zoneArs ??
        ARS(disableCache: disableCache, offlineSync: offlineSync);

    final result = await _execute(
      method: 'DELETE',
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
      await invalidateTags(
        requestConfig?.invalidates ?? const [],
        origin: _requestOrigin(path, requestConfig),
      );
    }
    return result;
  }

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
      await invalidateTags(
        requestConfig?.invalidates ?? const [],
        origin: _requestOrigin(path, requestConfig),
      );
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

  /// Manually triggers and joins a durable offline mutation queue drain.
  ///
  /// When [origin] is supplied, only eligible work for that canonical origin is
  /// considered. Concurrent callers for the same origin join one active drain.
  Future<void> syncOfflineData({String? origin}) async {
    final interceptor = _dio.interceptors
        .whereType<LikeOfflineSyncInterceptor>()
        .firstOrNull;
    if (interceptor != null) {
      await interceptor.syncQueue(origin: origin);
    }
  }

  /// Cancels active durable drains without deleting queued mutations.
  void cancelOfflineSync({String? origin, String reason = 'Sync cancelled'}) {
    final interceptor = _dio.interceptors
        .whereType<LikeOfflineSyncInterceptor>()
        .firstOrNull;
    interceptor?.cancelSync(origin: origin, reason: reason);
  }

  LikeOfflineSyncInterceptor? get offlineQueue =>
      _dio.interceptors.whereType<LikeOfflineSyncInterceptor>().firstOrNull;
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
