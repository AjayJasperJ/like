# Cursor Pagination & Load-More (`like` v2.7.0)

This guide shows how to wire cursor-based pagination and load-more UI states using `PaginationTool<T>` with either **`LikePagedQuery<T>`** (standalone `ValueNotifier`) or **`LikeChangeNotifier` + `LikePaginatedResponse<T>`** when your API:

- **Accepts** `cursor` (optional on the first page) and `limit` as inputs.
- **Returns** `currentCursor`, `nextCursor`, a `loadMore` boolean, and the page `items`.

---

## 1. Model the API Response with `PaginationTool<T>`

Extend `PaginationTool<T>` in your response model and map:

- `cursor` ← API's current cursor
- `nextCursor` ← API's next cursor
- `hasNextOverride` ← API's `loadMore` boolean
- `cursorBased: true`
- `listData` ← parsed items list

```dart
import 'package:like/like.dart';

class PostItem {
  final String id;
  final String title;

  const PostItem({required this.id, required this.title});

  factory PostItem.fromJson(Map<String, dynamic> json) => PostItem(
    id: json['id'].toString(),
    title: json['title'] as String? ?? '',
  );
}

class CursorPostsResponse extends PaginationTool<PostItem> {
  const CursorPostsResponse({
    required super.listData,
    super.cursor,
    super.nextCursor,
    super.hasNextOverride,
    super.contentLimit,
  }) : super(cursorBased: true);

  factory CursorPostsResponse.fromJson(dynamic raw) {
    final json = raw as Map<String, dynamic>;
    final rawItems = (json['items'] as List? ?? const <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .map(PostItem.fromJson)
        .toList(growable: false);

    return CursorPostsResponse(
      listData: rawItems,
      cursor: json['currentCursor'] as String?,
      nextCursor: json['nextCursor'] as String?,
      hasNextOverride: json['loadMore'] as bool?,
      contentLimit: json['limit'] as int?,
    );
  }
}
```

> **Note:** Setting `hasNextOverride` to your API's `loadMore` boolean makes `hasMore` use that flag directly. If `nextCursor` repeats `cursor`, both `LikePagedQuery` and `LikePaginatedResponse` automatically stop pagination to prevent infinite loops.

---

## 2. Option A: Standalone `LikePagedQuery<T>` (Recommended)

`LikePagedQuery<T>` is a `ValueNotifier<LikePageSnapshot<T>>` with built-in item deduplication by `identity`, `CancelToken` cancellation on `refresh()`, and per-page cursor retention for `retryFailedPage()`.

```dart
import 'package:flutter/material.dart';
import 'package:like/like.dart';

class PostFeedPagedScreen extends StatefulWidget {
  final LikeHttpClient http;

  const PostFeedPagedScreen({super.key, required this.http});

  @override
  State<PostFeedPagedScreen> createState() => _PostFeedPagedScreenState();
}

class _PostFeedPagedScreenState extends State<PostFeedPagedScreen> {
  late final LikePagedQuery<PostItem> _query;

  @override
  void initState() {
    super.initState();
    _query = LikePagedQuery<PostItem>(
      pageSize: 20,
      identity: (item) => item.id,
      action: (page, cursor, cancelToken) async {
        final result = await widget.http.get(
          '/posts',
          cancelToken: cancelToken,
          query: <String, dynamic>{
            'limit': 20,
            if (cursor != null && cursor.isNotEmpty) 'cursor': cursor,
          },
        );
        return result.map((res) => CursorPostsResponse.fromJson(res.data));
      },
    )..refresh();
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<LikePageSnapshot<PostItem>>(
      valueListenable: _query,
      builder: (context, snapshot, _) {
        if (snapshot.loading && snapshot.items.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.error != null && snapshot.items.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(snapshot.error!.message),
                ElevatedButton(
                  onPressed: _query.refresh,
                  child: const Text('Retry'),
                ),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: _query.refresh,
          child: LikeInfiniteScroll(
            hasMore: snapshot.hasMore && !snapshot.loading && snapshot.error == null,
            onLoadMore: _query.loadNext,
            child: ListView.builder(
              itemCount: snapshot.items.length + 1,
              itemBuilder: (context, index) {
                if (index < snapshot.items.length) {
                  return ListTile(title: Text(snapshot.items[index].title));
                }
                if (snapshot.loading) {
                  return const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snapshot.error != null) {
                  return TextButton(
                    onPressed: _query.retryFailedPage,
                    child: Text('Load more failed (${snapshot.error!.message}). Tap to retry'),
                  );
                }
                return snapshot.hasMore
                    ? TextButton(
                        onPressed: _query.loadNext,
                        child: const Text('Load more'),
                      )
                    : const Padding(
                        padding: EdgeInsets.all(16),
                        child: Center(child: Text('End of feed')),
                      );
              },
            ),
          ),
        );
      },
    );
  }
}
```

---

## 3. Option B: `LikeChangeNotifier` + `LikePaginatedResponse<T>`

If you manage state with `LikeChangeNotifier`, use `loadCursor<T>(...)` and `pagedOf<T>('feed')`. `LikePaginatedResponse<T>` keeps page 1 in `feed.response` and page 2+ in `feed.loadMoreResponse`, so a failed load-more never clears existing items.

```dart
import 'package:flutter/foundation.dart';
import 'package:like/like.dart';

class PostFeedController extends ChangeNotifier with LikeChangeNotifier {
  final LikeHttpClient _http;
  static const _feedKey = 'posts_feed';

  PostFeedController(this._http);

  LikePaginatedResponse<PostItem> get feed =>
      pagedOf<PostItem>(_feedKey, pageSize: 20);

  Future<LikeApiResult<CursorPostsResponse>> _fetchPage(
    String? cursor,
    int limit,
    CancelToken ct,
  ) async {
    final result = await _http.get(
      '/posts',
      cancelToken: ct,
      query: <String, dynamic>{
        'limit': limit,
        if (cursor != null && cursor.isNotEmpty) 'cursor': cursor,
      },
    );
    return result.map((res) => CursorPostsResponse.fromJson(res.data));
  }

  /// Initial load or pull-to-refresh (pass `refresh: true` to reset cursor).
  Future<LikePaginatedResponse<PostItem>> loadInitial({bool refresh = false}) {
    return loadCursor<PostItem>(
      key: _feedKey,
      pageSize: 20,
      refresh: refresh,
      action: _fetchPage,
    );
  }

  /// Appends the next slice using `feed.nextCursor`.
  /// Automatically no-ops if `!feed.hasMore` or `feed.isLoadingMore`.
  Future<void> loadMore() async {
    if (!feed.hasMore || feed.isLoadingMore) return;
    await loadCursor<PostItem>(
      key: _feedKey,
      pageSize: 20,
      action: _fetchPage,
    );
  }
}
```

### Useful getters on `LikePaginatedResponse<T>`

| Getter                    | Purpose                                                                      |
| ------------------------- | ---------------------------------------------------------------------------- |
| `feed.items`            | Merged list of all loaded pages                                              |
| `feed.currentCursor`    | Cursor of the most recently loaded page                                      |
| `feed.nextCursor`       | Cursor token for the next page                                               |
| `feed.hasMore`          | `true` when `loadMore` / `nextCursor` indicates another page           |
| `feed.isLoadingMore`    | `true` while `loadMoreResponse` is loading or refreshing                 |
| `feed.loadMoreError`    | `LikeError` from a failed load-more call (without clearing existing items) |
| `feed.response`         | `LikeStateResponse<List<T>>` for primary list state                        |
| `feed.loadMoreResponse` | `LikeStateResponse<List<T>>` dedicated to footer loading/error UI          |

### Render with `LikeBuilder<List<T>>` + `LikeInfiniteScroll`

```dart
import 'package:flutter/material.dart';
import 'package:like/like.dart';

class PostFeedScreen extends StatefulWidget {
  final PostFeedController controller;

  const PostFeedScreen({super.key, required this.controller});

  @override
  State<PostFeedScreen> createState() => _PostFeedScreenState();
}

class _PostFeedScreenState extends State<PostFeedScreen> {
  @override
  void initState() {
    super.initState();
    widget.controller.loadInitial();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final feed = widget.controller.feed;

        return RefreshIndicator(
          onRefresh: () => widget.controller.loadInitial(refresh: true),
          child: LikeBuilder<List<PostItem>>(
            observe: () => feed.response,
            onLoading: () => const Center(child: CircularProgressIndicator()),
            onError: (error) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(error.message),
                  ElevatedButton(
                    onPressed: () => widget.controller.loadInitial(refresh: true),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
            onSuccess: (items, isRefreshing, isSWR) {
              return LikeInfiniteScroll(
                hasMore: feed.hasMore &&
                    !feed.isLoadingMore &&
                    feed.loadMoreError == null,
                onLoadMore: widget.controller.loadMore,
                child: ListView.builder(
                  itemCount: items.length + 1,
                  itemBuilder: (context, index) {
                    if (index < items.length) {
                      return ListTile(title: Text(items[index].title));
                    }

                    // Footer driven by feed.loadMoreResponse
                    return LikeBuilder<List<PostItem>>(
                      observe: () => feed.loadMoreResponse,
                      onIdle: () => feed.hasMore
                          ? TextButton(
                              onPressed: widget.controller.loadMore,
                              child: const Text('Load more'),
                            )
                          : const SizedBox.shrink(),
                      onLoading: () => const Padding(
                        padding: EdgeInsets.all(16),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                      onError: (error) => Padding(
                        padding: const EdgeInsets.all(16),
                        child: TextButton(
                          onPressed: widget.controller.loadMore,
                          child: Text(
                            'Load more failed (${error.message}). Tap to retry',
                          ),
                        ),
                      ),
                      onSuccess: (_, _, _) => feed.hasMore
                          ? TextButton(
                              onPressed: widget.controller.loadMore,
                              child: const Text('Load more'),
                            )
                          : const Padding(
                              padding: EdgeInsets.all(16),
                              child: Center(child: Text('End of feed')),
                            ),
                    );
                  },
                ),
              );
            },
          ),
        );
      },
    );
  }
}
```
