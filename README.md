# LIKE — Flutter networking for the way your app is built

LIKE is a Dio-based networking toolkit for Flutter. Start with a small HTTPS client, add token injection while keeping session policy in your app, or choose the full client for caching and offline mutation support.

**Current repository version:** `3.0.0-beta.3` (pre-release source; not the stable 3.0 release).  
**Requirements:** Flutter 3.44+ and Dart 3.12+.

[Documentation](https://ajayjasperj.github.io/like/) · [Changelog](CHANGELOG.md) · [Contributing](CONTRIBUTING.md) · [Issues](https://github.com/AjayJasperJ/like/issues)

## Choose your profile

| Package | Use it when | Includes |
| --- | --- | --- |
| `like_lite` | You want a small direct HTTP client | Dio transport, HTTPS by default, TLS configuration and pinning, typed results, multipart |
| `like_basic` | Your app owns login, refresh and logout | Lite transport, optional token supplier, trusted-origin checks and custom interceptors |
| `like` | You need the complete toolkit | Full client, L1/L2 caching, SWR/ETag, offline mutation queue, session boundaries, auth options, diagnostics and UI/state helpers |

`like_core` contains shared types for the profiles. It is not an app-facing client. The 3.0 profile packages are currently available from this repository; check pub.dev before assuming a profile has been published.

## Quick request

The published `like` package also exposes a lightweight HTTP entry point for direct requests:

```dart
import 'package:like/like_http.dart' as http;

Future<void> loadProducts() async {
  final result = await http.get('https://dummyjson.com/products');
  if (!result.isSuccess) {
    throw StateError(result.error?.message ?? 'Request failed');
  }
  final products = result.data;
}
```

For the 3.0 source profiles, see the [profile examples](examples/). Use a reviewed commit or tag in application dependencies so builds do not move with a branch.

## Add the full package

For the current published release:

```sh
flutter pub add like
```

Then initialize storage before using the full engine:

```dart
import 'package:flutter/widgets.dart';
import 'package:like/like.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LikeService.init(
    config: LikeConfig(
      projectName: 'my_app',
      baseUrl: 'https://api.example.com',
    ),
  );
  runApp(const MyApp());
}
```

`Like` root widgets are optional. Use them when their notification or developer-tool integration is useful to your app.

## Build a Basic client

Basic leaves refresh and logout to your application:

```dart
import 'package:like_basic/like_basic.dart';

final client = LikeBasicClient(
  baseUrl: 'https://api.example.com',
  getAccessToken: tokenStore.readAccessToken,
  trustedOrigins: {'https://identity.example.com'},
  interceptors: [appInterceptor],
);
```

The token supplier is called for requests to the configured or trusted origin. Your app decides when to refresh credentials, end a session, and retry a request.

## What the full package provides

- **HTTP:** injectable client, typed results, cancellation, multipart and per-request options.
- **Cache:** in-memory and persistent caching, SWR, ETag validation and tag-based invalidation.
- **Offline mutations:** opt-in durable queuing and replay with session ownership and idempotency support.
- **Authentication:** app-owned or managed integration, with trusted-origin forwarding.
- **State coordination:** queries, pagination, optimistic updates and optional Flutter widgets.
- **Diagnostics:** payload-free request traces, sanitized logs and test utilities.

See the [quick start](https://ajayjasperj.github.io/like/quickstart/) for setup, then choose the [architecture guide](https://ajayjasperj.github.io/like/architecture/) that matches your application.

## Platform and security notes

Lite and Basic reject cleartext HTTP unless `allowInsecureHttp: true` is explicitly enabled for local development. Keep certificate verification enabled in production. Browser requests are subject to CORS and browser TLS policy. Android release apps need Internet permission.

LIKE handles API responses; it is not a browser engine for arbitrary HTML, CSS or JavaScript. Use a WebView for websites.

## 3.0 beta status

This repository is preparing the 3.0 beta line. The version in `pubspec.yaml` identifies source under evaluation; it does not mean a package was published or that every target platform has passed a release gate. Read the [3.0 beta notes](documents/like_3_0_modular_profiles.md) and [changelog](CHANGELOG.md) before adopting it. Stable 3.0 will be announced separately after release checks are complete.

## For contributors

Run `dart format`, `flutter analyze` and relevant `flutter test` targets before opening a pull request. See [CONTRIBUTING.md](CONTRIBUTING.md) for the repository workflow and the site source in [site/README.md](site/README.md).
