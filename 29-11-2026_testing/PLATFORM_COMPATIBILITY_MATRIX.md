# PLATFORM COMPATIBILITY MATRIX (`like` v2.6.1)

**Date:** `2026-11-29`

| Platform | Support Status | Execution Evidence in This Workspace | Limitations / Unsupported Surfaces |
|---|---|---|---|
| **Linux (Dart VM / Flutter)** | **Supported & Executed** | **`EXEC-NET-0011` / `EXEC-NET-0012`:** `151` root tests (`139/140` Doc 02 cases) | `TC-NET-0053` (Web-only `UnsupportedError` check) does not apply to VM (`kIsWeb == false`). |
| **Web (Google Chrome 157)** | **Supported & Executed** | **`flutter test --platform chrome`:** `portable_smoke_test.dart` (`TC-NET-0001`, `TC-NET-0053`) | `setupSSL` is a no-op (`like_ssl_stub.dart`); `LikeWebSocketClient` throws `UnsupportedError` (caught by `TC-NET-0053`); `LikeLogger` file rotation and `AppCacheManager` native disk pruning are guarded off on Web. |
| **Android** | **Supported (Not Executed Locally)** | Covered by CI `.github/workflows/` (`native-checks.yml`, `device-flows.yml`); no Android emulator booted in this Linux workspace. | Same `dart:io` surface as Linux VM; real `connectivity_plus` / `path_provider` plugin channels require emulator/device run. |
| **iOS** | **Supported (Not Executed Locally)** | Covered by CI macOS/iOS simulator workflow; requires macOS host. | Same `dart:io` surface; requires macOS/Xcode simulator. |
| **macOS** | **Supported (Not Executed Locally)** | Covered by CI native workflow; requires macOS host. | Same `dart:io` surface. |
| **Windows** | **Supported (Not Executed Locally)** | Covered by CI native workflow; requires Windows host. | Same `dart:io` surface (note: path separator / file lock semantics verified in CI). |
