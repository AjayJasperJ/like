import 'dart:convert';

import 'package:like/src/core/like_session_scope.dart';

/// Internal utility class for URL normalization and request key generation.
class LikeHelpers {
  /// Normalizes the base URL by removing the trailing slash if present.
  static String normalizeBaseUrl(String url) {
    if (url.endsWith('/')) {
      return url.substring(0, url.length - 1);
    }
    return url;
  }

  /// Generates a unique request key based on method, path, query parameters,
  /// and (for `QUERY` requests) a canonical hash of [body].
  static String generateRequestKey(
    String method,
    String path,
    Map<String, dynamic>? query, {
    Object? body,
  }) {
    // Normalize path: ensure leading slash, remove trailing slash
    String normalizedPath = path.startsWith('/') ? path : '/$path';
    if (normalizedPath.endsWith('/') && normalizedPath.length > 1) {
      normalizedPath = normalizedPath.substring(0, normalizedPath.length - 1);
    }

    final bodySuffix = method.toUpperCase() == 'QUERY'
        ? '#${LikeSessionIdentity.hashRequestBody(body)}'
        : '';

    if (query == null || query.isEmpty) {
      return '$method:$normalizedPath$bodySuffix';
    }

    if (query.length == 1) {
      final entry = query.entries.first;
      final name = Uri.encodeQueryComponent(entry.key);
      final value = Uri.encodeQueryComponent(jsonEncode(entry.value));
      return '$method:$normalizedPath?$name=$value$bodySuffix';
    }

    final sortedKeys = query.keys.toList()..sort();
    final buffer = StringBuffer(method)
      ..write(':')
      ..write(normalizedPath)
      ..write('?');
    for (var i = 0; i < sortedKeys.length; i++) {
      if (i > 0) buffer.write('&');
      final key = sortedKeys[i];
      buffer.write(Uri.encodeQueryComponent(key));
      buffer.write('=');
      buffer.write(Uri.encodeQueryComponent(jsonEncode(query[key])));
    }
    buffer.write(bodySuffix);
    return buffer.toString();
  }

  /// Global JSON parser for use with background isolates.
  static dynamic parseJson(String text) => jsonDecode(text);
}
