# LIKE Meal Planner App

A feature-first, BLoC-only Recipe & Meal Planner Flutter application powered by `package:like` and TheMealDB API.

## Architecture
- **State Management:** Strictly `Bloc<Event, State>` (`flutter_bloc` + `equatable`, zero `Cubit`).
  - `HomeBloc`, `RecipeSearchBloc`, `RecipeDetailsBloc`, `CategoryBloc`, `FavoritesBloc`, `MealPlannerBloc`, `ShoppingListBloc`, `RecentlyViewedBloc`, `SettingsBloc`.
- **Dependency Injection:** `get_it` (`lib/core/di/injection_container.dart`).
- **Networking (`package:like`):** `MealApiClient` initializes `LikeService.init(...)` and executes all TheMealDB requests (`search.php`, `lookup.php`, `random.php`, `categories.php`, `filter.php`, `list.php`) via `LikeClient.query(...)` with `CancelToken` cancellation and `LikeARS`.
- **Local Persistence:** `LocalStorageService` (`shared_preferences`) for favorites, weekly meal plans, unit-safe shopping lists, recently viewed recipes, search history, and theme preference.

## Running
```bash
cd examples/meal_planner_app
flutter pub get
flutter test
flutter run
```
