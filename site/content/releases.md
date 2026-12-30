# Releases & migration

## Current line: 3.0.0-beta.3

This repository is preparing the third 3.0 beta. It is a pre-release for evaluation and integration work; stable 3.0 will be announced separately after its release checks finish. A repository version does not prove that a package version is published on pub.dev.

The 3.0 package layout has three app-facing profiles:

| Profile | Import | Responsibility |
| --- | --- | --- |
| Lite | `package:like_lite/like_lite.dart` | Direct HTTP transport, HTTPS by default, TLS setup and typed results |
| Basic | `package:like_basic/like_basic.dart` | Lite transport, optional token injection and caller interceptors; the app owns refresh and logout |
| Full | `package:like/like.dart` | Full client, cache, offline mutation support and optional state/UI integrations |

`like_core` supplies shared types and is not an app-facing client. The Lite and Basic packages are available from this repository; verify pub.dev before relying on package publication.

## What is verified

- Lite, Basic and Full app fixtures passed analyzer/tests and produced Android arm64 release APKs in [GitHub Actions run 6](https://github.com/AjayJasperJ/like/actions/runs/52768310156).
- The same run reported fixture APK sizes of 15,668,812 bytes (Lite), 15,668,812 bytes (Basic) and 16,301,282 bytes (Full). These are demo-app outputs, not the incremental size of the packages in a production app.
- Web release output and earlier root test results are summarized in the [profile report](../../documents/like_3_0_modular_profiles.md).

These checks do not establish that every target platform or all release gates have passed. Check the current Actions results before adopting a beta in production.

## Using a beta from source

For repository-only profile packages, start from the matching fixture under `examples/profile_*_app`. Pin a reviewed commit SHA in your application dependency instead of following a moving branch. Check the version and publication state before using `flutter pub add`.

## Migrating from the 2.x package

- Existing full-client code continues to use `package:like/like.dart`; choose Lite or Basic only when their smaller responsibility fits your app.
- Basic supplies an access token when requested; your application owns refresh, logout, session switching and retry policy.
- Review managed-auth behavior and trusted-origin configuration before forwarding credentials to additional hosts.
- Offline mutation queueing is opt-in. Check session ownership, persistence initialization, idempotency and replay policy for each mutation.
- Review cache policy and invalidation tags; do not assume a request is persisted or queued unless its policy explicitly enables it.

See the [quick start](quickstart/) and [authentication guide](authentication/) before changing production request flows.
