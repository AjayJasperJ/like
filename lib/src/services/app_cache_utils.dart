/// Utilities for normalizing image cache URLs and keys.
class AppCacheUtils {
  /// Normalizes a URL for caching by removing dynamic parameters (like timestamps or cache-busters)
  /// while preserving access tokens, API keys, and auth signatures required for image access.
  ///
  /// Set [ignoreQueryParams] to `true` for pre-signed URLs (e.g. S3/Firebase
  /// Storage) whose `token`/`sig` query parameters rotate on every fetch while
  /// pointing to the same image; only [preserveParams] (if any) are kept.
  static String normalizeUrl(
    String rawUrl, {
    List<String>? preserveParams,
    bool ignoreQueryParams = false,
  }) {
    if (rawUrl.isEmpty) return '';
    try {
      var trimmed = rawUrl.trim();
      final schemeMatch = RegExp(r'^([a-zA-Z0-9+\-.]+):').firstMatch(trimmed);
      if (schemeMatch != null) {
        final scheme = schemeMatch.group(1)!;
        trimmed = '${scheme.toLowerCase()}${trimmed.substring(scheme.length)}';
      }

      final uri = Uri.parse(trimmed);
      final normalizedHost = uri.hasAuthority ? uri.host.toLowerCase() : null;

      // Common auth / access keys preserved by default unless ignoreQueryParams is true.
      final keysToKeep = <String>{
        if (!ignoreQueryParams) ...const <String>{
          'apikey',
          'api_key',
          'key',
          'token',
          'access_token',
          'auth',
          'sig',
          'signature',
          'sv',
          'se',
          'sr',
          'sp',
        },
        if (preserveParams != null)
          ...preserveParams.map((e) => e.toLowerCase()),
      };

      final filteredQuery = uri.queryParameters.isEmpty
          ? null
          : (Map<String, String>.from(uri.queryParameters)..removeWhere(
              (key, _) => !keysToKeep.contains(key.toLowerCase()),
            ));

      final resultUri = uri.replace(
        host: normalizedHost,
        queryParameters: (filteredQuery != null && filteredQuery.isNotEmpty)
            ? filteredQuery
            : null,
        fragment: '',
      );

      var result = resultUri.toString();
      if (result.contains('#')) {
        result = result.split('#').first;
      }
      if ((filteredQuery == null || filteredQuery.isEmpty) &&
          result.contains('?')) {
        result = result.split('?').first;
      }
      return result;
    } catch (_) {
      return rawUrl.trim();
    }
  }
}
