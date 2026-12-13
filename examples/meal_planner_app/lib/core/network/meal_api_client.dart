import 'package:like/like.dart';
import 'package:meal_planner_app/core/constants/api_constants.dart';

/// Centralized networking layer backed exclusively by `package:like`.
class MealApiClient {
  final LikeHttpClient _client;

  MealApiClient({LikeHttpClient? client}) : _client = client ?? LikeClient();

  /// Initializes `LikeService` with TheMealDB base URL, caching, and logging.
  static Future<void> initialize() async {
    await LikeService.init(
      config: LikeConfig(
        projectName: 'meal_planner_app',
        baseUrl: ApiConstants.baseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 15),
        compactApiLogs: true,
        enableRedaction: true,
        silentApiStartLogs: true,
        defaultHeaders: const {'Accept': 'application/json'},
      ),
    );
  }

  Future<LikeApiResult<Map<String, dynamic>>> getJson(
    String path, {
    Map<String, dynamic>? queryParameters,
    CancelToken? cancelToken,
    LikeARS? ars,
  }) async {
    final res = await _client.get(
      path,
      query: queryParameters,
      cancelToken: cancelToken,
      ars: ars ?? const LikeARS(checkAvailability: true),
    );
    return res.mapSuccess(
      (response) => response.data is Map<String, dynamic>
          ? response.data as Map<String, dynamic>
          : <String, dynamic>{},
    );
  }

  /// Clears HTTP cache via `like`'s `AppCacheManager`.
  Future<void> clearHttpCache() => AppCacheManager().emptyCache();
}
