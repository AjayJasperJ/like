# `like` Package — Complete Modules & Symbols Listing

> Exhaustive inventory of every module, class, widget, mixin, enum, extension, typedef, top-level function/variable, constructor, field, getter/setter, and method in `lib/` (including `public`, `testing`, and `internal` surfaces).

## 1. Summary Inventory

| Metric | Count |
| :--- | ---: |
| **Entrypoint Barrels** (`lib/like.dart`, `lib/testing.dart`) | 2 |
| **Source Modules (`lib/src/**/*.dart`)** | 82 |
| **Public Modules (`like.dart`)** | 53 |
| **Testing-Surface Modules (`testing.dart`)** | 12 |
| **Internal Modules** | 17 |
| **Classes** | 117 |
| **Widgets** | 10 |
| **Mixins** | 3 |
| **Enums** | 15 |
| **Extensions** | 4 |
| **Typedefs** | 15 |
| **Top-Level Functions** | 17 |
| **Top-Level Variables / Constants** | 3 |
| **Total Top-Level Declarations** | 184 |
| **Constructors** | 117 |
| **Fields** | 653 |
| **Getters / Setters** | 287 |
| **Methods** | 560 |
| **Enum Values** | 82 |

## 2. Entrypoint Barrels

- `lib/like.dart` — Main public API barrel (exports core, extensions, helpers, models, client, services, engine, mixins, mocking, widgets, interceptors, diagnostics, and `CancelToken`, `Response` from `package:dio/dio.dart`).
- `lib/testing.dart` — Explicit testing surface barrel (re-exports `like.dart` plus `LikeClientFactory`, `LikeRequestRegistry`, internal interceptors, connectivity/pipeline/sync managers, and `HttpClientAdapter`, `RequestOptions`, `ResponseBody`, `Options` from `package:dio/dio.dart`).

## 3. Module Index

| # | Module | Surface | Top-Level Symbols |
| ---: | :--- | :--- | :--- |
| 1 | `lib/src/core/like_ars.dart` | public (like.dart) | `typedef ARS`, `LikeARS` |
| 2 | `lib/src/core/like_auth_config.dart` | public (like.dart) | `LikeAuthConfig` |
| 3 | `lib/src/core/like_client_config.dart` | public (like.dart) | `LikeClientConfig` |
| 4 | `lib/src/core/like_config.dart` | public (like.dart) | `LikeToastConfig`, `LikeConfig` |
| 5 | `lib/src/core/like_constants.dart` | public (like.dart) | `LikeConstants` |
| 6 | `lib/src/core/like_data_unpacker.dart` | public (like.dart) | `LikeDataUnpacker`, `LikeUnpackedResponse`, `DefaultLikeUnpacker` |
| 7 | `lib/src/core/like_helpers.dart` | internal | `LikeHelpers`, `LikeMultipartFile` |
| 8 | `lib/src/core/like_multipart_file.dart` | internal | `MultipartBytesFile` |
| 9 | `lib/src/core/like_request_config.dart` | public (like.dart) | `LikeRequestConfig` |
| 10 | `lib/src/core/like_retry_policy.dart` | public (like.dart) | `LikeRetryPolicy` |
| 11 | `lib/src/core/like_session_scope.dart` | public (like.dart) | `LikeSessionScope`, `LikeSessionIdentity`, `LikeSessionInterceptor` |
| 12 | `lib/src/client/internal/like_helpers.dart` | internal | `LikeHelpers` |
| 13 | `lib/src/client/internal/like_mapper.dart` | internal | `LikeMapper`, `_MapperTask` |
| 14 | `lib/src/client/internal/like_registry.dart` | internal | `LikeRegistry` |
| 15 | `lib/src/client/like_client.dart` | public (like.dart) | `LikeClient` |
| 16 | `lib/src/client/like_client_factory.dart` | testing (testing.dart) | `LikeClientFactory` |
| 17 | `lib/src/client/like_error_handler.dart` | public (like.dart) | `LikeErrorHandler` |
| 18 | `lib/src/client/like_http_client.dart` | public (like.dart) | `LikeHttpClient` |
| 19 | `lib/src/client/like_request_registry.dart` | testing (testing.dart) | `_L1CacheEntry`, `LikeRequestRegistry` |
| 20 | `lib/src/client/like_ssl_io.dart` | internal | `void setupSSL` |
| 21 | `lib/src/client/like_ssl_stub.dart` | internal | `void setupSSL` |
| 22 | `lib/src/client/like_websocket_client.dart` | public (like.dart) | `_WsLifecycleObserver`, `LikeWebSocketClient` |
| 23 | `lib/src/engine/like_engine.dart` | public (like.dart) | `_LikeLifecycleObserver`, `_LikePipelineStateBinding`, `LikeEngine`, `_LikeGranularSyncTask`, `typedef StateEngine` |
| 24 | `lib/src/interceptors/like_auth_interceptor.dart` | public (like.dart) | `LikeAuthInterceptor` |
| 25 | `lib/src/interceptors/like_cache_interceptor.dart` | testing (testing.dart) | `LikeCacheInterceptor` |
| 26 | `lib/src/interceptors/like_connectivity_interceptor.dart` | testing (testing.dart) | `LikeConnectivityInterceptor` |
| 27 | `lib/src/interceptors/like_etag_interceptor.dart` | testing (testing.dart) | `LikeEtagInterceptor` |
| 28 | `lib/src/interceptors/like_logger_interceptor.dart` | internal | `LikeLoggerInterceptor` |
| 29 | `lib/src/interceptors/like_mock_interceptor.dart` | public (like.dart) | `LikeMockInterceptor` |
| 30 | `lib/src/interceptors/like_offline_sync_interceptor.dart` | testing (testing.dart) | `LikeOfflineSyncInterceptor` |
| 31 | `lib/src/interceptors/like_perf_interceptors.dart` | internal | `LikePerformanceInterceptor`, `LikeThrottlingInterceptor` |
| 32 | `lib/src/interceptors/like_pipeline_interceptor.dart` | testing (testing.dart) | `LikePipelineInterceptor` |
| 33 | `lib/src/interceptors/like_retry_interceptor.dart` | testing (testing.dart) | `LikeRetryInterceptor` |
| 34 | `lib/src/services/app_cache_manager.dart` | public (like.dart) | `AppCacheManager`, `AppCacheUtils` |
| 35 | `lib/src/services/internal/like_io_stub.dart` | internal | `SocketException`, `HandshakeException`, `HttpException`, `OSError`, `InternetAddress`, `HttpClientResponse`, `HttpClientRequest`, `HttpClient`, `Socket`, `FileMode`, `FileSystemEntity`, `File`, `Directory`, `WebSocket` |
| 36 | `lib/src/services/internal/like_paths_io.dart` | internal | `Future<String?> getTempDirPath`, `Future<String?> getDocsDirPath` |
| 37 | `lib/src/services/internal/like_paths_stub.dart` | internal | `Future<String?> getTempDirPath`, `Future<String?> getDocsDirPath` |
| 38 | `lib/src/services/like_base_api_service.dart` | public (like.dart) | `typedef BaseApiService`, `LikeBaseApiService` |
| 39 | `lib/src/services/like_connectivity_manager.dart` | testing (testing.dart) | `typedef LikeInterfaceCheck`, `typedef LikeInternetCheck`, `typedef LikeServerCheck`, `LikeConnectivityManager`, `_InterfaceResult` |
| 40 | `lib/src/services/like_invalidation.dart` | public (like.dart) | `LikeInvalidationEvent`, `LikeInvalidationHub`, `LikeResourceIndex` |
| 41 | `lib/src/services/like_logger.dart` | public (like.dart) | `LikeLogLevel`, `LikeLogger` |
| 42 | `lib/src/services/like_mock_controller.dart` | public (like.dart) | `LikeMockFailure`, `MockRule`, `MockController` |
| 43 | `lib/src/services/like_mock_scenario.dart` | public (like.dart) | `LikeMockScenario` |
| 44 | `lib/src/services/like_offline_sync_manager.dart` | testing (testing.dart) | `LikeOfflineSyncManager` |
| 45 | `lib/src/services/like_pipeline.dart` | testing (testing.dart) | `LikePipeline` |
| 46 | `lib/src/services/like_replay_codec.dart` | public (like.dart) | `LikeReplayCodec`, `DefaultLikeReplayCodec` |
| 47 | `lib/src/services/like_service.dart` | public (like.dart) | `LikeStorageStatus`, `LikeService` |
| 48 | `lib/src/services/like_sync_manager.dart` | testing (testing.dart) | `LikeSyncStatus`, `LikeSyncManager` |
| 49 | `lib/src/services/like_utils.dart` | internal | `LikeToastStyle`, `LikeUtils` |
| 50 | `lib/src/models/like_api_result.dart` | public (like.dart) | `typedef ApiResult<T>`, `LikeApiResult`, `ApiResultFutureX`, `_IsolateMapperParams`, `T _isolateMapper<T>` |
| 51 | `lib/src/models/like_connectivity_check_result.dart` | public (like.dart) | `LikeConnectivityCheckReason`, `LikeConnectivityCheckResult` |
| 52 | `lib/src/models/like_connectivity_transition.dart` | public (like.dart) | `LikeConnectivityTransition` |
| 53 | `lib/src/models/like_error.dart` | public (like.dart) | `LikeApiErrorType`, `LikeError` |
| 54 | `lib/src/models/like_event.dart` | internal | `LikeEvent` |
| 55 | `lib/src/models/like_notifier_state.dart` | public (like.dart) | `LikeNotifierState`, `typedef NotifierState<T>`, `PaginatedNotifierState` |
| 56 | `lib/src/models/like_offline_task.dart` | public (like.dart) | `LikeOfflineTaskStatus`, `LikeOfflineTask` |
| 57 | `lib/src/models/like_optimistic_store.dart` | public (like.dart) | `_OptimisticLayer`, `LikeOptimisticStore` |
| 58 | `lib/src/models/like_paged_query.dart` | public (like.dart) | `LikePageSnapshot`, `LikePagedQuery` |
| 59 | `lib/src/models/like_paginated_response.dart` | public (like.dart) | `LikePaginatedResponse`, `_ExtractedPage` |
| 60 | `lib/src/models/like_query.dart` | public (like.dart) | `LikeQuery`, `LikeQueryNotifier` |
| 61 | `lib/src/models/like_resync_state.dart` | internal | `LikeResyncPhase`, `LikeResyncTrigger`, `LikeResyncState` |
| 62 | `lib/src/models/like_state_response.dart` | public (like.dart) | `typedef StateResponse<T>`, `typedef States`, `typedef LikeModelFactory<T>`, `LikeState`, `LikeStateResponse`, `extension LikeStateResponseExtension<T> on LikeStateResponse<T>` |
| 63 | `lib/src/models/like_sync_event.dart` | internal | `LikeSyncEvent` |
| 64 | `lib/src/models/like_sync_task.dart` | public (like.dart) | `LikeSyncPriority`, `LikeSyncTask`, `LikeAdHocSyncTask` |
| 65 | `lib/src/mixins/like_change_notifier.dart` | public (like.dart) | `LikeChangeNotifier` |
| 66 | `lib/src/mixins/like_screen_mixin.dart` | public (like.dart) | `final RouteObserver<ModalRoute<void>> likeRouteObserver`, `LikeScreenMixin` |
| 67 | `lib/src/mixins/like_state_mixin.dart` | public (like.dart) | `_LikePipelineStateBinding`, `LikeStateMixin`, `typedef StateMixin`, `_LikeProviderSyncTask`, `_LikeGranularSyncTask`, `_LikeStateSyncTask` |
| 68 | `lib/src/widgets/like_builder.dart` | public (like.dart) | `typedef LikeStateResponseBuilder<T>`, `T? _castLikeData<T>`, `Widget _buildLikeStateWidget<T>`, `LikeBuilder`, `_LikeBuilderState`, `LikeNotifierBuilder`, `LikeResponseBuilder` |
| 69 | `lib/src/widgets/like_cache_image.dart` | public (like.dart) | `LikeCacheImage` |
| 70 | `lib/src/widgets/like_infinite_scroll.dart` | public (like.dart) | `LikeInfiniteScroll` |
| 71 | `lib/src/widgets/like_root.dart` | public (like.dart) | `Like`, `_LikeState` |
| 72 | `lib/src/widgets/like_sliver_builder.dart` | public (like.dart) | `typedef LikeStateResponseBuilderSliver<T extends Object>`, `T? _castSliverData<T extends Object>`, `Widget _buildLikeSliverWidget<T extends Object>`, `LikeSliverBuilder`, `_LikeSliverBuilderState`, `LikeNotifierSliver`, `LikeResponseSliver` |
| 73 | `lib/src/widgets/like_when.dart` | public (like.dart) | `Future<void> updateNotifier<T extends Object>`, `Future<void> likeWhenNotifier<T extends Object>`, `LikeWhen` |
| 74 | `lib/src/helpers/like_pagination.dart` | public (like.dart) | `PaginationTool`, `typedef Pagination<T>` |
| 75 | `lib/src/extensions/date_time_extensions.dart` | public (like.dart) | `LikeDateTimeExtension` |
| 76 | `lib/src/extensions/json_parse.dart` | public (like.dart) | `JsonParse`, `Map<String, dynamic> jsonMap` |
| 77 | `lib/src/extensions/number_extensions.dart` | public (like.dart) | `LikeNumExtension` |
| 78 | `lib/src/extensions/string_extensions.dart` | public (like.dart) | `LikeStringExtension` |
| 79 | `lib/src/diagnostics/like_network_quality.dart` | public (like.dart) | `LikeNetworkQuality`, `LikeNetworkQualitySample`, `LikeNetworkQualityMonitor`, `LikeNetworkQualityInterceptor` |
| 80 | `lib/src/diagnostics/like_redaction.dart` | public (like.dart) | `LikeRedaction` |
| 81 | `lib/src/diagnostics/like_request_trace.dart` | public (like.dart) | `LikeResponseSource`, `LikeTracePhase`, `LikeRequestTrace`, `LikeDiagnostics`, `LikeTraceContext`, `LikeTraceCaptureInterceptor` |
| 82 | `lib/src/debug/like_suggestions.dart` | internal | `LikeSuggestion`, `bool _hasPrintedSuggestion`, `void printRandomSuggestion`, `void printAllSuggestions`, `const List<LikeSuggestion> _suggestions` |

## 4. Detailed Module-by-Module Breakdown

### Core Configuration & Constants (`lib/src/core/`)

#### `lib/src/core/like_ars.dart`
- **Surface**: `public (like.dart)`

- **Typedefs**:
  - `typedef ARS = LikeARS`
- **Class**: `class LikeARS`
  - *Constructors*:
    - `const LikeARS({ this.visibility = false, this.staleWhileRevalidate = false, this.refresh = false, this.singleFetch = false, this.sessionStale = false, this.disableCache = false, this.resetSingleFetch = false, this.resetSessionStale = false, this.offlineSync = false, this.verifySSL = true, this.checkAvailability = false, this.deduplicate = true, this.suppressErrors = true, this.skip = false, })`
    - `factory LikeARS.fromJson(Map<String, dynamic> json)`
  - *Fields*:
    - `final bool staleWhileRevalidate`
    - `final bool refresh`
    - `final bool singleFetch`
    - `final bool sessionStale`
    - `final bool disableCache`
    - `final bool resetSingleFetch`
    - `final bool resetSessionStale`
    - `final bool suppressErrors`
    - `final bool offlineSync`
    - `final bool verifySSL`
    - `final bool checkAvailability`
    - `final bool deduplicate`
    - `final bool visibility`
    - `final bool skip`
  - *Methods*:
    - `LikeARS copyWith({ bool? staleWhileRevalidate, bool? refresh, bool? singleFetch, bool? sessionStale, bool? disableCache, bool? resetSingleFetch, bool? resetSessionStale, bool? offlineSync, bool? verifySSL, bool? checkAvailability, bool? deduplicate, bool? suppressErrors, bool? visibility, bool? skip, })`
    - `Map<String, dynamic> toJson()`

#### `lib/src/core/like_auth_config.dart`
- **Surface**: `public (like.dart)`

- **Class**: `class LikeAuthConfig`
  - *Constructors*:
    - `const LikeAuthConfig({ this.getToken, this.refreshToken, this.onLogout, this.getApiKey, })`
  - *Fields*:
    - `final FutureOr<String?> Function()? getToken`
    - `final FutureOr<String?> Function()? refreshToken`
    - `final FutureOr<void> Function({int? statusCode, bool force})? onLogout`
    - `final FutureOr<String?> Function()? getApiKey`
  - *Getters / Setters*:
    - `bool get hasTokenSupplier`
    - `bool get hasRefreshSupplier`
    - `bool get hasLogoutSupplier`
    - `bool get hasApiKeySupplier`
  - *Methods*:
    - `LikeAuthConfig copyWith({ FutureOr<String?> Function()? getToken, FutureOr<String?> Function()? refreshToken, FutureOr<void> Function({int? statusCode, bool force})? onLogout, FutureOr<String?> Function()? getApiKey, })`
    - `String toString()`

#### `lib/src/core/like_client_config.dart`
- **Surface**: `public (like.dart)`

- **Class**: `class LikeClientConfig`
  - *Constructors*:
    - `const LikeClientConfig({ this.sessionScope = const LikeSessionScope(), this.baseUrl, this.authConfig, this.connectTimeout, this.receiveTimeout, this.sendTimeout, this.defaultHeaders, this.unpacker, this.verifySSL, this.sslCertSha256, this.enableApiHeaderLog, this.interceptors, })`
  - *Fields*:
    - `final LikeSessionScope sessionScope`
    - `final String? baseUrl`
    - `final LikeAuthConfig? authConfig`
    - `final Duration? connectTimeout`
    - `final Duration? receiveTimeout`
    - `final Duration? sendTimeout`
    - `final Map<String, String>? defaultHeaders`
    - `final LikeDataUnpacker? unpacker`
    - `final bool? verifySSL`
    - `final String? sslCertSha256`
    - `final bool? enableApiHeaderLog`
    - `final List<Interceptor>? interceptors`
  - *Methods*:
    - `String toString()`

#### `lib/src/core/like_config.dart`
- **Surface**: `public (like.dart)`

- **Class**: `class LikeToastConfig`
  - *Constructors*:
    - `const LikeToastConfig({ this.connected, this.disconnected, this.slowInternet, this.resync, this.actionQueued, this.cacheUse, this.swrUse, })`
  - *Fields*:
    - `final void Function(String message)? connected`
    - `final void Function(String message)? disconnected`
    - `final void Function(String message)? slowInternet`
    - `final void Function(String message, double progress)? resync`
    - `final void Function(String message)? actionQueued`
    - `final void Function(String message)? cacheUse`
    - `final void Function(String message)? swrUse`
- **Class**: `class LikeConfig`
  - *Constructors*:
    - `LikeConfig({ required this.projectName, this.authConfig, this.toastConfig, this.baseUrl = , this.unpacker = const DefaultLikeUnpacker(), this.extraBaseUrls = const {}, this.defaultHeaders = const {}, this.connectTimeout = const Duration(seconds: 30), this.receiveTimeout = const Duration(seconds: 30), this.sendTimeout = const Duration(seconds: 30), this.initTimeout = const Duration(seconds: 15), this.connTimeout = const Duration(seconds: 5), this.connDebounceMs = 500, this.enableLogging = true, this.silentConsole = false, this.silentSyncLogs = false, this.compactApiLogs = false, this.silentApiStartLogs = false, this.disableFileLogging = false, this.verboseLogging = false, this.sensitiveHeaders = const [ , , ], this.enableRedaction = true, this.enableApiHeaderLog = true, this.allowUnsafeReplay = false, this.computeThresholdKB = 100, bool? verifySSL, this.sslCertSha256 = , this.cacheEnabled = true, this.cacheAuthenticatedGets = true, this.staleWhileRevalidateEnabled = true, this.deduplicateEnabled = true, this.perfTrackingEnabled = true, this.rateLimitEnabled = true, this.autoRetryRateLimit = true, this.mockEnabled = false, this.throttleEnabled = true, this.silentRefreshEnabled = true, this.cacheOnOffline = false, this.cacheOnError = false, this.cacheOnException = false, this.maxAutoRetries = 3, this.retryDelays = const [1, 2, 4], this.automaticConnectivityChecksEnabled = true, this.automaticFailureCheckCooldown = const Duration(seconds: 3), this.offlineSyncEnabled = true, this.backgroundSyncEnabled = true, this.withAuthByDefault = true, this.offlineSyncByDefault = false, this.disableCacheByDefault = false, this.disableLoggerByDefault = false, this.suppressErrorsByDefault = false, this.staleWhileRevalidateByDefault = false, this.sessionStaleByDefault = false, this.singleFetchByDefault = false, this.refreshByDefault = false, this.bottomRefreshByDefault = false, this.healthCheckByDefault = false, this.deduplicateByDefault = true, this.cacheTTL = 7, this.maxL1CacheItems = 200, this.maxInFlightRequests = 100, this.sessionStaleTTL = 5, this.imageStalePeriod = 90, this.maxImageCacheItems = 5000, this.maxImageCacheMB = 500.0, this.minImageCacheMB = 400.0, String? boxApiCache, String? boxOfflineQueue, String? boxCacheMetadata, String? boxEtags, this.connCheckHost = , this.supportWeb = kIsWeb, this.interceptors = const [], })`
  - *Fields*:
    - `final LikeAuthConfig? authConfig`
    - `final LikeToastConfig? toastConfig`
    - `final String projectName`
    - `final String baseUrl`
    - `final Map<String, String> extraBaseUrls`
    - `final Duration connectTimeout`
    - `final Duration receiveTimeout`
    - `final Duration sendTimeout`
    - `final Duration initTimeout`
    - `final Duration connTimeout`
    - `final int connDebounceMs`
    - `final bool enableLogging`
    - `final bool silentConsole`
    - `final bool silentSyncLogs`
    - `final bool compactApiLogs`
    - `final bool silentApiStartLogs`
    - `final bool disableFileLogging`
    - `final bool verboseLogging`
    - `final List<String> sensitiveHeaders`
    - `final bool enableRedaction`
    - `final bool enableApiHeaderLog`
    - `final bool allowUnsafeReplay`
    - `final int computeThresholdKB`
    - `final LikeDataUnpacker unpacker`
    - `final Map<String, String> defaultHeaders`
    - `final bool verifySSL`
    - `final String sslCertSha256`
    - `final bool cacheEnabled`
    - `final bool cacheAuthenticatedGets`
    - `final bool staleWhileRevalidateEnabled`
    - `final bool deduplicateEnabled`
    - `final bool perfTrackingEnabled`
    - `final bool rateLimitEnabled`
    - `final bool autoRetryRateLimit`
    - `final bool mockEnabled`
    - `final bool throttleEnabled`
    - `final bool silentRefreshEnabled`
    - `final bool cacheOnOffline`
    - `final bool cacheOnError`
    - `final bool cacheOnException`
    - `final int maxAutoRetries`
    - `final List<int> retryDelays`
    - `final bool automaticConnectivityChecksEnabled`
    - `final Duration automaticFailureCheckCooldown`
    - `final bool offlineSyncEnabled`
    - `final bool backgroundSyncEnabled`
    - `final bool withAuthByDefault`
    - `final bool offlineSyncByDefault`
    - `final bool disableCacheByDefault`
    - `final bool disableLoggerByDefault`
    - `final bool suppressErrorsByDefault`
    - `final bool staleWhileRevalidateByDefault`
    - `final bool sessionStaleByDefault`
    - `final bool singleFetchByDefault`
    - `final bool refreshByDefault`
    - `final bool bottomRefreshByDefault`
    - `final bool healthCheckByDefault`
    - `final bool deduplicateByDefault`
    - `final int cacheTTL`
    - `final int maxL1CacheItems`
    - `final int maxInFlightRequests`
    - `final int sessionStaleTTL`
    - `final int imageStalePeriod`
    - `final int maxImageCacheItems`
    - `final double maxImageCacheMB`
    - `final double minImageCacheMB`
    - `final String boxApiCache`
    - `final String boxOfflineQueue`
    - `final String boxCacheMetadata`
    - `final String boxEtags`
    - `final String connCheckHost`
    - `final bool supportWeb`
    - `final List<Interceptor> interceptors`
  - *Getters / Setters*:
    - `bool get disableLogger`
  - *Methods*:
    - `LikeConfig copyWith({ String? projectName, LikeAuthConfig? authConfig, LikeToastConfig? toastConfig, String? baseUrl, LikeDataUnpacker? unpacker, Map<String, String>? extraBaseUrls, Map<String, String>? defaultHeaders, Duration? connectTimeout, Duration? receiveTimeout, Duration? sendTimeout, Duration? initTimeout, Duration? connTimeout, int? connDebounceMs, bool? enableLogging, bool? silentConsole, bool? silentSyncLogs, bool? compactApiLogs, bool? silentApiStartLogs, bool? disableFileLogging, bool? verboseLogging, List<String>? sensitiveHeaders, bool? enableRedaction, bool? enableApiHeaderLog, bool? allowUnsafeReplay, int? computeThresholdKB, bool? verifySSL, String? sslCertSha256, bool? cacheEnabled, bool? cacheAuthenticatedGets, bool? staleWhileRevalidateEnabled, bool? deduplicateEnabled, bool? perfTrackingEnabled, bool? rateLimitEnabled, bool? autoRetryRateLimit, bool? mockEnabled, bool? throttleEnabled, bool? silentRefreshEnabled, bool? cacheOnOffline, bool? cacheOnError, bool? cacheOnException, int? maxAutoRetries, List<int>? retryDelays, bool? automaticConnectivityChecksEnabled, Duration? automaticFailureCheckCooldown, bool? offlineSyncEnabled, bool? backgroundSyncEnabled, bool? withAuthByDefault, bool? offlineSyncByDefault, bool? disableCacheByDefault, bool? disableLoggerByDefault, bool? suppressErrorsByDefault, bool? staleWhileRevalidateByDefault, bool? sessionStaleByDefault, bool? singleFetchByDefault, bool? refreshByDefault, bool? bottomRefreshByDefault, bool? healthCheckByDefault, bool? deduplicateByDefault, int? cacheTTL, int? maxL1CacheItems, int? maxInFlightRequests, int? sessionStaleTTL, int? imageStalePeriod, int? maxImageCacheItems, double? maxImageCacheMB, double? minImageCacheMB, String? boxApiCache, String? boxOfflineQueue, String? boxCacheMetadata, String? boxEtags, String? connCheckHost, bool? supportWeb, List<Interceptor>? interceptors, })`

#### `lib/src/core/like_constants.dart`
- **Surface**: `public (like.dart)`

- **Class**: `class LikeConstants`
  - *Fields*:
    - `static LikeConfig _config`
  - *Getters / Setters*:
    - `static LikeConfig get current`
    - `static String get projectName`
    - `static bool get logApiResponses`
    - `static bool get silentConsole`
    - `static bool get silentSyncLogs`
    - `static bool get compactApiLogs`
    - `static bool get silentApiStartLogs`
    - `static bool get disableFileLogging`
    - `static bool get enableRedaction`
    - `static bool get enableApiHeaderLog`
    - `static bool get allowUnsafeReplay`
    - `static bool get debugMode`
    - `static bool get verifySSL`
    - `static bool get offlineSyncEnabled`
    - `static bool get backgroundSyncEnabled`
    - `static bool get cacheEnabled`
    - `static bool get cacheAuthenticatedGets`
    - `static bool get staleWhileRevalidateEnabled`
    - `static bool get verboseLogging`
    - `static bool get mockEnabled`
    - `static bool get throttleEnabled`
    - `static bool get deduplicateEnabled`
    - `static bool get silentRefreshEnabled`
    - `static bool get perfTrackingEnabled`
    - `static bool get rateLimitEnabled`
    - `static bool get autoRetryRateLimit`
    - `static bool get automaticConnectivityChecksEnabled`
    - `static Duration get automaticFailureCheckCooldown`
    - `static bool get cacheOnOffline`
    - `static bool get cacheOnError`
    - `static bool get cacheOnException`
    - `static String get defaultAcceptHeader`
    - `static String get defaultContentTypeHeader`
    - `static bool get withAuthByDefault`
    - `static bool get offlineSyncByDefault`
    - `static bool get disableCacheByDefault`
    - `static bool get disableLoggerByDefault`
    - `static bool get resetSingleFetchByDefault`
    - `static bool get resetSessionStaleByDefault`
    - `static bool get suppressErrorsByDefault`
    - `static bool get staleWhileRevalidateByDefault`
    - `static bool get sessionStaleByDefault`
    - `static bool get singleFetchByDefault`
    - `static bool get refreshByDefault`
    - `static bool get bottomRefreshByDefault`
    - `static bool get healthCheckByDefault`
    - `static bool get deduplicateByDefault`
    - `static int get connectTimeout`
    - `static int get receiveTimeout`
    - `static int get sendTimeout`
    - `static int get initTimeout`
    - `static int get connTimeout`
    - `static int get connDebounceMs`
    - `static String get connCheckHost`
    - `static int get maxAutoRetries`
    - `static List<int> get retryDelays`
    - `static int get cacheTTL`
    - `static int get maxL1CacheItems`
    - `static int get maxInFlightRequests`
    - `static int get sessionStaleTTL`
    - `static int get imageStalePeriod`
    - `static int get maxImageCacheItems`
    - `static double get maxImageCacheMB`
    - `static double get minImageCacheMB`
    - `static String get sslCertSha256`
    - `static int get computeThreshold`
    - `static String get boxApiCache`
    - `static String get boxOfflineQueue`
    - `static String get boxCacheMetadata`
    - `static String get boxEtags`
    - `static bool get supportWeb`
    - `static LikeDataUnpacker get unpacker`
  - *Methods*:
    - `static void apply(LikeConfig config)`
    - `static void reset()`

#### `lib/src/core/like_data_unpacker.dart`
- **Surface**: `public (like.dart)`

- **Class**: `abstract class LikeDataUnpacker`
  - *Constructors*:
    - `const LikeDataUnpacker()`
  - *Methods*:
    - `LikeUnpackedResponse unpack(dynamic json)`
- **Class**: `class LikeUnpackedResponse`
  - *Constructors*:
    - `LikeUnpackedResponse({ required this.data, this.message = , this.isSuccess = true, this.errors, })`
  - *Fields*:
    - `final dynamic data`
    - `final String message`
    - `final bool isSuccess`
    - `final Map<String, dynamic>? errors`
- **Class**: `class DefaultLikeUnpacker extends LikeDataUnpacker`
  - *Constructors*:
    - `const DefaultLikeUnpacker()`
  - *Methods*:
    - `LikeUnpackedResponse unpack(dynamic json)`

#### `lib/src/core/like_helpers.dart`
- **Surface**: `internal`

- **Class**: `class LikeHelpers`
  - *Methods*:
    - `static String normalizeBaseUrl(String url)`
    - `static String generateRequestKey(String path, Map<String, dynamic>? query)`
    - `static String getPathFromKey(String key)`
    - `static dynamic parseJson(String text)`
    - `static T extract<T>(Response res, LikeModelFactory<T> factory)`
- **Class**: `class LikeMultipartFile`
  - *Constructors*:
    - `const LikeMultipartFile({ required this.field, required this.bytes, required this.filename, this.contentType, })`
  - *Fields*:
    - `final String field`
    - `final Uint8List bytes`
    - `final String filename`
    - `final MediaType? contentType`

#### `lib/src/core/like_multipart_file.dart`
- **Surface**: `internal`

- **Class**: `class MultipartBytesFile`
  - *Constructors*:
    - `const MultipartBytesFile({ required this.field, required this.bytes, required this.filename, this.contentType, })`
  - *Fields*:
    - `final String field`
    - `final Uint8List bytes`
    - `final String filename`
    - `final MediaType? contentType`

#### `lib/src/core/like_request_config.dart`
- **Surface**: `public (like.dart)`

- **Class**: `class LikeRequestConfig`
  - *Constructors*:
    - `const LikeRequestConfig({ this.cacheTags = const [], this.invalidates = const [], this.idempotencyKey, this.baseUrl, this.namedBaseUrl, this.connectTimeout, this.receiveTimeout, this.sendTimeout, this.headers, this.unpacker, this.verifySSL, this.sslCertSha256, this.interceptors, this.cacheOnOffline, this.cacheOnError, this.cacheOnException, this.maxAutoRetries, this.retryDelays, })`
  - *Fields*:
    - `final List<String> cacheTags`
    - `final List<String> invalidates`
    - `final String? idempotencyKey`
    - `final String? baseUrl`
    - `final String? namedBaseUrl`
    - `final Duration? connectTimeout`
    - `final Duration? receiveTimeout`
    - `final Duration? sendTimeout`
    - `final Map<String, String>? headers`
    - `final LikeDataUnpacker? unpacker`
    - `final bool? verifySSL`
    - `final String? sslCertSha256`
    - `final List<Interceptor>? interceptors`
    - `final bool? cacheOnOffline`
    - `final bool? cacheOnError`
    - `final bool? cacheOnException`
    - `final int? maxAutoRetries`
    - `final List<int>? retryDelays`
  - *Getters / Setters*:
    - `bool get hasCustomBaseUrl`
    - `bool get hasInterceptors`
    - `bool get hasSslPin`
    - `bool get hasResiliencyOverrides`
  - *Methods*:
    - `String toString()`

#### `lib/src/core/like_retry_policy.dart`
- **Surface**: `public (like.dart)`

- **Class**: `class LikeRetryPolicy`
  - *Constructors*:
    - `LikeRetryPolicy({this.maximumDelay = const Duration(seconds: 60), double Function()? random})`
  - *Fields*:
    - `final Duration maximumDelay`
    - `final double Function() random`
  - *Methods*:
    - `Duration jitter(Duration base)`
    - `Duration? rateLimit(String? header, int attempt, {DateTime? now})`

#### `lib/src/core/like_session_scope.dart`
- **Surface**: `public (like.dart)`

- **Class**: `class LikeSessionScope`
  - *Constructors*:
    - `const LikeSessionScope({this.environment = , this.accountId})`
  - *Fields*:
    - `final String environment`
    - `final String? accountId`
  - *Getters / Setters*:
    - `bool get isAnonymous`
    - `String get key`
- **Class**: `class LikeSessionIdentity`
  - *Fields*:
    - `static const scopeKey`
    - `static const currentKey`
  - *Methods*:
    - `static String forRequest(RequestOptions options)`
    - `static bool isCurrent(RequestOptions options)`
- **Class**: `class LikeSessionInterceptor extends Interceptor`
  - *Constructors*:
    - `LikeSessionInterceptor(this.currentSession)`
  - *Fields*:
    - `final LikeSessionScope Function() currentSession`
  - *Methods*:
    - `void onRequest(RequestOptions options, RequestInterceptorHandler handler)`

### Client & Transport (`lib/src/client/`)

#### `lib/src/client/internal/like_helpers.dart`
- **Surface**: `internal`

- **Class**: `class LikeHelpers`
  - *Methods*:
    - `static String normalizeBaseUrl(String url)`
    - `static String generateRequestKey( String method, String path, Map<String, dynamic>? query, )`
    - `static dynamic parseJson(String text)`

#### `lib/src/client/internal/like_mapper.dart`
- **Surface**: `internal`

- **Class**: `class LikeMapper`
  - *Methods*:
    - `static Future<T> map<T>( dynamic data, T Function(dynamic) parser, { int thresholdKB = 50, }) async`
    - `static bool _exceedsThreshold(dynamic value, int thresholdBytes)`
    - `static T _parseInIsolate<T>(_MapperTask<T> task)`
- **Class**: `class _MapperTask<T>`
  - *Constructors*:
    - `_MapperTask(this.data, this.parser)`
  - *Fields*:
    - `final dynamic data`
    - `final T Function(dynamic) parser`

#### `lib/src/client/internal/like_registry.dart`
- **Surface**: `internal`

- **Class**: `class LikeRegistry`
  - *Constructors*:
    - `factory LikeRegistry()`
    - `LikeRegistry._internal()`
  - *Fields*:
    - `static final LikeRegistry _instance`
    - `bool _disposed`
    - `final LinkedHashMap<String, LikeStateResponse<dynamic>> _l1Cache`
    - `final LinkedHashSet<String> _sessionFetchedKeys`
  - *Methods*:
    - `final LinkedHashMap<String, (Future<LikeStateResponse<dynamic>>, CancelToken?)> _inFlight = LinkedHashMap()`
    - `void addInFlight( String key, Future<LikeStateResponse<dynamic>> future, { CancelToken? cancelToken, })`
    - `(Future<LikeStateResponse<dynamic>>, CancelToken?)? getInFlight(String key)`
    - `void removeInFlight(String key)`
    - `void setL1(String key, LikeStateResponse<dynamic> response)`
    - `LikeStateResponse<dynamic>? getL1(String key)`
    - `void clearL1()`
    - `void markStale(String key)`
    - `bool isStale(String key)`
    - `void resetStale({String? path})`
    - `void dispose()`

#### `lib/src/client/like_client.dart`
- **Surface**: `public (like.dart)`

- **Class**: `class LikeClient implements LikeHttpClient`
  - *Constructors*:
    - `factory LikeClient({ String? baseUrl, Duration? timeout, Dio? dio, LikeAuthConfig? authConfig, LikeSessionScope sessionScope = const LikeSessionScope(), })`
    - `factory LikeClient.scoped(LikeClientConfig config)`
    - `LikeClient._internal({ String? baseUrl, Duration? timeout, Dio? dio, LikeAuthConfig? authConfig, LikeSessionScope sessionScope = const LikeSessionScope(), })`
    - `LikeClient._scoped(LikeClientConfig config)`
  - *Fields*:
    - `static LikeClient? _instance`
    - `final _resourceIndex`
    - `final _sessionChanges`
    - `StreamSubscription<LikeInvalidationEvent>? _invalidationSubscription`
    - `LikeSessionScope _sessionScope`
    - `bool? _enableApiHeaderLog`
    - `LikeAuthConfig? _authConfig`
    - `late final Dio _dio`
    - `late final LikeRequestRegistry _registry`
    - `final StreamController<String> _refreshController`
    - `final StreamController<LikeSyncEvent> _syncController`
  - *Getters / Setters*:
    - `Stream<LikeSessionScope> get sessionChanges`
    - `LikeSessionScope get sessionScope`
    - `String get origin`
    - `Dio get dio`
    - `LikeRequestRegistry get registry`
    - `Stream<String> get refreshStream`
    - `Stream<LikeSyncEvent> get syncStream`
    - `Stream<LikeEvent> get responsePipeline`
    - `LikeOfflineSyncInterceptor? get offlineQueue`
    - `List<LikeOfflineTask> get offlineTasks`
  - *Methods*:
    - `static void reset()`
    - `void _watchInvalidations()`
    - `Future<void> invalidateTags(Iterable<String> tags, {String? origin}) async`
    - `void setSessionScope(LikeSessionScope scope)`
    - `String _resolveBaseUrl(LikeRequestConfig? requestConfig)`
    - `String _requestOrigin(String path, LikeRequestConfig? config)`
    - `Future<LikeApiResult<Response>> _execute({ required String method, required String path, Object? data, Map<String, dynamic>? queryParameters, CancelToken? cancelToken, Options? options, ProgressCallback? onSendProgress, ProgressCallback? onReceiveProgress, LikeRequestConfig? requestConfig, }) async`
    - `Response? _cachedMemory(String key, RequestOptions current)`
    - `Future<LikeApiResult<Response>> _executeRequest({ required String method, required String path, Object? data, Map<String, dynamic>? queryParameters, CancelToken? cancelToken, Options? options, ProgressCallback? onSendProgress, ProgressCallback? onReceiveProgress, LikeRequestConfig? requestConfig, }) async`
    - `Future<LikeApiResult<Response>> _handleSuccess( Response response, String key, ) async`
    - `Future<LikeApiResult<Response>> get( String path, { Map<String, dynamic>? query, Map<String, String>? headers, bool withAuth = false, bool disableCache = false, bool staleWhileRevalidate = false, bool sessionStale = false, bool singleFetch = false, bool resetSessionStale = false, bool resetSingleFetch = false, bool deduplicate = true, bool suppressErrors = false, Duration? timeout, CancelToken? cancelToken, ARS? ars, LikeRequestConfig? requestConfig, }) async`
    - `Future<LikeApiResult<Response>> post( String path, { Object? body, Map<String, dynamic>? query, Map<String, String>? headers, bool withAuth = false, bool offlineSync = false, bool disableCache = false, CancelToken? cancelToken, ARS? ars, LikeRequestConfig? requestConfig, }) async`
    - `Future<LikeApiResult<Response>> put( String path, { Object? body, Map<String, dynamic>? query, Map<String, String>? headers, bool withAuth = false, bool offlineSync = false, bool disableCache = false, CancelToken? cancelToken, ARS? ars, LikeRequestConfig? requestConfig, }) async`
    - `Future<LikeApiResult<Response>> patch( String path, { Object? body, Map<String, dynamic>? query, Map<String, String>? headers, bool withAuth = false, bool offlineSync = false, bool disableCache = false, CancelToken? cancelToken, ARS? ars, LikeRequestConfig? requestConfig, }) async`
    - `Future<LikeApiResult<Response>> delete( String path, { Object? body, Map<String, dynamic>? query, Map<String, String>? headers, bool withAuth = false, bool offlineSync = false, bool disableCache = false, CancelToken? cancelToken, ARS? ars, LikeRequestConfig? requestConfig, }) async`
    - `Future<LikeApiResult<Response>> multipart( String path, { String method = , Map<String, String>? fields, dynamic filePaths, List<MultipartBytesFile>? files, Map<String, String>? headers, bool withAuth = false, bool offlineSync = false, CancelToken? cancelToken, ProgressCallback? onSendProgress, ProgressCallback? onReceiveProgress, ARS? ars, LikeRequestConfig? requestConfig, }) async`
    - `Future<LikeConnectivityCheckResult> checkConnectivity({bool force = false})`
    - `Future<LikeConnectivityCheckResult> checkServerReachability({ bool force = false, })`
    - `void updateBaseUrl(String newUrl)`
    - `LikeClient copyWith({String? baseUrl, Duration? timeout})`
    - `Map<String, dynamic> _extractPayload( Object? body, Map<String, dynamic>? query, )`
    - `void notifySync(String path, Map<String, dynamic> payload)`
    - `void notifyRefresh(String path)`
    - `void triggerReconnectionSync()`
    - `Future<void> syncOfflineData({String? origin}) async`
    - `void cancelOfflineSync({String? origin, String reason = })`
    - `void clearSession()`
    - `void dispose()`

#### `lib/src/client/like_client_factory.dart`
- **Surface**: `testing (testing.dart)`

- **Class**: `class LikeClientFactory`
  - *Getters / Setters*:
    - `static bool get _isOfflineQueueOpen`
  - *Methods*:
    - `static Dio create({ required String baseUrl, Duration? timeout, required LikeRequestRegistry registry, LikeSessionScope Function()? currentSession, LikeAuthConfig? authConfig, List<Interceptor> customInterceptors = const [], Map<String, String> extraHeaders = const {}, bool? verifySSL, String? sslCertSha256, })`
    - `static void _setupInterceptors( Dio dio, LikeRequestRegistry registry, List<Interceptor> customInterceptors, { LikeAuthConfig? authConfig, LikeSessionScope Function()? currentSession, })`

#### `lib/src/client/like_error_handler.dart`
- **Surface**: `public (like.dart)`

- **Class**: `class LikeErrorHandler`
  - *Methods*:
    - `static Future<LikeError> handle(dynamic error) async`
    - `static Future<LikeError> _handleDioError(DioException error) async`
    - `static Future<LikeError> parseResponse(Response res) async`

#### `lib/src/client/like_http_client.dart`
- **Surface**: `public (like.dart)`

- **Class**: `abstract interface class LikeHttpClient`
  - *Methods*:
    - `Future<ApiResult<Response>> get( String path, { Map<String, dynamic>? query, Map<String, String>? headers, bool withAuth = false, bool disableCache = false, CancelToken? cancelToken, ARS? ars, LikeRequestConfig? requestConfig, })`
    - `Future<ApiResult<Response>> post( String path, { Object? body, Map<String, dynamic>? query, Map<String, String>? headers, bool withAuth = false, bool offlineSync = false, CancelToken? cancelToken, ARS? ars, LikeRequestConfig? requestConfig, })`
    - `Future<ApiResult<Response>> put( String path, { Object? body, Map<String, dynamic>? query, Map<String, String>? headers, bool withAuth = false, bool offlineSync = false, bool disableCache = false, CancelToken? cancelToken, ARS? ars, LikeRequestConfig? requestConfig, })`
    - `Future<ApiResult<Response>> delete( String path, { Object? body, Map<String, dynamic>? query, Map<String, String>? headers, bool withAuth = false, bool offlineSync = false, bool disableCache = false, CancelToken? cancelToken, ARS? ars, LikeRequestConfig? requestConfig, })`
    - `Future<ApiResult<Response>> patch( String path, { Object? body, Map<String, dynamic>? query, Map<String, String>? headers, bool withAuth = false, bool offlineSync = false, bool disableCache = false, CancelToken? cancelToken, ARS? ars, LikeRequestConfig? requestConfig, })`
    - `Future<ApiResult<Response>> multipart( String path, { String method = , Map<String, String>? fields, dynamic filePaths, List<MultipartBytesFile>? files, Map<String, String>? headers, bool withAuth = false, bool offlineSync = false, CancelToken? cancelToken, ProgressCallback? onSendProgress, ProgressCallback? onReceiveProgress, ARS? ars, LikeRequestConfig? requestConfig, })`

#### `lib/src/client/like_request_registry.dart`
- **Surface**: `testing (testing.dart)`

- **Class**: `class _L1CacheEntry`
  - *Constructors*:
    - `_L1CacheEntry({required this.response, required this.timestamp})`
  - *Fields*:
    - `final Response? response`
    - `final DateTime timestamp`
- **Class**: `class LikeRequestRegistry`
  - *Fields*:
    - `bool _disposed`
    - `final LinkedHashMap<String, _L1CacheEntry> _l1Cache`
  - *Methods*:
    - `final LinkedHashMap<String, (Future<Response>, CancelToken?)> _inFlightRequests = LinkedHashMap()`
    - `void addSessionKey(String key, {Response? response})`
    - `bool isSessionStale(String key)`
    - `Response? getSessionData(String key)`
    - `bool isFresh(String key, {Duration? ttl})`
    - `void resetSessionStale({String? path})`
    - `void addInFlight(String key, (Future<Response>, CancelToken?) entry)`
    - `(Future<Response>, CancelToken?)? getInFlight(String key)`
    - `bool removeInFlight(String key, Future<Response> owner)`
    - `void invalidateKeys(Iterable<String> keys)`
    - `void clear()`
    - `void dispose()`

#### `lib/src/client/like_ssl_io.dart`
- **Surface**: `internal`

- **Top-Level Functions**:
  - `void setupSSL( Dio dio, { required bool verifySSL, required String sslCertSha256, })`

#### `lib/src/client/like_ssl_stub.dart`
- **Surface**: `internal`

- **Top-Level Functions**:
  - `void setupSSL( Dio dio, { required bool verifySSL, required String sslCertSha256, })`

#### `lib/src/client/like_websocket_client.dart`
- **Surface**: `public (like.dart)`

- **Class**: `class _WsLifecycleObserver with WidgetsBindingObserver`
  - *Constructors*:
    - `_WsLifecycleObserver(this.onState)`
  - *Fields*:
    - `final ValueChanged<AppLifecycleState> onState`
  - *Methods*:
    - `void didChangeAppLifecycleState(AppLifecycleState state)`
- **Class**: `class LikeWebSocketClient`
  - *Constructors*:
    - `LikeWebSocketClient({ required this.url, this.getToken, this.authTicketSupplier, this.onConnectedAuth, this.useQueryToken = true, this.authConfig, this.reconnectInterval = const Duration(seconds: 5), this.maxReconnectInterval = const Duration(seconds: 60), this.maxReconnectAttempts, this.pingInterval = const Duration(seconds: 30), this.pingPayload = , this.pauseWhenBackgrounded = true, })`
  - *Fields*:
    - `final String url`
    - `final FutureOr<String?> Function()? getToken`
    - `final FutureOr<String?> Function()? authTicketSupplier`
    - `final FutureOr<void> Function(LikeWebSocketClient client, String token)? onConnectedAuth`
    - `final bool useQueryToken`
    - `final LikeAuthConfig? authConfig`
    - `final Duration reconnectInterval`
    - `final Duration maxReconnectInterval`
    - `final int? maxReconnectAttempts`
    - `final Duration pingInterval`
    - `final String pingPayload`
    - `final bool pauseWhenBackgrounded`
    - `WebSocket? _socket`
    - `bool _isDisposed`
    - `bool _isPaused`
    - `Timer? _reconnectTimer`
    - `Timer? _pingTimer`
    - `bool _isConnecting`
    - `int _reconnectAttempts`
    - `_WsLifecycleObserver? _lifecycleObserver`
    - `final Random _random`
    - `final Lock _lock`
    - `final _connectionController`
    - `final StreamController<dynamic> _messageController`
  - *Getters / Setters*:
    - `Stream<bool> get connectionChanges`
    - `Stream<dynamic> get messages`
    - `bool get isConnected`
  - *Methods*:
    - `void _handleAppLifecycle(AppLifecycleState state)`
    - `void pause()`
    - `void resume()`
    - `Future<void> connect() async`
    - `Future<void> disconnect() async`
    - `void _onConnected(WebSocket socket)`
    - `void _handleIncomingMessage(dynamic rawData)`
    - `void _startHeartbeat()`
    - `void _handleDisconnect(WebSocket socket)`
    - `void _scheduleReconnect()`
    - `Future<void> send(dynamic message) async`
    - `Future<void> dispose() async`

### State Engine (`lib/src/engine/`)

#### `lib/src/engine/like_engine.dart`
- **Surface**: `public (like.dart)`

- **Typedefs**:
  - `typedef StateEngine = LikeEngine`
- **Class**: `class _LikeLifecycleObserver with WidgetsBindingObserver`
  - *Constructors*:
    - `_LikeLifecycleObserver(this.onChanged)`
  - *Fields*:
    - `final ValueChanged<AppLifecycleState> onChanged`
  - *Methods*:
    - `void didChangeAppLifecycleState(AppLifecycleState state)`
- **Class**: `class _LikePipelineStateBinding`
  - *Constructors*:
    - `_LikePipelineStateBinding({ required this.state, required this.getEndpointPath, required this.getCleanEndpointPath, required this.getActiveQuery, required this.exactQueryMatch, required this.processAndAssign, })`
  - *Fields*:
    - `final LikeNotifierState<dynamic> state`
    - `final String? Function() getEndpointPath`
    - `final String? Function() getCleanEndpointPath`
    - `final Map<String, dynamic> Function() getActiveQuery`
    - `final bool exactQueryMatch`
    - `final void Function(dynamic rawData) processAndAssign`
  - *Getters / Setters*:
    - `int get hashCode`
  - *Methods*:
    - `bool operator ==(Object other)`
- **Class**: `class LikeEngine`
  - *Fields*:
    - `static int _ownerSequence`
    - `static const List<Duration> _resyncDelays`
    - `StreamSubscription<String>? _refreshSubscription`
    - `StreamSubscription<LikeSyncEvent>? _syncSubscription`
    - `StreamSubscription<LikeEvent>? _pipelineSubscription`
    - `StreamSubscription<LikeConnectivityTransition>? _restorationSubscription`
    - `_LikeLifecycleObserver? _lifecycleObserver`
    - `late final String _resyncOwnerScope`
    - `bool _isResyncActive`
    - `bool _isDisposed`
    - `AppLifecycleState _lastAppState`
  - *Getters / Setters*:
    - `String get resyncOwnerScope`
    - `bool get isResyncActive`
    - `bool get shouldRetry`
    - `LikeSyncPriority get syncPriority`
  - *Methods*:
    - `final Set<_LikeGranularSyncTask> _granularTasks =`
    - `final Set<LikeNotifierState<dynamic>> _registeredStates =`
    - `final Set<_LikePipelineStateBinding> _pipelineBindings =`
    - `final Map<LikeNotifierState<dynamic>, Future<void>> _resyncRuns =`
    - `final Set<LikeNotifierState<dynamic>> _cancelledResyncStates =`
    - `final Map<LikeNotifierState<dynamic>, Timer> _resyncTimers =`
    - `final Map<LikeNotifierState<dynamic>, Completer<bool>> _resyncDelayCompleters =`
    - `final Map<_LikeGranularSyncTask, Future<void>> _granularRuns =`
    - `void initAutoReconnect({bool registerInitialTask = false})`
    - `void syncWith<T>({ required String endpoint, required Future<void> Function() action, required ValueGetter<LikeStateResponse<T>> state, required ValueGetter<CancelToken?> cancelToken, LikeSyncPriority priority = LikeSyncPriority.normal, })`
    - `void syncWithState<T>({ required String endpoint, required Future<void> Function() action, required LikeNotifierState<T> state, LikeSyncPriority priority = LikeSyncPriority.normal, })`
    - `void setResyncActive(bool active)`
    - `Future<void> triggerResync( LikeNotifierState<dynamic> state, { LikeResyncTrigger trigger = LikeResyncTrigger.manual, String? origin, })`
    - `void cancelResync([LikeNotifierState<dynamic>? state])`
    - `void triggerFocusRefetch()`
    - `void _handleOriginRestoration(String origin)`
    - `void _handleAppLifecycleState(AppLifecycleState appState)`
    - `Future<void> _runLegacyReconnect(LikeResyncTrigger trigger) async`
    - `Future<void> _runGranularTask(_LikeGranularSyncTask task)`
    - `Future<void> _runStateResync( LikeNotifierState<dynamic> state, LikeResyncTrigger trigger, String? origin, ) async`
    - `Future<bool> _waitForResyncDelay( LikeNotifierState<dynamic> state, Duration delay, )`
    - `bool regularRetry(LikeStateResponse? state, CancelToken? cancelToken)`
    - `void cancelTokenNow(CancelToken? cancelToken, String? message)`
    - `CancelToken newCT(CancelToken? cancelToken)`
    - `Future<StateResponse<T>> fetch<T>({ required NotifierState<T> state, LikeARS? ars, bool autoResync = false, LikeSyncPriority priority = LikeSyncPriority.normal, bool disableRequestCancellation = false, bool exactQueryMatch = false, required Future<StateResponse<T>> Function() action, }) async`
    - `Future<StateResponse<T>> fetchResult<T>({ required NotifierState<T> state, LikeARS? ars, bool autoResync = false, LikeSyncPriority priority = LikeSyncPriority.normal, bool disableRequestCancellation = false, bool exactQueryMatch = false, required Future<ApiResult<T>> Function() action, }) async`
    - `bool checkQueryOverlap( Map<String, dynamic> stateQuery, Map<String, dynamic> eventPayload, { bool exact = false, })`
    - `DateTime? _parseDateTime(dynamic value)`
    - `void dispose()`
- **Class**: `class _LikeGranularSyncTask extends LikeSyncTask`
  - *Constructors*:
    - `_LikeGranularSyncTask({ required this.providerId, this.endpoint, required this.priority, required this.action, required this.condition, this.recoveryCondition, })`
  - *Fields*:
    - `final String providerId`
    - `final String? endpoint`
    - `final LikeSyncPriority priority`
    - `final Future<void> Function() action`
    - `final bool Function() condition`
    - `final bool Function()? recoveryCondition`
  - *Getters / Setters*:
    - `String get id`
    - `bool get isRecovery`
  - *Methods*:
    - `Future<void> run() async`

### Interceptors (`lib/src/interceptors/`)

#### `lib/src/interceptors/like_auth_interceptor.dart`
- **Surface**: `public (like.dart)`

- **Class**: `class LikeAuthInterceptor extends Interceptor`
  - *Constructors*:
    - `LikeAuthInterceptor({required this.dio, this.authConfig, LikeRetryPolicy? retryPolicy})`
  - *Fields*:
    - `final Dio dio`
    - `final LikeAuthConfig? authConfig`
    - `final LikeRetryPolicy retryPolicy`
    - `Future<void>? _logoutFuture`
    - `static const String _retryCountKey`
    - `static final ValueNotifier<bool> isRefreshing`
    - `final ValueNotifier<bool> instanceIsRefreshing`
    - `static FutureOr<String?> Function()? getToken`
    - `static FutureOr<String?> Function()? refreshToken`
    - `static FutureOr<void> Function({int? statusCode, bool force})? onLogout`
    - `static FutureOr<String?> Function()? getApiKey`
  - *Methods*:
    - `static final Map<String, DateTime> _rateLimitedUntilByOrigin =`
    - `static final Map<String, Future<String?>> _legacyRefreshes =`
    - `final Map<String, Future<String?>> _scopedRefreshes =`
    - `static void resetGlobalState()`
    - `static bool _isReplayEligible(RequestOptions options)`
    - `Future<void> _safeLogout()`
    - `Future<String?> _joinRefresh(RequestOptions options)`
    - `FutureOr<String?> _resolveToken()`
    - `FutureOr<String?> _resolveRefreshToken()`
    - `FutureOr<void> _resolveLogout({int? statusCode, bool force = false})`
    - `FutureOr<String?> _resolveApiKey()`
    - `Future<void> onRequest( RequestOptions options, RequestInterceptorHandler handler, ) async`
    - `void onError(DioException err, ErrorInterceptorHandler handler) async`
    - `static Future<void> _cancellableDelay( Duration duration, CancelToken? cancelToken, )`
    - `Future<void> _retryRequest( RequestOptions options, String token, ErrorInterceptorHandler handler, ) async`

#### `lib/src/interceptors/like_cache_interceptor.dart`
- **Surface**: `testing (testing.dart)`

- **Class**: `class LikeCacheInterceptor extends Interceptor`
  - *Methods*:
    - `Future<void> onResponse( Response response, ResponseInterceptorHandler handler, ) async`
    - `Future<void> pruneCache() async`

#### `lib/src/interceptors/like_connectivity_interceptor.dart`
- **Surface**: `testing (testing.dart)`

- **Class**: `class LikeConnectivityInterceptor extends Interceptor`
  - *Fields*:
    - `static const String _preflightOfflineKey`
  - *Methods*:
    - `Future<void> onRequest( RequestOptions options, RequestInterceptorHandler handler, ) async`
    - `void onResponse(Response response, ResponseInterceptorHandler handler)`
    - `void onError(DioException err, ErrorInterceptorHandler handler)`
    - `static bool _shouldCheckAfter(DioException error)`
    - `static bool _isSocketFailure(Object? error)`

#### `lib/src/interceptors/like_etag_interceptor.dart`
- **Surface**: `testing (testing.dart)`

- **Class**: `class LikeEtagInterceptor extends Interceptor`
  - *Constructors*:
    - `LikeEtagInterceptor({this.dio})`
  - *Fields*:
    - `final Dio? dio`
  - *Getters / Setters*:
    - `bool get _etagStorageReady`
  - *Methods*:
    - `void onRequest(RequestOptions options, RequestInterceptorHandler handler)`
    - `Future<void> onResponse( Response response, ResponseInterceptorHandler handler, ) async`
    - `void onError(DioException err, ErrorInterceptorHandler handler) async`

#### `lib/src/interceptors/like_logger_interceptor.dart`
- **Surface**: `internal`

- **Class**: `class LikeLoggerInterceptor extends Interceptor`
  - *Fields*:
    - `final _uuid`
  - *Methods*:
    - `void onRequest( RequestOptions options, RequestInterceptorHandler handler, ) async`
    - `void onResponse(Response response, ResponseInterceptorHandler handler) async`
    - `void onError(DioException err, ErrorInterceptorHandler handler) async`

#### `lib/src/interceptors/like_mock_interceptor.dart`
- **Surface**: `public (like.dart)`

- **Class**: `class LikeMockInterceptor extends Interceptor`
  - *Fields*:
    - `Object? _rulesIdentity`
  - *Methods*:
    - `final Map<String, int> _uses =`
    - `void onRequest( RequestOptions options, RequestInterceptorHandler handler, ) async`

#### `lib/src/interceptors/like_offline_sync_interceptor.dart`
- **Surface**: `testing (testing.dart)`

- **Class**: `class LikeOfflineSyncInterceptor extends Interceptor`
  - *Constructors*:
    - `LikeOfflineSyncInterceptor({ required this.dio, required this._queueBox, this.authConfig, this.codec = const DefaultLikeReplayCodec(), this.autoSchedule = false, LikeSessionScope Function()? currentSession, FutureOr<void> Function(String path)? notifyRefresh, })`
  - *Fields*:
    - `static const int queueSchemaVersion`
    - `static const int _maximumReplayAttempts`
    - `static const List<Duration> _replayDelays`
    - `final LikeReplayCodec codec`
    - `final bool autoSchedule`
    - `Timer? _retryTimer`
    - `StreamSubscription<BoxEvent>? _queueSubscription`
    - `bool _disposed`
    - `bool _paused`
    - `final _changes`
    - `final Dio dio`
    - `final LikeSessionScope Function() currentSession`
    - `final Box _queueBox`
    - `final LikeAuthConfig? authConfig`
    - `final FutureOr<void> Function(String path) _notifyRefresh`
    - `final Lock _lock`
    - `final Lock _drainLock`
  - *Getters / Setters*:
    - `Stream<List<LikeOfflineTask>> get taskChanges`
    - `List<LikeOfflineTask> get tasks`
    - `List<dynamic> get queueKeys`
  - *Methods*:
    - `final Map<dynamic, CancelToken> _running =`
    - `void _publish()`
    - `void _scheduleNext()`
    - `void resume()`
    - `Future<void> retryTask(dynamic key) async`
    - `Future<void> cancelTask(dynamic key) async`
    - `Future<void> dispose() async`
    - `void onRequest(RequestOptions options, RequestInterceptorHandler handler)`
    - `final Map<String, Future<void>> _originDrains =`
    - `final Map<String, CancelToken> _drainTokens =`
    - `Future<void> onError( DioException err, ErrorInterceptorHandler handler, ) async`
    - `Future<void> _queueRequest(RequestOptions options) async`
    - `static String _stableId(RequestOptions options, String origin)`
    - `static bool _isNetworkError(DioException err)`
    - `dynamic _castToMapStringDynamic(dynamic data)`
    - `Future<void> syncSingle(dynamic key, {CancelToken? cancelToken}) async`
    - `Future<void> _recordFailure( dynamic key, Map<String, dynamic> task, Object error, ) async`
    - `Future<void> syncQueue({String? origin})`
    - `Future<void> _drain(String? origin, CancelToken token) async`
    - `void cancelSync({String? origin, String reason = })`

#### `lib/src/interceptors/like_perf_interceptors.dart`
- **Surface**: `internal`

- **Class**: `class LikePerformanceInterceptor extends Interceptor`
  - *Methods*:
    - `void onRequest(RequestOptions options, RequestInterceptorHandler handler)`
    - `void onResponse(Response response, ResponseInterceptorHandler handler)`
    - `void onError(DioException err, ErrorInterceptorHandler handler)`
    - `void _checkPerformance( Response? response, RequestOptions options, int? statusCode, )`
- **Class**: `class LikeThrottlingInterceptor extends Interceptor`
  - *Methods*:
    - `void onRequest( RequestOptions options, RequestInterceptorHandler handler, ) async`
    - `void onResponse(Response response, ResponseInterceptorHandler handler) async`

#### `lib/src/interceptors/like_pipeline_interceptor.dart`
- **Surface**: `testing (testing.dart)`

- **Class**: `class LikePipelineInterceptor extends Interceptor`
  - *Methods*:
    - `void onResponse(Response response, ResponseInterceptorHandler handler)`

#### `lib/src/interceptors/like_retry_interceptor.dart`
- **Surface**: `testing (testing.dart)`

- **Class**: `class LikeRetryInterceptor extends Interceptor`
  - *Constructors*:
    - `LikeRetryInterceptor({required this.dio, LikeRetryPolicy? policy})`
  - *Fields*:
    - `static const String retryCountKey`
    - `static const String _retryInterceptorKey`
    - `final Dio dio`
    - `final LikeRetryPolicy policy`
  - *Methods*:
    - `void onRequest(RequestOptions options, RequestInterceptorHandler handler)`
    - `Future<void> onError( DioException err, ErrorInterceptorHandler handler, ) async`
    - `static bool willRetry(DioException error)`
    - `static bool canRetry(DioException error)`
    - `static bool _isRetryableTransportFailure(DioException error)`
    - `static int _resolveMaximumRetries(RequestOptions options)`
    - `static int _nonNegativeInt(Object? value, {int fallback = 0})`
    - `static List<Duration> resolveDelays(RequestOptions options)`
    - `static Duration _delayForAttempt(RequestOptions options, int attemptIndex)`
    - `static Future<void> _cancellableDelay( Duration duration, CancelToken? cancelToken, )`

### Services & Managers (`lib/src/services/`)

#### `lib/src/services/app_cache_manager.dart`
- **Surface**: `public (like.dart)`

- **Class**: `class AppCacheManager extends CacheManager`
  - *Constructors*:
    - `factory AppCacheManager()`
    - `AppCacheManager._internal()`
  - *Fields*:
    - `static AppCacheManager? _instance`
  - *Getters / Setters*:
    - `static String get key`
  - *Methods*:
    - `static void reset()`
    - `Stream<FileResponse> getFileStream( String url, { String? key, Map<String, String>? headers, bool withProgress = false, })`
    - `Future<void> _updateAccessTime(String path) async`
    - `Future<void> pruneCacheIfExceedsSize({double? maxMB, double? minMB}) async`
    - `Future<void> clearAll() async`
- **Class**: `class AppCacheUtils`
  - *Methods*:
    - `static String normalizeUrl(String rawUrl, {List<String>? preserveParams})`

#### `lib/src/services/internal/like_io_stub.dart`
- **Surface**: `internal`

- **Class**: `class SocketException implements Exception`
  - *Constructors*:
    - `const SocketException([this.message = ])`
  - *Fields*:
    - `final String message`
- **Class**: `class HandshakeException implements Exception`
  - *Constructors*:
    - `const HandshakeException([this.message = ])`
  - *Fields*:
    - `final String message`
- **Class**: `class HttpException implements Exception`
  - *Constructors*:
    - `const HttpException([this.message = ])`
  - *Fields*:
    - `final String message`
- **Class**: `class OSError implements Exception`
  - *Constructors*:
    - `const OSError([this.message = , this.errorCode = 0])`
  - *Fields*:
    - `final String message`
    - `final int errorCode`
- **Class**: `class InternetAddress`
  - *Constructors*:
    - `const InternetAddress(this.address)`
  - *Fields*:
    - `final String address`
  - *Getters / Setters*:
    - `List<int> get rawAddress`
  - *Methods*:
    - `static Future<List<InternetAddress>> lookup(String host) async`
- **Class**: `class HttpClientResponse`
  - *Getters / Setters*:
    - `int get statusCode`
- **Class**: `class HttpClientRequest`
  - *Fields*:
    - `bool followRedirects`
  - *Methods*:
    - `Future<HttpClientResponse> close() async`
- **Class**: `class HttpClient`
  - *Fields*:
    - `Duration? connectionTimeout`
  - *Methods*:
    - `Future<HttpClientRequest> openUrl(String method, Uri url)`
    - `void close({bool force = false})`
- **Class**: `class Socket`
  - *Methods*:
    - `static Future<Socket> connect( dynamic host, int port, { Duration? timeout, })`
    - `void destroy()`
- **Class**: `class FileMode`
  - *Constructors*:
    - `const FileMode._(this._value)`
  - *Fields*:
    - `static const write`
    - `static const append`
    - `final int _value`
  - *Getters / Setters*:
    - `int get hashCode`
  - *Methods*:
    - `bool operator ==(Object other)`
- **Class**: `class FileSystemEntity`
  - *Constructors*:
    - `const FileSystemEntity(this.path)`
  - *Fields*:
    - `final String path`
- **Class**: `class File extends FileSystemEntity`
  - *Constructors*:
    - `const File(super.path)`
  - *Methods*:
    - `Future<bool> exists() async`
    - `Future<File> create({bool recursive = false}) async`
    - `Future<void> setLastModified(DateTime time) async`
    - `Future<int> length() async`
    - `int lengthSync()`
    - `DateTime lastModifiedSync()`
    - `Future<void> delete() async`
    - `Future<List<String>> readAsLines() async`
    - `Future<Uint8List> readAsBytes() async`
    - `Future<File> writeAsString( String contents, { FileMode mode = FileMode.write, bool flush = false, }) async`
- **Class**: `class Directory extends FileSystemEntity`
  - *Constructors*:
    - `const Directory(super.path)`
  - *Methods*:
    - `Future<bool> exists() async`
    - `Stream<FileSystemEntity> list({bool recursive = false})`
- **Class**: `class WebSocket`
  - *Fields*:
    - `static const int connecting`
    - `static const int open`
    - `static const int closing`
    - `static const int closed`
  - *Getters / Setters*:
    - `int get readyState`
  - *Methods*:
    - `static Future<WebSocket> connect(String url)`
    - `void add(dynamic data)`
    - `Future<void> close([int? code, String? reason]) async`
    - `StreamSubscription<dynamic> listen( void Function(dynamic event)? onData, { Function? onError, void Function()? onDone, bool? cancelOnError, })`

#### `lib/src/services/internal/like_paths_io.dart`
- **Surface**: `internal`

- **Top-Level Functions**:
  - `Future<String?> getTempDirPath() async`
  - `Future<String?> getDocsDirPath() async`

#### `lib/src/services/internal/like_paths_stub.dart`
- **Surface**: `internal`

- **Top-Level Functions**:
  - `Future<String?> getTempDirPath() async`
  - `Future<String?> getDocsDirPath() async`

#### `lib/src/services/like_base_api_service.dart`
- **Surface**: `public (like.dart)`

- **Typedefs**:
  - `typedef BaseApiService = LikeBaseApiService`
- **Class**: `abstract class LikeBaseApiService`
  - *Constructors*:
    - `LikeBaseApiService({LikeHttpClient? client})`
  - *Fields*:
    - `final LikeHttpClient _client`
  - *Methods*:
    - `Future<ApiResult<Response>> get( String path, { Map<String, dynamic>? query, Map<String, String>? headers, bool withAuth = false, bool disableCache = false, CancelToken? cancelToken, ARS? ars, LikeRequestConfig? requestConfig, })`
    - `Future<ApiResult<Response>> post( String path, { Object? body, Map<String, dynamic>? query, Map<String, String>? headers, bool withAuth = false, bool offlineSync = false, CancelToken? cancelToken, ARS? ars, LikeRequestConfig? requestConfig, })`
    - `Future<ApiResult<Response>> put( String path, { Object? body, Map<String, dynamic>? query, Map<String, String>? headers, bool withAuth = false, bool offlineSync = false, bool disableCache = false, CancelToken? cancelToken, ARS? ars, LikeRequestConfig? requestConfig, })`
    - `Future<ApiResult<Response>> delete( String path, { Object? body, Map<String, dynamic>? query, Map<String, String>? headers, bool withAuth = false, bool offlineSync = false, bool disableCache = false, CancelToken? cancelToken, ARS? ars, LikeRequestConfig? requestConfig, })`
    - `Future<ApiResult<Response>> patch( String path, { Object? body, Map<String, dynamic>? query, Map<String, String>? headers, bool withAuth = false, bool offlineSync = false, bool disableCache = false, CancelToken? cancelToken, ARS? ars, LikeRequestConfig? requestConfig, })`
    - `Future<ApiResult<Response>> multipart( String path, { String method = , Map<String, String>? fields, dynamic filePaths, List<MultipartBytesFile>? files, Map<String, String>? headers, bool withAuth = false, bool offlineSync = false, CancelToken? cancelToken, ProgressCallback? onSendProgress, ProgressCallback? onReceiveProgress, ARS? ars, LikeRequestConfig? requestConfig, })`

#### `lib/src/services/like_connectivity_manager.dart`
- **Surface**: `testing (testing.dart)`

- **Typedefs**:
  - `typedef LikeInterfaceCheck = Future<List<ConnectivityResult>> Function()`
  - `typedef LikeInternetCheck = Future<bool> Function(String host, Duration timeout)`
  - `typedef LikeServerCheck = Future<bool?> Function(String host, int port, Duration timeout)`
- **Class**: `class LikeConnectivityManager`
  - *Constructors*:
    - `factory LikeConnectivityManager()`
    - `LikeConnectivityManager._internal()`
  - *Fields*:
    - `static final LikeConnectivityManager _instance`
    - `final Connectivity _connectivity`
    - `StreamController<bool> _connectionChangeController`
    - `StreamController<LikeConnectivityTransition> _originTransitionController`
    - `final ValueNotifier<bool> _isInternetConnectedNotifier`
    - `final ValueNotifier<bool> _isServerAvailableNotifier`
    - `StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription`
    - `Timer? _debounceTimer`
    - `bool _isInitialized`
    - `List<ConnectivityResult>? _lastResults`
    - `String? _serverUrl`
    - `String? _primaryOrigin`
    - `Future<_InterfaceResult>? _interfaceFlight`
    - `LikeInterfaceCheck? _interfaceCheckOverride`
    - `LikeInternetCheck? _internetCheckOverride`
    - `LikeServerCheck? _serverCheckOverride`
    - `bool? _isWebOverride`
  - *Getters / Setters*:
    - `bool get isInternetConnected`
    - `bool get isServerAvailable`
    - `ValueListenable<bool> get isInternetConnectedListenable`
    - `ValueListenable<bool> get isServerAvailableListenable`
    - `bool get hasConnection`
    - `bool get isOnline`
    - `Stream<bool> get connectionChange`
    - `Stream<bool> get statusStream`
    - `Stream<LikeConnectivityTransition> get originTransitions`
    - `Stream<LikeConnectivityTransition> get originRestorations`
    - `bool get _isWeb`
  - *Methods*:
    - `final Map<String, Future<bool?>> _serverFlights =`
    - `final Map<String, DateTime> _lastAutomaticChecks =`
    - `final Map<String, int> _originEpochs =`
    - `final Map<String, bool?> _originAvailability =`
    - `DateTime Function() _clock = DateTime.now`
    - `static String? canonicalOrigin(String? serverUrl)`
    - `Future<void> init({String? serverUrl}) async`
    - `Future<LikeConnectivityCheckResult> checkConnectivity({ String? serverUrl, bool force = false, })`
    - `Future<LikeConnectivityCheckResult> checkServerReachability( String serverUrl, { bool force = false, })`
    - `Future<void> forceCheck() async`
    - `void checkAfterApiFailure(String serverUrl, {bool force = false})`
    - `void _onConnectivityChanged(List<ConnectivityResult> results)`
    - `Future<void> _runBackgroundCheck({ required String? serverUrl, required LikeConnectivityCheckReason reason, List<ConnectivityResult>? knownResults, bool forceNewFlight = false, }) async`
    - `Future<LikeConnectivityCheckResult> _checkConnectivity({ required String? serverUrl, required LikeConnectivityCheckReason reason, List<ConnectivityResult>? knownResults, bool forceNewFlight = false, }) async`
    - `Future<_InterfaceResult> _interfaceAndInternet({ List<ConnectivityResult>? knownResults, bool forceNewFlight = false, })`
    - `Future<_InterfaceResult> _runInterfaceAndInternet( List<ConnectivityResult>? knownResults, ) async`
    - `Future<bool?> _serverReachability( String origin, { bool forceNewFlight = false, })`
    - `Future<bool?> _runServerReachability(String origin) async`
    - `static Future<bool> _lookupHost(String host, Duration timeout) async`
    - `static Future<bool?> _connectSocket( String host, int port, Duration timeout, ) async`
    - `void _applyInternetState(bool available)`
    - `void _applyOriginState(String origin, bool? available)`
    - `void _emitIfChanged(bool previous)`
    - `void markServerAvailable({String? serverUrl})`
    - `void markServerUnavailable({String? serverUrl})`
    - `bool? serverAvailabilityFor(String serverUrl)`
    - `bool isOriginAvailable(String serverUrl, {bool allowUnknown = true})`
    - `void debugSetStatus({bool? internet, bool? server})`
    - `void debugConfigure({ LikeInterfaceCheck? interfaceCheck, LikeInternetCheck? internetCheck, LikeServerCheck? serverCheck, DateTime Function()? clock, bool? isWeb, })`
    - `Future<void> reset() async`
    - `void dispose()`
- **Class**: `class _InterfaceResult`
  - *Constructors*:
    - `const _InterfaceResult(this.hasNetworkInterface, this.internetReachable)`
  - *Fields*:
    - `final bool hasNetworkInterface`
    - `final bool internetReachable`

#### `lib/src/services/like_invalidation.dart`
- **Surface**: `public (like.dart)`

- **Class**: `class LikeInvalidationEvent`
  - *Constructors*:
    - `LikeInvalidationEvent( Iterable<String> tags, { required this.scope, required this.origin, })`
  - *Fields*:
    - `final Set<String> tags`
    - `final String scope`
    - `final String origin`
- **Class**: `class LikeInvalidationHub`
  - *Fields*:
    - `static final shared`
    - `final _events`
  - *Getters / Setters*:
    - `Stream<LikeInvalidationEvent> get stream`
  - *Methods*:
    - `void emit(LikeInvalidationEvent event)`
    - `Future<void> dispose()`
- **Class**: `class LikeResourceIndex`
  - *Methods*:
    - `final Map<String, ({String origin, Set<String> tags})> _resources =`
    - `void bind(String key, String origin, Iterable<String> tags)`
    - `Set<String> matching(LikeInvalidationEvent event)`
    - `void clear()`

#### `lib/src/services/like_logger.dart`
- **Surface**: `public (like.dart)`

- **Enum**: `enum LikeLogLevel`
  - *Values*: `info`, `warning`, `error`, `debug`
- **Class**: `class LikeLogger`
  - *Fields*:
    - `static File? _logFile`
    - `static final _lock`
    - `static final _logStream`
    - `static const int _maxLogSize`
    - `static bool _isInitialized`
  - *Getters / Setters*:
    - `static Stream<String> get logStream`
  - *Methods*:
    - `static Future<void> init() async`
    - `static Future<void> _ensureInitialized() async`
    - `static Future<void> log({ required LikeLogLevel level, required String category, required String message, Map<String, dynamic>? details, }) async`
    - `static Future<void> logApi( String endpoint, { required bool success, dynamic response, int? statusCode, String? requestId, String? method, dynamic requestHeaders, dynamic responseHeaders, dynamic requestBody, dynamic requestFields, dynamic requestQuery, bool? shrinkEndpointOnly, String? statusText, }) async`
    - `static Future<void> logApiRequest( String endpoint, { required String requestId, String? method, dynamic headers, dynamic body, dynamic fields, dynamic query, }) async`
    - `static Future<void> _writeLine(String line) async`
    - `static void _printToConsole( LikeLogLevel level, String category, String message, Map<String, dynamic>? details, String fullTimestamp, )`
    - `static void initGlobalErrorHandling()`
    - `static Future<String> readLogs() async`
    - `static Future<void> clearLogs() async`

#### `lib/src/services/like_mock_controller.dart`
- **Surface**: `public (like.dart)`

- **Enum**: `enum LikeMockFailure`
  - *Values*: `none`, `offline`, `timeout`, `cancelled`
- **Class**: `class MockRule`
  - *Constructors*:
    - `MockRule({ required this.id, this.delayMs = 0, this.maxUses = 0, this.failure = LikeMockFailure.none, this.responseHeaders = const {}, this.name = , this.description = , required this.pathPattern, this.baseUrlPattern = , required this.method, this.statusCode = 200, required this.responseBody, this.requestBodyPattern = , this.queryParametersPattern = , this.headersPattern = , this.isEnabled = true, this.useRegex = false, })`
    - `factory MockRule.fromMap(Map<dynamic, dynamic> map)`
  - *Fields*:
    - `final int delayMs`
    - `final int maxUses`
    - `final LikeMockFailure failure`
    - `final Map<String, String> responseHeaders`
    - `final String id`
    - `final String name`
    - `final String description`
    - `final String pathPattern`
    - `final String baseUrlPattern`
    - `final String method`
    - `final int statusCode`
    - `final String responseBody`
    - `final String requestBodyPattern`
    - `final String queryParametersPattern`
    - `final String headersPattern`
    - `final bool isEnabled`
    - `final bool useRegex`
  - *Methods*:
    - `Map<String, dynamic> toMap()`
    - `MockRule copyWith({ int? delayMs, int? maxUses, LikeMockFailure? failure, Map<String, String>? responseHeaders, String? id, String? name, String? description, String? pathPattern, String? baseUrlPattern, String? method, int? statusCode, String? responseBody, String? requestBodyPattern, String? queryParametersPattern, String? headersPattern, bool? isEnabled, bool? useRegex, })`
- **Class**: `class MockController`
  - *Constructors*:
    - `MockController._internal()`
    - `factory MockController()`
  - *Fields*:
    - `static final MockController _instance`
    - `static const String _boxName`
    - `final ValueNotifier<List<MockRule>> rules`
    - `final ValueNotifier<bool> isEngineEnabled`
    - `bool _isInitialized`
  - *Methods*:
    - `void reset()`
    - `Future<void> init() async`
    - `Future<void> setEngineEnabled(bool enabled) async`
    - `Future<void> addRule(MockRule rule) async`
    - `Future<void> updateRule(MockRule rule) async`
    - `Future<void> deleteRule(String id) async`
    - `Future<void> toggleRule(String id) async`
    - `Future<void> importRules( List<MockRule> newRules, { bool clearExisting = false, }) async`

#### `lib/src/services/like_mock_scenario.dart`
- **Surface**: `public (like.dart)`

- **Class**: `class LikeMockScenario`
  - *Constructors*:
    - `LikeMockScenario({required this.name, required Iterable<MockRule> rules})`
    - `factory LikeMockScenario.fromJson(String json)`
  - *Fields*:
    - `final String name`
    - `final List<MockRule> rules`
  - *Methods*:
    - `String exportSafe()`
    - `Future<void> install() async`
    - `static LikeMockScenario failureThenSuccess( String path, { int status = 429, LikeMockFailure failure = LikeMockFailure.none, int delayMs = 0, })`

#### `lib/src/services/like_offline_sync_manager.dart`
- **Surface**: `testing (testing.dart)`

- **Class**: `class LikeOfflineSyncManager`
  - *Constructors*:
    - `factory LikeOfflineSyncManager()`
    - `LikeOfflineSyncManager._internal()`
  - *Fields*:
    - `static final LikeOfflineSyncManager _instance`
    - `StreamSubscription<LikeConnectivityTransition>? _connectivitySubscription`
    - `bool _isInitialized`
  - *Methods*:
    - `void init()`
    - `void _triggerSync(String? origin)`
    - `void dispose()`

#### `lib/src/services/like_pipeline.dart`
- **Surface**: `testing (testing.dart)`

- **Class**: `class LikePipeline`
  - *Constructors*:
    - `factory LikePipeline()`
    - `LikePipeline._internal()`
  - *Fields*:
    - `static final LikePipeline _instance`
    - `final StreamController<LikeEvent> _responseController`
  - *Getters / Setters*:
    - `Stream<LikeEvent> get stream`
  - *Methods*:
    - `void emit( String key, Response data, { dynamic model, bool isSyncing = false, DateTime? timestamp, })`
    - `void dispose()`

#### `lib/src/services/like_replay_codec.dart`
- **Surface**: `public (like.dart)`

- **Class**: `abstract interface class LikeReplayCodec`
  - *Methods*:
    - `Future<Map<String, dynamic>> encode(Object? body)`
    - `Object? decode(Map body)`
- **Class**: `class DefaultLikeReplayCodec implements LikeReplayCodec`
  - *Constructors*:
    - `const DefaultLikeReplayCodec({this.maximumBytes = 10 * 1024 * 1024})`
  - *Fields*:
    - `final int maximumBytes`
  - *Methods*:
    - `Future<Map<String, dynamic>> encode(Object? body) async`
    - `Object? _value(Object? value)`
    - `Object? decode(Map body)`

#### `lib/src/services/like_service.dart`
- **Surface**: `public (like.dart)`

- **Enum**: `enum LikeStorageStatus`
  - *Values*: `uninitialized`, `available`, `disabled`, `timedOut`, `unavailable`
- **Class**: `class LikeService`
  - *Fields*:
    - `static int _invalidationGeneration`
    - `static bool _initialized`
    - `static bool _storageAvailable`
    - `static LikeStorageStatus _storageStatus`
    - `static Object? _storageError`
    - `static final ValueNotifier<bool> isSyncing`
  - *Getters / Setters*:
    - `static bool get storageAvailable`
    - `static LikeStorageStatus get storageStatus`
    - `static Object? get storageError`
    - `static Box get cacheBox`
    - `static Box get metadataBox`
    - `static Box get etagBox`
    - `static Box get boxOfflineQueue`
  - *Methods*:
    - `static final Set<String> _invalidatedKeys =`
    - `static final Map<String, int> _keyInvalidationGenerations =`
    - `static Future<void> reset({bool closeBoxes = false}) async`
    - `static Future<void> init({required LikeConfig config}) async`
    - `static Future<void> _configureStorage( LikeConfig config, void Function(String) logDebug, ) async`
    - `static Box getBox(String name)`
    - `static Future<void> putEtag(String key, String etag) async`
    - `static String? getEtag(String key)`
    - `static void deleteEtag(String key)`
    - `static Future<Response?> fetchResponseFromCache( RequestOptions options, ) async`
    - `static int generationForKey(String key)`
    - `static void markKeysInvalidated(Iterable<String> keys)`
    - `static Future<void> saveResponseToCache(Response response) async`
    - `static Future<Set<String>> invalidateTags( Set<String> tags, String scope, String origin, ) async`
    - `static void setSyncing(bool value)`

#### `lib/src/services/like_sync_manager.dart`
- **Surface**: `testing (testing.dart)`

- **Enum**: `enum LikeSyncStatus`
  - *Values*: `idle`, `syncing`, `completed`, `error`
- **Class**: `class LikeSyncManager`
  - *Constructors*:
    - `factory LikeSyncManager()`
    - `LikeSyncManager._internal()`
  - *Fields*:
    - `static final LikeSyncManager _instance`
    - `final PriorityQueue<LikeSyncTask> _taskQueue`
    - `StreamSubscription<bool>? _connectivitySubscription`
    - `Future<void>? _processingFuture`
    - `Timer? _idleTimer`
    - `bool _isProcessing`
    - `bool _isDisposed`
    - `LikeSyncStatus _status`
    - `StreamController<LikeSyncStatus> _statusController`
    - `int _totalTasks`
    - `int _completedTasks`
    - `bool _hasRecoveryTask`
    - `StreamController<double> _progressController`
    - `static const int _maxTaskAttempts`
  - *Getters / Setters*:
    - `Stream<LikeSyncStatus> get statusStream`
    - `LikeSyncStatus get status`
    - `Stream<double> get progressStream`
    - `bool get hasRecoveryTask`
  - *Methods*:
    - `final Map<String, LikeSyncTask> _pendingTasks =`
    - `void _init()`
    - `void registerTask(LikeSyncTask task)`
    - `Future<void> processQueue()`
    - `Future<void> _processQueue() async`
    - `void _updateStatus(LikeSyncStatus newStatus)`
    - `void _updateProgress()`
    - `Future<void> reset() async`
    - `void dispose()`

#### `lib/src/services/like_utils.dart`
- **Surface**: `internal`

- **Enum**: `enum LikeToastStyle`
  - *Values*: `success`, `info`, `warning`, `error`
- **Class**: `class LikeUtils`
  - *Methods*:
    - `static dynamic castToMapStringDynamic(dynamic data)`
    - `static void showToast({ required String message, String? submessage, required LikeToastStyle type, BuildContext? context, })`
    - `static void notifyCacheUse(BuildContext context)`
    - `static void notifySwrUse(BuildContext context)`

### Models & State Containers (`lib/src/models/`)

#### `lib/src/models/like_api_result.dart`
- **Surface**: `public (like.dart)`

- **Typedefs**:
  - `typedef ApiResult<T> = LikeApiResult<T>`
- **Top-Level Functions**:
  - `T _isolateMapper<T>(_IsolateMapperParams<T> params)`
- **Class**: `class LikeApiResult<T>`
  - *Constructors*:
    - `LikeApiResult.success( this.data, { this.isFromCache = false, this.isFromStaleWhileRevalidate = false, this.isResiliencyFallback = false, this.isFrom304 = false, this.revalidation, })`
    - `LikeApiResult.error( this.error, { this.isFromCache = false, this.isFromStaleWhileRevalidate = false, this.isResiliencyFallback = false, this.isFrom304 = false, this.revalidation, })`
  - *Fields*:
    - `final T? data`
    - `final LikeError? error`
    - `final bool isSuccess`
    - `final bool isFromCache`
    - `final bool isFromStaleWhileRevalidate`
    - `final bool isResiliencyFallback`
    - `final bool isFrom304`
    - `final Future<LikeApiResult<T>>? revalidation`
  - *Getters / Setters*:
    - `bool get isError`
  - *Methods*:
    - `R when<R>({ required R Function(T data) onSuccess, required R Function(LikeError error) onError, })`
    - `R maybeWhen<R>({ R Function(T data)? onSuccess, R Function(LikeError error)? onError, required R Function() orElse, })`
    - `LikeApiResult<R> mapSuccess<R>(R Function(T data) mapper)`
    - `Future<LikeApiResult<R>> mapSuccessAsync<R>( LikeModelFactory<R> mapper, ) async`
    - `LikeStateResponse<T> toStateResponse()`
- **Extension**: `extension ApiResultFutureX on Future<ApiResult<Response>>`
  - *Methods*:
    - `Future<ApiResult<R>> mapAsync<R>(LikeModelFactory<R> mapper) async`
    - `Future<ApiResult<R>> mapSync<R>(LikeModelFactory<R> mapper) async`
- **Class**: `class _IsolateMapperParams<T>`
  - *Constructors*:
    - `_IsolateMapperParams(this.data, this.factory)`
  - *Fields*:
    - `final dynamic data`
    - `final LikeModelFactory<T> factory`

#### `lib/src/models/like_connectivity_check_result.dart`
- **Surface**: `public (like.dart)`

- **Enum**: `enum LikeConnectivityCheckReason`
  - *Values*: `manual`, `manualServer`, `connectivityChange`, `apiFailure`
- **Class**: `class LikeConnectivityCheckResult`
  - *Constructors*:
    - `const LikeConnectivityCheckResult({ required this.reason, required this.hasNetworkInterface, required this.isInternetReachable, required this.isServerAvailable, required this.origin, required this.timestamp, })`
  - *Fields*:
    - `final LikeConnectivityCheckReason reason`
    - `final bool hasNetworkInterface`
    - `final bool isInternetReachable`
    - `final bool? isServerAvailable`
    - `final String? origin`
    - `final DateTime timestamp`
  - *Getters / Setters*:
    - `bool get hasConnection`
    - `bool get isOnline`

#### `lib/src/models/like_connectivity_transition.dart`
- **Surface**: `public (like.dart)`

- **Class**: `class LikeConnectivityTransition`
  - *Constructors*:
    - `const LikeConnectivityTransition({ required this.origin, required this.previousAvailability, required this.availability, required this.timestamp, })`
  - *Fields*:
    - `final String origin`
    - `final bool? previousAvailability`
    - `final bool? availability`
    - `final DateTime timestamp`
  - *Getters / Setters*:
    - `bool get isRestoration`
    - `bool get becameUnavailable`
  - *Methods*:
    - `String toString()`

#### `lib/src/models/like_error.dart`
- **Surface**: `public (like.dart)`

- **Enum**: `enum LikeApiErrorType`
  - *Values*: `network`, `timeout`, `unauthorized`, `server`, `cancelled`, `parsing`, `unknown`, `badRequest`, `forbidden`, `notFound`, `rateLimit`, `serverUnavailable`, `offlineQueued`, `methodNotAllowed`, `conflict`, `gone`, `payloadTooLarge`
- **Class**: `class LikeError`
  - *Constructors*:
    - `LikeError({ required this.message, this.code, required this.type, this.rawResponse, this.transportReason, })`
  - *Fields*:
    - `final String message`
    - `final int? code`
    - `final LikeApiErrorType type`
    - `final dynamic rawResponse`
    - `final String? transportReason`
  - *Getters / Setters*:
    - `Map<String, dynamic> get errors`
  - *Methods*:
    - `String toString()`

#### `lib/src/models/like_event.dart`
- **Surface**: `internal`

- **Class**: `class LikeEvent<T>`
  - *Constructors*:
    - `LikeEvent({ required this.key, required this.response, this.model, this.isSyncing = false, this.timestamp, })`
  - *Fields*:
    - `final String key`
    - `final Response response`
    - `final T? model`
    - `final bool isSyncing`
    - `final DateTime? timestamp`
  - *Getters / Setters*:
    - `dynamic get data`
    - `bool get hasModel`

#### `lib/src/models/like_notifier_state.dart`
- **Surface**: `public (like.dart)`

- **Typedefs**:
  - `typedef NotifierState<T> = LikeNotifierState<T>`
- **Class**: `class LikeNotifierState<T> extends ChangeNotifier`
  - *Constructors*:
    - `LikeNotifierState({LikeStateResponse<T>? initialValue, this.mapper})`
  - *Fields*:
    - `LikeStateResponse<T> _value`
    - `bool _isDisposed`
    - `CancelToken? ct`
    - `Map<String, dynamic>? activeQuery`
    - `String? _endpointPath`
    - `String? _cleanEndpointPath`
    - `String? canonicalOrigin`
    - `LikeResyncState _resyncState`
    - `bool autoResync`
    - `bool refetchOnFocus`
    - `LikeSyncPriority syncPriority`
    - `Future<void> Function()? refreshAction`
    - `final T Function(dynamic json)? mapper`
  - *Getters / Setters*:
    - `bool get isDisposed`
    - `LikeStateResponse<T> get value`
    - `set value(LikeStateResponse<T> newValue)`
    - `LikeResyncState get resyncState`
    - `set resyncState(LikeResyncState value)`
    - `String? get endpointPath`
    - `set endpointPath(String? value)`
    - `String? get cleanEndpointPath`
    - `bool get isSuccess`
    - `bool get isLoading`
    - `bool get isError`
    - `bool get isIdle`
    - `bool get isException`
    - `bool get isRefreshing`
    - `bool get isStaleWhileRevalidate`
    - `T? get data`
    - `String get message`
    - `LikeError? get error`
  - *Methods*:
    - `void clear({String? message})`
    - `void toInitState({String? message})`
    - `void cancel([String? message])`
    - `void dispose()`
- **Class**: `class PaginatedNotifierState<T> extends NotifierState<List<T>>`
  - *Constructors*:
    - `PaginatedNotifierState({this.pageSize = 10, this.fetcher, super.initialValue})`
  - *Fields*:
    - `final LikeEngine _ownedEngine`
    - `Pagination<T> _pagination`
    - `final loadMoreState`
    - `final int pageSize`
    - `final Future<ApiResult<List<T>>> Function(int page, int limit)? fetcher`
  - *Getters / Setters*:
    - `Pagination<T> get pagination`
    - `NotifierState<List<T>> get paginationState`
    - `bool get hasMore`
    - `String? get currentCursor`
    - `String? get nextCursor`
    - `bool get isCursorMode`
    - `bool get isLoadingMore`
    - `LikeError? get loadMoreError`
    - `LikeError? get paginationError`
    - `List<T> get items`
  - *Methods*:
    - `void dispose()`
    - `void clear({String? message})`
    - `void applyPageData({ required int page, required List<T> data, required bool isFirstPage, int? totalPages, int? totalContent, String? cursor, String? nextCursor, bool? hasNext, bool? hasPrevious, })`
    - `void overwritePageData({ required int page, required List<T> data, int? totalPages, int? totalContent, String? cursor, String? nextCursor, bool? hasNext, bool? hasPrevious, })`
    - `void applyPagination(Pagination<T> newPagination, {bool append = false})`
    - `Future<void> load({ required Future<dynamic> Function(int page, int limit) action, int page = 1, bool refresh = false, bool overwrite = false, LikeEngine? engine, LikeARS? ars, List<T> Function(dynamic data)? itemExtractor, }) async`
    - `Future<void> loadNext({ required Future<dynamic> Function(int page, int limit) action, LikeEngine? engine, LikeARS? ars, List<T> Function(dynamic data)? itemExtractor, }) async`
    - `Future<void> loadCursor({ required Future<dynamic> Function(String? cursor, int limit) action, String? cursor, bool refresh = false, LikeEngine? engine, LikeARS? ars, List<T> Function(dynamic data)? itemExtractor, }) async`
    - `Future<void> loadNextCursor({ required Future<dynamic> Function(String? cursor, int limit) action, LikeEngine? engine, LikeARS? ars, List<T> Function(dynamic data)? itemExtractor, }) async`
    - `void _applyCursorResultPayload({ required dynamic payload, required int page, required String? cursor, required bool isFirstPage, List<T> Function(dynamic data)? itemExtractor, })`
    - `void _applyResultPayload({ required dynamic payload, required int page, required bool isFirstPage, required bool overwrite, List<T> Function(dynamic data)? itemExtractor, })`
    - `Future<void> fetchInitial({ required LikeEngine engine, LikeARS? ars, bool autoResync = false, LikeSyncPriority priority = LikeSyncPriority.normal, bool disableRequestCancellation = false, }) async`
    - `Future<void> fetchNextPage({required LikeEngine engine, LikeARS? ars}) async`

#### `lib/src/models/like_offline_task.dart`
- **Surface**: `public (like.dart)`

- **Enum**: `enum LikeOfflineTaskStatus`
  - *Values*: `pending`, `running`, `blocked`, `failed`
- **Class**: `class LikeOfflineTask`
  - *Constructors*:
    - `const LikeOfflineTask({required this.key, required this.id, required this.origin, required this.attempts, required this.status, this.failure, this.nextAttemptAt})`
  - *Fields*:
    - `final dynamic key`
    - `final String id`
    - `final String origin`
    - `final int attempts`
    - `final LikeOfflineTaskStatus status`
    - `final String? failure`
    - `final DateTime? nextAttemptAt`

#### `lib/src/models/like_optimistic_store.dart`
- **Surface**: `public (like.dart)`

- **Class**: `class _OptimisticLayer<T>`
  - *Constructors*:
    - `_OptimisticLayer(this.id, this.apply)`
  - *Fields*:
    - `final int id`
    - `T Function(T) apply`
    - `bool settled`
- **Class**: `class LikeOptimisticStore<T> extends ValueNotifier<T>`
  - *Constructors*:
    - `LikeOptimisticStore(super.value)`
  - *Fields*:
    - `T _base`
    - `int _sequence`
    - `bool _disposed`
    - `final List<_OptimisticLayer<T>> _layers`
  - *Methods*:
    - `final Map<int, CancelToken> _tokens =`
    - `void replaceBase(T base)`
    - `int begin(T Function(T) optimistic)`
    - `void commit(int id, T Function(T) reconcile)`
    - `void rollback(int id)`
    - `void _drain()`
    - `void _publish()`
    - `Future<LikeApiResult<R>> mutate<R>({ required T Function(T) optimistic, required T Function(T base, R? result) reconcile, required Future<LikeApiResult<R>> Function(CancelToken) action, }) async`
    - `void dispose()`

#### `lib/src/models/like_paged_query.dart`
- **Surface**: `public (like.dart)`

- **Class**: `class LikePageSnapshot<T>`
  - *Constructors*:
    - `LikePageSnapshot({ Iterable<T> items = const [], this.loading = false, this.hasMore = true, this.page = 0, this.failedPage, this.error, })`
  - *Fields*:
    - `final List<T> items`
    - `final bool loading`
    - `final bool hasMore`
    - `final int page`
    - `final int? failedPage`
    - `final LikeError? error`
- **Class**: `class LikePagedQuery<T> extends ValueNotifier<LikePageSnapshot<T>>`
  - *Constructors*:
    - `LikePagedQuery({ required this.action, required this.identity, this.pageSize = 20, })`
  - *Fields*:
    - `final Future<LikeApiResult<PaginationTool<T>>> Function( int page, String? cursor, CancelToken token, ) action`
    - `final Object Function(T) identity`
    - `final int pageSize`
    - `CancelToken? _token`
    - `int _epoch`
    - `bool _disposed`
    - `String? _nextCursor`
  - *Methods*:
    - `final Map<int, List<T>> _pages =`
    - `final Map<int, String?> _cursors =`
    - `Future<void> refresh()`
    - `Future<void> loadNext()`
    - `Future<void> retryFailedPage()`
    - `List<T> _items()`
    - `Future<void> _load(int page, String? cursor, {bool refresh = false}) async`
    - `void dispose()`

#### `lib/src/models/like_paginated_response.dart`
- **Surface**: `public (like.dart)`

- **Class**: `class LikePaginatedResponse<T>`
  - *Constructors*:
    - `const LikePaginatedResponse({ required this.response, this.loadMoreResponse = const LikeStateResponse<List<Never>>( state`
    - `factory LikePaginatedResponse.idle({ int pageSize = 10, String message = , })`
    - `factory LikePaginatedResponse.loading({ int pageSize = 10, String message = , })`
  - *Fields*:
    - `final LikeStateResponse<List<T>> response`
    - `final LikeStateResponse<List<T>> loadMoreResponse`
    - `final PaginationTool<T> pagination`
    - `final int pageSize`
  - *Getters / Setters*:
    - `LikeState get state`
    - `List<T> get items`
    - `bool get isIdle`
    - `bool get isLoading`
    - `bool get isRefreshing`
    - `bool get isSuccess`
    - `bool get isError`
    - `bool get isException`
    - `bool get hasData`
    - `LikeError? get error`
    - `bool get hasMore`
    - `int get currentPage`
    - `int? get totalPages`
    - `int? get totalContent`
    - `String? get currentCursor`
    - `String? get nextCursor`
    - `bool get isCursorMode`
    - `bool get isLoadingMore`
    - `LikeError? get loadMoreError`
    - `int get hashCode`
  - *Methods*:
    - `LikePaginatedResponse<T> copyWith({ LikeStateResponse<List<T>>? response, LikeStateResponse<List<T>>? loadMoreResponse, PaginationTool<T>? pagination, int? pageSize, })`
    - `LikePaginatedResponse<T> toInitState({String? message})`
    - `LikePaginatedResponse<T> startLoad({ int page = 1, bool refresh = false, bool overwrite = false, })`
    - `LikePaginatedResponse<T> applyPayload({ required dynamic payload, int page = 1, bool overwrite = false, List<T> Function(dynamic data)? itemExtractor, })`
    - `LikePaginatedResponse<T> applyCursorPayload({ required dynamic payload, bool refresh = false, List<T> Function(dynamic data)? itemExtractor, })`
    - `LikePaginatedResponse<T> applyError(LikeError error, {int page = 1})`
    - `LikePaginatedResponse<T> applyException( String message, { Object? error, int page = 1, })`
    - `_ExtractedPage<T> _extractPagination({ required dynamic payload, required int page, List<T> Function(dynamic data)? itemExtractor, })`
    - `bool operator ==(Object other)`
- **Class**: `class _ExtractedPage<T>`
  - *Constructors*:
    - `const _ExtractedPage({ required this.items, this.totalPages, this.totalContent, this.contentLimit, this.cursor, this.nextCursor, this.hasNext, this.hasPrevious, })`
  - *Fields*:
    - `final List<T> items`
    - `final int? totalPages`
    - `final int? totalContent`
    - `final int? contentLimit`
    - `final String? cursor`
    - `final String? nextCursor`
    - `final bool? hasNext`
    - `final bool? hasPrevious`

#### `lib/src/models/like_query.dart`
- **Surface**: `public (like.dart)`

- **Class**: `class LikeQuery<T>`
  - *Constructors*:
    - `LikeQuery({ required this.action, required this.scope, required this.origin, Iterable<String> tags = const [], LikeInvalidationHub? invalidations, Stream<Object?>? sessionChanges, Stream<String>? restoredOrigins, })`
  - *Fields*:
    - `final Future<LikeApiResult<T>> Function(CancelToken token) action`
    - `final String Function() scope`
    - `final String origin`
    - `final Set<String> tags`
    - `final _events`
    - `final List<StreamSubscription<dynamic>> _subscriptions`
    - `LikeStateResponse<T> _state`
    - `CancelToken? _token`
    - `int _generation`
    - `bool _disposed`
    - `bool _refreshScheduled`
  - *Getters / Setters*:
    - `LikeStateResponse<T> get state`
  - *Methods*:
    - `Stream<LikeStateResponse<T>> watch()`
    - `void _set(LikeStateResponse<T> value)`
    - `void _scheduleRefresh()`
    - `Future<void> refresh() async`
    - `Future<void> dispose() async`
- **Class**: `class LikeQueryNotifier<T> extends ChangeNotifier`
  - *Constructors*:
    - `LikeQueryNotifier(this.query, {this.ownsQuery = true})`
  - *Fields*:
    - `final LikeQuery<T> query`
    - `final bool ownsQuery`
    - `late final StreamSubscription<LikeStateResponse<T>> _subscription`
  - *Getters / Setters*:
    - `LikeStateResponse<T> get state`
  - *Methods*:
    - `Future<void> refresh()`
    - `void dispose()`

#### `lib/src/models/like_resync_state.dart`
- **Surface**: `internal`

- **Enum**: `enum LikeResyncPhase`
  - *Values*: `idle`, `waiting`, `running`, `succeeded`, `cancelled`, `failed`
- **Enum**: `enum LikeResyncTrigger`
  - *Values*: `manual`, `restoration`, `mutation`, `legacyReconnection`, `initial`
- **Class**: `class LikeResyncState`
  - *Constructors*:
    - `const LikeResyncState({ required this.phase, required this.attempt, required this.maxAttempts, required this.updatedAt, this.trigger, this.delay, this.nextRetryAt, this.origin, this.terminalError, this.startedAt, this.completedAt, })`
    - `factory LikeResyncState.idle({DateTime? timestamp})`
  - *Fields*:
    - `final LikeResyncPhase phase`
    - `final LikeResyncTrigger? trigger`
    - `final int attempt`
    - `final int maxAttempts`
    - `final Duration? delay`
    - `final DateTime? nextRetryAt`
    - `final String? origin`
    - `final Object? terminalError`
    - `final DateTime? startedAt`
    - `final DateTime updatedAt`
    - `final DateTime? completedAt`
  - *Getters / Setters*:
    - `bool get isActive`
    - `bool get isTerminal`

#### `lib/src/models/like_state_response.dart`
- **Surface**: `public (like.dart)`

- **Typedefs**:
  - `typedef StateResponse<T> = LikeStateResponse<T>`
  - `typedef States = LikeState`
  - `typedef LikeModelFactory<T> = T Function(dynamic json)`
- **Top-Level Functions**:
  - `extension LikeStateResponseExtension<T> on LikeStateResponse<T>`
- **Enum**: `enum LikeState`
  - *Values*: `idle`, `loading`, `refreshing`, `staleWhileRevalidate`, `success`, `error`, `exception`
- **Class**: `class LikeStateResponse<T>`
  - *Constructors*:
    - `const LikeStateResponse({ required this.state, required this.message, this.data, this.error, this.errorType, this.code, this.isFromCache = false, this.isFromStaleWhileRevalidate = false, this.isResiliencyFallback = false, this.isFrom304 = false, this.revalidation, })`
    - `factory LikeStateResponse.idle({String? message})`
    - `factory LikeStateResponse.loading({String? message})`
    - `factory LikeStateResponse.success( T data, { String? message, bool isFromCache = false, bool isFromStaleWhileRevalidate = false, bool isResiliencyFallback = false, bool isFrom304 = false, Future<LikeStateResponse<T>>? revalidation, })`
    - `factory LikeStateResponse.staleWhileRevalidate( T data, { String? message, Future<LikeStateResponse<T>>? revalidation, })`
    - `factory LikeStateResponse.refreshing( T data, { String? message, bool isFromCache = false, })`
    - `factory LikeStateResponse.error( LikeError error, { T? data, bool isFromCache = false, bool isFromStaleWhileRevalidate = false, bool isResiliencyFallback = false, bool isFrom304 = false, })`
    - `factory LikeStateResponse.exception( String? message, { T? data, dynamic error, bool isFromCache = false, bool isFromStaleWhileRevalidate = false, bool isResiliencyFallback = false, bool isFrom304 = false, })`
    - `factory LikeStateResponse.unknown()`
    - `factory LikeStateResponse.missingData(String message)`
    - `factory LikeStateResponse.fromResult(LikeApiResult<dynamic> result)`
  - *Fields*:
    - `final LikeState state`
    - `final String message`
    - `final T? data`
    - `final LikeError? error`
    - `final LikeApiErrorType? errorType`
    - `final int? code`
    - `final bool isFromCache`
    - `final bool isFromStaleWhileRevalidate`
    - `final bool isResiliencyFallback`
    - `final bool isFrom304`
    - `final Future<LikeStateResponse<T>>? revalidation`
  - *Getters / Setters*:
    - `bool get isSuccess`
    - `bool get isLoading`
    - `bool get isError`
    - `bool get isIdle`
    - `bool get isException`
    - `bool get isRefreshing`
    - `bool get isStaleWhileRevalidate`
    - `String get resolvedMessage`
    - `int get hashCode`
  - *Methods*:
    - `static LikeError parseError()`
    - `LikeStateResponse<T> copyWith({ LikeState? state, String? message, T? data, LikeError? error, LikeApiErrorType? errorType, int? code, bool? isFromCache, bool? isFromStaleWhileRevalidate, bool? isResiliencyFallback, bool? isFrom304, })`
    - `bool operator ==(Object other)`

#### `lib/src/models/like_sync_event.dart`
- **Surface**: `internal`

- **Class**: `class LikeSyncEvent`
  - *Constructors*:
    - `const LikeSyncEvent({required this.path, required this.payload})`
  - *Fields*:
    - `final String path`
    - `final Map<String, dynamic> payload`
  - *Methods*:
    - `String toString()`

#### `lib/src/models/like_sync_task.dart`
- **Surface**: `public (like.dart)`

- **Enum**: `enum LikeSyncPriority`
  - *Values*: `critical`, `normal`, `background`
- **Class**: `abstract class LikeSyncTask`
  - *Getters / Setters*:
    - `String? get endpoint`
    - `String get id`
    - `LikeSyncPriority get priority`
    - `bool get retryOnError`
    - `bool get isRecovery`
    - `int get hashCode`
  - *Methods*:
    - `Future<void> run()`
    - `bool operator ==(Object other)`
- **Class**: `class LikeAdHocSyncTask extends LikeSyncTask`
  - *Constructors*:
    - `LikeAdHocSyncTask({ required this.id, this.priority = LikeSyncPriority.normal, required this._action, this.endpoint, this.retryOnError = true, this.isRecovery = false, })`
  - *Fields*:
    - `final String id`
    - `final LikeSyncPriority priority`
    - `final Future<void> Function() _action`
    - `final String? endpoint`
    - `final bool retryOnError`
    - `final bool isRecovery`
  - *Methods*:
    - `Future<void> run()`

### Mixins & State Notifiers (`lib/src/mixins/`)

#### `lib/src/mixins/like_change_notifier.dart`
- **Surface**: `public (like.dart)`

- **Mixin**: `mixin LikeChangeNotifier on ChangeNotifier`
  - *Fields*:
    - `bool _isDisposed`
  - *Getters / Setters*:
    - `Map<Object, LikeNotifierState<dynamic>> get keyedStates`
    - `Map<Object, PaginatedNotifierState<dynamic>> get paginatedStates`
    - `Map<Object, LikeStateResponse<dynamic>> get keyedResponses`
    - `Map<Object, LikePaginatedResponse<dynamic>> get keyedPaginatedResponses`
  - *Methods*:
    - `final Set<LikeNotifierState<dynamic>> _registeredStates =`
    - `final Map<Object, LikeNotifierState<dynamic>> _keyedStates =`
    - `final Map<Object, PaginatedNotifierState<dynamic>> _paginatedStates =`
    - `final Map<Object, LikeStateResponse<dynamic>> _keyedResponses =`
    - `final Map<Object, LikePaginatedResponse<dynamic>> _keyedPaginatedResponses =`
    - `final Map<Object, CancelToken> _responseTokens =`
    - `LikeNotifierState<T> getByKey<T>( Object key, { LikeStateResponse<T>? initialValue, T Function(dynamic json)? mapper, })`
    - `PaginatedNotifierState<T> getPaginatedByKey<T>( Object key, { int pageSize = 10, Future<LikeApiResult<List<T>>> Function(int page, int limit)? fetcher, LikeStateResponse<List<T>>? initialValue, })`
    - `LikeStateResponse<T> getResponseByKey<T>( Object key, { LikeStateResponse<T>? initialValue, })`
    - `void setResponseByKey<T>(Object key, LikeStateResponse<T> response)`
    - `LikePaginatedResponse<T> getPaginatedResponseByKey<T>( Object key, { int pageSize = 10, LikePaginatedResponse<T>? initialValue, })`
    - `void setPaginatedResponseByKey<T>( Object key, LikePaginatedResponse<T> response, )`
    - `void toInitState([Object? key, String? message])`
    - `void cancelTokenNow(CancelToken? cancelToken, [String? message])`
    - `CancelToken newCT(CancelToken? cancelToken, [String? message])`
    - `Future<LikeStateResponse<T>> fetch<T>({ required LikeNotifierState<T> state, LikeARS? ars, bool disableRequestCancellation = false, required Future<LikeStateResponse<T>> Function(CancelToken ct, LikeARS ars) action, })`
    - `Future<LikeStateResponse<T>> fetchResult<T>({ required LikeNotifierState<T> state, LikeARS? ars, bool disableRequestCancellation = false, required Future<LikeApiResult<T>> Function(CancelToken ct, LikeARS ars) action, })`
    - `Future<LikeStateResponse<T>> fetchResponse<T>({ required LikeStateResponse<T> state, required void Function(LikeStateResponse<T> next) onUpdate, Object? key, CancelToken? ct, void Function(CancelToken next)? onRotate, LikeARS? ars, bool disableRequestCancellation = false, required Future<LikeStateResponse<T>> Function(CancelToken ct, LikeARS ars) action, })`
    - `Future<LikeStateResponse<T>> fetchResponseResult<T>({ required LikeStateResponse<T> state, required void Function(LikeStateResponse<T> next) onUpdate, Object? key, CancelToken? ct, void Function(CancelToken next)? onRotate, LikeARS? ars, bool disableRequestCancellation = false, required Future<LikeApiResult<T>> Function(CancelToken ct, LikeARS ars) action, })`
    - `Future<LikeStateResponse<T>> fetchResponseByKey<T>({ required Object key, LikeStateResponse<T>? initialValue, LikeARS? ars, bool disableRequestCancellation = false, required Future<LikeStateResponse<T>> Function(CancelToken ct, LikeARS ars) action, })`
    - `Future<LikeStateResponse<T>> fetchResponseResultByKey<T>({ required Object key, LikeStateResponse<T>? initialValue, LikeARS? ars, bool disableRequestCancellation = false, required Future<LikeApiResult<T>> Function(CancelToken ct, LikeARS ars) action, })`
    - `Future<LikePaginatedResponse<T>> fetchPaginatedResponse<T>({ required LikePaginatedResponse<T> state, required void Function(LikePaginatedResponse<T> next) onUpdate, required Future<dynamic> Function(int page, int limit, CancelToken ct) action, int page = 1, bool refresh = false, bool overwrite = false, Object? key, CancelToken? ct, void Function(CancelToken next)? onRotate, LikeARS? ars, bool disableRequestCancellation = false, List<T> Function(dynamic data)? itemExtractor, })`
    - `Future<LikePaginatedResponse<T>> fetchPaginatedResponseByKey<T>({ required Object key, required Future<dynamic> Function(int page, int limit, CancelToken ct) action, int page = 1, int pageSize = 10, bool refresh = false, bool overwrite = false, LikePaginatedResponse<T>? initialValue, LikeARS? ars, bool disableRequestCancellation = false, List<T> Function(dynamic data)? itemExtractor, })`
    - `Future<LikePaginatedResponse<T>> fetchPaginatedCursorResponse<T>({ required LikePaginatedResponse<T> state, required void Function(LikePaginatedResponse<T> next) onUpdate, required Future<dynamic> Function(String? cursor, int limit, CancelToken ct) action, bool refresh = false, String? initialCursor, Object? key, CancelToken? ct, void Function(CancelToken next)? onRotate, LikeARS? ars, bool disableRequestCancellation = false, List<T> Function(dynamic data)? itemExtractor, })`
    - `Future<LikePaginatedResponse<T>> fetchPaginatedCursorResponseByKey<T>({ required Object key, required Future<dynamic> Function(String? cursor, int limit, CancelToken ct) action, int pageSize = 10, bool refresh = false, String? initialCursor, LikePaginatedResponse<T>? initialValue, LikeARS? ars, bool disableRequestCancellation = false, List<T> Function(dynamic data)? itemExtractor, })`
    - `Future<LikePaginatedResponse<T>> _executePaginatedResponse<T>({ required LikePaginatedResponse<T> state, required void Function(LikePaginatedResponse<T> next) onUpdate, required int page, required bool refresh, required bool overwrite, required bool cursorMode, required Future<dynamic> Function(CancelToken ct) invoke, Object? key, CancelToken? ct, void Function(CancelToken next)? onRotate, LikeARS? ars, bool disableRequestCancellation = false, List<T> Function(dynamic data)? itemExtractor, }) async`
    - `Future<LikePaginatedResponse<T>> paginatedFetcher<T>({ required LikePaginatedResponse<T> state, required void Function(LikePaginatedResponse<T> next) onUpdate, required Future<dynamic> Function(CancelToken ct) action, int page = 1, bool refresh = false, bool overwrite = false, bool cursorMode = false, Object? key, CancelToken? ct, void Function(CancelToken next)? onRotate, LikeARS? ars, bool disableRequestCancellation = false, List<T> Function(dynamic data)? itemExtractor, })`
    - `Future<LikeStateResponse<T>> fetcher<T>({ LikeARS? ars, Object? key, CancelToken? ct, void Function(CancelToken next)? onRotate, required Future<LikeStateResponse<T>> Function(CancelToken ct, LikeARS ars) action, required void Function(LikeStateResponse<T> state) onUpdate, bool disableRequestCancellation = false, bool Function(CancelToken next)? isObsolete, LikeStateResponse<T>? previousState, }) async`
    - `Future<LikeStateResponse<T>> fetcherResult<T>({ LikeARS? ars, Object? key, CancelToken? ct, void Function(CancelToken next)? onRotate, required Future<LikeApiResult<T>> Function(CancelToken ct, LikeARS ars) action, required void Function(LikeStateResponse<T> state) onUpdate, bool disableRequestCancellation = false, bool Function(CancelToken next)? isObsolete, LikeStateResponse<T>? previousState, })`
    - `void dispose()`

#### `lib/src/mixins/like_screen_mixin.dart`
- **Surface**: `public (like.dart)`

- **Top-Level Variables / Constants**:
  - `final RouteObserver<ModalRoute<void>> likeRouteObserver`
- **Interface**: `abstract interface class LikeScreenController`
  - Exposes `onlineListenable`, `isOnline`, `isInternetConnected`, `isServerAvailable`, `isCurrentlyVisible`, `notifyVisibility`, `checkConnectivity`, and `checkServerReachability`.
- **Mixin**: `mixin LikeScreenMixin<T extends StatefulWidget> on State<T> implements RouteAware, LikeScreenController`
  - *Fields*:
    - `bool _isVisible`
    - `bool _routeVisible`
    - `bool _manualVisible`
    - `bool _dependenciesReady`
    - `ModalRoute<void>? _subscribedRoute`
    - `bool _isRecovering`
    - `final ValueNotifier<bool> _onlineNotifier`
    - `LikeConnectivityTransition? _pendingRestoration`
    - `StreamSubscription<bool>? _connectionSubscription`
    - `StreamSubscription<LikeConnectivityTransition>? _transitionSubscription`
  - *Getters / Setters*:
    - `ValueListenable<bool> get onlineListenable`
    - `bool get deferRecoveryUntilVisible`
    - `bool get isOnline`
    - `bool get isInternetConnected`
    - `bool get isServerAvailable`
    - `bool get isCurrentlyVisible`
  - *Methods*:
    - `void onVisibilityChanged(bool visible)`
    - `void onConnectivityChanged(bool isOnline)`
    - `void onOnline()`
    - `void onOffline()`
    - `void onOriginTransition(LikeConnectivityTransition transition)`
    - `Future<void> onConnectivityRestored( LikeConnectivityTransition transition, ) async`
    - `Future<void> onRecover() async`
    - `FutureOr<void> onVisibleRestored(bool restored)`
    - `void notifyVisibility(bool visible)`
    - `Future<LikeConnectivityCheckResult> checkConnectivity({bool force = false})`
    - `Future<LikeConnectivityCheckResult> checkServerReachability( String serverUrl, { bool force = false, })`
    - `void initState()`
    - `void didChangeDependencies()`
    - `void dispose()`
    - `void didPush()`
    - `void didPopNext()`
    - `void didPushNext()`
    - `void didPop()`
    - `void _updateVisibility(bool visible)`
    - `void _runRecovery(LikeConnectivityTransition transition)`
    - `void _scheduleFocusRefetch()`

#### `lib/src/mixins/like_state_mixin.dart`
- **Surface**: `public (like.dart)`

- **Typedefs**:
  - `typedef StateMixin = LikeStateMixin`
- **Class**: `class _LikePipelineStateBinding`
  - *Constructors*:
    - `_LikePipelineStateBinding({ required this.state, required this.getEndpointPath, required this.getCleanEndpointPath, required this.getActiveQuery, required this.exactQueryMatch, required this.processAndAssign, })`
  - *Fields*:
    - `final LikeNotifierState<dynamic> state`
    - `final String? Function() getEndpointPath`
    - `final String? Function() getCleanEndpointPath`
    - `final Map<String, dynamic> Function() getActiveQuery`
    - `final bool exactQueryMatch`
    - `final void Function(dynamic rawData) processAndAssign`
  - *Getters / Setters*:
    - `int get hashCode`
  - *Methods*:
    - `bool operator ==(Object other)`
- **Mixin**: `mixin LikeStateMixin on ChangeNotifier`
  - *Fields*:
    - `StreamSubscription<String>? _refreshSubscription`
    - `StreamSubscription<LikeSyncEvent>? _syncSubscription`
    - `StreamSubscription<LikeEvent>? _pipelineSubscription`
    - `bool _isDisposed`
  - *Getters / Setters*:
    - `bool get shouldRetry`
    - `LikeSyncPriority get syncPriority`
  - *Methods*:
    - `final Set<_LikeGranularSyncTask> _granularTasks =`
    - `final Set<LikeNotifierState<dynamic>> _registeredStates =`
    - `final Set<_LikePipelineStateBinding> _pipelineBindings =`
    - `static String _cleanPath(String input)`
    - `void onAutoRefresh(String path)`
    - `Future<void> onReconnect() async`
    - `void _initAutoReconnect({bool registerInitialTask = false})`
    - `void syncWith<T>({ required String endpoint, required Future<void> Function() action, required ValueGetter<LikeStateResponse<T>> state, required ValueGetter<CancelToken?> cancelToken, LikeSyncPriority priority = LikeSyncPriority.normal, })`
    - `void syncWithState<T>({ required String endpoint, required Future<void> Function() action, required LikeNotifierState<T> state, LikeSyncPriority priority = LikeSyncPriority.normal, })`
    - `bool _regularRetry(LikeStateResponse? state, CancelToken? cancelToken)`
    - `void _cancelTokenNow(CancelToken? cancelToken, String? message)`
    - `CancelToken _newCT(CancelToken? cancelToken)`
    - `Future<LikeStateResponse<T>> fetch<T>({ required LikeNotifierState<T> state, LikeARS? ars, bool autoResync = false, LikeSyncPriority priority = LikeSyncPriority.normal, bool disableRequestCancellation = false, bool exactQueryMatch = false, required Future<LikeStateResponse<T>> Function(CancelToken ct, LikeARS ars) action, }) async`
    - `Future<LikeStateResponse<T>> _fetcher<T>({ LikeARS? ars, required CancelToken? ct, required void Function(CancelToken next) onRotate, required Future<LikeStateResponse<T>> Function(CancelToken ct, LikeARS ars) action, required void Function(LikeStateResponse<T> state) onUpdate, bool disableRequestCancellation = false, bool Function(CancelToken next)? isObsolete, LikeStateResponse<T>? previousState, }) async`
    - `FutureOr<T> loadOrFetch<T>( LikeStateResponse<T> response, Future<LikeStateResponse<T>> Function() fetcher, )`
    - `bool _checkQueryOverlap( Map<String, dynamic> stateQuery, Map<String, dynamic> eventPayload, { bool exact = false, })`
    - `void dispose()`
- **Class**: `class _LikeProviderSyncTask extends LikeSyncTask`
  - *Constructors*:
    - `_LikeProviderSyncTask(this._mixin, {this.isInitial = false})`
  - *Fields*:
    - `final LikeStateMixin _mixin`
    - `final bool isInitial`
  - *Getters / Setters*:
    - `String get id`
    - `LikeSyncPriority get priority`
    - `bool get isRecovery`
  - *Methods*:
    - `Future<void> run() async`
- **Class**: `class _LikeGranularSyncTask extends LikeSyncTask`
  - *Constructors*:
    - `_LikeGranularSyncTask({ required this.providerId, this.endpoint, required this.priority, required this.action, required this.condition, this.recoveryCondition, })`
  - *Fields*:
    - `final String providerId`
    - `final String? endpoint`
    - `final LikeSyncPriority priority`
    - `final Future<void> Function() action`
    - `final bool Function() condition`
    - `final bool Function()? recoveryCondition`
  - *Getters / Setters*:
    - `String get id`
    - `bool get isRecovery`
  - *Methods*:
    - `Future<void> run() async`
- **Class**: `class _LikeStateSyncTask extends LikeSyncTask`
  - *Constructors*:
    - `_LikeStateSyncTask(this.state)`
  - *Fields*:
    - `final LikeNotifierState<dynamic> state`
  - *Getters / Setters*:
    - `String get id`
    - `LikeSyncPriority get priority`
    - `bool get isRecovery`
  - *Methods*:
    - `Future<void> run() async`

### Widgets (`lib/src/widgets/`)

#### `lib/src/widgets/like_builder.dart`
- **Surface**: `public (like.dart)`

- **Typedefs**:
  - `typedef LikeStateResponseBuilder<T> = LikeResponseBuilder<T>`
- **Top-Level Functions**:
  - `T? _castLikeData<T>(dynamic data)`
  - `Widget _buildLikeStateWidget<T>({ required LikeStateResponse<dynamic> response, required Widget Function( T data, bool isRefreshing, bool isFromStaleWhileRevalidate, ) onSuccess, Widget Function()? onLoading, Widget Function()? onIdle, Widget Function(LikeError error)? onError, Widget Function(String message, LikeError? error)? onException, })`
- **Widget**: `class LikeBuilder<T> extends StatefulWidget`
  - *Constructors*:
    - `const LikeBuilder({ super.key, required this.observe, required this.onSuccess, this.onLoading, this.onIdle, this.onError, this.onException, this.listener, this.buildWhen, this.selector, })`
  - *Fields*:
    - `final dynamic Function() observe`
    - `final Widget Function( T data, bool isRefreshing, bool isFromStaleWhileRevalidate, ) onSuccess`
    - `final Widget Function()? onLoading`
    - `final Widget Function()? onIdle`
    - `final Widget Function(LikeError error)? onError`
    - `final Widget Function(String message, LikeError? error)? onException`
    - `final void Function(LikeStateResponse<dynamic> response)? listener`
    - `final bool Function( LikeStateResponse<dynamic> previous, LikeStateResponse<dynamic> next, )? buildWhen`
    - `final Object? Function(T data)? selector`
  - *Methods*:
    - `State<LikeBuilder<T>> createState()`
- **Class**: `class _LikeBuilderState<T> extends State<LikeBuilder<T>>`
  - *Fields*:
    - `LikeStateResponse<dynamic>? _lastNotifiedResponse`
    - `LikeStateResponse<dynamic>? _lastRenderedResponse`
    - `Object? _lastSelectedValue`
    - `bool _hasSelectedValue`
    - `Listenable? _observedListenable`
    - `ValueNotifier<LikeStateResponse<dynamic>>? _filteredNotifier`
  - *Getters / Setters*:
    - `bool get _needsFiltering`
  - *Methods*:
    - `void initState()`
    - `void didUpdateWidget(covariant LikeBuilder<T> oldWidget)`
    - `void dispose()`
    - `LikeStateResponse<dynamic> _resolveResponse(dynamic rawObserved)`
    - `void _syncSubscription(dynamic rawObserved)`
    - `void _unsubscribe()`
    - `void _notifyListenerIfNeeded(LikeStateResponse<dynamic> response)`
    - `bool _shouldSkipRebuild( LikeStateResponse<dynamic>? prev, LikeStateResponse<dynamic> next, )`
    - `void _handleUpdate()`
    - `Widget _renderResponse(LikeStateResponse<dynamic> response)`
    - `Widget build(BuildContext context)`
- **Widget**: `class LikeNotifierBuilder<T> extends StatelessWidget`
  - *Constructors*:
    - `const LikeNotifierBuilder({ super.key, required this.state, required this.onSuccess, this.onLoading, this.onIdle, this.onError, this.onException, this.listener, this.buildWhen, this.selector, })`
  - *Fields*:
    - `final LikeNotifierState<T> state`
    - `final Widget Function( T data, bool isRefreshing, bool isFromStaleWhileRevalidate, ) onSuccess`
    - `final Widget Function()? onLoading`
    - `final Widget Function()? onIdle`
    - `final Widget Function(LikeError error)? onError`
    - `final Widget Function(String message, LikeError? error)? onException`
    - `final void Function(LikeStateResponse<dynamic> response)? listener`
    - `final bool Function( LikeStateResponse<dynamic> previous, LikeStateResponse<dynamic> next, )? buildWhen`
    - `final Object? Function(T data)? selector`
  - *Methods*:
    - `Widget build(BuildContext context)`
- **Widget**: `class LikeResponseBuilder<T> extends StatelessWidget`
  - *Constructors*:
    - `const LikeResponseBuilder({ super.key, required this.response, required this.onSuccess, this.onLoading, this.onIdle, this.onError, this.onException, })`
  - *Fields*:
    - `final LikeStateResponse<T> response`
    - `final Widget Function( T data, bool isRefreshing, bool isFromStaleWhileRevalidate, ) onSuccess`
    - `final Widget Function()? onLoading`
    - `final Widget Function()? onIdle`
    - `final Widget Function(LikeError error)? onError`
    - `final Widget Function(String message, LikeError? error)? onException`
  - *Methods*:
    - `Widget build(BuildContext context)`

#### `lib/src/widgets/like_cache_image.dart`
- **Surface**: `public (like.dart)`

- **Widget**: `class LikeCacheImage extends StatelessWidget`
  - *Constructors*:
    - `const LikeCacheImage({ super.key, required this.imageUrl, this.fit = BoxFit.cover, this.width, this.height, this.placeholder, this.errorWidget, this.imageBuilder, this.memCacheWidth, this.memCacheHeight, this.fadeInDuration = const Duration(milliseconds: 500), this.fadeOutDuration = const Duration(milliseconds: 1000), this.normalizeUrl = true, this.color, this.borderRadius, })`
  - *Fields*:
    - `final String imageUrl`
    - `final BoxFit fit`
    - `final double? width`
    - `final double? height`
    - `final Widget Function(BuildContext, String)? placeholder`
    - `final Widget Function(BuildContext, String, dynamic)? errorWidget`
    - `final Widget Function(BuildContext, ImageProvider)? imageBuilder`
    - `final int? memCacheWidth`
    - `final int? memCacheHeight`
    - `final Duration fadeInDuration`
    - `final Duration fadeOutDuration`
    - `final bool normalizeUrl`
    - `final Color? color`
    - `final BorderRadiusGeometry? borderRadius`
  - *Methods*:
    - `Widget _applyBorderRadius(Widget child)`
    - `Widget build(BuildContext context)`

#### `lib/src/widgets/like_infinite_scroll.dart`
- **Surface**: `public (like.dart)`

- **Widget**: `class LikeInfiniteScroll extends StatelessWidget`
  - *Constructors*:
    - `const LikeInfiniteScroll({ super.key, required this.child, required this.onLoadMore, this.hasMore = true, this.threshold = 200.0, this.scrollDirection = Axis.vertical, this.notificationPredicate, })`
  - *Fields*:
    - `final Widget child`
    - `final FutureOr<void> Function() onLoadMore`
    - `final bool hasMore`
    - `final double threshold`
    - `final Axis? scrollDirection`
    - `final bool Function(ScrollNotification notification)? notificationPredicate`
  - *Methods*:
    - `Widget build(BuildContext context)`

#### `lib/src/widgets/like_root.dart`
- **Surface**: `public (like.dart)`

- **Widget**: `class Like extends StatefulWidget`
  - *Constructors*:
    - `const Like({ super.key, required this.child, this.showConnectivityToasts = true, this.showSlowInternetToasts = true, this.authConfig, this.toastConfig, this.devTool, })`
  - *Fields*:
    - `final Widget child`
    - `final bool showConnectivityToasts`
    - `final bool showSlowInternetToasts`
    - `final LikeToastConfig? toastConfig`
    - `final Widget Function(Widget child)? devTool`
    - `final LikeAuthConfig? authConfig`
  - *Methods*:
    - `static void help()`
    - `static void printRandomSuggestion()`
    - `State<Like> createState()`
- **Class**: `class _LikeState extends State<Like>`
  - *Fields*:
    - `StreamSubscription<bool>? _subscription`
    - `StreamSubscription<LikeNetworkQualitySample>? _qualitySubscription`
  - *Methods*:
    - `final Set<String> _slowOrigins =`
    - `void _onQuality(LikeNetworkQualitySample sample)`
    - `void initState()`
    - `Future<void> _initialize() async`
    - `void dispose()`
    - `Widget build(BuildContext context)`

#### `lib/src/widgets/like_sliver_builder.dart`
- **Surface**: `public (like.dart)`

- **Typedefs**:
  - `typedef LikeStateResponseBuilderSliver<T extends Object> = LikeResponseSliver<T>`
- **Top-Level Functions**:
  - `T? _castSliverData<T extends Object>(dynamic data)`
  - `Widget _buildLikeSliverWidget<T extends Object>({ required LikeStateResponse<dynamic> response, required List<Widget> Function( T data, bool isRefreshing, bool isFromStaleWhileRevalidate, ) onSuccess, List<Widget> Function()? onLoading, List<Widget> Function()? onIdle, List<Widget> Function(LikeError error)? onError, List<Widget> Function(String message, LikeError? error)? onException, })`
- **Widget**: `class LikeSliverBuilder<T extends Object> extends StatefulWidget`
  - *Constructors*:
    - `const LikeSliverBuilder({ super.key, required this.observe, required this.onSuccess, this.onLoading, this.onIdle, this.onError, this.onException, this.listener, this.buildWhen, this.selector, })`
  - *Fields*:
    - `final dynamic Function() observe`
    - `final List<Widget> Function( T data, bool isRefreshing, bool isFromStaleWhileRevalidate, ) onSuccess`
    - `final List<Widget> Function()? onLoading`
    - `final List<Widget> Function()? onIdle`
    - `final List<Widget> Function(LikeError error)? onError`
    - `final List<Widget> Function(String message, LikeError? error)? onException`
    - `final void Function(LikeStateResponse<dynamic> response)? listener`
    - `final bool Function( LikeStateResponse<dynamic> previous, LikeStateResponse<dynamic> next, )? buildWhen`
    - `final Object? Function(T data)? selector`
  - *Methods*:
    - `State<LikeSliverBuilder<T>> createState()`
- **Class**: `class _LikeSliverBuilderState<T extends Object> extends State<LikeSliverBuilder<T>>`
  - *Fields*:
    - `LikeStateResponse<dynamic>? _lastNotifiedResponse`
    - `LikeStateResponse<dynamic>? _lastRenderedResponse`
    - `Object? _lastSelectedValue`
    - `bool _hasSelectedValue`
    - `Listenable? _observedListenable`
    - `ValueNotifier<LikeStateResponse<dynamic>>? _filteredNotifier`
  - *Getters / Setters*:
    - `bool get _needsFiltering`
  - *Methods*:
    - `void initState()`
    - `void didUpdateWidget(covariant LikeSliverBuilder<T> oldWidget)`
    - `void dispose()`
    - `LikeStateResponse<dynamic> _resolveResponse(dynamic rawObserved)`
    - `void _syncSubscription(dynamic rawObserved)`
    - `void _unsubscribe()`
    - `void _notifyListenerIfNeeded(LikeStateResponse<dynamic> response)`
    - `bool _shouldSkipRebuild( LikeStateResponse<dynamic>? prev, LikeStateResponse<dynamic> next, )`
    - `void _handleUpdate()`
    - `Widget _renderResponse(LikeStateResponse<dynamic> response)`
    - `Widget build(BuildContext context)`
- **Widget**: `class LikeNotifierSliver<T extends Object> extends StatelessWidget`
  - *Constructors*:
    - `const LikeNotifierSliver({ super.key, required this.state, required this.onSuccess, this.onLoading, this.onIdle, this.onError, this.onException, this.listener, this.buildWhen, this.selector, })`
  - *Fields*:
    - `final LikeNotifierState<T> state`
    - `final List<Widget> Function( T data, bool isRefreshing, bool isFromStaleWhileRevalidate, ) onSuccess`
    - `final List<Widget> Function()? onLoading`
    - `final List<Widget> Function()? onIdle`
    - `final List<Widget> Function(LikeError error)? onError`
    - `final List<Widget> Function(String message, LikeError? error)? onException`
    - `final void Function(LikeStateResponse<dynamic> response)? listener`
    - `final bool Function( LikeStateResponse<dynamic> previous, LikeStateResponse<dynamic> next, )? buildWhen`
    - `final Object? Function(T data)? selector`
  - *Methods*:
    - `Widget build(BuildContext context)`
- **Widget**: `class LikeResponseSliver<T extends Object> extends StatelessWidget`
  - *Constructors*:
    - `const LikeResponseSliver({ super.key, required this.response, required this.onSuccess, this.onLoading, this.onIdle, this.onError, this.onException, })`
  - *Fields*:
    - `final LikeStateResponse<T> response`
    - `final List<Widget> Function( T data, bool isRefreshing, bool isFromStaleWhileRevalidate, ) onSuccess`
    - `final List<Widget> Function()? onLoading`
    - `final List<Widget> Function()? onIdle`
    - `final List<Widget> Function(LikeError error)? onError`
    - `final List<Widget> Function(String message, LikeError? error)? onException`
  - *Methods*:
    - `Widget build(BuildContext context)`

#### `lib/src/widgets/like_when.dart`
- **Surface**: `public (like.dart)`

- **Top-Level Functions**:
  - `Future<void> updateNotifier<T extends Object>({ required LikeStateResponse<dynamic> response, BuildContext? context, Future<void> Function(LikeState state)? onInit, Future<void> Function(T data)? onSuccess, Future<void> Function(LikeError error)? onError, Future<void> Function(String message)? onException, bool enableHaptics = true, }) async`
  - `Future<void> likeWhenNotifier<T extends Object>({ required LikeStateResponse<dynamic> response, Future<void> Function(T data)? onSuccess, Future<void> Function(LikeError error)? onError, Future<void> Function(String message)? onException, Future<void> Function(LikeState state)? onInit, }) async`
- **Widget**: `class LikeWhen<T> extends StatelessWidget`
  - *Constructors*:
    - `const LikeWhen({ super.key, required this.response, required this.onSuccess, this.onLoading, this.onIdle, this.onError, this.onException, })`
  - *Fields*:
    - `final LikeStateResponse<dynamic> response`
    - `final Widget Function(T data) onSuccess`
    - `final Widget Function()? onLoading`
    - `final Widget Function()? onIdle`
    - `final Widget Function(LikeError error)? onError`
    - `final Widget Function(String message)? onException`
  - *Methods*:
    - `T? _castData(dynamic data)`
    - `Widget build(BuildContext context)`

### Helpers (`lib/src/helpers/`)

#### `lib/src/helpers/like_pagination.dart`
- **Surface**: `public (like.dart)`

- **Typedefs**:
  - `typedef Pagination<T> = PaginationTool<T>`
- **Class**: `class PaginationTool<T>`
  - *Constructors*:
    - `const PaginationTool({ this.page, this.contentLimit, this.totalPages, this.totalContent, this.currentPage, this.currentContent, this.hasNextOverride, this.hasPreviousOverride, this.cursorBased = false, this.cursor, this.nextCursor, this.listData, })`
    - `factory PaginationTool.initial()`
  - *Fields*:
    - `final int? page`
    - `final int? contentLimit`
    - `final int? totalPages`
    - `final int? totalContent`
    - `final int? currentPage`
    - `final int? currentContent`
    - `final bool? hasNextOverride`
    - `final bool? hasPreviousOverride`
    - `final bool cursorBased`
    - `final String? cursor`
    - `final String? nextCursor`
    - `final List<T>? listData`
  - *Getters / Setters*:
    - `int? get limit`
    - `int? get total`
    - `List<T>? get items`
    - `bool get hasNext`
    - `bool get hasPrevious`
    - `bool get hasMoreByTotal`
    - `bool get hasMoreByPages`
    - `bool get hasMoreByList`
    - `bool get isCursorMode`
    - `bool get hasMoreByCursor`
    - `bool get hasMore`
    - `bool get isComplete`
    - `int get resolvedPage`
    - `int get loadedContent`
    - `int get nextPage`
    - `int get remainingPages`
    - `int get remainingContent`
    - `double get progress`
  - *Methods*:
    - `Map<String, dynamic> toMap()`
    - `Map<String, dynamic> toJson()`
    - `PaginationTool<T> updatePage({ required int page, required int limit, required List<T> pageData, required bool append, int? totalPages, int? totalContent, String? cursor, String? nextCursor, bool? hasNext, bool? hasPrevious, })`
    - `PaginationTool<T> updateCursor({ required List<T> pageData, required bool append, String? cursor, String? nextCursor, int? limit, int? totalContent, bool? hasNext, bool? hasPrevious, })`
    - `PaginationTool<T> overwritePage({ required int pageNumber, required int limit, required List<T> pageData, int? totalPages, int? totalContent, String? cursor, String? nextCursor, bool? hasNext, bool? hasPrevious, })`
    - `PaginationTool<T> reset()`
    - `PaginationTool<T> copyWith({ int? page, int? contentLimit, int? totalPages, int? totalContent, int? currentPage, int? currentContent, bool? hasNextOverride, bool? hasPreviousOverride, bool? cursorBased, String? cursor, String? nextCursor, List<T>? listData, })`

### Extensions (`lib/src/extensions/`)

#### `lib/src/extensions/date_time_extensions.dart`
- **Surface**: `public (like.dart)`

- **Extension**: `extension LikeDateTimeExtension on DateTime`
  - *Getters / Setters*:
    - `bool get isToday`
    - `DateTime get nextDay`
    - `DateTime get previousDay`
    - `DateTime get nextWeek`
    - `DateTime get previousWeek`
    - `DateTime get nextMonth`
    - `DateTime get previousMonth`
    - `DateTime get nextYear`
    - `DateTime get previousYear`
    - `DateTime get startOfDay`
    - `DateTime get endOfDay`
    - `DateTime get startOfWeek`
    - `DateTime get endOfWeek`
    - `DateTime get startOfMonth`
    - `DateTime get endOfMonth`
    - `DateTime get startOfYear`
    - `DateTime get endOfYear`
    - `String get toDateString`
    - `String get timeAgo`
  - *Methods*:
    - `bool isSameDay(DateTime other)`
    - `bool isSameMonth(DateTime other)`
    - `bool isSameYear(DateTime other)`
    - `Duration differenceFrom(DateTime other)`

#### `lib/src/extensions/json_parse.dart`
- **Surface**: `public (like.dart)`

- **Top-Level Functions**:
  - `Map<String, dynamic> jsonMap(Object? value)`
- **Class**: `abstract final class JsonParse`
  - *Methods*:
    - `static Map<String, dynamic> map(Object? value)`
    - `static String string(Object? value, {String fallback = })`
    - `static int integer(Object? value, {int fallback = 0})`
    - `static double decimal(Object? value, {double fallback = 0.0})`
    - `static num number(Object? value, {num fallback = 0})`
    - `static bool boolean(Object? value, {bool fallback = false})`
    - `static DateTime? nullableDateTime(Object? value)`
    - `static DateTime dateTime(Object? value, {DateTime? fallback})`
    - `static List<T> list<T>( Object? value, [ T Function(dynamic item)? itemParser, ])`
    - `static List<String> stringList(Object? value)`
    - `static Color? color(Object? value)`

#### `lib/src/extensions/number_extensions.dart`
- **Surface**: `public (like.dart)`

- **Extension**: `extension LikeNumExtension on num?`
  - *Getters / Setters*:
    - `num get orZero`
    - `int get intOrZero`
    - `double get doubleOrZero`
    - `String get clean`
  - *Methods*:
    - `String padLeft(int width)`
    - `String toCurrency({String symbol = })`

#### `lib/src/extensions/string_extensions.dart`
- **Surface**: `public (like.dart)`

- **Extension**: `extension LikeStringExtension on String?`
  - *Getters / Setters*:
    - `bool get isNullOrEmpty`
    - `bool get isNotNullOrEmpty`
    - `String get capitalize`
    - `String get titleCase`
    - `bool get isEmail`
    - `bool get isUrl`
  - *Methods*:
    - `String capitalizeOr(String fallback)`

### Diagnostics & Telemetry (`lib/src/diagnostics/`)

#### `lib/src/diagnostics/like_network_quality.dart`
- **Surface**: `public (like.dart)`

- **Enum**: `enum LikeNetworkQuality`
  - *Values*: `unknown`, `normal`, `slow`
- **Class**: `class LikeNetworkQualitySample`
  - *Constructors*:
    - `const LikeNetworkQualitySample( {required this.origin, required this.elapsed, required this.quality, this.estimatedBytesPerSecond})`
  - *Fields*:
    - `final String origin`
    - `final Duration elapsed`
    - `final double? estimatedBytesPerSecond`
    - `final LikeNetworkQuality quality`
- **Class**: `class LikeNetworkQualityMonitor`
  - *Constructors*:
    - `LikeNetworkQualityMonitor( {this.slowAfter = const Duration(seconds: 2), this.minimumBytes = 32768, this.slowBytesPerSecond = 32768, this.samplesForSlow = 2})`
  - *Fields*:
    - `static final shared`
    - `final Duration slowAfter`
    - `final int minimumBytes`
    - `final double slowBytesPerSecond`
    - `final int samplesForSlow`
    - `final _events`
    - `bool _disposed`
  - *Getters / Setters*:
    - `Stream<LikeNetworkQualitySample> get stream`
  - *Methods*:
    - `final Map<String, int> _slowCounts =`
    - `final Map<String, LikeNetworkQualitySample> _latest =`
    - `LikeNetworkQualitySample? latest(String origin)`
    - `void record( {required Uri uri, required Duration elapsed, int? bytes, bool timedOut = false})`
    - `Future<void> dispose() async`
- **Class**: `class LikeNetworkQualityInterceptor extends Interceptor`
  - *Constructors*:
    - `LikeNetworkQualityInterceptor({LikeNetworkQualityMonitor? monitor})`
  - *Fields*:
    - `static const _clockKey`
    - `final LikeNetworkQualityMonitor monitor`
  - *Methods*:
    - `void onRequest(RequestOptions options, RequestInterceptorHandler handler)`
    - `void _record(RequestOptions options, Response? response, {bool timeout = false})`
    - `void onResponse(Response response, ResponseInterceptorHandler handler)`
    - `void onError(DioException err, ErrorInterceptorHandler handler)`

#### `lib/src/diagnostics/like_redaction.dart`
- **Surface**: `public (like.dart)`

- **Class**: `class LikeRedaction`
  - *Fields*:
    - `static const masked`
    - `static const omitted`
  - *Methods*:
    - `static const _keys = <String>`
    - `static Object? apiPayload(Object? value, {required bool release})`
    - `static String message(String value)`
    - `static String _normalize(String key)`
    - `static Object? sanitize(Object? value, {Iterable<String> sensitiveKeys = const []})`
    - `static Object? _sanitize(Object? value, Set<String> keys, int depth)`
    - `static String endpoint(String value)`

#### `lib/src/diagnostics/like_request_trace.dart`
- **Surface**: `public (like.dart)`

- **Enum**: `enum LikeResponseSource`
  - *Values*: `network`, `mocked`, `memoryCache`, `diskCache`, `staleWhileRevalidate`, `notModified`, `fallback`, `queued`, `cancelled`, `failed`
- **Enum**: `enum LikeTracePhase`
  - *Values*: `started`, `completed`
- **Class**: `class LikeRequestTrace`
  - *Constructors*:
    - `LikeRequestTrace({ required this.requestId, required this.method, required this.origin, required this.scope, required this.phase, required this.source, this.elapsed = Duration.zero, this.statusCode, this.transportRetries = 0, this.rateLimitRetries = 0, this.authRetried = false, })`
  - *Fields*:
    - `final String requestId`
    - `final String method`
    - `final String origin`
    - `final String scope`
    - `final LikeTracePhase phase`
    - `final LikeResponseSource source`
    - `final Duration elapsed`
    - `final int? statusCode`
    - `final int transportRetries`
    - `final int rateLimitRetries`
    - `final bool authRetried`
    - `final DateTime timestamp`
  - *Methods*:
    - `Map<String, Object?> toLog()`
- **Class**: `class LikeDiagnostics`
  - *Fields*:
    - `static final shared`
    - `final _events`
    - `final List<LikeRequestTrace> _history`
    - `bool enabled`
    - `int maxHistory`
  - *Getters / Setters*:
    - `Stream<LikeRequestTrace> get stream`
    - `List<LikeRequestTrace> get history`
  - *Methods*:
    - `void emit(LikeRequestTrace trace)`
    - `void clear()`
    - `Future<void> dispose()`
- **Class**: `class LikeTraceContext`
  - *Fields*:
    - `RequestOptions? lastOptions`
- **Class**: `class LikeTraceCaptureInterceptor extends Interceptor`
  - *Methods*:
    - `void onRequest(RequestOptions options, RequestInterceptorHandler handler)`

### Debug Utilities (`lib/src/debug/`)

#### `lib/src/debug/like_suggestions.dart`
- **Surface**: `internal`

- **Top-Level Variables / Constants**:
  - `bool _hasPrintedSuggestion`
  - `const List<LikeSuggestion> _suggestions`
- **Top-Level Functions**:
  - `void printRandomSuggestion()`
  - `void printAllSuggestions()`
- **Class**: `class LikeSuggestion`
  - *Constructors*:
    - `const LikeSuggestion({ required this.name, required this.type, required this.useCase, required this.description, required this.code, })`
  - *Fields*:
    - `final String name`
    - `final String type`
    - `final String useCase`
    - `final String description`
    - `final String code`
