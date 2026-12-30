/// Explicit per-request cache behavior.
enum LikeCachePolicy {
  networkOnly,
  cacheOnly,
  cacheFirst,
  networkFirst,
  staleWhileRevalidate,
  cacheIfOffline,
  noStore,
}
