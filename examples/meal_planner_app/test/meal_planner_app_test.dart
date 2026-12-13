import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart';
import 'package:meal_planner_app/core/error/app_failure.dart';
import 'package:meal_planner_app/core/network/meal_api_client.dart';
import 'package:meal_planner_app/core/storage/local_storage_service.dart';
import 'package:meal_planner_app/features/favorites/data/favorites_repository.dart';
import 'package:meal_planner_app/features/favorites/presentation/bloc/favorites_bloc.dart';
import 'package:meal_planner_app/features/meal_planner/data/meal_planner_repository.dart';
import 'package:meal_planner_app/features/meal_planner/domain/models/meal_plan_entry.dart';
import 'package:meal_planner_app/features/meal_planner/presentation/bloc/meal_planner_bloc.dart';
import 'package:meal_planner_app/features/recipes/data/recipe_repository.dart';
import 'package:meal_planner_app/features/recipes/domain/models/meal.dart';
import 'package:meal_planner_app/features/recipes/presentation/bloc/recipe_search_bloc.dart';
import 'package:meal_planner_app/features/settings/data/settings_repository.dart';
import 'package:meal_planner_app/features/settings/presentation/bloc/settings_bloc.dart';
import 'package:meal_planner_app/features/shopping_list/data/shopping_list_repository.dart';
import 'package:meal_planner_app/features/shopping_list/presentation/bloc/shopping_list_bloc.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MockRecipeRepository extends Mock implements RecipeRepository {}

void main() {
  setUpAll(() {
    registerFallbackValue(CancelToken());
  });

  group('Models & Error Mapping', () {
    test('Meal.fromJson parses dynamic ingredients and ignores empty ones', () {
      final meal = Meal.fromJson({
        'idMeal': '52772',
        'strMeal': 'Teriyaki Chicken',
        'strCategory': 'Chicken',
        'strArea': 'Japanese',
        'strInstructions': 'Cook it.',
        'strMealThumb': 'https://example.com/a.jpg',
        'strTags': 'Meat,Asian',
        'strIngredient1': 'Chicken',
        'strMeasure1': '500g',
        'strIngredient2': '',
        'strMeasure2': '',
      });
      expect(meal.id, '52772');
      expect(meal.ingredients.length, 1);
      expect(meal.ingredients.first.ingredient, 'Chicken');
      expect(meal.tags, ['Meat', 'Asian']);
    });

    test('AppFailure.fromLikeError detects cancellation and network errors', () {
      final cancelled = AppFailure.fromLikeError(
        LikeError(
          type: LikeApiErrorType.values.first,
          message: 'Request cancelled',
        ),
      );
      expect(cancelled.isCancelled, isTrue);

      final net = AppFailure.fromLikeError(
        LikeError(
          type: LikeApiErrorType.values.first,
          message: 'SocketException: connection refused',
        ),
      );
      expect(net.isNetworkIssue, isTrue);
    });
  });

  group('RecipeSearchBloc', () {
    late MockRecipeRepository repo;

    setUp(() {
      repo = MockRecipeRepository();
      when(() => repo.getSearchHistory()).thenReturn([]);
    });

    blocTest<RecipeSearchBloc, RecipeSearchState>(
      'emits [Loading, Success] on non-empty search',
      build: () {
        when(
          () => repo.searchByName('pasta', cancelToken: any(named: 'cancelToken')),
        ).thenAnswer((_) async => ([
              const Meal(
                id: '1',
                name: 'Arrabiata',
                category: 'Pasta',
                area: 'Italian',
                instructions: 'Boil',
                thumbnail: '',
              ),
            ], null));
        return RecipeSearchBloc(repo);
      },
      act: (bloc) => bloc.add(const RecipeSearchQueryChanged('pasta')),
      expect: () => [
        const RecipeSearchLoading(history: []),
        isA<RecipeSearchSuccess>()
            .having((s) => s.results.length, 'count', 1)
            .having((s) => s.activeLabel, 'label', 'pasta'),
      ],
    );

    blocTest<RecipeSearchBloc, RecipeSearchState>(
      'emits [Loading, Empty] when no meals match',
      build: () {
        when(
          () => repo.searchByName('xyz', cancelToken: any(named: 'cancelToken')),
        ).thenAnswer((_) async => (<Meal>[], null));
        return RecipeSearchBloc(repo);
      },
      act: (bloc) => bloc.add(const RecipeSearchQueryChanged('xyz')),
      expect: () => [
        const RecipeSearchLoading(history: []),
        const RecipeSearchEmpty(activeLabel: 'xyz', history: []),
      ],
    );
  });

  group('Local Persistence Blocs', () {
    late LocalStorageService storage;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      storage = LocalStorageService(prefs);
    });

    test('FavoritesBloc toggles without duplicates', () async {
      final bloc = FavoritesBloc(FavoritesRepository(storage));
      const meal = Meal(
        id: '10',
        name: 'Curry',
        category: 'Chicken',
        area: 'Indian',
        instructions: 'Simmer',
        thumbnail: '',
        ingredients: [IngredientMeasure(ingredient: 'Chicken', measure: '500g')],
      );
      bloc.add(const FavoriteToggled(meal));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect((bloc.state as FavoritesLoaded).allFavorites.length, 1);

      bloc.add(const FavoriteToggled(meal));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect((bloc.state as FavoritesLoaded).allFavorites, isEmpty);
      await bloc.close();
    });

    test('MealPlannerBloc & ShoppingListBloc assign and generate unit-safe items', () async {
      final planner = MealPlannerBloc(MealPlannerRepository(storage));
      final shopping = ShoppingListBloc(ShoppingListRepository(storage));
      const meal = Meal(
        id: '20',
        name: 'Soup',
        category: 'Starter',
        area: 'French',
        instructions: 'Heat',
        thumbnail: '',
        ingredients: [
          IngredientMeasure(ingredient: 'Water', measure: '2 cups'),
        ],
      );
      planner.add(const MealAssignedToSlot(
        day: WeekDay.monday,
        slot: MealSlot.lunch,
        meal: meal,
      ));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(planner.state.entries.length, 1);

      shopping.add(ShoppingListGeneratedFromPlan(planner.state.entries));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(shopping.state.items.length, 1);
      expect(shopping.state.items.first.measure, '2 cups');

      await planner.close();
      await shopping.close();
    });

    test('SettingsBloc toggles dark mode', () async {
      final settings = SettingsBloc(
        SettingsRepository(storage, _FakeApiClient()),
      );
      settings.add(const SettingsThemeToggled(true));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(settings.state.themeMode, ThemeMode.dark);
      await settings.close();
    });
  });
}

class _FakeApiClient extends Fake implements MealApiClient {}
