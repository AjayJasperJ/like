# PaginatedResponseMapper

`PaginatedResponseMapper` runs page-based and cursor-based requests and emits immutable `LikePaginatedResponse<T>` snapshots through a callback. Your app owns the state and decides how changes trigger UI updates.

## Page-based requests

```dart
LikePaginatedResponse<Post> posts = LikePaginatedResponse<Post>.idle(pageSize: 20);

Future<void> loadFirstPage() async {
  posts = await PaginatedResponseMapper.run<Post>(
    previousState: posts,
    request: (page, limit) => api.getPosts(page: page, limit: limit),
    onStateChanged: (next) {
      posts = next;
      // Notify/emit/update your chosen state manager here.
    },
  );
}

Future<void> loadMore() async {
  posts = await PaginatedResponseMapper.run<Post>(
    previousState: posts,
    page: posts.currentPage + 1,
    request: (page, limit) => api.getPosts(page: page, limit: limit),
    onStateChanged: (next) {
      posts = next;
      notifyListeners();
    },
  );
}
```

The callback receives loading or refreshing, then success/error. Refresh retains prior items while fetching the new first page. A load-more error stays in `loadMoreResponse` and preserves loaded items.

## Cursor requests

```dart
Future<void> loadNextCursorPage() async {
  posts = await PaginatedResponseMapper.runCursor<Post>(
    previousState: posts,
    request: (cursor, limit) => api.getPosts(cursor: cursor, limit: limit),
    onStateChanged: (next) {
      posts = next;
      notifyListeners();
    },
  );
}
```

Pass `refresh: true` to restart cursor pagination from `initialCursor`.

## State-management adapters

Use the same callback with any state holder:

- **Provider / ChangeNotifier:** assign `next`, then call `notifyListeners()`.
- **Riverpod Notifier:** assign `state = next`.
- **Bloc / Cubit:** pass `emit` as `onStateChanged`.
- **ValueNotifier:** assign `notifier.value = next`.
- **StatefulWidget:** assign inside `setState` (check `mounted` for async work).

## Stale request protection

Use `isCurrent` to stop an obsolete request from overwriting newer state:

```dart
final requestGeneration = ++generation;
await PaginatedResponseMapper.run<Post>(
  previousState: posts,
  request: (page, limit) => api.getPosts(page: page, limit: limit),
  isCurrent: () => requestGeneration == generation,
  onStateChanged: (next) {
    posts = next;
    notifyListeners();
  },
);
```

The app owns the `LikePaginatedResponse<T>` instance. The mapper has no dependency on a state-management package.