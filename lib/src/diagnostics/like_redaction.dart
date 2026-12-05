import 'dart:convert';

/// Sanitizes diagnostic copies only; application responses are never modified.
class LikeRedaction {
  static const masked = '[REDACTED]';
  static const omitted = '[PAYLOAD OMITTED]';
  static const _keys = <String>{
    'authorization',
    'proxyauthorization',
    'cookie',
    'setcookie',
    'password',
    'passwd',
    'secret',
    'token',
    'accesstoken',
    'refreshtoken',
    'idtoken',
    'apikey',
    'xapikey',
    'email',
    'phone',
    'creditcard',
    'cardnumber',
    'cvv',
    'clientsecret',
    'sessionid',
    'ssn',
    'privatekey',
  };

  static final RegExp _urlRegex = RegExp(r'https?://[^\s]+');
  static final RegExp _bearerRegex = RegExp(
    r'Bearer\s+[^\s,;]+',
    caseSensitive: false,
  );
  static final RegExp _nonAlnumRegex = RegExp('[^a-z0-9]');

  static Object? apiPayload(Object? value, {required bool release}) =>
      release ? omitted : sanitize(value);

  static String message(String value) => value
      .replaceAllMapped(_urlRegex, (match) => endpoint(match.group(0)!))
      .replaceAll(_bearerRegex, 'Bearer $masked');

  static String _normalize(String key) =>
      key.toLowerCase().replaceAll(_nonAlnumRegex, '');

  static Object? sanitize(
    Object? value, {
    Iterable<String> sensitiveKeys = const [],
  }) {
    final keys = sensitiveKeys.isEmpty
        ? _keys
        : <String>{..._keys, ...sensitiveKeys.map(_normalize)};
    return _sanitize(value, keys, 0);
  }

  static Object? _sanitize(Object? value, Set<String> keys, int depth) {
    if (depth > 20) return omitted;
    if (value is Map) {
      final out = <String, Object?>{};
      for (final entry in value.entries) {
        final keyStr = entry.key is String
            ? entry.key as String
            : entry.key.toString();
        out[keyStr] = keys.contains(_normalize(keyStr))
            ? masked
            : _sanitize(entry.value, keys, depth + 1);
      }
      return out;
    }
    if (value is Iterable) {
      return value.map((item) => _sanitize(item, keys, depth + 1)).toList();
    }
    if (value is String) {
      final trimmed = value.trimLeft();
      if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
        try {
          final decoded = jsonDecode(value);
          if (decoded is Map || decoded is List) {
            return _sanitize(decoded, keys, depth + 1);
          }
        } catch (_) {}
      }
      return message(value);
    }
    if (value == null || value is num || value is bool) return value;
    // Never call arbitrary toString() on payloads (e.g. multipart objects).
    return omitted;
  }

  /// Drops URL queries/fragments and userinfo before diagnostic publication.
  static String endpoint(String value) {
    final uri = Uri.tryParse(value);
    if (uri == null) return omitted;
    final path = uri.path;
    if (!uri.hasScheme) return path;
    return Uri(
      scheme: uri.scheme,
      host: uri.host,
      port: uri.hasPort ? uri.port : null,
      path: path,
    ).toString();
  }
}
