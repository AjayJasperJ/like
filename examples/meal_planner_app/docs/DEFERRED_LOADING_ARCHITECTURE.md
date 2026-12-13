# Deferred Loading Architecture

## Overview

The Meal Planner application splits non-essential feature modules out of the initial Flutter Web bundle using Dart's native `deferred as` imports, lazy GetIt dependency registration, and scoped `BlocProvider` lifecycles.

## Initial Bundle vs. Deferred Modules

### Initial Application Bundle
Kept minimal to optimize first-frame and Home-screen readiness:
- Application bootstrap (`lib/main.dart`)
- Main shell & bottom navigation (`lib/app.dart`)
- Home screen (`HomePage`, `HomeBloc`, `CategoryBloc`, `RecentlyViewedBloc`)
- Theme configuration (`AppTheme`, `ValueNotifier<ThemeMode>`)
- Shared UI components (`AppNetworkImage`, `DeferredFeatureView`)
- Core DI (`lib/core/di/injection_container.dart`)
- Centralized `like` networking (`MealApiClient`, `MealRemoteDataSource`, `RecipeRepository`)

### Deferred Feature Modules
Loaded on demand via `deferred as` imports in `lib/app.dart`:
1. **Discover** (`discover_page.dart` `deferred as discover`) — `DiscoverPage`, `RecipeSearchBloc`
2. **Meal Planner** (`meal_planner_page.dart` `deferred as meal_planner`) — `MealPlannerPage`, `MealPlannerBloc`, `MealPlannerRepository`
3. **Favorites** (`favorites_page.dart` `deferred as favorites`) — `FavoritesPage`, `FavoritesBloc`, `FavoritesRepository`
4. **Settings** (`settings_page.dart` `deferred as settings`) — `SettingsPage`, `SettingsBloc`, `SettingsRepository`

## Feature Loading Lifecycle

`DeferredFeatureView` (`lib/core/widgets/deferred_feature_view.dart`) manages each deferred tab:
1. **Lazy Tab Activation:** `_MainShellState._visitedTabs` ensures unvisited tabs render `SizedBox.shrink()` and do not trigger `loadLibrary()`.
2. **Deduplicated Loading:** `DeferredFeatureView._moduleCache` caches the `Future<void>` per `featureKey` so repeat navigations never trigger duplicate `loadLibrary()` calls.
3. **Loading & Error States:** Displays a centered `CircularProgressIndicator` with a feature label while downloading, and an error view with a **Retry** button if `loadLibrary()` fails.
4. **Lazy DI & BLoC Scoping:** Once `loadLibrary()` resolves, `build<Feature>Feature()` registers the feature's repository/BLoC in `GetIt` (guarded by `sl.isRegistered<...>`) and provides the BLoC via `BlocProvider`.

## Networking & BLoC Rules
- All networking remains centralized in `MealApiClient` (`package:like`).
- All state management uses `Bloc` (never `Cubit`).
- Android and iOS builds are unaffected by `deferred as` (the libraries are bundled normally on native targets).
