import 'package:flutter/foundation.dart';
import 'package:like/src/core/like_constants.dart';

export 'package:like/src/services/app_cache_utils.dart';

/// Web/WASM-compatible [AppCacheManager] stub (browser HTTP cache handles caching).
class AppCacheManager {
  /// Cache namespace key matching the native manager.
  static String get key =>
      '${LikeConstants.projectName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '_')}_universalImageCache_v2';

  static final AppCacheManager _instance = AppCacheManager._internal();

  /// Resets the cached singleton instance for testing.
  @visibleForTesting
  static void reset() {}

  /// Returns the shared [AppCacheManager] singleton instance.
  factory AppCacheManager() => _instance;

  AppCacheManager._internal();

  /// No-op on Web/WASM where browser HTTP cache manages storage.
  Future<void> pruneCacheIfExceedsSize({double? maxMB, double? minMB}) async {}

  /// No-op on Web/WASM where browser HTTP cache manages storage.
  Future<void> clearAll() async {}

  /// No-op on Web/WASM.
  Future<void> emptyCache() async {}
}
