import 'package:meal_planner_app/core/storage/local_storage_service.dart';
import 'package:meal_planner_app/features/recipes/domain/models/meal.dart';

/// Persists favorite recipes locally and prevents duplicates.
class FavoritesRepository {
  static const _key = 'favorite_meals_v1';
  final LocalStorageService _storage;

  FavoritesRepository(this._storage);

  List<Meal> getFavorites() {
    return _storage.readJsonList(_key).map(Meal.fromJson).toList();
  }

  bool isFavorite(String mealId) => getFavorites().any((m) => m.id == mealId);

  Future<List<Meal>> toggleFavorite(Meal meal) async {
    final current = getFavorites();
    final exists = current.any((m) => m.id == meal.id);
    if (exists) {
      current.removeWhere((m) => m.id == meal.id);
    } else {
      current.insert(0, meal);
    }
    await _storage.writeJsonList(
      _key,
      current.map((e) => e.toJson()).toList(),
    );
    return current;
  }

  Future<List<Meal>> removeFavorite(String mealId) async {
    final current = getFavorites()..removeWhere((m) => m.id == mealId);
    await _storage.writeJsonList(
      _key,
      current.map((e) => e.toJson()).toList(),
    );
    return current;
  }
}
