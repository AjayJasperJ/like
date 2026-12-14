import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:like/src/services/app_cache_utils.dart';
import 'package:path_provider/path_provider.dart';

/// Persistent image cache manager backed by `dart:io` and `path_provider`.
/// Works on Android, iOS, macOS, Linux, and Windows without `sqflite`.
class AppCacheManager {
  static const String key = 'like_image_cache_v1';
  static final AppCacheManager _instance = AppCacheManager._internal();

  factory AppCacheManager() => _instance;
  static AppCacheManager get instance => _instance;

  AppCacheManager._internal();

  Directory? _cacheDir;
  final Map<String, File> _memoryFiles = <String, File>{};

  /// Returns a cached [File] synchronously if already resolved in memory.
  File? getFileFromMemorySync(String url, {String? key}) {
    final effectiveKey = key ?? AppCacheUtils.normalizeUrl(url);
    final file = _memoryFiles[effectiveKey];
    if (file != null && file.existsSync()) {
      return file;
    }
    _memoryFiles.remove(effectiveKey);
    return null;
  }

  Future<Directory> _getCacheDir() async {
    if (_cacheDir != null && await _cacheDir!.exists()) {
      return _cacheDir!;
    }
    Directory base;
    try {
      base = await getTemporaryDirectory();
    } catch (_) {
      base = Directory.systemTemp;
    }
    final dir = Directory('${base.path}/$key');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _cacheDir = dir;
    return dir;
  }

  String _fileNameForKey(String cacheKey) {
    final digest = sha256.convert(utf8.encode(cacheKey)).toString();
    return '$digest.bin';
  }

  /// Downloads or returns a cached [File] for [url].
  Future<File> getSingleFile(
    String url, {
    String? key,
    Map<String, String>? headers,
  }) async {
    final effectiveKey = key ?? AppCacheUtils.normalizeUrl(url);
    final dir = await _getCacheDir();
    final file = File('${dir.path}/${_fileNameForKey(effectiveKey)}');
    if (await file.exists() && await file.length() > 0) {
      _memoryFiles[effectiveKey] = file;
      return file;
    }
    final client = HttpClient();
    try {
      final request = await client.getUrl(Uri.parse(url));
      headers?.forEach((k, v) => request.headers.set(k, v));
      final response = await request.close();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException(
          'HTTP ${response.statusCode} while fetching $url',
          uri: Uri.parse(url),
        );
      }
      final bytes = await consolidateHttpClientResponseBytes(response);
      await file.writeAsBytes(bytes, flush: true);
      _memoryFiles[effectiveKey] = file;
      return file;
    } finally {
      client.close(force: true);
    }
  }

  /// Removes a single cached entry by [cacheKey].
  Future<void> removeFile(String cacheKey) async {
    _memoryFiles.remove(cacheKey);
    try {
      final dir = await _getCacheDir();
      final file = File('${dir.path}/${_fileNameForKey(cacheKey)}');
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Ignore cache removal errors on restricted filesystems.
    }
  }

  /// Empties all cached image files.
  Future<void> emptyCache() async {
    _memoryFiles.clear();
    try {
      final dir = await _getCacheDir();
      if (await dir.exists()) {
        await dir.delete(recursive: true);
        await dir.create(recursive: true);
      }
    } catch (_) {
      // Ignore cache clear errors on restricted filesystems.
    }
  }

  /// Prunes the disk cache if it exceeds [maxMB] down to [minMB].
  Future<void> pruneCacheIfExceedsSize({
    double maxMB = 50,
    double minMB = 25,
  }) async {
    try {
      final dir = await _getCacheDir();
      if (!await dir.exists()) return;
      final files = dir.listSync().whereType<File>().toList();
      var totalBytes = 0;
      for (final f in files) {
        totalBytes += f.lengthSync();
      }
      final maxBytes = (maxMB * 1024 * 1024).round();
      final minBytes = (minMB * 1024 * 1024).round();
      if (totalBytes <= maxBytes) return;
      files.sort(
        (a, b) => a.lastModifiedSync().compareTo(b.lastModifiedSync()),
      );
      for (final f in files) {
        if (totalBytes <= minBytes) break;
        final len = f.lengthSync();
        await f.delete();
        totalBytes -= len;
      }
    } catch (_) {
      // Ignore pruning errors on restricted filesystems.
    }
  }

  /// Resets cached directory handle (used in tests).
  static void reset() {
    _instance._cacheDir = null;
    _instance._memoryFiles.clear();
  }

  /// Alias for [emptyCache].
  Future<void> clearAll() => emptyCache();

  /// Alias for [emptyCache].
  static Future<void> clear() => instance.emptyCache();

  /// Alias for [removeFile].
  static Future<void> remove(String url) =>
      instance.removeFile(AppCacheUtils.normalizeUrl(url));
}
