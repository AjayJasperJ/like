# DEFECT REGISTER (`like` v2.6.1)

**Package:** `like` v2.6.1 (`69b5f77` + Phase 4 defect fixes, `main`)  
**Updated:** `2026-11-29` (`EXEC-NET-0011`)

## 1. Summary Table

| Defect ID | Severity / Priority | Module / File | Summary | Reproducing / Regression Test | Status |
|---|---|---|---|---|---|
| `BUG-NET-0001` | High / P0 | Root `test/` | Root `/test` directory was missing in v2.6.1 baseline. | All root `test/**/*_test.dart` | **FIXED** (`151` root tests implemented) |
| `BUG-NET-0002` | **High / P0** | [like_websocket_client.dart](file:///home/ja5p3r/Projects/packages/like/lib/src/client/like_websocket_client.dart#L131-L197) | `onConnectedAuth` ran inside non-reentrant `_lock.synchronized`; calling `client.send()` deadlocked. | `TC-NET-0052` | **FIXED** (`EXEC-NET-0011` PASS) |
| `BUG-NET-0003` | **High / P0** | [like_ssl_io.dart](file:///home/ja5p3r/Projects/packages/like/lib/src/client/like_ssl_io.dart#L12-L59) | `setupSSL` relied solely on `badCertificateCallback` with default OS trust store, allowing CA-trusted certs to bypass `sslCertSha256` pinning. | `TC-NET-0047` | **FIXED** (`EXEC-NET-0011` PASS) |
| `BUG-NET-0006` | **Medium / P1** | [like_screen_mixin.dart](file:///home/ja5p3r/Projects/packages/like/lib/src/mixins/like_screen_mixin.dart#L112-L115) & [L233-L253](file:///home/ja5p3r/Projects/packages/like/lib/src/mixins/like_screen_mixin.dart#L233-L253) | `_runRecovery` used `unawaited(Future.wait(...).whenComplete(...))` without error handling, leaking unhandled async exceptions when `onRecover` threw. | `TC-NET-0093` | **FIXED** (`EXEC-NET-0011` PASS) |
| `BUG-NET-0004` | Medium / P1 | [like_config.dart](file:///home/ja5p3r/Projects/packages/like/lib/src/core/like_config.dart#L366-L367) | `sessionStaleTTL` doc comment aligned to seconds matching `LikeRequestRegistry.isFresh`; `TC-NET-0009` verifies 1s TTL expiry. | `TC-NET-0009` | **FIXED** (`v2.7.0` `EXEC-NET-0001` PASS) |
| `BUG-NET-0005` | Medium / P1 | [like_client.dart](file:///home/ja5p3r/Projects/packages/like/lib/src/client/like_client.dart#L1228-L1234) | `LikeClient.multipart()` now calls `invalidateTags` on success, matching `post`/`put`/`patch`/`delete`. | `TC-NET-0035` | **FIXED** (`EXEC-NET-0015` PASS) |
| `BUG-NET-0007` | Medium / P2 | [like_client.dart](file:///home/ja5p3r/Projects/packages/like/lib/src/client/like_client.dart#L47-L51) | `LikeClient.reset()` now disposes the previous singleton before clearing `_instance`. | `TC-NET-0039` | **FIXED** (`EXEC-NET-0015` PASS) |
| `BUG-NET-0008` | Low / P2 | [string_extensions.dart](file:///home/ja5p3r/Projects/packages/like/lib/src/extensions/string_extensions.dart#L30-L34) | `LikeStringExtension.isEmail` updated to `{2,}` TLD regex, accepting `.digital` and modern TLDs. | `TC-NET-0066` | **FIXED** (`EXEC-NET-0015` PASS) |
| `BUG-NET-0009` | Medium / P2 | [like_state_mixin.dart](file:///home/ja5p3r/Projects/packages/like/lib/src/mixins/like_state_mixin.dart#L450-L453) | `LikeStateMixin.loadOrFetch` now throws typed `LikeError` instead of raw `String`. | `TC-NET-0094` | **FIXED** (`EXEC-NET-0015` PASS) |
| `BUG-NET-0010` | Low / P2 | [like_data_unpacker.dart](file:///home/ja5p3r/Projects/packages/like/lib/src/core/like_data_unpacker.dart#L49-L57) | `DefaultLikeUnpacker.unpack` now treats integer `2xx` `status` (e.g. `200`) as `isSuccess: true`. | `TC-NET-0012` | **FIXED** (`EXEC-NET-0015` PASS) |

---

## 2. Phase 4 Resolved Defect Governance Records

### `BUG-NET-0002` — WebSocket Authentication Deadlock (**FIXED**)
- **Root Cause:** `LikeWebSocketClient.connect()` executed `await onConnectedAuth!(this, resolvedToken)` while holding non-reentrant `_lock.synchronized(...)`. Any callback invoking `client.send(...)` attempted to acquire `_lock`, causing an indefinite deadlock.
- **Affected Modules & APIs:** `MOD-NET-0024` (`LikeWebSocketClient.connect`, `onConnectedAuth`, `send`).
- **Approved Requirement ID:** `REQ-NET-0026` ([REQUIREMENTS_DECISION_RECORD.md](file:///home/ja5p3r/Projects/packages/like/29-11-2026_testing/REQUIREMENTS_DECISION_RECORD.md)).
- **Production Files Modified:** [like_websocket_client.dart](file:///home/ja5p3r/Projects/packages/like/lib/src/client/like_websocket_client.dart).
- **Correction Summary:** Captured `pendingAuthToken` and `connectedSocket` inside `_lock`, added `_isDisposed || _isPaused` post-handshake socket closure guard, released `_lock`, and invoked `onConnectedAuth` inside a `try/catch` outside `_lock`.
- **Regression Tests:** `TC-NET-0052` in [like_websocket_ssl_test.dart](file:///home/ja5p3r/Projects/packages/like/test/client/like_websocket_ssl_test.dart#L199-L240) covering `onConnectedAuth` frame delivery, concurrent `connect()` serialization, throwing `onConnectedAuth`, and `disconnect()` during initialization.
- **Before / After:** `EXEC-NET-0010` (`FAIL` — `TimeoutException` after 500ms) → `EXEC-NET-0011` (`PASS`).
- **Remaining Risks:** WebSocket on Web (`TC-NET-0053`) remains `NOT RUN` on Linux VM and `NEEDS REQUIREMENT`.

### `BUG-NET-0006` — `LikeScreenMixin` Recovery Error Handling (**FIXED**)
- **Root Cause:** `LikeScreenMixin._runRecovery` wrapped `Future.wait([...])` in `unawaited(...)` with only `.whenComplete(() => _isRecovering = false)`, which propagates unhandled async exceptions to the Zone when any recovery callback throws.
- **Affected Modules & APIs:** `MOD-NET-0046` (`LikeScreenMixin._runRecovery`, `onRecover`, `onConnectivityRestored`, `onVisibleRestored`).
- **Approved Requirement ID:** `REQ-NET-0052` ([REQUIREMENTS_DECISION_RECORD.md](file:///home/ja5p3r/Projects/packages/like/29-11-2026_testing/REQUIREMENTS_DECISION_RECORD.md)).
- **Production Files Modified:** [like_screen_mixin.dart](file:///home/ja5p3r/Projects/packages/like/lib/src/mixins/like_screen_mixin.dart).
- **Correction Summary:** Added `_guardedRecover` around each callback so errors are routed to `onRecoveryError(Object error, StackTrace stackTrace)` (defaulting to `debugPrint`) without aborting sibling callbacks or leaking unhandled async exceptions, while always resetting `_isRecovering = false`.
- **Regression Tests:** `TC-NET-0093` in [engine_mixins_test.dart](file:///home/ja5p3r/Projects/packages/like/test/engine_mixins_test.dart#L241-L316) covering `throwOnRecover: true`, repeated recovery after failure, and widget disposal during/after recovery.
- **Before / After:** `EXEC-NET-0010` (`FAIL` — uncaught `Bad state: recover_boom`) → `EXEC-NET-0011` (`PASS`).
- **Remaining Risks:** None for VM/widget lifecycle; callers wishing custom telemetry should override `onRecoveryError`.

### `BUG-NET-0003` — TLS Certificate Pinning Bypass on CA-Trusted Certificates (**FIXED**)
- **Root Cause:** `setupSSL` created `HttpClient()` with the default OS trust store. Because `HttpClient.badCertificateCallback` only fires when the trust store rejects a certificate, any OS/CA-trusted certificate bypassed `sslCertSha256` pinning. Additionally, pinned certificates did not check `startValidity`/`endValidity`.
- **Affected Modules & APIs:** `MOD-NET-0022` (`setupSSL` IO).
- **Approved Requirement ID:** `REQ-NET-0024` (`RFC 5280` / OWASP TLS pinning).
- **Production Files Modified:** [like_ssl_io.dart](file:///home/ja5p3r/Projects/packages/like/lib/src/client/like_ssl_io.dart).
- **Correction Summary:** When `verifySSL && sslCertSha256.isNotEmpty` (respecting Zone overrides), `HttpClient` is constructed with `SecurityContext(withTrustedRoots: false)` so `badCertificateCallback` is **always** invoked for every certificate (including CA-trusted ones), and `badCertificateCallback` explicitly rejects expired/not-yet-valid certificates (`cert.startValidity` / `cert.endValidity`) before comparing the DER SHA-256 fingerprint.
- **Regression Tests:** `TC-NET-0047` in [like_websocket_ssl_test.dart](file:///home/ja5p3r/Projects/packages/like/test/client/like_websocket_ssl_test.dart#L16-L130) covering matching pin, mismatching pin, Zone pin override, and `verifySSL: false`.
- **Before / After:** `EXEC-NET-0010` (self-signed only) → `EXEC-NET-0011` (`PASS`, with `withTrustedRoots: false` + validity check enforced).
- **Remaining Risks:** Zone-level `#sslCertSha256` override on an already-created `IOHttpClientAdapter` `HttpClient` still requires `createHttpClient` to run per adapter instance (already how `IOHttpClientAdapter` works per scoped client).
