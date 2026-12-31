import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:like/src/core/like_constants.dart';

/// Stable identity supplied by the application after authentication.
/// Never use an access token as accountId: tokens rotate independently of users.
class LikeSessionScope {
  final String environment;
  final String? accountId;
  const LikeSessionScope({this.environment = 'default', this.accountId});
  bool get isAnonymous => accountId == null || accountId!.isEmpty;
  String get key => isAnonymous && environment == 'default'
      ? ''
      : sha256
            .convert(utf8.encode(jsonEncode([environment, accountId])))
            .toString();
}

/// Shared cache identity used by L1, persistent cache and ETags.
class LikeSessionIdentity {
  static const scopeKey = 'like.sessionScope';
  static const currentKey = 'like.sessionIsCurrent';

  /// Returns `true` for safe, cacheable read HTTP methods (`GET` and `QUERY`).
  static bool isCacheableReadMethod(String method) {
    final upper = method.toUpperCase();
    return upper == 'GET' || upper == 'QUERY';
  }

  /// Computes a deterministic SHA-256 hash of [body] (with sorted Map keys)
  /// so `QUERY` requests with identical payloads share cache & ETag keys.
  static String hashRequestBody(Object? body) {
    if (body == null) return 'empty';
    String serialized;
    try {
      serialized = jsonEncode(_canonicalize(body));
    } catch (_) {
      serialized = body.toString();
    }
    return sha256.convert(utf8.encode(serialized)).toString();
  }

  static Object? _canonicalize(Object? value) {
    if (value is Map) {
      final sorted = <String, Object?>{};
      final keys = value.keys.map((k) => k.toString()).toList()..sort();
      for (final key in keys) {
        final originalKey = value.keys.firstWhere((k) => k.toString() == key);
        sorted[key] = _canonicalize(value[originalKey]);
      }
      return sorted;
    }
    if (value is List) {
      return value.map(_canonicalize).toList(growable: false);
    }
    return value;
  }

  static const Set<String> _sensitiveUrlParameterNames = <String>{
    'access_token', 'refresh_token', 'id_token', 'api_key', 'x_api_key',
    'authorization', 'auth', 'auth_token', 'password', 'passwd', 'secret',
    'client_secret', 'credential', 'credentials', 'session_id', 'signature',
    'sig', 'token',
  };

  /// Credential-like URL parameters must not enter persistent cache or queue storage.
  static bool hasSensitiveUrlParameter(Uri uri) => uri.queryParameters.keys.any((key) {
    final normalized = key.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    return _sensitiveUrlParameterNames.any(
          (name) => name.replaceAll(RegExp(r'[^a-z0-9]'), '') == normalized,
        ) ||
        normalized == 'key' ||
        normalized.endsWith('token') ||
        normalized.endsWith('apikey') ||
        normalized.endsWith('secret') ||
        normalized.endsWith('signature');
  });

  static String forRequest(RequestOptions options) {
    final scope = options.extra[scopeKey] as String? ?? '';
    var base = scope.isEmpty
        ? options.uri.toString()
        : '$scope::${options.uri}';
    // Preserve legacy keys for default representations; hash non-default
    // variants so header values are not stored in cache keys.
    final variants = <String, String>{};
    for (final entry in options.headers.entries) {
      final name = entry.key.toLowerCase();
      final value = entry.value.toString();
      if (name == 'accept-language' ||
          name == 'accept-encoding' ||
          (name == 'accept' && value != LikeConstants.defaultAcceptHeader)) {
        variants[name] = value;
      }
    }
    if (variants.isNotEmpty) base += '::variant::${hashRequestBody(variants)}';
    if (options.method.toUpperCase() == 'QUERY') {
      return '$base::QUERY::${hashRequestBody(options.data)}';
    }
    return base;
  }

  /// Conservative response policy shared by memory, disk and ETag stores.
  static bool canCacheResponse(Response response) {
    final options = response.requestOptions;
    if (!LikeConstants.cacheEnabled || options.extra['disableCache'] == true ||
        hasSensitiveUrlParameter(options.uri) ||
        response.extra['isMocked'] == true || !isCurrent(options)) {
      return false;
    }
    final directives = (response.headers['cache-control'] ?? const <String>[]).join(',').toLowerCase().split(',').map((v) => v.trim().split('=').first);
    if (directives.contains('no-store') || directives.contains('no-cache')) {
      return false;
    }
    final vary = (response.headers['vary'] ?? const <String>[]).join(',').toLowerCase().split(',').map((v) => v.trim());
    return vary.every((v) => v.isEmpty || v == 'accept' || v == 'accept-language' || v == 'accept-encoding');
  }

  static bool isCurrent(RequestOptions options) {
    final check = options.extra[currentKey];
    return check is bool Function() ? check() : true;
  }
}

/// Rejects stale requests before they can acquire another session's credentials.
class LikeSessionInterceptor extends Interceptor {
  final LikeSessionScope Function() currentSession;
  LikeSessionInterceptor(this.currentSession);
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final scope = currentSession();
    final captured = options.extra[LikeSessionIdentity.scopeKey] as String?;
    if ((captured != null && captured != scope.key) ||
        !LikeSessionIdentity.isCurrent(options)) {
      handler.reject(
        DioException.requestCancelled(
          requestOptions: options,
          reason: 'Session changed',
        ),
      );
      return;
    }
    options.extra[LikeSessionIdentity.scopeKey] = scope.key;
    options.extra[LikeSessionIdentity.currentKey] ??= () =>
        currentSession().key == scope.key;
    // Authenticated persistence requires a stable application-owned identity.
    if (scope.isAnonymous &&
        (options.extra['withAuth'] ?? LikeConstants.withAuthByDefault) ==
            true) {
      options.extra['disableCache'] = true;
      options.extra['offlineSync'] = false;
    }
    handler.next(options);
  }
}
