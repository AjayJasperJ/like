# LIKE 3.0 modular profiles

Status: 3.0.0-beta.3 source preparation. Lite, Basic and Full fixtures now pass the GitHub profile CI checks, including Android arm64 release builds. Package publication and non-Android platform verification remain separate release tasks.

## Package boundaries

| Package | Intended entry point | Dependencies and behavior |
| --- | --- | --- |
| `like_core` | Shared package dependency | Shared response/error/unpacker and multipart value types. Not intended as the app-facing client. |
| `like_lite` | `package:like_lite/like_lite.dart` | Dio direct HTTP client, TLS setup/pinning, typed results, and multipart support. HTTPS is enforced unless `allowInsecureHttp` is explicitly enabled. It does not depend on Hive, path-provider, Provider, offline sync, cache, refresh, or logout flows. |
| `like_basic` | `package:like_basic/like_basic.dart` | Lite transport plus optional bearer access-token injection restricted to the base origin and explicit `trustedOrigins`, and caller-provided Dio interceptors. It does not refresh tokens or own logout. |
| `like` | Existing `package:like/like.dart` | Full package and compatibility entry point. |

The three `examples/profile_*_app` fixtures import the named package in `main.dart` and construct/use the profile client. Their local path overrides resolve not-yet-published packages from this checkout.

## App size measurement

Measured with Flutter 3.44.0/Dart 3.12.0 using matched Flutter web release example apps and the same small Material UI plus one HTTP client request. `main.dart.js` is the profile-specific compiled app code; gzip sizes use gzip level 9. Total output contains shared CanvasKit assets and is not a useful app-only comparison.

| Profile | `main.dart.js` | Gzip | Non-CanvasKit output | Android plugin entries | iOS plugin entries |
| --- | ---: | ---: | ---: | ---: | ---: |
| Lite | 1,966,646 B | 578,562 B | 3,328,535 B | 0 | 0 |
| Basic | 1,966,805 B | 578,604 B | 3,328,696 B | 0 | 0 |
| Full | 2,149,675 B | 628,257 B | 3,540,468 B | 3 | 1 |

The Lite fixture’s compiled JavaScript is 183,029 B (about 8.5%) smaller than the Full fixture. Its gzip payload is 49,695 B (about 7.9%) smaller. Lite/Basic resolve no native plugins; Full resolves `path_provider_android`, `jni_flutter`, `jni`, and `path_provider_foundation`. This demonstrates the dependency-profile split and web output size; it does not predict every production app, since tree shaking depends on APIs actually used.

GitHub Actions run [#6](https://github.com/AjayJasperJ/like/actions/runs/52768310156) built the three Android arm64 fixtures. The reported APK sizes are Lite 15,668,812 B, Basic 15,668,812 B, and Full 16,301,282 B. These include a matched demo app and Flutter runtime; they are not standalone package-size deltas. The Lite and Basic fixtures are equal in this measurement, while Full is about 4.0% larger than Lite.

## Verification

- Each profile example: `flutter analyze` passed.
- Each profile example: `flutter test` passed. Lite tests verify cleartext HTTP rejection and HTTPS dispatch. Basic tests verify trusted-origin bearer injection/stripping and custom interceptor pass-through.
- Flutter web release builds succeeded for Lite, Basic, and Full.
- Root scoped analyzer: `flutter analyze lib test` passed.
- Root factory regression file: `test/client/phase3_optimizations_test.dart` passed 4/4 after restoring optional auth interceptor construction and adding a final credential-origin guard.
- Root full suite: 225 passed; 2 existing environment-sensitive failures remain: the SSL wildcard test cannot resolve `sub.localhost` in Colab, and the offline-sync E2E test fails at its loopback mutation expectation under Flutter’s widget-test binding.

## Integration notes

The current `like` root package is the full package. The three app-facing tiers are `like_lite`, `like_basic`, and `like`; `like_core` is an internal shared dependency. Publish `like_core` first, followed by `like_lite` and `like_basic`.
