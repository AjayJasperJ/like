import 'package:meal_planner_app/core/storage/local_storage_service.dart';
import 'package:meal_planner_app/features/meal_planner/domain/models/meal_plan_entry.dart';
import 'package:meal_planner_app/features/recipes/domain/models/meal.dart';

/// Manages weekly meal plan persistence and slot assignment.
class MealPlannerRepository {
  static const _key = 'meal_plan_v1';
  final LocalStorageService _storage;

  MealPlannerRepository(this._storage);

  List<MealPlanEntry> getEntries() {
    return _storage.readJsonList(_key).map(MealPlanEntry.fromJson).toList();
  }

  Future<List<MealPlanEntry>> assignMeal({
    required WeekDay day,
    required MealSlot slot,
    required Meal meal,
  }) async {
    final current = getEntries()
      ..removeWhere((e) => e.day == day && e.slot == slot);
    current.add(MealPlanEntry(day: day, slot: slot, meal: meal));
    await _storage.writeJsonList(
      _key,
      current.map((e) => e.toJson()).toList(),
    );
    return current;
  }

  Future<List<MealPlanEntry>> removeMeal({
    required WeekDay day,
    required MealSlot slot,
  }) async {
    final current = getEntries()
      ..removeWhere((e) => e.day == day && e.slot == slot);
    await _storage.writeJsonList(
      _key,
      current.map((e) => e.toJson()).toList(),
    );
    return current;
  }
}
