import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:meal_planner_app/core/network/meal_api_client.dart';
import 'package:meal_planner_app/core/storage/local_storage_service.dart';
import 'package:meal_planner_app/features/categories/presentation/bloc/category_bloc.dart';
import 'package:meal_planner_app/features/home/presentation/bloc/home_bloc.dart';
import 'package:meal_planner_app/features/recently_viewed/data/recently_viewed_repository.dart';
import 'package:meal_planner_app/features/recently_viewed/presentation/bloc/recently_viewed_bloc.dart';
import 'package:meal_planner_app/features/recipes/data/meal_remote_data_source.dart';
import 'package:meal_planner_app/features/recipes/data/recipe_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

final sl = GetIt.instance;

/// Registers only core services, shared repositories, and initial-bundle Blocs.
///
/// Deferred features register their own repositories and Blocs lazily when
/// their deferred library is loaded.
Future<void> configureDependencies() async {
  await MealApiClient.initialize();
  final prefs = await SharedPreferences.getInstance();

  sl
    ..registerLazySingleton<LocalStorageService>(
      () => LocalStorageService(prefs),
    )
    ..registerLazySingleton<ValueNotifier<ThemeMode>>(
      () => ValueNotifier<ThemeMode>(ThemeMode.system),
    )
    ..registerLazySingleton<MealApiClient>(() => MealApiClient())
    ..registerLazySingleton<MealRemoteDataSource>(
      () => MealRemoteDataSource(sl<MealApiClient>()),
    )
    ..registerLazySingleton<RecipeRepository>(
      () => RecipeRepository(
        sl<MealRemoteDataSource>(),
        sl<LocalStorageService>(),
      ),
    )
    ..registerLazySingleton<RecentlyViewedRepository>(
      () => RecentlyViewedRepository(sl<LocalStorageService>()),
    )
    ..registerFactory<HomeBloc>(() => HomeBloc(sl<RecipeRepository>()))
    ..registerFactory<CategoryBloc>(() => CategoryBloc(sl<RecipeRepository>()))
    ..registerFactory<RecentlyViewedBloc>(
      () => RecentlyViewedBloc(sl<RecentlyViewedRepository>()),
    );
}
