# `LikeChangeNotifier` Guide: Custom Models, Custom Maps & Pagination

`LikeChangeNotifier` is a lightweight `ChangeNotifier` mixin for managing `LikeStateResponse<T>` and `LikePaginatedResponse<T>` with automatic `CancelToken` rotation, silent cancellation handling, `ars.skip` / `ars.refresh` / `ars.checkAvailability`, SWR background revalidation, keyed state maps (`keyedResponses` & `keyedPaginatedResponses`), and `reset()` / `dispose()` cleanup.

---

## 1. Custom Model Example

```dart
class PostModel {
  final String id;
  final String title;

  const PostModel({required this.id, required this.title});

  factory PostModel.fromJson(dynamic raw) {
    final json = raw as Map<String, dynamic>;
    return PostModel(
      id: json['id'].toString(),
      title: json['title'] as String? ?? '',
    );
  }
}
```

---

## 2. Storing Custom Models & Custom Maps in `LikeChangeNotifier` (Keyed Style)

Use `stateOf<T>(key)` + `load<T>` for any custom model or custom `Map<K, V>`, and `pagedOf<T>(key)` + `loadPaged<T>` / `loadCursor<T>` for paginated lists:

```dart
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:like/like.dart';

class FeedProvider extends ChangeNotifier with LikeChangeNotifier {
  final LikeHttpClient _http;
  FeedProvider(this._http);

  // 1. Custom model snapshot by key
  LikeStateResponse<PostModel> postResponse(String postId) =>
      stateOf<PostModel>('post:$postId');
  // 2. Custom Map snapshot by key (e.g. dashboard counters or grouped items)
  LikeStateResponse<Map<String, dynamic>> get statsMapResponse =>
      stateOf<Map<String, dynamic>>('dashboard_stats');

  LikeStateResponse<Map<String, List<PostModel>>> get groupedPostsResponse =>
      stateOf<Map<String, List<PostModel>>>('grouped_posts');

  // 3. Paginated custom model snapshot by key
  LikePaginatedResponse<PostModel> feedResponse(String category) =>
      pagedOf<PostModel>('feed:$category', pageSize: 20);

  // 4. Optional local custom map alongside keyed states
  final Map<String, PostModel> _pinnedById = {};
  Map<String, PostModel> get pinnedById => Map.unmodifiable(_pinnedById);

  Future<void> loadPost(String postId, {bool forceRefresh = false}) {
    return load<PostModel>(
      key: 'post:$postId',
      ars: LikeARS(skip: !forceRefresh, checkAvailability: true),
      action: (ct, ars) => _http
          .get('/posts/$postId', cancelToken: ct, ars: ars)
          .mapSync(PostModel.fromJson),
    );
  }

  Future<void> loadStatsMap() {
    return load<Map<String, dynamic>>(
      key: 'dashboard_stats',
      action: (ct, ars) => _http
          .get('/stats', cancelToken: ct, ars: ars)
          .mapSync((data) => Map<String, dynamic>.from(data as Map)),
    );
  }

  Future<void> loadGroupedPosts() {
    return load<Map<String, List<PostModel>>>(
      key: 'grouped_posts',
      action: (ct, ars) => _http
          .get('/posts/grouped', cancelToken: ct, ars: ars)
          .mapSync((raw) {
            final map = raw as Map<String, dynamic>;
            return map.map(
              (group, items) => MapEntry(
                group,
                (items as List)
                    .map(PostModel.fromJson)
                    .toList(growable: false),
              ),
            );
          }),
    );
  }

  /// Cursor-based pagination
  Future<void> loadCategoryFeed(String category, {bool refresh = false}) {
    return loadCursor<PostModel>(
      key: 'feed:$category',
      pageSize: 20,
      refresh: refresh,
      action: (cursor, limit, ct) => _http
          .get(
            '/posts',
            query: {
              'category': category,
              'limit': limit,
              if (cursor != null) 'cursor': cursor,
            },
            cancelToken: ct,
          )
          .mapSync((raw) {
            final json = raw as Map<String, dynamic>;
            return PaginationTool<PostModel>(
              cursorBased: true,
              cursor: json['currentCursor'] as String?,
              nextCursor: json['nextCursor'] as String?,
              hasNextOverride: json['loadMore'] as bool?,
              listData: (json['items'] as List? ?? const [])
                  .map(PostModel.fromJson)
                  .toList(growable: false),
            );
          }),
    );
  }

  /// Page/offset-based pagination
  Future<void> loadCategoryFeedByOffset(
    String category, {
    int page = 1,
    bool refresh = false,
  }) {
    return loadPaged<PostModel>(
      key: 'feed:$category',
      page: refresh ? 1 : page,
      pageSize: 20,
      refresh: refresh,
      action: (p, limit, ct) {
        final offset = (p - 1) * limit;
        return _http
            .get(
              '/posts',
              query: {
                'category': category,
                'offset': offset,
                'limit': limit,
              },
              cancelToken: ct,
            )
            .mapSync((raw) {
              final json = raw as Map<String, dynamic>;
              return PaginationTool<PostModel>(
                page: p,
                contentLimit: limit,
                totalContent: json['total'] as int?,
                hasNextOverride: json['hasMore'] as bool?,
                listData: (json['items'] as List? ?? const [])
                    .map(PostModel.fromJson)
                    .toList(growable: false),
              );
            });
      },
    );
  }

  void pinPost(PostModel post) {
    _pinnedById[post.id] = post;
    notifyListeners();
  }

  /// Reset one key or all keyed & paginated states back to idle
  void resetKey(Object key) => reset(key);

  void resetAll() {
    _pinnedById.clear();
    reset();
  }
}
```

---

## 3. Observing `LikeChangeNotifier` in Flutter UI

Use `LikeBuilder<T>` (or `LikeSliverBuilder<T>`) with `observe:` pointing to `stateOf<T>(key)`, and `LikeInfiniteScroll` for paginated lists:

```dart
// Observing a custom model by key with LikeBuilder
LikeBuilder<PostModel>(
  observe: () => provider.postResponse('42'),
  onLoading: () => const CircularProgressIndicator(),
  onSuccess: (post, isRefreshing, isFromSWR) => Text(post.title),
  onError: (err) => Text(err.message),
)

// Observing a custom Map by key
LikeBuilder<Map<String, dynamic>>(
  observe: () => provider.statsMapResponse,
  onSuccess: (stats, _, _) => Text('Total: ${stats['total'] ?? 0}'),
)

// Observing paginated feed with LikeInfiniteScroll + LikeBuilder
Selector<FeedProvider, LikePaginatedResponse<PostModel>>(
  selector: (_, p) => p.feedResponse('news'),
  builder: (context, feedState, _) => LikeBuilder<List<PostModel>>(
    observe: () => feedState.response,
    onLoading: () => const CircularProgressIndicator(),
    onSuccess: (items, isRefreshing, _) => LikeInfiniteScroll(
      hasMore: feedState.hasMore &&
          !feedState.isLoadingMore &&
          feedState.loadMoreError == null,
      onLoadMore: () => provider.loadCategoryFeed('news'),
      child: ListView.builder(
        itemCount: items.length,
        itemBuilder: (_, i) => Text(items[i].title),
      ),
    ),
  ),
)

// Resetting a single key or all keys back to idle
provider.reset('feed:news');
provider.reset();
```

---

## 4. Direct Field-Based `LikeStateResponse<T>` Support

If you prefer plain immutable `LikeStateResponse<T>` or `LikePaginatedResponse<T>` fields instead of `keyedResponses` / `keyedPaginatedResponses`, use `run`, `runState`, `runPaged`, or `runCursor`:

```dart
class ProfileProvider extends ChangeNotifier with LikeChangeNotifier {
  final LikeHttpClient _http;
  ProfileProvider(this._http);

  LikeStateResponse<PostModel> featured = LikeStateResponse.idle();

  Future<void> loadFeatured({bool refresh = false}) {
    return run<PostModel>(
      key: 'featured',
      state: featured,
      ars: LikeARS(refresh: refresh, skip: !refresh),
      onUpdate: (next) => featured = next, // run calls notifyListeners()
      action: (ct, ars) => _http
          .get('/posts/featured', cancelToken: ct, ars: ars)
          .mapSync(PostModel.fromJson),
    );
  }
}
```

---

## 5. Complete `LikeChangeNotifier` API Reference

### Keyed Maps & Accessors

| Member                         | Kind   | Purpose                                                          |
| ------------------------------ | ------ | ---------------------------------------------------------------- |
| `keyedResponses`             | Getter | Unmodifiable `Map<Object, LikeStateResponse<dynamic>>`         |
| `keyedPaginatedResponses`    | Getter | Unmodifiable `Map<Object, LikePaginatedResponse<dynamic>>`     |
| `stateOf<T>(key)`            | Method | Get or initialize a `LikeStateResponse<T>` by key              |
| `putState<T>(key, response)` | Method | Store a `LikeStateResponse<T>` by key and notify listeners     |
| `pagedOf<T>(key)`            | Method | Get or initialize a `LikePaginatedResponse<T>` by key          |
| `putPaged<T>(key, response)` | Method | Store a `LikePaginatedResponse<T>` by key and notify listeners |

### Fetching & Orchestration

| Method            | Target Type                                                                                            |
| ----------------- | ------------------------------------------------------------------------------------------------------ |
| `load<T>`       | Keyed entry in `keyedResponses` (unwraps `LikeApiResult<T>`)                                       |
| `loadState<T>`  | Keyed entry in `keyedResponses` (`LikeStateResponse<T>`)                                           |
| `loadPaged<T>`  | Keyed entry in `keyedPaginatedResponses` (page-based)                                                |
| `loadCursor<T>` | Keyed entry in `keyedPaginatedResponses` (cursor-based)                                              |
| `run<T>`        | Direct `LikeStateResponse<T>` field (unwraps `LikeApiResult<T>`)                                   |
| `runState<T>`   | Direct `LikeStateResponse<T>` field (`key:` or explicit `ct:` / `onRotate:` / `isObsolete:`) |
| `runPaged<T>`   | Direct `LikePaginatedResponse<T>` field (page-based)                                                 |
| `runCursor<T>`  | Direct `LikePaginatedResponse<T>` field (cursor-based)                                               |

### Lifecycle & Cancellation

| Method                                | Purpose                                                                  |
| ------------------------------------- | ------------------------------------------------------------------------ |
| `reset([key, message])`             | Reset one key (or all keyed states) to `idle` and cancel tokens        |
| `cancel(cancelToken, [message])`    | Cancel a `CancelToken` if active                                       |
| `nextToken(cancelToken, [message])` | Cancel previous `CancelToken` and return a fresh `CancelToken`       |
| `dispose()`                         | Cancel all active tokens, clear keyed maps, and call `super.dispose()` |

### Matching UI Widgets

| Widget                                        | Input                                                                        |
| --------------------------------------------- | ---------------------------------------------------------------------------- |
| `LikeBuilder<T>` / `LikeSliverBuilder<T>` | Closure `observe:` returning `LikeStateResponse<T>`                      |
| `LikeInfiniteScroll`                        | `hasMore`, `threshold`, `onLoadMore` from `LikePaginatedResponse<T>` |
| `LikeWhen`                                  | Exhaustive pattern matching on `LikeStateResponse<T>`                      |

---

## 6. Replaced Method Names (Old → New)

| Old Name                                          | New Name       | Notes                                                          |
| ------------------------------------------------- | -------------- | -------------------------------------------------------------- |
| `getResponseByKey`                              | `stateOf`    | Read/init keyed `LikeStateResponse<T>`                       |
| `setResponseByKey`                              | `putState`   | Store keyed `LikeStateResponse<T>`                           |
| `getPaginatedResponseByKey`                     | `pagedOf`    | Read/init keyed `LikePaginatedResponse<T>`                   |
| `setPaginatedResponseByKey`                     | `putPaged`   | Store keyed `LikePaginatedResponse<T>`                       |
| `fetchResponseResultByKey`                      | `load`       | Keyed fetch unwrapping `LikeApiResult<T>`                    |
| `fetchResponseByKey`                            | `loadState`  | Keyed fetch returning `LikeStateResponse<T>`                 |
| `fetchPaginatedResponseByKey`                   | `loadPaged`  | Keyed page-based pagination                                    |
| `fetchPaginatedCursorResponseByKey`             | `loadCursor` | Keyed cursor-based pagination                                  |
| `fetchResponseResult` / `fetcherResult`       | `run`        | Merged field-based & low-level `LikeApiResult<T>` runner     |
| `fetchResponse` / `fetcher`                   | `runState`   | Merged field-based & low-level `LikeStateResponse<T>` runner |
| `fetchPaginatedResponse` / `paginatedFetcher` | `runPaged`   | Field-based page pagination                                    |
| `fetchPaginatedCursorResponse`                  | `runCursor`  | Field-based cursor pagination                                  |
| `toInitState`                                   | `reset`      | Reset one key (or all) to `idle`                             |
| `cancelTokenNow`                                | `cancel`     | Cancel an active `CancelToken`                               |
| `newCT`                                         | `nextToken`  | Cancel old & create a fresh `CancelToken`                    |
