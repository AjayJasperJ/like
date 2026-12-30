import 'package:dio/dio.dart';
import 'package:like/src/core/like_auth_config.dart';
import 'package:like/src/core/like_constants.dart';
import 'package:like/src/services/like_connectivity_manager.dart';

/// Final credential boundary for all client requests, including when managed
/// auth is disabled and application interceptors provide their own headers.
class LikeTrustedOriginInterceptor extends Interceptor {
  final Dio dio;
  final LikeAuthConfig? authConfig;

  LikeTrustedOriginInterceptor({required this.dio, this.authConfig});

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (!LikeTrustedOriginPolicy.isTrusted(
      options,
      dio: dio,
      authConfig: authConfig,
    )) {
      options.headers.removeWhere((key, _) {
        final normalized = key.toLowerCase();
        return normalized == 'authorization' || normalized == 'x-api-key';
      });
    }
    handler.next(options);
  }
}

/// Shared origin policy for credential injection and final request sanitizing.
class LikeTrustedOriginPolicy {
  const LikeTrustedOriginPolicy._();

  static bool isTrusted(
    RequestOptions options, {
    required Dio dio,
    LikeAuthConfig? authConfig,
  }) {
    final requestOrigin = LikeConnectivityManager.canonicalOrigin(
      options.uri.toString(),
    );
    if (requestOrigin == null) return false;
    final baseOrigin = LikeConnectivityManager.canonicalOrigin(
      dio.options.baseUrl,
    );
    if (requestOrigin == baseOrigin) return true;
    final configuredOrigins = <String>{
      ...LikeConstants.current.authConfig?.trustedOrigins ?? const <String>{},
      ...authConfig?.trustedOrigins ?? const <String>{},
    };
    return configuredOrigins.any(
      (origin) =>
          LikeConnectivityManager.canonicalOrigin(origin) == requestOrigin,
    );
  }
}
