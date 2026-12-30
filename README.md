# LIKE — Link Intelligent Kernel Engine

[![pub.dev](https://img.shields.io/pub/v/like.svg)](https://pub.dev/packages/like) [![Docs](https://img.shields.io/badge/docs-ajayjasperj.github.io%2Flike-blue.svg)](https://ajayjasperj.github.io/like/) [![MIT](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)

> Flutter 3.44+ · Dart 3.12+

![LIKE — Link Intelligent Kernel Engine](https://raw.githubusercontent.com/AjayJasperJ/like/29666f892b0f28c3b97686a5ed1db6e26b6da512/assets/banner_2.png)

LIKE is a Flutter networking toolkit built on Dio. Choose a small direct HTTP client, add app-owned token injection, or use the full client with caching and offline mutation support. Use it with Provider, Riverpod, BLoC/Cubit, or Flutter primitives.

LIKE works with JSON and other API responses. It does not render arbitrary HTML, CSS, or JavaScript; use a WebView or browser engine for that.

## Choose a package

| Package | Best fit | Included |
| --- | --- | --- |
| `like_lite` | Small apps and simple API access | Direct Dio requests, HTTPS by default, TLS pinning, typed results, and multipart support. No cache, offline queue, or auth lifecycle. |
| `like_basic` | Apps that need token injection but own session policy | Lite transport, a token supplier, trusted-origin checks, and custom interceptors. Your app owns refresh and logout. |
| `like` | Apps that need the complete feature set | L1/L2 cache, SWR, offline sync, managed or app-owned auth, reactive queries, diagnostics, and UI helpers. |

The `like_lite` and `like_basic` package manifests are in this repository but are not yet published on pub.dev. See [profile source setup](#use-the-30-profiles-from-the-repository).

## Start with a request

The published `like` package can be used as a direct HTTP client without initializing the full engine:

```dart
import 'package:like/like_http.dart' as http;

Future<void> loadProducts() async {
  final result = await http.get('https://dummyjson.com/products');
  if (!result.isSuccess) {
    throw StateError(result.error?.message ?? 'Request failed');
  }
  final products = result.data;
  // Map products into your app's model or state.
}
```

For cache, offline sync, or application session behavior, continue to [full client initialization](#full-engine-initialization). For architecture and test guidance, see [developer resources](#developer-resources-and-contributing).

## Contents

- [Choose a package](#choose-a-package)
- [Start with a request](#start-with-a-request)
- [Latest updates](#latest-updates)
- [Features](#features)
- [Install and configure](#install-and-configure)
- [Services, state, auth, cache, and offline sync](#1-initialization)
- [Example apps](#complete-example-apps)
- [Platform support and testing](#platform-support-and-testing)
- [Developer resources and contributing](#developer-resources-and-contributing)

## Latest updates

The **2.7.3** release includes:

- **Hardened TLS & Security**: Leaf-certificate SHA-256 pinning (with SAN/hostname verification, expiration checks, and comma-separated rotation pins via `sslCertSha256`) and `LikeClient.multipart()` tag invalidation.
- **High-Throughput $O(1)$ Client Core**: $O(1)$ HTTP status error lookup, pre-parsed SSL pin reuse, cached `origin` and `offlineQueue` accessors, early L1/L2 cache bypass before header/timeout setup, and precompiled `LikeRedaction` patterns.
- **Scoped Identity & Durable Offline Sync**: `LikeSessionScope` isolation for requests, caches, and queued mutations, plus durable multipart replay, scheduled retries, stable operation IDs, and queue controls.
- **Reactive Queries & State Coordination**: `LikeChangeNotifier`, `LikeScreenMixin`, `LikeQuery`, `LikePagedQuery` (with cursor & offset pagination), `LikeOptimisticStore`, and `LikeInfiniteScroll`.
- **Diagnostics & Developer Tools**: Payload-free `LikeDiagnostics` traces, passive `LikeNetworkQualityMonitor` slow-path detection, `LikeRedaction` (masking sensitive keys and `Bearer`/URL tokens without wiping safe strings), and `LikeMockScenario` presets.
- **Complete Example Apps & OpenAPI Codegen**: Three separate public-API shops using Provider, Riverpod, and BLoC/Cubit, plus optional typed code generation for a documented OpenAPI 3.0 JSON subset.

See the [changelog](CHANGELOG.md) for fixes and migration details. A repository
version is not proof that the matching version has been published to pub.dev.

The slow-connection notification API includes `LikeToastConfig.slowInternet`
and the independent `Like.showSlowInternetToasts` toggle.

## Features

| Area                | Included behavior                                                                           |
| ------------------- | ------------------------------------------------------------------------------------------- |
| HTTP                | GET, POST, PUT, PATCH, DELETE and multipart through injectable `LikeHttpClient`           |
| Request policy      | Cancellation, in-flight deduplication, scoped clients and per-request overrides             |
| Response handling   | `LikeApiResult<T>`, typed mapping, custom envelope unpackers and structured `LikeError` |
| Caching             | L1 memory, persistent Hive cache, stale-while-revalidate and ETag/304 validation            |
| Cache coordination  | Scope/origin isolation, resource tags and explicit invalidation                             |
| Authentication      | Token/API-key providers, shared refresh and deliberate logout callbacks                     |
| Offline actions     | Opt-in persistence, owner checks, durable payloads, bounded retry and manual recovery       |
| Reactive queries    | Snapshots/streams, cancellation, stale-result guards and reconnect refresh                  |
| UI state            | Loading, success, refreshing, stale data, error, exception and idle states                  |
| Mutations and lists | Layered optimistic reconciliation/rollback; deduplicated pages and failed-page retry        |
| Connectivity        | Interface/internet/server diagnostics and passive per-origin quality measurements           |
| Diagnostics         | Sanitized logs, request source/timing/status/retry traces and debug mock scenarios          |
| Media               | Managed image cache (`AppCacheManager`), `LikeCacheImage`, and `multipart` uploads    |
| Testing             | Public testing entry point, injectable transport and complete example flow tests            |

## Install and configure

`like` **2.7.3** requires **Flutter 3.44.0 / Dart 3.12 or newer**.

For the latest published version:

```sh
flutter pub add like
```

Or depend on the repository source directly in `pubspec.yaml`:

```yaml
dependencies:
  flutter:
    sdk: flutter
  like:
    git:
      url: https://github.com/AjayJasperJ/like.git
```

Then run `flutter pub get` and import:

```dart
import 'package:like/like.dart';
```

Android apps need Internet permission in the release manifest. Browser deployments
need an API that permits their origin through CORS. Keep TLS verification enabled
in production; browser certificate handling is controlled by the browser.

## Use the 3.0 profiles from the repository

The full `like` package remains the published compatibility choice. `like_lite` and
`like_basic` are 3.0 source packages in this repository and are not yet published
to pub.dev. Until publication, use the repository Git dependency and pin `ref`
to a reviewed commit or release tag for reproducible builds. The matching app
fixtures show complete path overrides and imports:

| Import package | Included |
| --- | --- |
| `like_lite` | Direct Dio HTTP, HTTPS required by default, TLS verification/pinning, typed results and multipart values. No auth lifecycle, cache, or offline queue. |
| `like_basic` | Lite transport, optional bearer-token injection for the base/trusted origins, plus caller interceptors. Refresh/logout stay with the application. |
| `like` | Existing complete package and compatibility import. |

For a repository checkout, start from the matching fixture’s `pubspec.yaml` and
`main.dart`: [Lite app](examples/profile_lite_app), [Basic app](examples/profile_basic_app),
and [Full app](examples/profile_full_app). The profile size results and native
build checks are in [the profile report](documents/like_3_0_modular_profiles.md).

Example Lite import:

```dart
import 'package:like_lite/like_lite.dart';

final client = LikeHttpLiteClient(baseUrl: 'https://api.example.com');
final result = await client.request('GET', '/items');
```

Basic applications can provide a token supplier and custom interceptors:

```dart
import 'package:like_basic/like_basic.dart';

final client = LikeBasicClient(
  baseUrl: 'https://api.example.com',
  getAccessToken: tokenStore.readAccessToken,
  trustedOrigins: {'https://identity.example.com'},
  interceptors: [appInterceptor],
);
```

Lite and Basic reject cleartext HTTP unless `allowInsecureHttp: true` is set for
local development. The profile behavior and app-size measurements are recorded in
[`documents/like_3_0_modular_profiles.md`](documents/like_3_0_modular_profiles.md).

## 1. Initialization

### Quickest start: Direct HTTP (drop-in `http` replacement)

No `Like(...)` widget, `LikeConfig`, or `LikeService.init(...)` is required:

```dart
// 1. Minimal binary size (no Hive, connectivity, offline sync, or image cache):
import 'package:like/like_http.dart' as http;

final res = await http.get('https://dummyjson.com/products/1');
final created = await http.post('https://dummyjson.com/products/add', body: {'title': 'Demo'});

// 2. Or with full L1/L2 cache, SWR, and offline sync support:
import 'package:like/like.dart' as like_http;

final cached = await like_http.get('https://dummyjson.com/products/1');
```

Both entry points expose `get`, `query`, `post`, `put`, `patch`, `delete`, and `multipart`.
See [`examples/direct_http_app`](examples/direct_http_app/lib/main.dart) for a complete runnable app.

### Full engine initialization

Initialize storage and networking before issuing requests. The optional `Like`
root coordinates notification hooks and a developer-tool wrapper.

```dart
import 'package:flutter/material.dart';
import 'package:like/like.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LikeService.init(
    config: LikeConfig(
      projectName: 'my_app',
      baseUrl: 'https://dummyjson.com',
    ),
  );
  runApp(
    const Like(
      showConnectivityToasts: false,
      child: MaterialApp(home: Scaffold(body: Text('LIKE is ready'))),
    ),
  );
}
```

Use a stable `projectName` to namespace application storage. To configure a custom
response envelope, set `LikeConfig.unpacker` to `DefaultLikeUnpacker` or your own
`LikeDataUnpacker`. Plain public JSON APIs do not require a custom envelope.

## 2. Services and repositories

Keep endpoint mapping in a service and application operations behind a repository
contract. Pass `CancelToken` through every boundary.

```dart
class Product {
  final int id;
  final String title;
  const Product(this.id, this.title);

  factory Product.fromJson(dynamic json) =>
      Product(json['id'] as int, json['title'] as String);
}

class ProductService {
  final LikeHttpClient http;
  const ProductService(this.http);

  Future<LikeApiResult<Product>> getProduct(int id, CancelToken token) =>
      http.get('/products/$id', cancelToken: token).mapSync(Product.fromJson);
}

abstract interface class ProductRepository {
  Future<LikeApiResult<Product>> getProduct(int id, CancelToken token);
}

class ApiProductRepository implements ProductRepository {
  final ProductService service;
  const ApiProductRepository(this.service);

  @override
  Future<LikeApiResult<Product>> getProduct(int id, CancelToken token) =>
      service.getProduct(id, token);
}

// Compose once, outside widget build methods.
final repository = ApiProductRepository(ProductService(LikeClient()));
```

`LikeApiResult` represents expected API failures as values. Inspect `isSuccess`,
`data` and `error`; a failed result does not automatically become a Riverpod
`AsyncError` or a thrown exception. Use `mapSync` for synchronous mapping and
`mapAsync` for supported isolate-based mapping. `LikeBaseApiService` also provides
an injectable base service if you prefer inheritance.

For separate API modules, create `LikeClient.scoped(LikeClientConfig(...))` with
its own base URL/auth policy. The creator owns disposal of scoped clients.
Use `LikeRequestConfig` for a one-call timeout, origin, tags or policy override.

## 3. State management and UI

```mermaid
flowchart TD
    UI["Flutter UI"] --> State["Provider, Riverpod or Cubit"]
    State --> Repository["Repository contract"]
    Repository --> Service["Endpoint service"]
    Service --> Client["LikeHttpClient"]
    Client --> API["HTTP API"]
    Client --> Cache["Memory and persistent cache"]
```

Services and repositories do not import presentation libraries. Inject the
repository into the state owner so tests can replace it with a fake.

For a shared reactive query over the repository above:

```dart
final client = LikeClient();
final query = LikeQuery<Product>(
  action: (token) => repository.getProduct(1, token),
  scope: () => client.sessionScope.key,
  origin: client.origin,
  tags: const ['products'],
  sessionChanges: client.sessionChanges,
);

final subscription = query.watch().listen((state) {
  // Publish/render state using your chosen state-management library.
});
await query.refresh();

// When the owning feature closes:
await subscription.cancel();
await query.dispose();
```

A new subscription receives the current snapshot. Refresh cancels superseded
work; session changes clear stale state. Matching resource invalidations and
origin restorations schedule refreshes. Dispose owned queries and subscriptions.

| Presentation style        | Building blocks                                                        | Working source                                         |
| ------------------------- | ---------------------------------------------------------------------- | ------------------------------------------------------ |
| Provider / ChangeNotifier | `LikeChangeNotifier`, `LikeStateResponse`, `LikeBuilder`         | [Provider shop](examples/provider_app)                  |
| Riverpod                  | Repository providers, Notifier or query streams with `ref.onDispose` | [Riverpod shop](examples/riverpod_app)                  |
| BLoC / Cubit              | Immutable state snapshots and explicit subscription/close ownership    | [BLoC shop](examples/bloc_app)                          |
| Flutter primitives        | `StreamBuilder`, `ValueListenableBuilder`, `LikeWhen`            | [State-management guide](documents/state_management.md) |

Existing notifier-based UI helpers remain available:

- `LikeBuilder` and `LikeSliverBuilder`: render a `LikeStateResponse` snapshot.
- `LikeInfiniteScroll`: threshold-based infinite scroll wrapper for `LikePagedQuery` and `LikePaginatedResponse`.
- `LikeWhen`: exhaustive pattern matching on a `LikeStateResponse` snapshot.
- `updateNotifier`: configurable action feedback and haptics.
- `likeWhenNotifier`: manually controlled side effects without built-in toast feedback.

Use `LikeOptimisticStore` for overlapping optimistic writes with reconciliation
and rollback. Use `LikePagedQuery` (or `LikeChangeNotifier.loadCursor` / `loadPaged`)
for separate page storage, identity-based item deduplication, cancellation, and
retrying a failed page. See [architecture](site/content/architecture.md),
[LikeChangeNotifier](documents/like_change_notifier.md),
[Cursor pagination](documents/cursor_pagination.md), and
[state-management examples](documents/state_management.md).

## 4. Authentication and session ownership

Provide token access and refresh functions through `LikeAuthConfig`, supplied to
`LikeConfig`, a scoped client, or the `Like` root. The application stores tokens
and defines logout behavior; do not hard-code credentials in configuration.

```dart
// tokenStore is your application's secure session store.
final auth = LikeAuthConfig(
  getToken: () => tokenStore.readAccessToken(),
  refreshToken: () => tokenStore.refreshAndSaveAccessToken(),
  onLogout: ({int? statusCode, bool force = false}) async {
    await tokenStore.clear();
    LikeClient().setSessionScope(const LikeSessionScope());
  },
);
```

After login, identify the account independently of its rotating access token:

```dart
final client = LikeClient();
client.setSessionScope(
  const LikeSessionScope(environment: 'production', accountId: 'customer-42'),
);
final profile = await client.get('/auth/me', withAuth: true);

// After clearing credentials on logout:
client.setSessionScope(const LikeSessionScope());
```

Scope changes cancel old work and prevent another account's queued operations
from replaying. Protected anonymous operations do not cache or queue. Set
`withAuth: true` explicitly on protected requests; supplying auth callbacks alone
does not make every endpoint authenticated.

In managed mode, LIKE sends credentials only to the client's base origin by
default. Add other trusted API origins explicitly:

```dart
LikeAuthConfig(
  trustedOrigins: {'https://identity.example.com'},
  getToken: tokenStore.readAccessToken,
)
```

On untrusted origins, LIKE strips `Authorization` and `x-api-key` before sending
the request and does not run 401 refresh or logout handling.

For applications that own token injection and 401 recovery, select
`LikeAuthMode.applicationManaged`. LIKE then leaves credentials and 401 handling
to your custom interceptor; 429 throttling remains available.

```dart
final client = LikeClient.scoped(
  LikeClientConfig(
    baseUrl: 'https://api.example.com',
    authConfig: const LikeAuthConfig(
      mode: LikeAuthMode.applicationManaged,
    ),
    interceptors: [
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await tokenStore.readAccessToken();
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          // Application-owned refresh/retry/logout policy.
          handler.next(error);
        },
      ),
    ],
  ),
);
```

## 5. Cache and mutation flows

| Layer/policy  | Behavior                                                     |
| ------------- | ------------------------------------------------------------ |
| L1            | Reuse memory responses within the request registry           |
| L2            | Persist supported response payloads in Hive                  |
| SWR           | Serve eligible stale data while refreshing in the background |
| ETag/304      | Revalidate using server freshness metadata                   |
| Resource tags | Invalidate related cached reads and active query observers   |

Reads can opt into SWR and resource tags:

```dart
final products = await LikeClient().get(
  '/products',
  staleWhileRevalidate: true,
  requestConfig: LikeRequestConfig(cacheTags: const ['products']),
);
```

Successful mutations can invalidate the same resource:

```dart
final result = await LikeClient().post(
  '/products/add',
  body: {'title': 'Demo product'},
  requestConfig: LikeRequestConfig(invalidates: const ['products']),
);
```

Cache use depends on configured policies, freshness, scope and request options.
Offline/error fallback policies are configurable; they are not a guarantee that
all failed requests return cached data. See the actual
[interceptor order](site/content/pipeline.md).

### Offline mutations are opt-in

```dart
final result = await LikeClient().post(
  '/orders',
  body: {'productId': 42, 'quantity': 1},
  withAuth: true,
  offlineSync: true,
  requestConfig: LikeRequestConfig(invalidates: const ['orders']),
);
```

A queued action is pending work, **not a confirmed server success**. Treat its
`offlineQueued` error/state separately in your UI.

```mermaid
flowchart TD
    Send["Send owned mutation"] --> Outcome{"Result"}
    Outcome -->|Acknowledged| Done["Invalidate affected resources"]
    Outcome -->|Eligible transport failure| Queue["Persist action and operation ID"]
    Outcome -->|Permanent failure| Failure["Report failure"]
    Queue --> Wake["Startup, scheduled retry or reconnect"]
    Wake --> Owner{"Owner and payload valid?"}
    Owner -->|Yes| Send
    Owner -->|No| Block["Expose blocked operation"]
```

Inspect `client.offlineTasks`, observe `client.offlineQueue?.taskChanges`, and use
`retryTask(key)` / `cancelTask(key)` on the queue for user-driven recovery. Failed
and blocked entries remain inspectable. Legacy ownerless entries require review.
Retries use bounded attempts, backoff and applicable `Retry-After` metadata.

Stable `Idempotency-Key` values survive replay, but preventing duplicate server
writes requires backend support for that key. The default durable multipart
snapshot limit is 10 MiB; larger uploads need an application-owned codec/storage
policy. Scheduling works while the process is running; this is not a guaranteed
OS background-job service after termination.

## 6. Connectivity and notifications

Connectivity diagnostics distinguish an interface being available, wider Internet
reachability and availability of a particular API origin. Use
`client.checkServerReachability(force: true)` for an explicit client-origin check.
An HTTP error response still establishes that its server is reachable.

Configure existing notifications through `LikeConfig.toastConfig` or the `Like`
root's `toastConfig`:

```dart
final notifications = LikeToastConfig(
  connected: (message) => showAppToast(message),
  disconnected: (message) => showAppToast(message),
  slowInternet: (message) => showAppToast(message),
  actionQueued: (message) => showAppToast(message),
);
```

The functions above are application callbacks. A custom callback replaces LIKE's
built-in feedback for its event. Configure callbacks when wrapping MaterialApp,
using your app's messenger key or toast service; default ScaffoldMessenger
notifications require a suitable ancestor context. `resync`, `cacheUse`, and
`swrUse` remain reserved configuration fields in 2.4.0 and are not dispatched
automatically by runtime flows.

### Slow API-path detection

Subscribe to `LikeNetworkQualityMonitor.shared.stream` and cancel the subscription
when its owner closes. The default monitor classifies an origin as slow after two
consecutive requests taking at least two seconds, timing out, or transferring a
large response below 32 KiB/s. Cached responses and cancellations are excluded.

This uses real request measurements and performs no extra speed-test downloads.
Server processing time can affect the result: it measures the API path, not
calibrated device-wide bandwidth. See [thresholds and configuration](site/content/privacy.md).

Configure the matching toast callback alongside the connectivity hooks:

```dart
final notifications = LikeToastConfig(
  slowInternet: (message) => showAppToast(message),
);
```

The root notifies once when an origin enters slow quality, suppresses repeated
slow samples and rearms after that origin recovers. A custom callback replaces
the default warning. Set `Like(showSlowInternetToasts: false, child: app)` to
disable slow notifications without disabling measurements. The default toast
requires a ScaffoldMessenger ancestor; when wrapping MaterialApp, supply your
app's callback. Custom monitor instances remain caller-owned.

## 7. Diagnostics and development tools

`LikeDiagnostics` provides bounded request traces containing source, status,
timing, retry counts and auth-replay metadata without request/response payloads.
`LikeLogger` sanitizes diagnostic copies before publication; release request and
response bodies are omitted. Sensitive keys are masked (`[REDACTED]`), and
non-JSON strings have `Bearer` and URL query/userinfo tokens stripped via
`LikeRedaction.message`. Application responses remain usable.

Redaction does not encrypt caches or hide data from someone controlling the
device. The raw `LikePipeline` is an application data bus, not a safe export
stream. Unversioned historical logs are filtered from exports, not erased from
the filesystem. See [privacy behavior](site/content/privacy.md).

The optional [DevTool companion](https://github.com/AjayJasperJ/like_devtool)
provides request inspection, safe previews, queue recovery controls and synthetic
scenarios. Access depends on that repository's permissions; it is not bundled
into the core dependency. Integrate a compatible version only in development.

`MockController`, `MockRule` and `LikeMockScenario` support persisted synthetic
responses, latency, bounded uses, failures and recovery presets. For example:

```dart
await LikeMockScenario.failureThenSuccess('/products', status: 429).install();
```

Scenario installation is disabled in release builds. Use synthetic data and
`exportSafe()` when sharing scenarios; do not include real credentials.

Optional typed generation is documented in [OpenAPI generation](site/content/openapi.md).
Unsupported schema shapes are rejected; this is not a complete OpenAPI implementation.

## 8. Media and uploads

- **Images:** `LikeCacheImage` supplies placeholders/error widgets over managed
  caching. `AppCacheManager` stores image bytes unchanged and supports pruning
  and explicit clearing. These caches are not encrypted. Review URL normalization
  before using account-sensitive image URLs.
- **Multipart:** `client.multipart(...)` supports form fields/files; native file
  paths are not available on web. Use browser-compatible file bytes and an
  explicit replay policy for uploads that must survive offline recovery.

## Complete example apps

| App           | State owner               | Source                                        |
| ------------- | ------------------------- | --------------------------------------------- |
| Provider shop | ChangeNotifier / Provider | [examples/provider_app](examples/provider_app) |
| Riverpod shop | Riverpod Notifier         | [examples/riverpod_app](examples/riverpod_app) |
| BLoC shop     | Cubit / BlocBuilder       | [examples/bloc_app](examples/bloc_app)         |

All three use [DummyJSON](https://dummyjson.com) without an internal server or
secret API key. The public demo account is **emilys / emilyspass**.

Browse → search/paging → product details → sign in → persistent account-scoped
cart → quantity changes → simulated checkout/receipt → sign out.

Each app includes restore/refresh, retry, slow-connection hints and safe
diagnostics. Tokens use secure storage; carts use Hive. DummyJSON writes are
simulated: checkout does not charge money or create a real purchase.

```sh
cd examples/provider_app # or riverpod_app / bloc_app
flutter pub get
flutter run
flutter run -d chrome
flutter test
flutter build web --release
flutter build apk --release
```

The [Public API shop apps workflow](https://github.com/AjayJasperJ/like/actions/workflows/shop-apps.yml) uploads
`like-provider-release-apk`, `like-riverpod-release-apk` and
`like-bloc-release-apk`, plus web builds. Download artifacts from a successful
[Actions run](https://github.com/AjayJasperJ/like/actions/workflows/shop-apps.yml).
APKs are retained for seven days and use test signing for evaluation. Production
store builds need your own protected signing configuration.

An `apps-v*` tag publishes the three APK assets to a GitHub release after its
checks pass. Package publication uses a separate `v<version>` workflow and
requires the owner to configure pub.dev automated publishing. Merging a PR does
not publish a package or create a tagged release. See [release setup](site/content/releases.md).

The legacy [example/](example) app and [server/](server) remain available for
additional integration demonstrations; they are not required by the three shops.

## Platform support and testing

| Target                  | Repository verification                                                                                                                                                    |
| ----------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Web (Dart2JS)           | Headless Chrome HTTP/model/widget flows, browser storage tests and release compilation                                                                                     |
| Web (WASM / Skwasm)     | Network-only mode supported when `LikeService.init` degrades unavailable Hive storage (`LikeService.storageStatus`); `hive 2.2.3` persistence is not WASM-compatible |
| Android                 | Native build, emulator UI flows and live production-repository integration                                                                                                 |
| iOS                     | Simulator build, isolated UI flows and live production-repository integration                                                                                              |
| Linux / macOS / Windows | Host VM tests and native example compilation                                                                                                                               |

These levels are different: compilation does not prove every plugin works on a
physical device, and Chrome Dart2JS coverage does not establish WASM or
Safari/Firefox parity. Browser CORS, TLS, storage quotas, non-persistent web
image caching, and background timer limits still apply.
Native certificate pinning cannot override browser certificate policy.

CI tests minimum Flutter 3.44.0 separately from current stable. Device jobs use
bounded startup recovery only before tests connect; assertion failures are not
retried. Temporary downloaded SDKs/dependency caches are cleaned at completion,
with one-hour job limits and disposable hosted runners.

For local core validation:

```sh
flutter pub get
flutter test
cd server && dart pub get && cd ..
cd example && flutter pub get && cd ..
flutter analyze
```

Root analysis includes the legacy server tests: resolve dependencies in `server/`
and `example/` first, as CI does. Full browser HTTP tests also require the local
fixture from `tool/browser_test_server.py`; follow [the testing guide](site/content/testing.md) for the complete command sequence.

Import `package:like/testing.dart` in tests to access transport adapters, cache,
queue, registry and pipeline boundaries without private `src/` imports. Prefer
injected fakes for unit tests and controlled adapters/fixtures for transport tests.

## Developer resources and contributing

Read the full interactive documentation at **[ajayjasperj.github.io/like](https://ajayjasperj.github.io/like/)**.

### For app developers

Keep network calls in a service or repository and inject `LikeHttpClient` (or a
scoped client) into that layer. LIKE does not require a specific state-management
package. Start with the profile table above, then use the auth, cache, and offline
sections for the behavior your app needs.

### For maintainers and contributors

The package boundary and source map are documented in [architecture](site/content/architecture.md).
Use [the pipeline guide](site/content/pipeline.md) to check interceptor ordering,
and [the testing guide](site/content/testing.md) for local, browser, and fixture
commands. Prefer adding a focused regression test beside the code path you change.

For changes to `like_core`, `like_lite`, or `like_basic`, run the corresponding
profile fixture’s analyzer and tests; the [profile workflow](https://github.com/AjayJasperJ/like/actions/workflows/like-profile-apps.yml)
also builds Lite, Basic, and Full Android arm64 APKs.

| Guide                                                             | What it covers                                                        |
| ----------------------------------------------------------------- | --------------------------------------------------------------------- |
| [Live Documentation Site](https://ajayjasperj.github.io/like/)     | Complete guides, search, API reference, and agent Markdown            |
| [Documentation website source](site/README.md)                     | Build, preview and publish the human/agent guide site                 |
| [Architecture and source map](site/content/architecture.md)        | Responsibilities, implementation paths and tests                      |
| [State management](documents/state_management.md)                  | Provider, Riverpod, Cubit and other integration patterns              |
| [Client-only with Cubit](site/content/client-only.md)             | Using `LikeClient`, cache & offline queue without `LikeQuery`         |
| [LikeChangeNotifier](documents/like_change_notifier.md)            | Keyed/field state, custom models, maps, and pagination                |
| [Cursor pagination](documents/cursor_pagination.md)                | Cursor-based feeds with `LikePagedQuery` and `LikeChangeNotifier` |
| [Screen visibility &amp; recovery](documents/like_screen_mixin.md) | `LikeScreenMixin`, `likeRouteObserver`, and deferred recovery     |
| [Multiple clients](documents/multi_client_support.md)              | Scoped clients and per-request policies                               |
| [Interceptor pipeline](site/content/pipeline.md)                   | Actual request/response ordering                                      |
| [Privacy and platforms](site/content/privacy.md)                   | Redaction, quality measurements and platform constraints              |
| [OpenAPI generation](site/content/openapi.md)                      | Supported schema subset and generated policies                        |
| [CI troubleshooting](site/content/ci-history.md)                   | Diagnosed runner failures and verification                            |
| [Releases](site/content/releases.md)                               | Publishing identity, versions and APK artifacts                       |

Redis belongs behind your HTTP API if your backend needs it; it is not a mobile
state-management layer or a bundled LIKE backend dependency. GetX, MobX and Redux
integration patterns are documented, but dedicated example apps/adapters are
currently provided for Provider, Riverpod and Cubit.

Report reproducible bugs in [this repository&#39;s issues](https://github.com/AjayJasperJ/like/issues).
See [CONTRIBUTING.md](CONTRIBUTING.md) for contribution guidelines and
[LICENSE](LICENSE) for the MIT license.
