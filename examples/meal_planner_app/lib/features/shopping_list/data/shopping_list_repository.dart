import 'package:meal_planner_app/core/storage/local_storage_service.dart';
import 'package:meal_planner_app/features/meal_planner/domain/models/meal_plan_entry.dart';
import 'package:meal_planner_app/features/shopping_list/domain/models/shopping_item.dart';

/// Persists shopping list items and generates unit-safe entries from planned meals.
class ShoppingListRepository {
  static const _key = 'shopping_list_v1';
  final LocalStorageService _storage;

  ShoppingListRepository(this._storage);

  List<ShoppingItem> getItems() {
    return _storage.readJsonList(_key).map(ShoppingItem.fromJson).toList();
  }

  Future<List<ShoppingItem>> _save(List<ShoppingItem> items) async {
    await _storage.writeJsonList(
      _key,
      items.map((e) => e.toJson()).toList(),
    );
    return items;
  }

  /// Generates shopping items from [entries], keeping incompatible units separate.
  Future<List<ShoppingItem>> generateFromPlan(List<MealPlanEntry> entries) async {
    final grouped = <String, List<String>>{};
    for (final entry in entries) {
      for (final ing in entry.meal.ingredients) {
        final key = ing.ingredient.trim().toLowerCase();
        if (key.isEmpty) continue;
        final list = grouped.putIfAbsent(key, () => []);
        final m = ing.measure.trim();
        if (m.isNotEmpty) list.add(m);
      }
    }

    final generated = <ShoppingItem>[];
    grouped.forEach((nameKey, measures) {
      final displayName =
          nameKey[0].toUpperCase() + (nameKey.length > 1 ? nameKey.substring(1) : '');
      if (measures.isEmpty) {
        generated.add(
          ShoppingItem(id: 'gen_$nameKey', name: displayName, measure: ''),
        );
      } else {
        // Keep distinct or incompatible measures separated cleanly.
        final uniqueMeasures = measures.toSet().join(' + ');
        generated.add(
          ShoppingItem(
            id: 'gen_$nameKey',
            name: displayName,
            measure: uniqueMeasures,
          ),
        );
      }
    });

    return _save(generated);
  }

  Future<List<ShoppingItem>> addManualItem(String name, String measure) async {
    final current = getItems();
    current.insert(
      0,
      ShoppingItem(
        id: 'manual_${DateTime.now().microsecondsSinceEpoch}',
        name: name.trim(),
        measure: measure.trim(),
      ),
    );
    return _save(current);
  }

  Future<List<ShoppingItem>> togglePurchased(String id) async {
    final current = getItems().map((item) {
      if (item.id == id) {
        return item.copyWith(isPurchased: !item.isPurchased);
      }
      return item;
    }).toList();
    return _save(current);
  }

  Future<List<ShoppingItem>> removeItem(String id) async {
    final current = getItems()..removeWhere((item) => item.id == id);
    return _save(current);
  }

  Future<List<ShoppingItem>> clearCompleted() async {
    final current = getItems()..removeWhere((item) => item.isPurchased);
    return _save(current);
  }
}
