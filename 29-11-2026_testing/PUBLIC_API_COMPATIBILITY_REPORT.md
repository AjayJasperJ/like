# PUBLIC API & BACKWARD COMPATIBILITY REPORT

**Package:** `like` v2.6.1  
**Comparison:** `git diff 69b5f77 -- lib/` (Baseline `v2.6.1` → Phase 4/5)  
**Date:** `2026-11-29`

---

## 1. Compatibility Checks

| Check | Result | Details |
|---|---|---|
| **New public methods / parameters** | **1 Additive Non-Breaking Method** | `LikeScreenMixin.onRecoveryError(Object error, StackTrace stackTrace)` added with a concrete default implementation (`debugPrint`). Subclasses are **not** forced to implement it. |
| **Removed or renamed APIs** | **None (`0`)** | All `84` modules and `83` public API groups remain intact. |
| **Constructor compatibility** | **100% Compatible** | Zero constructor signature or default parameter changes. |
| **Default parameter behavior** | **100% Compatible** | `LikeWebSocketClient.connect()` and `setupSSL()` preserve all parameter defaults. |
| **Exported symbols** | **100% Compatible** | `package:like/like.dart` and `package:like/testing.dart` exports unchanged (`TC-NET-0001`, `TC-NET-0002`). |
| **Generic type compatibility** | **100% Compatible** | No generic signature changes. |
| **Null safety** | **100% Compatible** | `flutter analyze` passes with `0` issues. |
| **Platform-specific public APIs** | **100% Compatible** | Conditional imports (`like_ssl_io.dart`/`like_ssl_stub.dart`, `like_io_vm.dart`/`like_io_stub.dart`) unchanged. |

## 2. Behavioral Changes vs `69b5f77`
- **`LikeWebSocketClient.connect()`:** `onConnectedAuth` now runs outside `_lock` (fixes `BUG-NET-0002` deadlock). Strictly additive/bugfix.
- **`LikeScreenMixin._runRecovery()`:** Errors in recovery callbacks are caught and routed to `onRecoveryError` instead of leaking unhandled async exceptions (fixes `BUG-NET-0006`).
- **`setupSSL` (`like_ssl_io.dart`):** Enforces `sslCertSha256` pinning even for OS/CA-trusted certs and checks `startValidity`/`endValidity` (fixes `BUG-NET-0003`). Callers using an **expired** pinned cert or a **CA-trusted** cert with a mismatched pin will now be rejected as required by TLS pinning security.
