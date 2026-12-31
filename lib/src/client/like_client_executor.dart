part of 'like_client.dart';

LikeResponseSource _resolveResponseSource(
  LikeApiResult<Response> result,
  Map<String, dynamic> flags,
) {
  if (result.isError) {
    final type = result.error?.type;
    if (type == LikeApiErrorType.offlineQueued) {
      return LikeResponseSource.queued;
    }
    if (type == LikeApiErrorType.cancelled) {
      return LikeResponseSource.cancelled;
    }
    return LikeResponseSource.failed;
  }
  if (flags['isMocked'] == true) return LikeResponseSource.mocked;
  if (flags['isFrom304'] == true) return LikeResponseSource.notModified;
  if (result.isFromStaleWhileRevalidate) {
    return LikeResponseSource.staleWhileRevalidate;
  }
  if (result.isResiliencyFallback) return LikeResponseSource.fallback;
  if (flags['isFromL1Cache'] == true) return LikeResponseSource.memoryCache;
  if (result.isFromCache) return LikeResponseSource.diskCache;
  return LikeResponseSource.network;
}

extension _LikeClientExecutor on LikeClient {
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

  String _originFor(String baseUrl, String path) {
    final uri = RequestOptions(baseUrl: baseUrl, path: path).uri;
    return uri.hasAuthority ? uri.origin : '';
  }

  String _requestOrigin(String path, LikeRequestConfig? config) =>
      _originFor(_resolveBaseUrl(config), path);

  Future<LikeApiResult<Response>> _execute({
    required String method,
    required String path,
    Object? data,
    Map<String, dynamic>? queryParameters,
    CancelToken? cancelToken,
    Options? options,
    ProgressCallback? onSendProgress,
    ProgressCallback? onReceiveProgress,
    LikeRequestConfig? requestConfig,
  }) async {
    final id = const Uuid().v4();
    final context = LikeTraceContext();
    final clock = Stopwatch()..start();
    final effectiveBaseUrl = _resolveBaseUrl(requestConfig);
    var origin = '';
    try {
      origin = _originFor(effectiveBaseUrl, path);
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
        resolvedBaseUrl: effectiveBaseUrl,
      );
      final response = result.data;
      final flags = response?.extra ?? const <String, dynamic>{};
      final source = _resolveResponseSource(result, flags);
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

  Future<LikeApiResult<Response>?> _tryPreNetworkCache({
    required String absoluteUriKey,
    required RequestOptions tempOptions,
    required bool sessionStale,
    required bool singleFetch,
    required bool resetSingleFetch,
  }) async {
    if (sessionStale) {
      final l1Cached = _cachedMemory(absoluteUriKey, tempOptions);
      if (l1Cached != null) {
        return await _handleSuccess(l1Cached, absoluteUriKey);
      }

      if (_registry.isSessionStale(absoluteUriKey)) {
        final cached = await LikeService.fetchResponseFromCache(tempOptions);
        if (cached != null) {
          cached.extra['isFromL2Cache'] = true;
          cached.extra['isFromCache'] = true;
          return await _handleSuccess(cached, absoluteUriKey);
        }
      }
    }

    if (singleFetch && !resetSingleFetch) {
      final cached = await LikeService.fetchResponseFromCache(tempOptions);
      if (cached != null) {
        cached.extra['isFromCache'] = true;
        return await _handleSuccess(cached, absoluteUriKey);
      }
    }

    return null;
  }

  void _deduplicateInFlight({
    required String requestKey,
    required CancelToken? cancelToken,
    required CancelToken? zoneCancelToken,
    required CancelToken effectiveCancelToken,
  }) {
    final inFlight = _registry.getInFlight(requestKey);
    final inFlightAlive =
        inFlight != null && !(inFlight.$2?.isCancelled ?? false);
    if (!inFlightAlive) return;

    final bool isExplicitUserToken =
        cancelToken != null || zoneCancelToken != null;
    final bool isDifferentToken =
        isExplicitUserToken && !identical(effectiveCancelToken, inFlight.$2);

    if (!isDifferentToken) {
      inFlight.$2?.cancel(
        'Cancelled by a newer identical request (take-latest)',
      );
    }
  }

  Future<LikeApiResult<Response>?> _tryStaleWhileRevalidate({
    required String absoluteUriKey,
    required RequestOptions tempOptions,
    required Future<Response> networkFuture,
    required bool effectiveCacheOnOffline,
  }) async {
    final bool isOnline = LikeConnectivityManager().hasConnection;
    if (!isOnline && !effectiveCacheOnOffline) return null;

    var cached = _cachedMemory(absoluteUriKey, tempOptions);
    if (cached == null) {
      cached = await LikeService.fetchResponseFromCache(tempOptions);
      if (cached != null) cached.extra['isFromL2Cache'] = true;
    }
    if (cached == null) return null;

    cached.extra['isFromStaleWhileRevalidate'] = true;
    final revalidationFuture = networkFuture.then<LikeApiResult<Response>>(
      (resp) async {
        try {
          return await _handleSuccess(resp, absoluteUriKey);
        } finally {
          _registry.removeInFlight(absoluteUriKey, networkFuture);
        }
      },
      onError: (Object e, StackTrace _) async {
        _registry.removeInFlight(absoluteUriKey, networkFuture);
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

    final cachedResult = await _handleSuccess(cached, absoluteUriKey);
    if (cachedResult.isSuccess) {
      return LikeApiResult<Response>.success(
        cachedResult.data!,
        isFromCache: cachedResult.isFromCache,
        isFromStaleWhileRevalidate: cachedResult.isFromStaleWhileRevalidate,
        isResiliencyFallback: cachedResult.isResiliencyFallback,
        isFrom304: cachedResult.isFrom304,
        revalidation: revalidationFuture,
      );
    }
    return cachedResult;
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
    LikeRequestConfig? requestConfig,
    String? resolvedBaseUrl,
  }) async {
    final extra = Map<String, dynamic>.from(options?.extra ?? {});
    if (LikeConstants.mockEnabled) extra['disableCache'] = true;
    final capturedScope = _sessionScope;
    final offlineRequested = extra['offlineSync'] == true;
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
    // Request-level offline opt-in must survive ARS/cache overrides. The only
    // intentional exception is an authenticated request without an application
    // session owner, which must never be persisted under an anonymous scope.
    if (offlineRequested &&
        !(capturedScope.isAnonymous && extra['withAuth'] == true)) {
      extra['offlineSync'] = true;
    }
    final bool isGet = LikeSessionIdentity.isCacheableReadMethod(method);
    final effectivePath = path.startsWith('http') || path.startsWith('/')
        ? path
        : '/$path';

    extra['like.cacheTags'] = List<String>.unmodifiable(
      requestConfig?.cacheTags ?? const [],
    );
    extra['like.invalidates'] = List<String>.unmodifiable(
      requestConfig?.invalidates ?? const [],
    );

    if (requestConfig?.unpacker != null) {
      extra['requestUnpacker'] = requestConfig!.unpacker;
    }

    final effectiveBaseUrl = resolvedBaseUrl ?? _resolveBaseUrl(requestConfig);

    final zoneCancelToken =
        Zone.current[#likeActiveCancelToken] as CancelToken?;
    final effectiveCancelToken =
        cancelToken ?? zoneCancelToken ?? CancelToken();
    if (effectiveCancelToken.isCancelled) {
      return LikeApiResult.error(
        LikeError(
          message: 'Request cancelled',
          type: LikeApiErrorType.cancelled,
        ),
      );
    }
    final mergedHeaders = <String, dynamic>{};
    for (final entry in _dio.options.headers.entries) {
      mergedHeaders[entry.key] = entry.value.toString();
    }
    void mergeHeaders(Map<String, dynamic>? values) {
      if (values == null) return;
      for (final entry in values.entries) {
        mergedHeaders.removeWhere(
          (key, _) => key.toLowerCase() == entry.key.toLowerCase(),
        );
        mergedHeaders[entry.key] = entry.value;
      }
    }

    mergeHeaders(options?.headers);
    mergeHeaders(requestConfig?.headers);
    final tempOptions = RequestOptions(
      method: method,
      baseUrl: effectiveBaseUrl,
      path: effectivePath,
      queryParameters: queryParameters,
      data: data,
      headers: mergedHeaders,
      cancelToken: effectiveCancelToken,
      extra: extra,
    );
    final absoluteUriKey = LikeSessionIdentity.forRequest(tempOptions);
    if (isGet) {
      extra['like.cacheGeneration'] = LikeService.generationForKey(
        absoluteUriKey,
      );
    }
    if (isGet && tempOptions.uri.hasAuthority) {
      _resourceIndex.bind(
        absoluteUriKey,
        tempOptions.uri.origin,
        requestConfig?.cacheTags ?? const <String>[],
      );
    }

    final bool resetSessionStale = extra['resetSessionStale'] ?? false;
    final bool resetSingleFetch = extra['resetSingleFetch'] ?? false;
    final policy = requestConfig?.cachePolicy;
    if (policy == LikeCachePolicy.networkOnly ||
        policy == LikeCachePolicy.noStore) {
      extra['disableCache'] = true;
    }
    if (policy == LikeCachePolicy.staleWhileRevalidate) {
      extra['staleWhileRevalidate'] = true;
      extra['sessionStale'] = true;
    }
    if (policy == LikeCachePolicy.cacheFirst ||
        policy == LikeCachePolicy.cacheOnly) {
      extra['singleFetch'] = true;
    }
    if (policy == LikeCachePolicy.cacheIfOffline) {
      extra['cacheOnOffline'] = true;
      extra['cacheOnException'] = true;
    }
    if (isGet && resetSessionStale) {
      _registry.resetSessionStale(path: absoluteUriKey);
    }

    final bool disableCache =
        !LikeConstants.cacheEnabled ||
        LikeSessionIdentity.hasSensitiveUrlParameter(tempOptions.uri) ||
        (extra['disableCache'] ?? LikeConstants.disableCacheByDefault);
    extra['disableCache'] = disableCache;
    final bool singleFetch =
        extra['singleFetch'] ?? LikeConstants.singleFetchByDefault;
    final bool sessionStale =
        extra['sessionStale'] ?? LikeConstants.sessionStaleByDefault;
    final bool staleWhileRevalidate =
        extra['staleWhileRevalidate'] ??
        LikeConstants.staleWhileRevalidateByDefault;

    if (isGet && !disableCache) {
      final cachedHit = await _tryPreNetworkCache(
        absoluteUriKey: absoluteUriKey,
        tempOptions: tempOptions,
        sessionStale: sessionStale,
        singleFetch: singleFetch,
        resetSingleFetch: resetSingleFetch,
      );
      if (cachedHit != null) return cachedHit;
      if (policy == LikeCachePolicy.cacheOnly) {
        return LikeApiResult.error(
          LikeError(
            message: 'No cached response is available for this request.',
            type: LikeApiErrorType.notFound,
          ),
        );
      }
    }

    final bool baseUrlOverridden = effectiveBaseUrl != _dio.options.baseUrl;
    final bool hasBody = data != null;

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

    final effectiveConnectTimeout =
        requestConfig?.connectTimeout ?? _dio.options.connectTimeout;
    final effectiveReceiveTimeout =
        requestConfig?.receiveTimeout ?? _dio.options.receiveTimeout;
    final effectiveSendTimeout = kIsWeb && !hasBody
        ? null
        : (requestConfig?.sendTimeout ?? _dio.options.sendTimeout);

    final bool effectiveCacheOnOffline =
        policy == LikeCachePolicy.cacheIfOffline ||
        (requestConfig?.cacheOnOffline ?? LikeConstants.cacheOnOffline);
    final bool effectiveCacheOnError =
        requestConfig?.cacheOnError ?? LikeConstants.cacheFallbackEnabled;
    final bool effectiveCacheOnException =
        policy == LikeCachePolicy.cacheIfOffline ||
        (requestConfig?.cacheOnException ?? LikeConstants.cacheFallbackEnabled);

    if (requestConfig?.idempotencyKey != null) {
      extra['idempotencyKey'] = requestConfig!.idempotencyKey;
    }
    if (requestConfig?.maxAutoRetries != null) {
      extra['maxAutoRetries'] = requestConfig!.maxAutoRetries;
    }
    if (requestConfig?.retryDelays != null) {
      extra['retryDelays'] = requestConfig!.retryDelays;
    }

    final bool deduplicate =
        LikeConstants.deduplicateEnabled &&
        (extra['deduplicate'] ?? LikeConstants.deduplicateByDefault);
    if (isGet && deduplicate) {
      _deduplicateInFlight(
        requestKey: absoluteUriKey,
        cancelToken: cancelToken,
        zoneCancelToken: zoneCancelToken,
        effectiveCancelToken: effectiveCancelToken,
      );
    }

    final effectiveOptions = (options ?? Options()).copyWith(
      method: method,
      responseType: ResponseType.plain,
      headers: mergedHeaders,
      receiveTimeout: effectiveReceiveTimeout,
      sendTimeout: effectiveSendTimeout,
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
      _registry.addInFlight(absoluteUriKey, (future, effectiveCancelToken));
    }

    if (isGet &&
        !disableCache &&
        staleWhileRevalidate &&
        LikeConstants.staleWhileRevalidateEnabled) {
      final swrResult = await _tryStaleWhileRevalidate(
        absoluteUriKey: absoluteUriKey,
        tempOptions: tempOptions,
        networkFuture: future,
        effectiveCacheOnOffline: effectiveCacheOnOffline,
      );
      if (swrResult != null) return swrResult;
    }

    try {
      final response = await future;

      return await _handleSuccess(response, absoluteUriKey);
    } on DioException catch (e) {
      if (offlineRequested &&
          !isGet &&
          LikeOfflineSyncInterceptor.isNetworkError(e) &&
          e.error != 'OFFLINE_QUEUED') {
        final reason = capturedScope.isAnonymous && extra['withAuth'] == true
            ? 'offline_queue_session_required'
            : !LikeConstants.offlineSyncEnabled
            ? 'offline_queue_disabled'
            : offlineQueue == null || !LikeService.storageAvailable
            ? 'offline_queue_storage_unavailable'
            : 'offline_queue_persist_failed';
        return LikeApiResult.error(
          LikeError(
            message: switch (reason) {
              'offline_queue_session_required' =>
                'Offline action not saved: an account session scope is required.',
              'offline_queue_disabled' =>
                'Offline action not saved: offline sync is disabled.',
              'offline_queue_storage_unavailable' =>
                'Offline action not saved: queue storage is unavailable. Initialize LikeService before creating the client.',
              _ => 'Offline action could not be persisted.',
            },
            type: LikeApiErrorType.network,
            transportReason: reason,
          ),
        );
      }
      final isNetworkError = e.type != DioExceptionType.badResponse;
      final bool isOnline = LikeConnectivityManager().hasConnection;

      final shouldFallback =
          (isNetworkError &&
              (isOnline
                  ? effectiveCacheOnException
                  : effectiveCacheOnOffline)) ||
          (!isNetworkError && effectiveCacheOnError);

      if (shouldFallback &&
          isGet &&
          !disableCache &&
          !effectiveCancelToken.isCancelled &&
          e.type != DioExceptionType.cancel &&
          e.type != DioExceptionType.badCertificate) {
        final cached = await LikeService.fetchResponseFromCache(
          e.requestOptions,
        );
        if (cached != null) {
          cached.extra['isCacheFallback'] = true;
          cached.extra['isResiliencyFallback'] = true;
          return await _handleSuccess(cached, absoluteUriKey);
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
      if (isGet) _registry.removeInFlight(absoluteUriKey, future);
    }
  }

  Future<LikeApiResult<Response>> _handleSuccess(
    Response response,
    String key,
  ) async {
    if (response.requestOptions.cancelToken?.isCancelled == true) {
      return LikeApiResult.error(
        LikeError(
          message: 'Request cancelled',
          type: LikeApiErrorType.cancelled,
        ),
      );
    }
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

    if (response.data is String && (response.data as String).isNotEmpty) {
      final dataStr = response.data as String;
      dynamic decoded;
      try {
        if (dataStr.length > LikeConstants.computeThreshold) {
          decoded = await runInLikeWorker(LikeHelpers.parseJson, dataStr);
        } else {
          decoded = LikeHelpers.parseJson(dataStr);
        }
      } catch (_) {
        decoded = LikeHelpers.parseJson(dataStr);
      }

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

    if (LikeSessionIdentity.isCacheableReadMethod(
      response.requestOptions.method,
    )) {
      final absoluteUriKey = LikeSessionIdentity.forRequest(
        response.requestOptions,
      );

      final startGen =
          response.requestOptions.extra['like.cacheGeneration'] as int?;
      final invalidatedInFlight =
          !isFromCache &&
          startGen != null &&
          startGen < LikeService.generationForKey(absoluteUriKey);
      if (LikeSessionIdentity.canCacheResponse(response) &&
          !invalidatedInFlight) {
        _registry.addSessionKey(absoluteUriKey, response: response);
      }
    }

    return LikeApiResult.success(
      response,
      isFromCache: response.extra['isFromCache'] ?? false,
      isFromStaleWhileRevalidate:
          response.extra['isFromStaleWhileRevalidate'] ?? false,
      isCacheFallback:
          response.extra['isCacheFallback'] ??
          response.extra['isResiliencyFallback'] ??
          false,
      isFrom304: response.extra['isFrom304'] ?? false,
    );
  }
}
