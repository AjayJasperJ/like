## [3.0.0-beta.3] - Unreleased

### Highlights

- Present the three app-facing profiles: `like_lite` for direct HTTPS requests, `like_basic` for app-owned session policy with optional token injection, and `like` for the full toolkit.
- Keep `like_core` as a shared internal package and retain the existing `package:like/like.dart` compatibility entry point.
- Document cache, offline mutation, authentication-boundary, and modular-package behavior for beta evaluation.
- Refresh the client and contributor onboarding and prepare a React-powered GitHub Pages landing page.

### Beta status

This is pre-release source documentation. It is not a stable 3.0 release, and this entry does not claim that all target-platform release checks or package publication have completed. See [the modular profile report](documents/like_3_0_modular_profiles.md) for the current evidence and remaining checks.

---

# Changelog

All notable changes to this project will be documented in this file.

## [2.7.5-beta.2] - 2026-12-20

### Changed
- Prepared the next beta release with the latest package, example, server, and test updates.

## [2.7.5-beta.1] - 2026-12-16

### Fixed
- **Offline Queue Auto-Drain on Reconnect**: `LikeOfflineSyncInterceptor` now subscribes to `LikeConnectivityManager().connectionChange` (and cleans up in `dispose()`) so queued offline mutations automatically drain on reconnection.
- **Concurrent API Performance**: Replaced per-request `compute()` calls in `LikeClientExecutor` and `LikeMapper` with a single persistent worker `Isolate` on IO (`runInLikeWorker`), and deferred `LikeLogger` JSON pretty-printing via `scheduleMicrotask`.
- **`LikeChangeNotifier.runCursor` & ETag Refresh**: Honored `ars?.refresh == true` in `runCursor` and skipped `If-None-Match` in `LikeEtagInterceptor` when `extra['refresh'] == true`.
- **Retry Visibility**: Added `[api] <METHOD> <path> | RETRY <attempt>/<max> in <ms>ms` logging in `LikeRetryInterceptor`.

## [2.7.4] - 2026-12-14

### Added
- **`LikeBlocMixin`**: Added `LikeBlocMixin` (`lib/src/mixins/like_bloc_mixin.dart`) with injectable `likeClient`, `stateOf`, `pagedOf`, `load`, `runLikeState`, `rotateCancelToken`, and `cancelAllLikeRequests` for `Bloc` and `Cubit` without extra dependencies.
- **Client-only & BLoC Examples**: Added [site/content/client-only.md](site/content/client-only.md) (Cubit + `LikeClient` / `BaseApiService`) and [examples/bloc_app/lib/paginated_bloc_example.dart](examples/bloc_app/lib/paginated_bloc_example.dart).

### Fixed
- **`LikeCacheImage` First-Frame Sync Lookup**: Added `AppCacheManager.getFileFromMemorySync` so already-cached images render synchronously on frame 1 during Hero transitions and `ListView` recycling without flashing `placeholder`.
- **Offline-Queued Logging**: Moved `LikeLoggerInterceptor` after `LikeOfflineSyncInterceptor` so queued mutations log as `OFFLINE_QUEUED` (`202`) instead of `FAILED`.

### Docs
- Added **Minimum SDK** (`Flutter 3.44.0+ / Dart 3.12.0+`) at the top of `README.md` and documented TLS leaf certificate pin rotation / store-release lag in `site/content/privacy.md`.

## [2.7.3] - 2026-12-13

### Added
- **Native Browser Web Image Loading (`LikeCacheImage`)**: On Flutter Web, `LikeCacheImage` now renders native `HTMLImageElement` (`<img>`) via `package:web`, `dart:ui_web`, and `HtmlElementView` with `loading="lazy"`, `decoding="async"`, CSS `object-fit`, and `crossOrigin="anonymous"` under WASM/COEP so the browser handles fetching, decoding, and `disk-cache` natively.
- **Lightweight HTTP Entry Point (`package:like/like_http.dart`)**: Added `LikeHttpLiteClient` and top-level `get`, `query`, `post`, `put`, `patch`, `delete`, `multipart`, `setLikeHttpClient`, and `resetLikeHttpClient` helpers with compile-time isolation from Hive and `LikeService`.
- **Direct HTTP Example & Docs**: Added `examples/direct_http_app` and updated `README.md` and `site/content/http.md`.

### Changed
- **Zero-warning cross-platform connectivity & image caching**: Replaced `connectivity_plus`, `flutter_cache_manager`, and `cached_network_image` with pure-Dart `dart:io` + `path_provider` implementations, achieving 20/20 platform support across Android, iOS, macOS, Linux, Windows, and Web, plus full WASM compatibility.
- **Conditional Interceptor Registration**: `LikeClientFactory` skips instantiating disabled optional interceptors.
- **WASM Storage Guard**: `LikeService` skips Hive IndexedDB initialization when `kIsWasm` is `true`, cleanly entering network-only mode with L1 RAM and browser HTTP caching.
- **Logger Initialization & Compact API Logs**: Separated general logging (`enableLogging`) from file logging (`disableFileLogging`) in `LikeService`, and included the HTTP method in `compactApiLogs` output.

## [2.7.3-beta.4] - 2026-12-13

### Changed
- **Zero-warning cross-platform connectivity & image caching**: Replaced `connectivity_plus`, `flutter_cache_manager`, and `cached_network_image` with pure-Dart `dart:io` + `path_provider` implementations, eliminating all Pana platform warnings across Android, iOS, macOS, Linux, Windows, and Web while preserving full functionality and WASM compatibility.

## [2.7.3-beta.3] - 2026-12-13

### Added
- **Lightweight HTTP Entry Point (`package:like/like_http.dart`)**: Added `LikeHttpLiteClient` and top-level `get`, `query`, `post`, `put`, `patch`, `delete`, `multipart`, `setLikeHttpClient`, and `resetLikeHttpClient` helpers with compile-time isolation from Hive, `connectivity_plus`, `flutter_cache_manager`, and `LikeService`.
- **Direct HTTP Example & Docs**: Added `examples/direct_http_app` and updated `README.md` and `site/content/http.md`.

### Changed
- **Conditional Interceptor Registration**: `LikeClientFactory` now skips instantiating disabled optional interceptors.
- **Logger Initialization**: Separated general logging (`enableLogging`) from file logging (`disableFileLogging`) in `LikeService`.

## [2.7.3-beta.2] - 2026-12-10

### Changed
- **Global error handling**: Removed package-level overrides of `FlutterError.onError` and `PlatformDispatcher.onError`; consuming applications retain control of Flutter and crash reporting.
- **Cross-platform image caching**: Replaced the SQLite-backed cache metadata repository with a platform-neutral cache provider for better Windows/Linux compatibility while retaining native disk image caching.

### Fixed
- **Cache pruning**: Replaced synchronous file timestamp access with asynchronous filesystem operations to avoid blocking the isolate during image-cache maintenance.

## [2.7.3-beta.1] - 2026-12-09

### Fixed
- **WASM compatibility**: Isolated `hive_flutter` and filesystem initialization to IO platforms so the public Web/WASM import graph no longer reaches `dart:io` through `path_provider`.

## [2.7.2] - 2026-12-07

### Added
- **`LikeScreenMixin.onVisibility(LikeARS ars)`**: Fires only when the screen becomes visible (`visible == true`), passing `LikeARS(skip: true, checkAvailability: true)` (and activating it in `Zone.current[#likeActiveArs]`).
- **`LikeScreenMixin.onAutoReconnect(LikeARS ars)`**: Fires on visibility + internet reconnection (immediate or deferred until visible), passing `LikeARS(checkAvailability: true)` (and activating it in `Zone.current[#likeActiveArs]`).
- **`LikeScreenMixin.onAppLifecycleChanged(AppLifecycleState state)`**: Added `WidgetsBindingObserver` integration so `AppLifecycleState.resumed` / `paused` / `hidden` / `detached` drive screen visibility and deferred recovery.

### Fixed
- **WASM Compatibility**: Added conditional `if (dart.library.io)` exports for [app_cache_manager.dart](lib/src/services/app_cache_manager.dart) and [like_cache_image.dart](lib/src/widgets/like_cache_image.dart) (with pure Web/WASM implementations in `app_cache_manager_web.dart`, `app_cache_utils.dart`, and `like_cache_image_web.dart`), eliminating `dart:io` from `flutter_cache_manager` on Web/WASM targets.
- **`LikeScreenMixin` `IndexedStack` & Frame Scheduling**: Added `RenderIndexedStack` + `IndexedSlot` ancestor detection (even without `TickerMode`), `_lastDispatchedVisible` deduplication for rapid synchronous visibility flips, and `WidgetsBinding.instance.ensureVisualUpdate()` for deferred post-frame recovery.

## [2.7.1] - 2026-12-06

### Changed
- **`LikeBuilder` & `LikeSliverBuilder`**: Consolidated both into [like_builder.dart](lib/src/widgets/like_builder.dart) as `StatelessWidget`s by default, with `const factory` `.listener(...)` constructors backed by `_LikeListenerHost` for stateful listener side-effects.
- **`likeNotifier`**: Consolidated `updateNotifier` and `likeWhenNotifier` into `likeNotifier` in [like_notifier.dart](lib/src/widgets/like_notifier.dart) with `enableHaptics` (default `false`), removing the `LikeWhen` widget and `context` parameter.
- **`LikeInfiniteScroll`**: Added `LikeLoadMoreDirection` (`end`, `start`, `both`) via `loadMoreDirection` (default `LikeLoadMoreDirection.end`).
- **Cleanup**: Removed unused query/optimistic/sync legacy models and `like_sliver_builder.dart` / `like_when.dart`.

### Tests
- Expanded unit and widget test coverage to 100% across `like_builder.dart`, `like_cache_image.dart`, `like_notifier.dart`, `like_infinite_scroll.dart`, `like_pagination.dart`, `like_state_response.dart`, `like_error.dart`, `like_connectivity_transition.dart`, `like_auth_config.dart`, `like_data_unpacker.dart`, and `like_helpers.dart`.

## [2.7.0] - 2026-12-05

### Performance
- **`LikeErrorHandler`**: Replaced the 45-case HTTP status `switch` in `parseResponse` with an $O(1)$ `const` lookup table (`_httpStatusMap`) and deferred `LikeConnectivityManager()` lookups in `_handleDioError` to network/timeout branches.
- **`like_ssl_io.dart`**: Pre-parsed default SHA-256 pins once in `setupSSL` for $O(1)$ reuse in `createHttpClient` and `badCertificateCallback`, replaced per-byte hex string allocations with `_formatColonHex`, hoisted `_cnRegex`, and unrolled the 5-byte SAN OID check.
- **`LikeClient`**: Cached `origin` and `offlineQueue` for $O(1)$ lookups, moved pre-network L1/L2 cache checks before header merging and timeout/retry resolution, consolidated `post`/`put`/`patch`/`delete` into `_mutateRequest`, and skipped empty `invalidateTags` / `_requestOrigin` calls.
- **`LikeRequestRegistry`**: Stored `timestampMicros` (`int`) in `_L1CacheEntry` for allocation-free $O(1)$ `isFresh` checks and added an empty-map guard in `resetSessionStale`.
- **`LikeHelpers` & `LikeMapper`**: Added an $O(1)$ single-parameter fast path + `StringBuffer` in `generateRequestKey`, and replaced the closure-allocating `_exceedsThreshold` visitor with a static `_remainingBudget` traversal.

### Fixed
- **`LikeRedaction`**: Fixed `_sanitize` replacing all non-JSON strings with `[PAYLOAD OMITTED]`—non-JSON strings are now sanitized via `LikeRedaction.message()` (stripping `Bearer` and URL query/userinfo tokens) while sensitive keys remain `[REDACTED]`. Precompiled regexes and reused `_keys` in $O(1)$ when `sensitiveKeys` is empty.

### Changed
- **Modularization**: Extracted internal `part` files ([like_client_executor.dart](lib/src/client/like_client_executor.dart), [like_toast_config.dart](lib/src/core/like_toast_config.dart), [like_offline_sync_engine.dart](lib/src/interceptors/like_offline_sync_engine.dart), [like_change_notifier_pagination.dart](lib/src/mixins/like_change_notifier_pagination.dart), and [like_connectivity_probes.dart](lib/src/services/like_connectivity_probes.dart)) without changing any public APIs. Marked legacy `LikeRegistry` `@Deprecated('Use LikeRequestRegistry instead.')`.
- **Docs & Site**: Updated `README.md`, `documents/` (`cursor_pagination.md`, `like_change_notifier.md`, `state_management.md`), and `site/` (`pages.json`, `api_reference.py` `part`-file indexing, and `test_api_reference.py`) to match v2.6.4 APIs.

## [2.6.4] - 2026-12-02

### Added
- **WebSocket Helpers on `LikeChangeNotifier`**: Added `connectSocket`, `sendSocket`, `disconnectSocket`, `isSocketConnected`, and `getSocket`, plus [documents/websocket_chat_guide.md](documents/websocket_chat_guide.md).
- **`LikeScreenController` Interface**: Added `abstract interface class LikeScreenController` exposing only screen-level visibility/connectivity controls (`onlineListenable`, `isOnline`, `isInternetConnected`, `isServerAvailable`, `isCurrentlyVisible`, `notifyVisibility`, `checkConnectivity`, `checkServerReachability`).

### Changed
- **`LikeWebSocketClient`**: Added bounded offline queue (`maxPendingMessages`), `pongTimeout` watchdog, binary frame passthrough, and non-blocking `send()` during connect.
- **`LikeScreenMixin`**:
  - Added automatic `IndexedStack` + `TickerMode` visibility tracking in `didChangeDependencies()`.
  - Replaced `setState` / `rebuildOnConnectivityChange` with `onlineListenable` (`ValueListenable<bool>`).
  - Suppressed initial-mount `onVisibilityChanged(true)` so `initState()` and `onVisibilityChanged()` do not duplicate initial API calls.
- **`LikeChangeNotifier`**: Optimized `keyedResponses`/`keyedPaginatedResponses` to `O(1)` using cached `UnmodifiableMapView` and `toInitState()` to `O(1)` auxiliary space via `Map.updateAll`.

## [2.6.3] - 2026-12-01

### Added
- Added [example/main.dart](example/main.dart) demonstrating `LikeService.init`, `LikeClient`, `LikeChangeNotifier`, and `LikeBuilder`.
- Added dartdoc documentation for `AppCacheManager` and `AppCacheUtils`.

### Fixed
- Resolved remaining static analysis `info` lints in `lib/src/services/like_replay_codec.dart`.
- Expanded unit/widget test coverage across `interceptors`, `mixins`, `services`, and `widgets` (`92.32%` overall LCOV coverage).

## [2.6.2] - 2026-11-29

### Removed
- Removed `LikeEngine`, `LikeNotifierState`, `PaginatedNotifierState`, `LikeNotifierBuilder`, `LikeNotifierSliver`, `LikeResponseBuilder` (`LikeStateResponseBuilder`), and `LikeResponseSliver` (`LikeStateResponseBuilderSliver`) in favor of `LikeChangeNotifier`, `LikeStateMixin`, `LikeBuilder`, and `LikeSliverBuilder` operating directly on immutable `LikeStateResponse<T>` and `LikePaginatedResponse<T>` snapshots.
- Removed `buildWhen` and `selector` from `LikeBuilder` and `LikeSliverBuilder`.

### Security
- **TLS Certificate Pinning (`like_ssl_io.dart`)**:
  - Enforced `SecurityContext(withTrustedRoots: false)` when `sslCertSha256` is configured so OS/CA-trusted certificates can no longer bypass SHA-256 pinning (`BUG-NET-0003`).
  - Added X.509 DER SubjectAlternativeName (`2.5.29.17`) and `CN=` fallback hostname verification so a matching fingerprint never bypasses hostname checks.
  - Added `startValidity` / `endValidity` expiration checks for pinned certificates.
  - Added comma-separated active/backup pin support in `sslCertSha256` for zero-downtime certificate rotation.

### Added
- **`LikeScreenMixin.onRecoveryError(Object error, StackTrace stackTrace)`**: Overridable error-reporting hook invoked when any screen recovery callback throws (`BUG-NET-0006`).

### Fixed
- **`LikeWebSocketClient.connect()` Auth Deadlock (`BUG-NET-0002`)**: Invoked `onConnectedAuth` outside `_lock` so calling `client.send()` from `onConnectedAuth` no longer deadlocks; added post-handshake disposal/pause guard and `try/catch` around `onConnectedAuth`.
- **`LikeScreenMixin._runRecovery` (`BUG-NET-0006`)**: Guarded each recovery callback and `onRecoveryError` independently so exceptions cannot leak unhandled async errors or leave `_isRecovering` stuck `true`.
- **`LikeClient.multipart()` (`BUG-NET-0005`)**: Added `invalidateTags` call on successful multipart mutations, matching `post`/`put`/`patch`/`delete`.
- **`LikeStringExtension.isEmail` (`BUG-NET-0008`)**: Updated TLD regex quantifier from `{2,4}` to `{2,}` to accept valid longer TLDs such as `.digital`.
- **`LikeConfig.sessionStaleTTL` Docs (`BUG-NET-0004`)**: Aligned doc comment to seconds to match `LikeRequestRegistry.isFresh`.

### Changed (Migration Notes)
- **`LikeClient.reset()` (`BUG-NET-0007`)**: Now calls `dispose()` on the previous singleton instance before clearing `_instance`.
- **`LikeStateMixin.loadOrFetch` (`BUG-NET-0009`)**: Now throws a typed `LikeError` instead of a raw `String` when data is null and fetch fails.
- **`DefaultLikeUnpacker.unpack` (`BUG-NET-0010`)**: Now treats integer `2xx` `status` values (e.g. `{'status': 200}`) as `isSuccess: true`.

## [2.6.1] - 2026-11-29

### Added
- **`LikeConfig.allowUnsafeReplay`** (`bool`, default `false`): Allows global opt-in for replaying `POST`/`PUT`/`PATCH`/`DELETE` requests without an `Idempotency-Key` header after `401` token refresh or `429` retry (per-request `extra['allowUnsafeReplay']` can still override).
- **`enableApiHeaderLog`** (`bool`, default `true` in `LikeConfig`, nullable override in `LikeClientConfig`): When `false`, omits `headers` from `STARTED` logs (keeping `query`) and omits `requestHeaders`/`responseHeaders` from `SUCCESS`/`FAILED` logs (keeping `response` and `requestQuery`).
- **SWR `revalidation` propagation**: Added `revalidation` future support to `LikeApiResult`, `LikeStateResponse`, and `LikeClient` SWR responses so `LikeChangeNotifier` automatically updates UI when fresh network data arrives.

### Fixed
- **`LikeChangeNotifier` SWR & `A → B → C` stale races**: Fixed SWR responses staying stuck on cached data and suppressed stale background revalidations from superseded requests.
- **`LikeChangeNotifier` disposal & key isolation**: Added `state.isDisposed` checks in `fetch`/`fetcher` `checkObsolete` and namespaced paginated response tokens (`(#paginated, key)`) to prevent cross-cancellation when `keyedResponses` and `keyedPaginatedResponses` share a key.

## [2.6.0] - 2026-11-28

### Added
- **`LikePaginatedResponse<T>` & `keyedPaginatedResponses`**: Immutable paginated state snapshot (`response`, `loadMoreResponse`, `pagination`, `pageSize`) usable with any state management (Riverpod, BLoC/Cubit, GetX, MobX, or `LikeChangeNotifier` via `getPaginatedResponseByKey`, `setPaginatedResponseByKey`, `fetchPaginatedResponse`, `fetchPaginatedResponseByKey`, `fetchPaginatedCursorResponse`, `fetchPaginatedCursorResponseByKey`).
- **Mechanism-specific Builders & Slivers**: Added `LikeNotifierBuilder<T>`, `LikeNotifierSliver<T>`, `LikeResponseBuilder<T>`, and `LikeResponseSliver<T>` (with backwards-compatible `LikeStateResponseBuilder` / `LikeStateResponseBuilderSliver` typedefs).
- **`LikeInfiniteScroll`**: Stateless `NotificationListener<ScrollNotification>` wrapper for load-more / infinite scrolling with `hasMore`, `threshold`, `scrollDirection` (`Axis.vertical` default), `notification.depth == 0`, and active `ModalRoute` gating.
- **`LikeChangeNotifier` `fetcher` enhancements**: Added optional `key:`-based `CancelToken` management to `fetcher<T>`, plus `fetcherResult<T>` and `paginatedFetcher<T>`.
- **Documentation**: Added `documents/like_screen_mixin.md` and expanded `documents/like_change_notifier.md` with offset-based pagination, `LikePaginatedResponse`, and a complete API reference.

### Changed
- **Full Web / Wasm Platform Compatibility (`pub.dev` `platform:web`)**: Replaced unconditional `universal_io`, `path_provider`, and `file` imports with `if (dart.library.io)` conditional imports (`like_io_stub.dart` / `like_paths_stub.dart`).
- **Widget Optimizations**: Updated `LikeBuilder` / `LikeSliverBuilder` to use `ListenableBuilder` on unfiltered `LikeNotifierState` paths, render direct `LikeStateResponse` snapshots without `ValueNotifier` overhead, decouple `listener` from `buildWhen`/`selector` rebuild skipping, and safely fall back when `LikeState.error` has `error == null`.
- **`LikeScreenMixin` Mutual Exclusion**: Made `onVisibilityChanged(true)` and `onVisibleRestored(true)` mutually exclusive on normal focus vs. connectivity restoration.

## [2.5.0] - 2026-11-26

### Added
- **`LikeChangeNotifier` mixin**: Lightweight `ChangeNotifier` state management with `fetch`, `fetchResult`, `fetchResponse`, `fetchResponseResult`, `fetcher`, `keyedStates`, `paginatedStates`, `keyedResponses`, `getByKey`, `getPaginatedByKey`, `getResponseByKey`, `setResponseByKey`, `fetchResponseByKey`, `fetchResponseResultByKey`, and `toInitState`.
- **`LikeScreenMixin`**: Unified `State` mixin combining route/tab visibility tracking (`likeRouteObserver`, `isCurrentlyVisible`, `notifyVisibility`) and connectivity/origin-reachability callbacks (`onConnectivityChanged`, `onOnline`, `onOffline`, `onOriginTransition`, `onConnectivityRestored`, `onRecover`, `onVisibleRestored`, `rebuildOnConnectivityChange`, `deferRecoveryUntilVisible`), replacing `LikeVisibilityMixin`.
- **Cursor Pagination**: Added `PaginationTool.updateCursor` and `PaginatedNotifierState.loadCursor` / `loadNextCursor` with `docs` in `documents/cursor_pagination.md`.
- **`LikeARS.skip`**: Short-circuits `fetcher` when `skip: true` and a prior success state with non-null data already exists.
- **`LikeConfig.enableRedaction`** (default `true`): Controls diagnostic redaction of headers, queries, and payloads.
- **`LikeBuilder` optimizations**: Replaced `setState` with `ValueNotifier` + `ValueListenableBuilder`, added `buildWhen` and `selector` filters, and eliminated redundant listener churn in `didUpdateWidget`.
- **`LikeCacheImage` `borderRadius` & Web `imageBuilder`**: Added `borderRadius` clipping on both Web and Native, and enabled `imageBuilder` support in the Web `Image` fallback.

### Fixed
- **2.4.1 Audit Patches**: Fixed `LikeService.init(cacheEnabled: false)` Hive skip, ETag 304 retry on cache miss, `LikeCacheInterceptor.pruneCache` safety, `LikeAuthInterceptor` unsafe POST replay guard, `LikeEngine` `exactQueryMatch` isolation, invalidation generation check against stale cache writes, `LikeMapper` `thresholdKB` compute offload check, `LikeDiagnostics` session scope reset, `LikePagedQuery` repeated-cursor stop & stale in-flight suppression, and `cacheAuthenticatedGets: false` gating on scoped `withAuth` GETs.

## [2.4.1] - 2026-11-24

### Changed
- Lowered the verified minimum Flutter SDK from 3.44.1 to 3.44.0.
- Integrated `like_devtool` directly in the production-style example through `Like.devTool`.

## [2.4.0] - 2026-11-01

### Added
- Explicit account/environment scopes for cache identities and offline operations.
- Durable multipart replay, scheduled bounded retries, operation IDs and queue controls.
- Shared query invalidation, cancellation, optimistic layers and cursor pagination.
- Passive slow API-path detection and payload-free request explanation traces.
- LikeToastConfig.slowInternet transition hook and independent slow-toast toggle.
- Conservative diagnostic redaction, synthetic failure scenarios and optional typed OpenAPI generation.
- Separate Provider, Riverpod and BLoC public API shops with browser flow tests and release test APK builds.
- Native/browser compatibility checks, dependency updates and gated OIDC release workflow.

### Fixed
- Origin isolation, cached payload types, registry disposal and stale-session response publication.
- Relative-URL cache indexing, throwing refresh hooks and Riverpod disposal cleanup.
- Browser filesystem guards, IndexedDB cleanup and deterministic WebSocket reconnect tests.

### Migration
- Requires Dart 3.12 / Flutter 3.44.0 or newer, matching the verified dependency floor.
- Explicitly set LikeSessionScope for protected account data. Unscoped protected requests do not cache or queue.
- Legacy ownerless offline operations remain blocked for review; idempotency requires backend support.
- Redaction affects diagnostic copies only. Application data and image caches are not encrypted by this package.
- Public demo checkout is simulated; release APKs are test-signed evaluation builds.

## [2.3.0] - 2026-09-27

### Added
- **Archify Architecture & Interactive Visualizations**: Added interactive compiled Archify diagrams (`like_package_architecture.html`, `like_package_sequence.html`, `like_package_workflow.html`) covering full 4-tier cache architecture, sequence lifecycle, and execution workflow.
- **Origin-Aware Connectivity Diagnostics**: Added structured manual connectivity checks through `LikeConnectivityManager` and `LikeClient`, reporting interface availability, internet reachability, server availability, canonical origin, and timestamps.
- **Terminal Failure Diagnostics**: Added non-blocking connectivity diagnostics after retry exhaustion for socket/timeout failures with single-flight probing and cooldown.

### Changed
- **Breaking — Toast Support Streamlining**: Completely removed automated toast handling (`disableSuccessToast`, `disableErrorToast`, `disableExceptionToast`, `disableCancelledToast`, `messageOverrides`, and `LikeUtils.showToast`) from `updateNotifier` and `LikeWhen` to keep the widget and action layer pure and unopinionated.
- **Breaking — Unencrypted Image Cache**: Simplified `AppCacheManager` to store image bytes directly without runtime encryption/decryption overhead while preserving URL normalization, LRU pruning, and web safety. Isolates legacy cache entries into `_universalImageCache_v2`.

## [2.2.6] - 2026-09-20

### Added
- **Multi-SDK & Multi-Platform Compatibility**: Ensured broad compatibility with Dart SDK `>=3.0.0 <4.0.0` and Flutter `>=3.16.0`.
- **Safe JSON Parsing Extensions & Utilities**: Standardized `JsonParse` static methods (`JsonParse.string`, `JsonParse.integer`, `JsonParse.decimal`, `JsonParse.boolean`, `JsonParse.dateTime`, `JsonParse.map`, `JsonParse.list`) for crash-proof model deserialization.
- **Pagination & Load-More Framework**: Comprehensive support for page-based and cursor-based pagination with `PaginationTool<T>` and `PaginatedNotifierState<T>`.

### Changed
- **Model Layer Standardization**: Standardized `PaginatedPosts`, `ApiPost`, `ApiUser`, and `AuthSession` model factories with robust null-safety defaults.
- **Ignore Rules**: Updated `.gitignore` and `.pubignore` to exclude internal `usage/` and `documents/` directories.

### Fixed
- **UI & Widget Test Suite**: Expanded full test coverage for `LikeBuilder`, `LikeWhen`, `LikeSliverBuilder`, `LikeCacheImage`, and `Like` root configuration widget.

### Fixed
- **Pana Static Analysis**: Added missing `await` on internal request retry inside the `try` block in `LikeAuthInterceptor` (`like_auth_interceptor.dart`).
- **Dependencies**: Removed unused dependencies `dio_smart_retry` and `path`.
- **Dependency Compatibility**: Expanded `cached_network_image` version constraint to `">=3.4.1 <5.0.0"` to support cached_network_image 4.x.
- **Ignore Files**: Updated `.gitignore` and `.pubignore` to exclude `.roomodes`, `example/.agent/`, `coverage/`, and `build/`.

### Improved
- **Example App Architecture & UI**: Refactored `posts_page.dart` into modular stateless widgets (`PostListItem`, `PostErrorView`, `PostPaginationFooter`), extracted auxiliary screens, and updated the theme to modern Material 3 styling.

## [2.2.4] - 2026-06-30

### Fixed

- **Static Analysis**: Enclosed single-line if statements in blocks to fix `curly_braces_in_flow_control_structures` lints.
- **Dependency Constraints**: Tightened dependencies to prevent downgrade analysis failure on pub.dev due to missing `transformTimeout` in older `dio` versions.

## [2.2.3] - 2026-06-29

### Fixed

- **Static Analysis & Platform Support**: Fixed a static analysis compilation failure on pub.dev by ensuring `DioExceptionType.transformTimeout` is exhaustively matched in `LikeErrorHandler`.
- **Analyzer Warnings**: Removed unused imports, added missing `const` constructors in models, and stripped `print()` debug diagnostic blocks from toast tests to achieve a perfect 100% clean analyzer score.
- **Dependency Requirements**: Bumped the minimum `dio` dependency constraint to `5.5.0` to guarantee the availability of the `transformTimeout` enum value.

## [2.2.2] - 2026-06-21

### Added

- **Thread-Safe WebSocket Support (`LikeWebSocketClient`)**:
  - Implemented a modern, platform-agnostic WebSocket client for real-time bi-directional streaming.
  - Designed with sequential state-machine logic using `synchronized` locks to prevent race conditions during parallel connect, disconnect, dispose, and send operations.
  - Automatically routes incoming events into the `LikePipeline` for zero-boilerplate, real-time UI synchronization.
  - Supports authorization token retrieval on connection handshake, heartbeats (ping/pong), auto-reconnect with backing-off strategy, and customized event callbacks.
  - Covered with comprehensive integration tests validating connection lifecycle, token parameters, pipeline broadcasts, and concurrent calls.

### Changed

- **Comprehensive `LikeLogger` Testing & Coverage**:
  - Achieved **100% test coverage** for the `LikeLogger` service.
  - Hardened unit tests covering global error handlers (`FlutterError.onError`, `PlatformDispatcher.instance.onError`), log rotation thresholds, compact vs full API log formatting, and file systems fallback paths.

## [2.2.1] - 2026-06-14

### Fixed

- **Silent Request Cancellation — Continuous UI State**: `LikeAutoReconnectMixin.fetcher` no longer surfaces a cancellation as a state regression. When a request is cancelled by a newer `fetch` call (via `newCT`):
  - If prior success data exists, the state is immediately restored to `success(data)` so the UI remains continuous and the user sees no disruption.
  - If no prior data exists (initial load), the state is explicitly set to `loading()` so the spinner persists until the new in-flight request resolves.
  - In both cases the cancelled state is fully absorbed — the new in-flight request owns the final state update.

- **Deduplication Block — Cancel Exception Swallowing New Request**: `LikeClient._execute` deduplication now correctly handles cancelled in-flight entries:
  - Added a pre-check: if the stored in-flight `CancelToken` is already cancelled, deduplication is skipped entirely and the caller proceeds to make a fresh independent network request.
  - Added a cancel-aware catch: if the shared in-flight future resolves with a cancellation while a waiter is awaiting it, the waiter falls through to step 4 (Start Network Request) instead of returning an error — fixing the root cause of "new request missing" after a `newCT` rotation.

- **`ARS` Default — `staleWhileRevalidate` Opt-In**: Changed the default value of `staleWhileRevalidate` from `true` to `false` in both the `LikeARS` constructor and `LikeARS.fromJson`. SWR is now opt-in, consistent with `LikeClient.get()` defaults, preventing unintended stale cache renders on endpoints that require real-time accuracy.

## [2.1.2] - 2026-06-04

### Changed

- **Dynamic Request Header & Timeout Configuration**:
  1. Refactored `Content-Type` header injection to be dynamic: automatically appends `Content-Type` if a request has a body (`data != null`) and no override is present, and cleans it up from the request headers if no body exists.
  1. Configured default `sendTimeout` in `LikeClientFactory` to fallback to `null` under Flutter Web (`kIsWeb`) to prevent web-specific adapter execution issues.

## [2.1.1] - 2026-06-04

### Fixed

- **Options connectTimeout Deprecation and Lower-bound Resolution**:
  - Resolved a compatibility compilation error that occurred during package downgrades due to `connectTimeout` not being defined as a parameter in `Options.copyWith`.
  - Re-routed the request-specific connection timeout via the request `extra` option and dynamically applied it inside `LikeConnectivityInterceptor.onRequest`.

## [2.1.0] - 2026-06-04

### Added

- **Full Flutter Web Platform Support**:
  - Achieved complete platform-agnostic architecture by isolating native `dart:io` compiler imports.
  - Introduced conditional exports (`like_ssl_io.dart` / `like_ssl_stub.dart`) to support certificate pinning/verification safely on native platforms while cleanly stubbing it out on Web.
  - Implemented runtime platform guards (`kIsWeb`) to safely bypass filesystem mutations and avoid multipart file extraction errors in browser environments.
  - Integrated `NonStoringObjectProvider` fallback for the caching layer on Web to bypass native SQLite / filesystem dependencies.
  - Added dynamic `sendTimeout` handling to suppress Dio web adapter errors when dispatching requests without a body.
- **Robust Multi-Category Error Mapping**:
  - Expanded `LikeApiErrorType` enum to include `methodNotAllowed`, `conflict`, `gone`, and `payloadTooLarge` for granular client handling.
  - Configured `LikeErrorHandler.parseResponse` to systematically decode dozens of HTTP status codes (3xx redirections, 4xx client issues, 5xx server issues).
  - Extended `LikeErrorHandler.handle` to intercept low-level Dart network and runtime failures, converting `SocketException`, `TimeoutException`, `HttpException`, `TypeError` (decoding mismatches), and `AssertionError` to unified, user-friendly `LikeError` formats.
- **Thorough Platform Test Harness**:
  - Added rigorous unit tests in `test/client/like_error_handler_test.dart` to verify mapping accuracy, connectivity states, and custom exception handling.

## [2.0.0] - 2026-05-31

### Added

- **Stable Major Milestone Release**: Officially declared the stable, fully-hardened production release of the **Link Intelligent Kernel Engine (LIKE)**.
- **Unified Engine Capabilities**:
  - **Zero-Config Pipeline Synchronization**: Streamlined event-driven state sync updates across viewmodels without boilerplate.
  - **Deduplicated Toast Notification Manager**: Fully contextless, queue-safe toast alerts to protect the UI.
  - **Advanced Offline Resilience**: Automatic request queuing, smart exponential retries (via `dio_smart_retry`), and circuit-breaker failure guards.
  - **Highly Reactive UI Builders**: Integrated `LikeBuilder`, `LikeSliverBuilder`, `LikeWhen`, `LikeSelector`, and `LikeSelectorSliver` for flawless frame-efficient state updates.
  - **Secure Cryptographic Caching**: Multi-tiered cache structure (L1/L2) with automatic AES-CBC 256-bit encryption.
  - **Perfect Code Health**: Zero static analysis warnings, 100% lint compliance, and 100% test coverage with all 87 test assertions passing cleanly.

## [1.2.7] - 2026-05-31

### Added

- **Unified SSL Support in Deserialization**: Added `verifySSL` configuration handling to `LikeARS.fromJson` to guarantee complete serialization/deserialization parity.

### Fixed

- **Toast Notification Duplicate Elimination**: Implemented strict, stateful deduplication inside `DefaultLikeToastDelegate` to prevent duplicate or overlapping toast prompts during concurrent operations (e.g. logouts).
- **Static Lint Warning Purge**: Restructured and backtick-escaped all generic widget and class doc comment headers (such as `LikeBuilder<T>`, `LikeSliverBuilder<T>`, `LikeWhen<T>`) to fully resolve `unintended_html_in_doc_comment` static analysis hints.
- **Unused Import Removal**: Cleaned up the `like_error_handler.dart` package structure by pruning redundant imports.
- **Improved Barrel Exports Naming**: Fixed duplicate export comment labels in the main barrel file `like.dart` for cleaner modularization.

## [1.2.6] - 2026-05-30

### Added

- **`LikeWhen<T>` Pattern-Matching Widget**: Implemented the promised declarative pattern-matching widget for inline `build()` rendering of `LikeStateResponse<T>` states (idle, loading, success, error, exception), fully verified with a comprehensive widget test suite.
- **Enterprise-Grade Network Circuit Breaker**: Introduced consecutive failure detection (`maxConsecutiveFailures = 3`) in `LikeSyncManager` to protect backend servers and client devices during outages. Automatically trips and transitions to offline-mode when thresholds are breached.

### Fixed

- **One-Fetch-Behind State Lag**: Moved provider notification logic out of the asynchronous `finally` blocks in `LikeAutoReconnectMixin` to fire immediately after individual state transitions. Fixed stale data rendering on sequential cached/SWR requests.
- **Systematic Widget Layer Loophole Mitigation**: Resolved 13 critical reactivity and safety issues:
  - Enabled active listener subscriptions in `LikeMultiBuilder` and `LikeMultiSliverBuilder` for full dynamic reactivity.
  - Implemented custom `operator ==` and `hashCode` in `LikeStateResponse` to eliminate recursive notification loops.
  - Upgraded generic cast assertions with detailed debug-mode diagnostics.
  - Integrated standard sliver progress indicators when custom builders are omitted.
  - Added dual-stage `context.mounted` verification (pre- and post-await) to prevent race conditions during widget disposal.
  - Corrected raw package exports in `like.dart` to expose `widgets/like.dart` properly.
- **Null-Payload & Envelope Verification**: Upgraded `DefaultLikeUnpacker` to use explicit key presence checks (`containsKey('data')`) rather than null-coalescing fallbacks. Safely preserves explicitly null payloads and implements priority-based success/failure boolean parsing.
- **Selector Debug Assertions**: Relaxed strict debug-time assertions in `LikeBuilder` and `LikeSliverBuilder` to permit direct `LikeStateResponse` value observation without throwing runtime assertion failures.
- **SWR Refresh Rebuilding**: Enhanced multi-builder sticky data state validation to aggregate `success`, `refreshing`, and `staleWhileRevalidate` states, eliminating loading flashes during background cache updates.
- **Recursive Queue Protection**: Wrapped dynamic queue process triggers in a micro-task throttle (`Future.delayed`) to shield the Flutter call-stack from recursive overflows during prolonged server outages.

## [1.2.5] - 2026-05-24

### Added

- **`LikeSuggestions` Diagnostic Engine**: Introduced a dedicated development-mode developer suggestions engine (`like_suggestions.dart`) that scans request profiles, identifies bad patterns (e.g. janky payloads parsed on UI thread, missing cache keys, redundant rebuilds), and outputs beautiful console advice.
- **Pruning Floor Safeguards**: Added silent cache capacity audits and automatic safety limits to `AppCacheManager` to prevent storage leaks.

### Fixed

- **Toastification Reliability / Release Build Support**: Overhauled `LikeRootWrapper` and `LikeToastManager` to fully resolve instances where toast alerts failed to display in release builds. Secured context lookup routines in `ToastificationWrapper` and mitigated context-loss crashes.
- **Resync Strategy Tuning**: Refined `LikeAutoReconnectMixin` and `LikeClient` query-overlap parsing logic to avoid redundant resync cascades on network recovery.

### Removed

- **Legacy Documentation Bloat**: Pruned unmaintained local wiki markdown files (`api_flow_implementation.md`, `toast_manupulation.md`, `auth_token_manupulation.md`, etc.) from the package root, pointing developers instead to the unified `like_docs` wiki repository to maintain a lightweight package profile (< 1MB).

## [1.2.4] - 2026-05-23

### Changed

- **Synchronized Release**: Bumped version to `1.2.4` to maintain version alignment with `like_devtool`.

## [1.2.2] - 2026-05-22

### Documentation

- **README Restructured — Clean Architecture Flow**: Replaced the "4-Tier" naming with an explicit, named layer breakdown: Reactive UI → Provider → Repository → Service → Cache layers. The architecture diagram now reflects a clean, reader-friendly ASCII flow with clearly labelled cache lanes (L1 RAM · L2 Hive · SWR · ETag/304).
- **Cache Layer Naming Clarified**: Renamed `L3 (SWR)` to **SWR** to avoid implying a third physical store. The four cache strategies are now documented as distinct columns: L1 (in-memory), L2 (Hive disk), SWR (stale-while-revalidate background revalidation), and ETag/304 (HTTP conditional requests).
- **Repository Layer Section Added**: Explicit section showing thin repository call-sites that forward to the service layer and own query-building logic — previously implied but never documented.
- **`LikeWhen<T>` Expanded**: Clarified the widget is intended for inline `build()` use when a `LikeStateResponse<T>` snapshot is already in scope, not as a live listener.
- **`updateNotifier` Fully Documented**: Added complete parameter reference — all five toast-control flags (`disableLoadingToast`, `disableSuccessToast`, `disableErrorToast`, `disableExceptionToast`, `disableCancelledToast`), `enableHaptics`, `messageOverrides`, and all lifecycle callbacks (`onInit`, `onSuccess`, `onError`, `onException`). Includes a state-by-state behaviour table (toast type + haptic weight + callback fired).
- **`likeWhenNotifier` Documented**: Added dedicated section for the raw, side-effect-free state handler — no automatic toasts or haptics. Includes real-world usage patterns (overlay hiding, custom bottom sheets, analytics) and a side-by-side comparison table against `updateNotifier`.
- **Connect & Contribute Section Improved**: Reformatted as a table with pub.dev, Docs/Wiki, Issues tracker, GitHub, LinkedIn, Instagram, and email — all in one scannable block.

## [1.2.1] - 2026-05-22

### Fixed

- **`LikeBuilder` / `LikeSliverBuilder` Sticky Data Leak**: When the state transitioned to `LikeState.loading` (primary loading), both builders checked `_lastSuccessfulData != null` and — if true — bypassed `onLoading` entirely, rendering stale data instead. `_lastSuccessfulData` is now reset to `null` on `LikeState.loading` transitions, and `onLoading` is always rendered when the state is `loading`, regardless of prior data.
- **Incorrect Initial-State Transition in `LikeAutoReconnectMixin.fetcher`**: The orchestration method did not differentiate between a background refresh (`ars.refresh == true`) and a clean/initial load. It now reads the active `LikeNotifierState` via a Zone-bound lookup: if `ars.refresh == true` and current data exists, the state transitions immediately to `LikeStateResponse.refreshing(currentData)`; otherwise it transitions cleanly to `LikeStateResponse.loading()` before the request fires.
- **Inaccurate SWR Cache State Mapping in `LikeApiResult.toStateResponse`**: When `isFromStaleWhileRevalidate == true`, the converter was returning a generic `LikeState.success` response with only a boolean flag, preventing downstream listeners from detecting the `LikeState.staleWhileRevalidate` state. It now returns `LikeStateResponse.staleWhileRevalidate(data, message: 'Serving from cache...')` explicitly.
- **`LikeNotifierState` Reactivity / `.clear()` Not Updating UI**: `LikeNotifierState` now extends `ChangeNotifier` and uses a backing-field getter/setter that calls `notifyListeners()` on every mutation. `LikeBuilder` and `LikeSliverBuilder` subscribe to the observed object as a `Listenable` (if applicable), rebuild on every notification, and cancel the subscription in `dispose()`. Calling `.clear()` now instantly drives the UI to `onIdle`/`onLoading` without requiring an external `notifyListeners()` call.

## [1.2.0] - 2026-05-20

### Added

- **Zero-Config Pipeline Synchronization**: Introduced a `mapper` field on `LikeNotifierState<T>`. When defined, `fetch()` automatically registers the state as a live pipeline listener — any response for the same endpoint+query broadcast on the `LikePipeline` updates the state instantly across all screens, with no extra parameters at the call site.
- **`LikePipelineMixin.bindPipeline`**: New zero-argument declarative method. Reads the `mapper` from the `LikeNotifierState` and registers the binding automatically. No endpoint string or mapper lambda needed at bind time.
- **`LikeAutoReconnectMixin` Pipeline Integration**: `fetch()` now auto-wires a pipeline binding if `state.mapper` is set. Background `autoResync` refresh cycles preserve the binding without re-declaring it.
- **Automatic Path & Query Verification**: Pipeline matching extracts `endpointPath` and `activeQuery` directly from the live HTTP request via `Zone`-based injection in `LikeClient`. Both path (with prefix-matching) and query parameters are verified automatically before dispatching a pipeline update.
- **In-Flight Race Guard**: Pipeline `processAndAssign` is suppressed while a state is actively loading or refreshing (`isLoading || isRefreshing`), preventing concurrent writers from corrupting the state.

### Changed

- **Wide SDK Support**: Lowered minimum Dart SDK constraint to `>=3.0.0 <4.0.0` and Flutter SDK to `>=3.16.0` to support older, existing, and modern projects.
- **Dependency Flexibility**: Widened dependency constraints (such as `dio`, `hive`, `connectivity_plus`, `toastification`, etc.) to use flexible ranges instead of high/pinned versions. This prevents dependency resolution conflicts in client projects.
- **`LikeUiConfig` Extraction Reverted**: `minSplashDuration` and `authRedirectDelay` were removed entirely from `LikeConfig` and `LikeConstants`. A network package has no business knowing what a splash screen is.
- **`LikePipelineMixin` Refactored**: Internal listener management unified into a single `_startPipelineListener()` method. `registerPipelineListener` and `unregisterPipelineListener` no longer restart the stream subscription unnecessarily. When all registrations are removed, the subscription is cancelled and nulled instead of being restarted empty.
- **`AppCacheSecurity` — Complete Encryption Redesign**: Replaced the hardcoded 32-character AES key (`LikeSecureEncryptionCacheKey1234`) and static IV (`LikeSecureIV1234`) with a proper async lifecycle. A fresh cryptographically random 16-byte IV is generated per file and prepended to the ciphertext (`[16-byte IV][AES-CBC ciphertext]`). `AppCacheSecurity.init()` reads `LikeConfig.encryptionKey` (SHA-256 derived to 32 bytes) or generates a per-device key persisted in `SharedPreferences` under `like_cache_encryption_key_v2`. Added `AppCacheSecurity.reset()` (`@visibleForTesting`).
- **`LikeService.init()` — Encryption First**: `AppCacheSecurity.init()` is now called as step `1a`, before Hive storage initialization, guaranteeing the encrypter is ready before any file cache access occurs.
- **`AppCacheManager.getFileStream` Override**: Stream transform now (a) skips files already in the `decrypted/` subdirectory, (b) calls `_updateAccessTime` on every cache hit to reset the stale-period clock, and (c) auto-deletes corrupted or legacy-format files on decryption failure so they are re-downloaded correctly.
- **`AppCacheManager.clearAll` — Structured Error Logging**: Replaced all silent `catch (_) {}` blocks with categorized `LikeLogger` calls (`error`/`warning`, category `'cache_manager'`).
- **`LikeAutoReconnectMixin` — Embedded Pipeline Listener**: `_pipelineSubscription` and `_pipelineBindings` are now managed directly inside `LikeAutoReconnectMixin`, removing the need for a separate `LikePipelineMixin` on providers that already use this mixin.
- **`LikeAutoReconnectMixin.checkQueryOverlap` — `exact` Parameter**: Now accepts `bool exact = false`. When `true`, query maps must be identical in length and value; `false` (default) uses subset/overlap matching.
- **`LikeLogger` — Null-Safe Map Entry Syntax**: Replaced deprecated null-conditional spread (`?key`) with Dart collection-if syntax (`if (key != null) 'key': key`) in `logHttp`, `logRequest`, and `LikeService._writeToDiskCache`.
- **`LikePipeline` — Internal Only**: Removed from the public `like.dart` barrel export; it is an internal broadcast bus.

### Fixed

- **Duplicate Pipeline Bindings**: `_LikePipelineStateBinding` now implements `==` and `hashCode` via an `identity` key. Repeated calls to `bindPipeline` for the same state object replace the prior binding rather than accumulating duplicates that would fire N times per event.
- **`autoResync` Lost Pipeline Binding**: The `refreshAction` closure stored inside `fetch()` previously called `fetch` without forwarding pipeline configuration, causing the binding to be dropped on background resync. The closure now re-registers the binding correctly.
- **Removed `workmanager` Dependency**: Fully removed the `workmanager` package and `LikeBackgroundSyncService`. The package is now platform-agnostic and runs on Flutter Web, Windows, macOS, and Linux. Offline sync is driven by `LikeConnectivityManager` reacting to foreground connectivity changes.
- **Cryptographic Hardening**: Replaced the hardcoded AES key and static IV in `AppCacheSecurity` with a per-device derived key (SHA-256) and a random IV per-file write. Cached data is now genuinely encrypted.
- **Registry Singleton Removed**: `LikeRequestRegistry` no longer uses a global singleton. Each `LikeClient` instance manages its own registry, preventing state corruption when using multiple clients or running parallel tests.
- **Auth-Aware Offline Replay**: `LikeOfflineSyncInterceptor` now fetches a fresh auth token before replaying queued mutations, fixing 401 errors for long-lived offline sessions.
- **SWR Background Future Bug**: `LikeClient._execute` was not awaiting the SWR background future, silently swallowing errors. This has been corrected.

## [1.1.3] - 2026-05-19

### Added

- **Repository Optimization**: Updated and pointed the package source repository metadata to the dedicated documentation/repository (`https://github.com/AjayJasperJ/like_docs`).
- **Modern SDK Support**: Upgraded the package constraints to target the latest stable Dart SDK (`^3.12.0`) and Flutter SDK (`>=3.44.0`) following system environment upgrades.

## [1.1.2] - 2026-05-18

### Added

- **Multi-Screen UI Demonstration App**: Added a full, robust multi-screen example application within `example/` demonstrating the comprehensive integration of all core package widgets and builders (including `LikeBuilder`, `LikeWhen`, `LikeSelector`, `LikeSelectorSliver`, `LikeMultiBuilder`, `LikeMultiSliverBuilder`, `LikeCacheImage`, `updateNotifier`, and `LikeToast`).
- **Reactive State Selectors**: Supported granular UI rebuilds via `LikeSelector` and `LikeSelectorSliver` to observe and rebuild on precise state slices.
- **Combined State Observers**: Introduced `LikeMultiBuilder` and `LikeMultiSliverBuilder` to elegantly bundle and process multiple concurrent state notifier updates.
- **Background Isolate Parsing**: Standardized `mapAsync` background parsing in repository layers to offload heavy JSON serialization cleanly.

## [1.1.1] - 2026-05-17

### Added

- **Metadata Tuning**: Updated the package description and topics in `pubspec.yaml` to highlight core Dio, Hive, and AES encryption integrations for enhanced discoverability on pub.dev.
- **Engine Optimization**: Consolidated brand-agnostic key transformations and optimized test configurations.

## [1.1.0] - 2026-05-17

### Added

- **Network Mocking Engine**: Integrated persistent Hive-backed mocking (`MockController`) and Dio request interception (`LikeMockInterceptor`) for offline, testing, and staging environment simulation.
- **Secure Image Caching**: Added transparent AES-CBC 256-bit disk encryption (`AppCacheManager`, `EncryptedHttpFileService`) with dynamic stream-based decryption for sensitive assets.
- **Auto LRU Image Pruning**: Implemented automatic Least Recently Used (LRU) pruning targeting size limits (`maxImageCacheMB` and `minImageCacheMB`).
- **`LikeCacheImage` Widget**: Added a robust network image caching widget that removes ephemeral tracking query parameters automatically to maximize cache hits.
- **DevTool Integration**: Added support for debug staging overlays via the new optional `devTool` callback in the root `Like` wrapper.
- **Unified Protocols & Technical Deep Dive**: Fully documented the engine's optimized Dio wrapper foundation, REST/GraphQL protocol support, offline mutation queues, background Isolate parsing, and rate limiting (HTTP 429) controls.

### Fixed

- **Code Hardening & Security Audit**: Audited the entire codebase to purge external branding and variables. Updated deprecated method channel testing APIs and resolved static analysis lints for 100% health.

## [1.0.7] - 2026-05-11

### Added

- **Documentation**: Major update to README with corrected initialization via the `Like` root wrapper widget.
- **4-Tier Roadmap**: Explicitly documented Tiers 1-4 (Service, Repository, Provider, UI) with production-grade examples.
- **Manual Initialization**: Added `addPostFrameCallback` pattern for deferred engine setup.
- **Contribution**: Integrated social links (GitHub, LinkedIn, Instagram) and email for community engagement.
- **Visuals**: Standardized package banners across all documentation using raw GitHub URLs.

## [1.0.6] - 2026-05-11

### Added

- **Background Parsing**: Added isolate-based JSON transformation for background processing.
- **LikeBuilder Updates**:
  - Added support for onLoading, onError, and onSuccess callbacks.
  - Added support for pagination loading states.
  - Created `LikeWhen` widget for pattern matching UI.
- **Reactive UI Components**: Added `LikeToast` for contextless notifications and `LikeNetworkImage` for caching.
- **Connectivity**: Integrated `ConnectivityPlus` for network status monitoring.
- **Haptics**: Added haptic feedback support.
- **Async Utilities**: Added `mapAsync` and `mapSuccessAsync` extensions.

### Fixed

- **Memory Safety**: Added critical documentation on `dispose` patterns to prevent background sync leaks in multi-screen applications.
- **Metadata**: Resolved `pubspec.yaml` topic limit issues for better discoverability.

## [1.0.5] - 2026-05-10

### Added

- **Architecture Roadmap**: Added comprehensive documentation for Clean Architecture integration covering Service, Repository, Provider, and UI layers.
- **Background Parsing**: Standardized `mapAsync` and `mapSuccessAsync` extensions for isolate-based JSON transformation to maintain 120 FPS.
- **Provider Hardening**: Enhanced `LikeAutoReconnectMixin` documentation with "Gold Standard" implementation patterns.
- **Resync Engine**: Formally documented cross-notifier synchronization (`syncWith`) and automated reconnection recovery (`onReconnect`).

### Fixed

- **Memory Safety**: Added critical documentation on `dispose` patterns to prevent background sync leaks in multi-screen applications.
- **Metadata**: Resolved `pubspec.yaml` topic limit issues for better discoverability.

## [1.0.4] - 2026-05-10

### Added

- **Multi-platform Support**: Integrated `universal_io` to enable Web support while maintaining mobile/desktop parity.
- **Dependency Hardening**: Synchronized all core packages to their latest resolvable versions for optimal security and performance.

### Fixed

- **Static Analysis**: Resolved all linter hints (info) across the codebase.
- **Documentation**: Finalized banner rendering paths.

## [1.0.3] - 2026-05-10

### Fixed

- **Documentation**: Finalized correct banner URL path for pub.dev.

## [1.0.2] - 2026-05-10

### Fixed

- **Pub.dev Asset Loading**: Switched to raw GitHub URLs for the banner to ensure correct rendering on pub.dev.
- **Package Size Optimization**: Added `.pubignore` to exclude the `build/` folder and other artifacts, significantly reducing the package size (from 16MB down to <1MB).

## [1.0.1] - 2026-05-10

### Added

- **Visual Identity**: Added a high-fidelity package banner to the README for a more professional presentation on pub.dev.

### Fixed

- **Code Hardening**: Fixed multiple `use_build_context_synchronously` lint issues in `LikeWhen` to ensure UI stability during async gaps.
- **Style Consistency**: Corrected string quoting and applied `dart format` across the entire package (63 files) for 100% lint compliance.

## [1.0.0] - 2026-05-10

### Initial Release

- **Link Intelligent Kernel Engine (LIKE)**: A high-performance, 4-tier caching networking package for Flutter.
- **3-Tier Caching Architecture**:
  - L1: RAM Cache for instantaneous session-level retrieval.
  - L2: Persistent Disk Cache (Hive) for cross-session persistence.
  - L3: Stale-While-Revalidate (SWR) logic for background data freshness.
- **Resilience Engine**:
  - Automated request deduplication.
  - Request suppression and cancellation logic.
  - Built-in smart retry mechanism.
- **Offline-First Synchronization**:
  - Background mutation queueing (POST/PUT/DELETE).
  - Automatic synchronization when connectivity is restored.
- **Notification Engine**:
  - Contextless high-fidelity toast notification system.
  - Custom animations (Slide, Fade, Scale, Bounce).
  - Swipe-to-dismiss and interactive action support.
- **Performance Optimizations**:
  - Automatic offloading of heavy JSON parsing to background isolates.
  - Efficient binary serialization for L2 disk storage.
- **Reactive UI Components**:
  - `LikeBuilder`: Declarative state handling for Loading, Success, SWR, and Error.
  - `LikeWhen`: Streamlined pattern matching for network results.
  - `updateNotifier`: Integrated side-effect handler with haptics and toast support.
- **Security & Configuration**:
  - Support for SSL Pinning (SHA256).
  - Sensitive header masking in logs.
  - Comprehensive `LikeConfig` with over 80+ customization options.
