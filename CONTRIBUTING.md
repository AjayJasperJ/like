![LIKE Banner](https://raw.githubusercontent.com/AjayJasperJ/like/29666f892b0f28c3b97686a5ed1db6e26b6da512/assets/banner_2.png)

# Contributing to LIKE 🚀

Thank you for contributing to the **Link Intelligent Kernel Engine (LIKE)**. To maintain the architectural standards, reliability, and $O(1)$ performance of this offline-first Flutter networking package, please follow these guidelines.

---

## 🏗️ Design Philosophy

1. **Strict 4-Tier Separation**:
   * **UI Layer**: Presentation only (`LikeBuilder`, `LikeSliverBuilder`, `LikeInfiniteScroll`, `LikeWhen`).
   * **State Layer**: State holding and asynchronous orchestration (`ChangeNotifier` + `LikeChangeNotifier`, Riverpod, BLoC/Cubit, or `LikeQuery` / `LikePagedQuery`).
   * **Repository Layer**: Business mapping, query building, and thin forwarding.
   * **Service / Client Layer**: Network client orchestration (`LikeHttpClient` / `LikeClient`, interceptors, caching).
2. **Context-Agnostic Core**: Keep core engine logic fully decoupled from Flutter's `BuildContext` to guarantee pure unit-testability. Keep UI-level side effects in widgets or application-owned callbacks.
3. **L1 · L2 · SWR Caching**: Respect the multi-tier caching system (L1 RAM → L2 Hive Box → background SWR revalidation → ETag/304 negotiation) and tag-based invalidation (`cacheTags` / `invalidates`).
4. **No Main-Thread Jank**: Delegate large payload parsing to background isolates using `.mapAsync()` or `LikeMapper.map()` (controlled by `LikeConstants.computeThreshold`).
5. **Immutable State Snapshots**: Never expose raw mutable state from notifiers to the UI. Wrap state in `LikeStateResponse<T>` or `LikePaginatedResponse<T>` to handle `idle`, `loading`, `refreshing`, `staleWhileRevalidate`, `success`, `error`, and `exception` states cleanly.
6. **Offline-Resiliency**: Opt-in mutable endpoints (`POST`/`PUT`/`PATCH`/`DELETE`) with `offlineSync: true` must preserve session scope, idempotency keys, and safe replay semantics.
7. **Web Compatibility & Platform Isolation**: Maintain full compatibility across Web and native. Never import `dart:io` directly in shared code—use `if (dart.library.io)` conditional imports (`like_io_stub.dart`, `like_paths_stub.dart`, `like_ssl_stub.dart`) or `kIsWeb` guards.

---

## 📐 Architectural Contracts & Coding Standards

### 1. The Tiered Flow

* **Service**: Returns `Future<LikeApiResult<T>>` via `LikeHttpClient`.
* **Repository**: Performs JSON mapping (synchronously via `.mapSync()` or on a background isolate via `.mapAsync()`):
  ```dart
  Future<LikeApiResult<User>> getUser(String id, CancelToken ct) =>
      _service.getUser(id, ct).mapAsync(User.fromJson);
  ```
* **State Owner**: Uses `ChangeNotifier with LikeChangeNotifier` (or Riverpod / Cubit) to manage `LikeStateResponse<T>` / `LikePaginatedResponse<T>` snapshots.
* **UI**: Observes state using `LikeBuilder<T>`, `LikeSliverBuilder<T>`, `LikeInfiniteScroll`, or `LikeWhen<T>`.

### 2. The Gold Standard Notifier (`LikeChangeNotifier`)

New `ChangeNotifier` state owners should follow this pattern:

```dart
class UserNotifier extends ChangeNotifier with LikeChangeNotifier {
  final UserRepository _repo;
  UserNotifier(this._repo);

  LikeStateResponse<User> userState(String id) => stateOf<User>('user:$id');

  Future<void> loadUser(String id, {bool forceRefresh = false}) {
    return load<User>(
      key: 'user:$id',
      ars: LikeARS(skip: !forceRefresh, checkAvailability: true),
      action: (ct, ars) => _repo.getUser(id, ct),
    );
  }
}
```

> `LikeChangeNotifier` automatically rotates `CancelToken`s, cancels in-flight work on `dispose()`, and exposes `load`, `loadState`, `loadPaged`, `loadCursor`, `run`, `runState`, `runPaged`, and `runCursor`.

### 3. Reactive UI Widgets

Always leverage LIKE's widget suite:

* `LikeBuilder<T>`: Renders `LikeStateResponse<T>` snapshots via an `observe:` closure.
* `LikeSliverBuilder<T>`: Sliver equivalent for `CustomScrollView`.
* `LikeInfiniteScroll`: Lightweight scroll-threshold trigger for `LikePagedQuery` and `LikePaginatedResponse`.
* `LikeWhen<T>`: Pattern-matching shorthand on `LikeStateResponse<T>`.

---

## 🛠️ Development Standards

### 1. Code Style & Formatting

* Adhere to the [Official Effective Dart Style Guide](https://dart.dev/guides/language/effective-dart/style).
* Run `dart format .` before creating any commits.
* Run `dart analyze` to ensure zero warnings, hints, or lints are present in the project.

### 2. Strict API Documentation

* All public-facing API signatures (classes, mixins, constructors, methods, extension functions) **MUST** have complete, clear DartDoc comments (`///`).
* Config options must be added to `LikeConfig` with default values and detailed documentation.

### 3. Testing Requirements

* All new features and core bugs must be validated with tests inside `test/`.
* Cover both success cases ("happy path") and error paths (offline simulation, HTTP timeout, 401 token refresh failures, 500 status envelopes).
* Use `package:like/testing.dart`, `MockController` / `LikeMockScenario`, or injected `LikeHttpClient` fakes.

---

## 🚀 Contribution Workflow

1. **Sync**: Pull the latest code from `main`.
2. **Branch**: Create a descriptive feature branch:
   ```bash
   git checkout -b feat/add-lru-cache-pruning
   ```
3. **Format & Analyze**: Check formatting and static analysis:
   ```bash
   dart format --output=none --set-exit-if-changed .
   dart analyze
   ```
4. **Test**: Ensure all tests pass with no regressions:
   ```bash
   flutter test
   ```
5. **Submit PR**: Open a Pull Request on GitHub detailing the **What**, **Why**, and **How** of your changes.

---

## 🤝 Connect & Contribute

Support the project or reach out for collaboration:

* 📦 **pub.dev**: [pub.dev/packages/like](https://pub.dev/packages/like)
* 📖 **Documentation**: [ajayjasperj.github.io/like](https://ajayjasperj.github.io/like/)
* 🐛 **Issues**: [github.com/AjayJasperJ/like/issues](https://github.com/AjayJasperJ/like/issues)
* 💻 **GitHub**: [@AjayJasperJ](https://github.com/AjayJasperJ)
* 💼 **LinkedIn**: [Ajay Jasper J](https://in.linkedin.com/in/ajay-jasper-j-8563852b4)
* 📸 **Instagram**: [@ajayjasper.j](https://www.instagram.com/ajayjasper.j)
* ✉️ **Email**: [ajayjasperj@outlook.com](mailto:ajayjasperj@outlook.com)

*Created with ❤️ by Ajay Jasper J. and contributors.*
