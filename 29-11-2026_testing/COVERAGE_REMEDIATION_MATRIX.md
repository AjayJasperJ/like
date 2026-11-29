# COVERAGE REMEDIATION MATRIX (`EXEC-NET-0002` Baseline)

**Baseline:** `EXEC-NET-0002` — `3,583 / 5,914` lines (**`60.59%`**), `2,331` uncovered lines, `12` `NOT RUN` cases.

## 1. Classification of Uncovered Areas & `NOT RUN` Cases

| Target Module / Test Case | Baseline Coverage | Gap Classification | Remediation Plan |
|---|---|---|---|
| `TC-NET-0047` (`like_ssl_io.dart`) | `14.29%` (`3/21`) | Unexecuted test case (needs TLS server) | Generate ephemeral self-signed PEM via `openssl` in temp dir; bind `HttpServer.bindSecure` on `127.0.0.1:0` and test matching vs. mismatched `sslCertSha256` + Zone overrides. |
| `TC-NET-0052` (`like_websocket_client.dart`) | `72.86%` (`102/140`) | Unexecuted test case + Known Defect (`BUG-NET-0002`) | Test `onConnectedAuth` non-deadlocking path + deterministic `timeout` check demonstrating `BUG-NET-0002` when `send()` is called inside `onConnectedAuth`. |
| `TC-NET-0053` (`like_websocket_client.dart` Web) | N/A | Platform limitation (Chrome / non-IO) | Document Chrome/non-IO stub coverage via `like_io_stub.dart`; keep VM `UnsupportedError` check. |
| `TC-NET-0076` (`like_connectivity_interceptor.dart`) | `66.67%` (`32/48`) | Unexecuted test case | Test `onError` triggering `checkAfterApiFailure` on real `connectionError` and skipping `like.synthetic` / retryable errors. |
| `TC-NET-0079` (`like_logger_interceptor.dart`) | `0.00%` (`0/73`) | Unexecuted test case | Test `onRequest`, `onResponse` (SWR/Cache/Fallback/Success), `onError`, `FormData` fields, and `disableLogger: true`. |
| `TC-NET-0084`, `0085` (`like_offline_sync_interceptor.dart`) | `72.31%` (`222/307`) | Unexecuted test cases | Test concurrent `syncQueue(origin)` drain coalescing (`0084`) and `retryTask`/`cancelTask` `StateError` on session mismatch (`0085`). |
| `TC-NET-0093` (`like_screen_mixin.dart`) | `70.29%` (`98/138`) | Unexecuted test case | Test `onRecover` throwing inside `_runRecovery` and resetting `_isRecovering`. |
| `TC-NET-0112` (`app_cache_manager.dart`) | `46.60%` (`48/103`) | Unexecuted test case | Seed temp cache dir with staggered `lastModified` files and verify `pruneCacheIfExceedsSize` + `clearAll`. |
| `TC-NET-0116` (`like_base_api_service.dart`) | `0.00%` (`0/14`) | Unexecuted test case (in root `/test`) | Add unit test subclassing `LikeBaseApiService` verifying all 6 HTTP methods delegate to `LikeHttpClient`. |
| `TC-NET-0122` (`like_logger.dart`) | `35.20%` (`44/125`) | Unexecuted test case + Static init flag | Add isolated test file `like_logger_rotation_test.dart` pre-seeding >5 MB log file and verifying truncation on write + `clearLogs`. |
| `TC-NET-0125` (`like_offline_sync_manager.dart`) | `48.28%` (`14/29`) | Unexecuted test case | Test `LikeOfflineSyncManager.init()` reacting to `originRestorations` transition. |
| `like_state_mixin.dart` | `6.10%` (`15/246`) | Missing tests | Test `fetch`, `syncWith`, `syncWithState`, `onAutoRefresh`, `onReconnect`, pipeline binding, `checkQueryOverlap`, `dispose`. |
| `like_engine.dart` | `43.73%` (`157/359`) | Missing tests | Test `fetchResult`, `syncWith`, `syncWithState`, `initAutoReconnect`, `triggerFocusRefetch`, pipeline bindings, `checkQueryOverlap`. |
| `like_change_notifier.dart` | `28.46%` (`76/267`) | Missing tests | Test `getPaginatedByKey`, `getResponseByKey`/`setResponseByKey`, `fetch`, `fetchResponse*`, `fetchPaginated*`, `fetchPaginatedCursor*`, `toInitState`. |
| `like_notifier_state.dart` | `29.67%` (`62/209`) | Missing tests | Test `PaginatedNotifierState` `load`, `loadNext`, `loadCursor`, `loadNextCursor`, `fetchInitial`, `fetchNextPage`, `overwritePageData`, `cancel`. |
| `like_paginated_response.dart` | `34.84%` (`54/155`) | Missing tests | Test `applyCursorPayload`, `applyError`, `applyException`, `copyWith`, `toInitState`, `loadMoreResponse`, getters. |
| `like_sliver_builder.dart` & `like_builder.dart` | `39.26%` / `61.11%` | Missing tests | Test `LikeNotifierSliver`, `LikeResponseSliver`, `buildWhen`, `selector`, `listener`, `onIdle`, `onError`, `onException`. |
| `like_connectivity_manager.dart` | `77.17%` (`169/219`) | Missing network/socket tests | Test real loopback `HttpServer` `HEAD` probe, non-HTTP `Socket.connect`, closed port failure, `forceCheck`. |
| `like_cache_image.dart` | `5.08%` (`3/59`) | Missing widget tests | Test `LikeCacheImage` with `memCacheWidth`/`borderRadius`/`imageBuilder`/`color` and `kIsWeb` / error builder paths. |
| `date_time_extensions.dart`, `like_pagination.dart`, `like_when.dart`, `like_io_stub.dart` | `19%`–`42%` | Missing secondary branch tests | Test remaining calendar getters, `PaginationTool` progress/remaining getters, `likeWhenNotifier`, and `like_io_stub` `File`/`Directory`/`HttpClient` stubs. |
| `like_registry.dart` (`66.67%`), `like_client_internal_helpers` | `66.67%` | Legacy/Dead code (`MOD-NET-0016`, `0014`) | Do not force artificial coverage on deprecated/unused paths beyond existing `TC-NET-0024`, `0027`. |
| `like_paths_io.dart`, `like_ssl_stub.dart`, `like_paths_stub.dart` | `100%` | Covered | Already 100% covered. |
