# Testing & CI

## Match the check to the claim

| Check | What it establishes |
| --- | --- |
| Controlled adapter tests | Request mapping, cache/offline policy, cancellation and races |
| Flutter analyzer and tests | Static correctness and deterministic package behavior |
| Web release build | Web compilation and output for the tested fixture |
| Native APK build | Android arm64 compilation and a demo fixture's APK size |
| Simulator/device test | Runtime behavior for the OS and device actually tested |
| Live API test | The external service behavior at the time of the run |

Passing one row does not prove the rows below it. Record the exact platform, SDK and command used when reporting coverage.

## Local checks

From the repository root:

```sh
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
```

For a profile change, also check the affected package and matching fixture under `examples/profile_*_app`. Example application dependencies may use local path overrides from this checkout.

## Current repository workflows

- **Documentation site:** pull requests build the Markdown docs and React landing. A push to `main` builds and deploys the combined site through GitHub Pages.
- **Profile app checks:** pull requests to `main` run Lite, Basic and Full app fixture analyzer/tests and Android arm64 release builds. The workflow also runs on pushes to the historical profile branch.

There is not currently a routine full cross-platform matrix for all Flutter targets. Android arm64 fixture success does not establish iOS, macOS, Windows, Linux, browser runtime or simulator coverage. Check the current Actions run before reporting a result.

## Writing tests

Use controlled Dio adapters for deterministic transport behavior. Import `package:like/testing.dart` for the public test hooks. Keep auth tests explicit about origin trust, refresh ownership and account switching. For offline writes, test persistence, session scope and replay behavior.

Avoid private credentials and real user data in tests. Do not describe a build as a runtime test when it only compiled.
