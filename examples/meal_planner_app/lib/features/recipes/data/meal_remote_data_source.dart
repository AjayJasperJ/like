import 'package:like/like.dart';
import 'package:meal_planner_app/core/constants/api_constants.dart';
import 'package:meal_planner_app/core/error/app_failure.dart';
import 'package:meal_planner_app/core/network/meal_api_client.dart';
import 'package:meal_planner_app/features/recipes/domain/models/meal.dart';

/// Remote data source for TheMealDB powered exclusively by `MealApiClient` (`like`).
class MealRemoteDataSource {
  final MealApiClient _api;

  MealRemoteDataSource(this._api);

  Future<(List<Meal>?, AppFailure?)> searchByName(
    String query, {
    CancelToken? cancelToken,
  }) async {
    final res = await _api.getJson(
      ApiConstants.searchByName,
      queryParameters: {'s': query},
      cancelToken: cancelToken,
    );
    if (!res.isSuccess || res.data == null) {
      return (null, AppFailure.fromLikeError(res.error));
    }
    final raw = res.data!['meals'];
    if (raw is! List) return (<Meal>[], null);
    return (
      raw.whereType<Map<String, dynamic>>().map(Meal.fromJson).toList(),
      null,
    );
  }

  Future<(List<Meal>?, AppFailure?)> searchByFirstLetter(
    String letter, {
    CancelToken? cancelToken,
  }) async {
    final res = await _api.getJson(
      ApiConstants.searchByName,
      queryParameters: {'f': letter},
      cancelToken: cancelToken,
    );
    if (!res.isSuccess || res.data == null) {
      return (null, AppFailure.fromLikeError(res.error));
    }
    final raw = res.data!['meals'];
    if (raw is! List) return (<Meal>[], null);
    return (
      raw.whereType<Map<String, dynamic>>().map(Meal.fromJson).toList(),
      null,
    );
  }

  Future<(Meal?, AppFailure?)> getMealById(
    String id, {
    CancelToken? cancelToken,
  }) async {
    final res = await _api.getJson(
      ApiConstants.lookupById,
      queryParameters: {'i': id},
      cancelToken: cancelToken,
    );
    if (!res.isSuccess || res.data == null) {
      return (null, AppFailure.fromLikeError(res.error));
    }
    final raw = res.data!['meals'];
    if (raw is! List || raw.isEmpty) return (null, null);
    final first = raw.first;
    if (first is! Map<String, dynamic>) return (null, null);
    return (Meal.fromJson(first), null);
  }

  Future<(Meal?, AppFailure?)> getRandomMeal({CancelToken? cancelToken}) async {
    final res = await _api.getJson(
      ApiConstants.randomMeal,
      cancelToken: cancelToken,
      ars: const LikeARS(disableCache: true, checkAvailability: true),
    );
    if (!res.isSuccess || res.data == null) {
      return (null, AppFailure.fromLikeError(res.error));
    }
    final raw = res.data!['meals'];
    if (raw is! List || raw.isEmpty) return (null, null);
    final first = raw.first;
    if (first is! Map<String, dynamic>) return (null, null);
    return (Meal.fromJson(first), null);
  }

  Future<(List<MealCategory>?, AppFailure?)> getCategories({
    CancelToken? cancelToken,
  }) async {
    final res = await _api.getJson(
      ApiConstants.categories,
      cancelToken: cancelToken,
    );
    if (!res.isSuccess || res.data == null) {
      return (null, AppFailure.fromLikeError(res.error));
    }
    final raw = res.data!['categories'];
    if (raw is! List) return (<MealCategory>[], null);
    return (
      raw
          .whereType<Map<String, dynamic>>()
          .map(MealCategory.fromJson)
          .toList(),
      null,
    );
  }

  Future<(List<MealSummary>?, AppFailure?)> filterBy({
    String? category,
    String? area,
    String? ingredient,
    CancelToken? cancelToken,
  }) async {
    final query = <String, dynamic>{};
    if (category != null && category.isNotEmpty) query['c'] = category;
    if (area != null && area.isNotEmpty) query['a'] = area;
    if (ingredient != null && ingredient.isNotEmpty) query['i'] = ingredient;

    final res = await _api.getJson(
      ApiConstants.filter,
      queryParameters: query,
      cancelToken: cancelToken,
    );
    if (!res.isSuccess || res.data == null) {
      return (null, AppFailure.fromLikeError(res.error));
    }
    final raw = res.data!['meals'];
    if (raw is! List) return (<MealSummary>[], null);
    return (
      raw
          .whereType<Map<String, dynamic>>()
          .map(MealSummary.fromJson)
          .toList(),
      null,
    );
  }

  Future<(List<String>?, AppFailure?)> listAreas({
    CancelToken? cancelToken,
  }) async {
    final res = await _api.getJson(
      ApiConstants.list,
      queryParameters: {'a': 'list'},
      cancelToken: cancelToken,
    );
    if (!res.isSuccess || res.data == null) {
      return (null, AppFailure.fromLikeError(res.error));
    }
    final raw = res.data!['meals'];
    if (raw is! List) return (<String>[], null);
    return (
      raw
          .whereType<Map<String, dynamic>>()
          .map((e) => (e['strArea'] ?? '').toString().trim())
          .where((e) => e.isNotEmpty)
          .toList(),
      null,
    );
  }

  Future<(List<String>?, AppFailure?)> listIngredients({
    CancelToken? cancelToken,
  }) async {
    final res = await _api.getJson(
      ApiConstants.list,
      queryParameters: {'i': 'list'},
      cancelToken: cancelToken,
    );
    if (!res.isSuccess || res.data == null) {
      return (null, AppFailure.fromLikeError(res.error));
    }
    final raw = res.data!['meals'];
    if (raw is! List) return (<String>[], null);
    return (
      raw
          .whereType<Map<String, dynamic>>()
          .map((e) => (e['strIngredient'] ?? '').toString().trim())
          .where((e) => e.isNotEmpty)
          .take(40)
          .toList(),
      null,
    );
  }
}
