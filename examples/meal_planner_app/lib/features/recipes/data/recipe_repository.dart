import 'package:like/like.dart';
import 'package:meal_planner_app/core/error/app_failure.dart';
import 'package:meal_planner_app/core/storage/local_storage_service.dart';
import 'package:meal_planner_app/features/recipes/data/meal_remote_data_source.dart';
import 'package:meal_planner_app/features/recipes/domain/models/meal.dart';

/// Repository coordinating recipe discovery, details, categories, and search history.
class RecipeRepository {
  static const _searchHistoryKey = 'search_history_v1';

  final MealRemoteDataSource _remote;
  final LocalStorageService _storage;

  RecipeRepository(this._remote, this._storage);

  Future<(List<Meal>?, AppFailure?)> searchByName(
    String query, {
    CancelToken? cancelToken,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isNotEmpty) {
      await _saveSearchTerm(trimmed);
    }
    return _remote.searchByName(trimmed, cancelToken: cancelToken);
  }

  Future<(List<Meal>?, AppFailure?)> searchByFirstLetter(
    String letter, {
    CancelToken? cancelToken,
  }) =>
      _remote.searchByFirstLetter(letter, cancelToken: cancelToken);

  Future<(Meal?, AppFailure?)> getMealById(
    String id, {
    CancelToken? cancelToken,
  }) =>
      _remote.getMealById(id, cancelToken: cancelToken);

  Future<(Meal?, AppFailure?)> getRandomMeal({CancelToken? cancelToken}) =>
      _remote.getRandomMeal(cancelToken: cancelToken);

  Future<(List<MealCategory>?, AppFailure?)> getCategories({
    CancelToken? cancelToken,
  }) =>
      _remote.getCategories(cancelToken: cancelToken);

  Future<(List<MealSummary>?, AppFailure?)> filterBy({
    String? category,
    String? area,
    String? ingredient,
    CancelToken? cancelToken,
  }) =>
      _remote.filterBy(
        category: category,
        area: area,
        ingredient: ingredient,
        cancelToken: cancelToken,
      );

  Future<(List<String>?, AppFailure?)> listAreas({CancelToken? cancelToken}) =>
      _remote.listAreas(cancelToken: cancelToken);

  Future<(List<String>?, AppFailure?)> listIngredients({
    CancelToken? cancelToken,
  }) =>
      _remote.listIngredients(cancelToken: cancelToken);

  List<String> getSearchHistory() => _storage.readStringList(_searchHistoryKey);

  Future<void> _saveSearchTerm(String term) async {
    final current = getSearchHistory()
        .where((e) => e.toLowerCase() != term.toLowerCase())
        .toList();
    current.insert(0, term);
    if (current.length > 15) {
      current.removeRange(15, current.length);
    }
    await _storage.writeStringList(_searchHistoryKey, current);
  }

  Future<void> clearSearchHistory() => _storage.remove(_searchHistoryKey);
}
