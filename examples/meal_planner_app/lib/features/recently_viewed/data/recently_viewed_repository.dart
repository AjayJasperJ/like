import 'package:meal_planner_app/core/storage/local_storage_service.dart';
import 'package:meal_planner_app/features/recipes/domain/models/meal.dart';

/// Persists recently viewed recipes without duplicates.
class RecentlyViewedRepository {
  static const _key = 'recently_viewed_v1';
  final LocalStorageService _storage;

  RecentlyViewedRepository(this._storage);

  List<MealSummary> getRecentlyViewed() {
    return _storage.readJsonList(_key).map(MealSummary.fromJson).toList();
  }

  Future<List<MealSummary>> recordView(MealSummary meal) async {
    final current = getRecentlyViewed()..removeWhere((m) => m.id == meal.id);
    current.insert(0, meal);
    if (current.length > 20) {
      current.removeRange(20, current.length);
    }
    await _storage.writeJsonList(
      _key,
      current.map((e) => e.toJson()).toList(),
    );
    return current;
  }

  Future<List<MealSummary>> removeItem(String id) async {
    final current = getRecentlyViewed()..removeWhere((m) => m.id == id);
    await _storage.writeJsonList(
      _key,
      current.map((e) => e.toJson()).toList(),
    );
    return current;
  }

  Future<void> clearHistory() => _storage.remove(_key);
}
