# Contributing to LIKE

Thanks for helping improve LIKE. Changes should keep the package understandable for application developers, preserve platform boundaries, and include evidence for behavior that changes.

## Before you start

- Search existing issues and pull requests to avoid duplicating work.
- For a substantial API or architecture change, open an issue first and describe the use case.
- Keep pull requests focused. Include migration notes when an existing call pattern changes.
- Do not include credentials, production data, or private endpoints in code or fixtures.

## Repository layout

| Path | Purpose |
| --- | --- |
| `lib/` | Full `like` package |
| `packages/like_core` | Shared profile types |
| `packages/like_lite` | Minimal HTTP profile |
| `packages/like_basic` | Token injection and caller interceptor profile |
| `examples/` | Runnable profile and state-management examples |
| `test/` | Full package regression and integration tests |
| `documents/` | Longer implementation and usage guides |
| `site/content/` | Documentation-site pages |

## Local checks

Use the Flutter version required by `pubspec.yaml` (currently Flutter 3.44+ / Dart 3.12+).

```sh
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
```

For a focused change, run the affected test files first, then the full suite when practical. For profile changes, also run checks for each affected package and its matching example:

```sh
cd packages/like_lite && flutter analyze && flutter test
cd ../like_basic && flutter analyze && flutter test
```

Do not claim a platform was tested unless its build or test actually ran. Record any unavailable device, SDK or runner in the pull request.

## Design and testing guidance

- Keep session refresh and logout ownership explicit. Basic clients provide token injection; application code owns the session lifecycle.
- Preserve trusted-origin rules when forwarding credentials.
- Keep Lite and Basic free of full-profile storage, cache and offline queue dependencies.
- For cache or offline changes, test both success and failure paths, including persistence, cancellation and account-scope behavior.
- Use injected Dio adapters or the public testing entry point for deterministic HTTP tests.
- Shared library code must remain portable. Put platform-specific imports behind conditional imports.
- Add DartDoc to public APIs where it explains behavior, constraints or lifecycle. Avoid comments that merely repeat a method name or implementation line.
- Keep documentation factual: distinguish source availability, test coverage, package publication and stable release status.

## Pull request workflow

1. Create a branch from `main` with a short descriptive name.
2. Make the smallest complete change and add or update tests and docs.
3. Run formatting, analysis and relevant tests.
4. Summarize the behavior change, motivation, validation performed and known limitations.
5. Request review; do not publish a package or create a stable release tag as part of an ordinary pull request.

## Documentation and website

Edit authored guides in `site/content/` and register their routes in `site/pages.json`. Longer guides may live in `documents/` and be referenced by the manifest. The React landing page lives under `site/react/`; the documentation build and GitHub Pages workflow are described in [site/README.md](site/README.md).

