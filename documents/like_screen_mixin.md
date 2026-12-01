# `LikeScreenMixin` Guide: Screen Visibility & Connectivity

`LikeScreenMixin<T extends StatefulWidget> on State<T> implements RouteAware` is a unified screen-level `State` mixin combining route/tab visibility tracking with connectivity and origin-reachability callbacks.

---

## 1. Setup `likeRouteObserver`

Register the global `likeRouteObserver` in `MaterialApp.navigatorObservers` or `GoRouter.observers` so route pushes and pops update screen visibility automatically:

```dart
// MaterialApp
MaterialApp(
  navigatorObservers: [likeRouteObserver],
  home: const FeedScreen(),
);

// GoRouter (including StatefulShellRoute.indexedStack)
final router = GoRouter(
  observers: [likeRouteObserver],
  routes: [
    StatefulShellRoute.indexedStack(
      // ...
    ),
  ],
);
```

---

## 2. Screen Lifecycle: `initState`, `onVisibilityChanged`, `onRecover`

`LikeScreenMixin` separates initial launch, viewport return, and network recovery so APIs are never called twice on mount:

1. **`initState()`** — run initial launch API calls (`onVisibilityChanged(true)` is suppressed on initial mount).
2. **`onVisibilityChanged(bool visible)`** — runs when returning to the viewport (tab switch or route pop) to retry failed or empty API calls.
3. **`onRecover()`** — runs when internet/server reachability is restored while visible (or upon returning to the screen when `deferRecoveryUntilVisible` is `true`).

```dart
import 'package:flutter/material.dart';
import 'package:like/like.dart';

class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen>
    with LikeScreenMixin<FeedScreen> {
  @override
  void initState() {
    super.initState();
    // 1. Initial launch API calls.
    context.read<FeedProvider>().loadInitial();
  }

  @override
  void onVisibilityChanged(bool visible) {
    if (!visible) return;
    // 2. Returned to viewport (tab switch or route pop):
    //    handle failed or empty API calls.
    context.read<FeedProvider>().fetchIfFailedOrEmpty();
  }

  @override
  Future<void> onRecover() async {
    // 3. Connectivity restored while visible (or upon returning to this screen):
    //    load fresh data. (onVisibilityChanged(true) does NOT fire here.)
    await context.read<FeedProvider>().refreshFromApi();
  }

  @override
  void onOffline() {
    // Optional: show an offline banner or toast.
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        // Rebuild only this widget when isOnline changes (no setState on screen).
        title: ValueListenableBuilder<bool>(
          valueListenable: onlineListenable,
          builder: (context, online, _) {
            return Text(online ? 'Feed' : 'Feed (Offline)');
          },
        ),
      ),
      body: const SizedBox(),
    );
  }
}
```

---

## 3. Tabs & `IndexedStack` (`TickerMode` + `notifyVisibility`)

`StatefulShellRoute.indexedStack` and `IndexedStack` with `TickerMode` are tracked automatically via `TickerMode.of(context)` in `didChangeDependencies()`.

For custom tab containers that do not toggle `TickerMode`, call `notifyVisibility(bool visible)` through `LikeScreenController` (which exposes only the allowed screen controls and hides `RouteAware` / lifecycle internals):

```dart
final LikeScreenController? controller = childStateKey.currentState;
controller?.notifyVisibility(isActiveTab);
```

`isCurrentlyVisible` checks route visibility, `TickerMode.of(context)`, attached non-empty `RenderBox` size, and `Offstage`.

---

## 4. Deferred Recovery

`deferRecoveryUntilVisible` defaults to `true`: if an origin drops and recovers while the screen is covered or hidden, `onConnectivityRestored`, `onRecover`, and `onVisibleRestored(true)` are queued and run post-frame as soon as `isCurrentlyVisible` becomes `true`.

---

## 5. Complete `LikeScreenMixin` API Reference

### Configuration Getters (Override)
| Getter | Default | Purpose |
|---|---|---|
| `deferRecoveryUntilVisible` | `true` | Queue offscreen origin restorations until the screen becomes visible |

### Status Getters
| Getter | Type | Purpose |
|---|---|---|
| `onlineListenable` | `ValueListenable<bool>` | Emits `isOnline` updates for `ValueListenableBuilder` without `setState` |
| `isOnline` | `bool` | Combined `isInternetConnected && isServerAvailable` |
| `isInternetConnected` | `bool` | Active network interface and internet reachability |
| `isServerAvailable` | `bool` | Reachability of the primary configured server origin |
| `isCurrentlyVisible` | `bool` | Whether the widget is visible (route, `TickerMode`, `RenderBox`, `Offstage`) |

### Lifecycle Callbacks (Override)
| Callback | When It Fires |
|---|---|
| `onVisibilityChanged(bool visible)` | Route, `TickerMode`, or `notifyVisibility` visibility changes (suppressed on initial mount) |
| `onConnectivityChanged(bool isOnline)` | Combined `isOnline` status changes |
| `onOnline()` | Transition from offline to online |
| `onOffline()` | Transition from online to offline |
| `onOriginTransition(LikeConnectivityTransition transition)` | Any origin reachability transition |
| `onConnectivityRestored(LikeConnectivityTransition transition)` | Origin transitions from unavailable to available (respecting `deferRecoveryUntilVisible`) |
| `onRecover()` | Custom recovery hook invoked alongside `onConnectivityRestored` |
| `onVisibleRestored(bool restored)` | Invoked on origin restoration when visible (or upon return); mutually exclusive with `onVisibilityChanged(true)` |

### Imperative Methods
| Method | Purpose |
|---|---|
| `notifyVisibility(bool visible)` | Manually update visibility for `IndexedStack` / tab containers |
| `checkConnectivity({bool force = false})` | Trigger a connectivity check via `LikeConnectivityManager` |
| `checkServerReachability(String serverUrl, {bool force = false})` | Trigger an origin reachability check for `serverUrl` |
