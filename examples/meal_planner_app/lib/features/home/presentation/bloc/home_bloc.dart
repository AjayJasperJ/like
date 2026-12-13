import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:like/like.dart';
import 'package:meal_planner_app/core/error/app_failure.dart';
import 'package:meal_planner_app/features/recipes/data/recipe_repository.dart';
import 'package:meal_planner_app/features/recipes/domain/models/meal.dart';

sealed class HomeEvent extends Equatable {
  const HomeEvent();
  @override
  List<Object?> get props => [];
}

final class HomeLoadRequested extends HomeEvent {
  const HomeLoadRequested();
}

final class HomeRandomMealRequested extends HomeEvent {
  const HomeRandomMealRequested();
}

class HomeData extends Equatable {
  final Meal? randomMeal;
  final List<MealCategory> categories;
  final List<MealSummary> featuredMeals;

  const HomeData({
    required this.randomMeal,
    required this.categories,
    required this.featuredMeals,
  });

  HomeData copyWith({
    Meal? randomMeal,
    List<MealCategory>? categories,
    List<MealSummary>? featuredMeals,
  }) => HomeData(
    randomMeal: randomMeal ?? this.randomMeal,
    categories: categories ?? this.categories,
    featuredMeals: featuredMeals ?? this.featuredMeals,
  );

  @override
  List<Object?> get props => [randomMeal, categories, featuredMeals];
}

class HomeBloc extends Bloc<HomeEvent, StateResponse<HomeData>> {
  final RecipeRepository _repository;
  CancelToken? _cancelToken;

  HomeBloc(this._repository) : super(StateResponse.idle()) {
    on<HomeLoadRequested>(_onLoadRequested);
    on<HomeRandomMealRequested>(_onRandomRequested);
  }

  Future<void> _onLoadRequested(
    HomeLoadRequested event,
    Emitter<StateResponse<HomeData>> emit,
  ) async {
    if (_cancelToken != null && !_cancelToken!.isCancelled) {
      _cancelToken!.cancel('Superseded by new HomeLoadRequested');
    }
    final token = CancelToken();
    _cancelToken = token;

    emit(StateResponse.loading());

    Meal? randomMeal;
    List<MealCategory> categories = const [];
    List<MealSummary> featuredMeals = const [];
    AppFailure? firstError;
    var completed = 0;

    void emitProgress() {
      if (token.isCancelled) return;
      final hasData =
          randomMeal != null ||
          categories.isNotEmpty ||
          featuredMeals.isNotEmpty;
      if (hasData) {
        emit(
          StateResponse.success(
            HomeData(
              randomMeal: randomMeal,
              categories: categories,
              featuredMeals: featuredMeals,
            ),
          ),
        );
      } else if (completed == 3) {
        emit(
          StateResponse.error(
            LikeError(
              message: firstError?.message ?? 'Failed to load home data.',
              type: LikeApiErrorType.unknown,
            ),
          ),
        );
      }
    }

    await Future.wait([
      _repository.getRandomMeal(cancelToken: token).then((res) {
        completed++;
        randomMeal = res.$1;
        firstError ??= res.$2;
        emitProgress();
      }),
      _repository.getCategories(cancelToken: token).then((res) {
        completed++;
        categories = res.$1 ?? const [];
        firstError ??= res.$2;
        emitProgress();
      }),
      _repository.filterBy(category: 'Seafood', cancelToken: token).then((res) {
        completed++;
        featuredMeals = (res.$1 ?? const []).take(10).toList();
        firstError ??= res.$2;
        emitProgress();
      }),
    ]);
  }

  Future<void> _onRandomRequested(
    HomeRandomMealRequested event,
    Emitter<StateResponse<HomeData>> emit,
  ) async {
    final currentData = state.data;
    final res = await _repository.getRandomMeal();
    if (res.$1 != null && currentData != null) {
      emit(StateResponse.success(currentData.copyWith(randomMeal: res.$1)));
    } else if (res.$2 != null && currentData == null) {
      emit(
        StateResponse.error(
          LikeError(message: res.$2!.message, type: LikeApiErrorType.unknown),
        ),
      );
    }
  }

  @override
  Future<void> close() {
    _cancelToken?.cancel('HomeBloc closed');
    return super.close();
  }
}
