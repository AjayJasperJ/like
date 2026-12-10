# WASM Score Root Cause and Fix

## Conclusion

The missing 10 pub points were caused by the package being marked as not compatible with the WebAssembly runtime. The package supports the six Flutter platforms listed by pub.dev, but its default import graph exposed `dart:io` through `hive_flutter` and `path_provider`.

## Evidence from the pub.dev analysis

The score report awarded 150 of 160 points and showed Platform support as 10/20. It confirmed support for Android, iOS, Windows, Linux, macOS, and Web. The report separately identified this issue:

`like.dart` → `like_mock_scenario.dart` → `like_mock_controller.dart` → `hive_flutter` → `path_provider` → `dart:io`

The report states that the package is not compatible with runtime WASM. Therefore the 10-point loss is the WASM portion of the platform-support section, not a missing native platform declaration.

## Repository verification

The repository confirmed two unconditional `hive_flutter` imports in the public package graph:

- `lib/src/services/like_mock_controller.dart` imported `package:hive_flutter/hive_flutter.dart`.
- `lib/src/services/like_service.dart` imported `package:hive_flutter/hive_flutter.dart` and called `Hive.initFlutter`.

The package barrel file exports both mock and service APIs from `lib/like.dart`, so these imports are reachable from the package’s public entry point.

## Implemented fix

The fix makes the platform boundary explicit:

- Mock controller persistence now imports `package:hive/hive.dart` directly.
- `LikeService` now imports `package:hive/hive.dart` directly.
- Hive initialization is routed through `internal/like_hive.dart`.
- The Web implementation is a no-op because Hive’s Web backend does not need a filesystem path.
- The IO implementation alone imports `hive_flutter` and calls `Hive.initFlutter`.

This keeps `hive_flutter`, `path_provider`, and their IO dependencies out of the Web/WASM-selected import graph while preserving existing IO behavior.

## Files changed

- `lib/src/services/like_mock_controller.dart`
- `lib/src/services/like_service.dart`
- `lib/src/services/internal/like_hive.dart`
- `lib/src/services/internal/like_hive_web.dart`
- `lib/src/services/internal/like_hive_io.dart`

## Validation status

The local environment does not expose `dart` or `flutter` on `PATH`, so formatting, analysis, tests, and Pana could not be executed here. The required verification after installing the Flutter toolchain is:

```text
dart format lib/src/services/like_mock_controller.dart lib/src/services/like_service.dart lib/src/services/internal/like_hive.dart lib/src/services/internal/like_hive_web.dart lib/src/services/internal/like_hive_io.dart
flutter analyze
flutter test test/portable/portable_smoke_test.dart
dart pub publish --dry-run
```

The final confirmation should come from the next pub.dev analysis. The expected result is that the WASM incompatibility warning is removed and the platform-support section returns to 20/20, subject to any unrelated dependency warnings.
