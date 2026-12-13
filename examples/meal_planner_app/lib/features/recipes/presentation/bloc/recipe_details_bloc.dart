import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:like/like.dart';
import 'package:meal_planner_app/core/error/app_failure.dart';
import 'package:meal_planner_app/features/recipes/data/recipe_repository.dart';
import 'package:meal_planner_app/features/recipes/domain/models/meal.dart';

sealed class RecipeDetailsEvent extends Equatable {
  const RecipeDetailsEvent();
  @override
  List<Object?> get props => [];
}

final class RecipeDetailsRequested extends RecipeDetailsEvent {
  final String mealId;
  const RecipeDetailsRequested(this.mealId);
  @override
  List<Object?> get props => [mealId];
}

sealed class RecipeDetailsState extends Equatable {
  const RecipeDetailsState();
  @override
  List<Object?> get props => [];
}

final class RecipeDetailsInitial extends RecipeDetailsState {
  const RecipeDetailsInitial();
}

final class RecipeDetailsLoading extends RecipeDetailsState {
  const RecipeDetailsLoading();
}

final class RecipeDetailsLoaded extends RecipeDetailsState {
  final Meal meal;
  const RecipeDetailsLoaded(this.meal);
  @override
  List<Object?> get props => [meal];
}

final class RecipeDetailsFailure extends RecipeDetailsState {
  final AppFailure failure;
  const RecipeDetailsFailure(this.failure);
  @override
  List<Object?> get props => [failure];
}

class RecipeDetailsBloc extends Bloc<RecipeDetailsEvent, RecipeDetailsState> {
  final RecipeRepository _repository;
  CancelToken? _cancelToken;

  RecipeDetailsBloc(this._repository) : super(const RecipeDetailsInitial()) {
    on<RecipeDetailsRequested>(_onRequested);
  }

  Future<void> _onRequested(
    RecipeDetailsRequested event,
    Emitter<RecipeDetailsState> emit,
  ) async {
    _cancelToken?.cancel('Superseded');
    final token = CancelToken();
    _cancelToken = token;

    emit(const RecipeDetailsLoading());
    final res = await _repository.getMealById(event.mealId, cancelToken: token);
    if (token.isCancelled) return;

    if (res.$2 != null) {
      emit(RecipeDetailsFailure(res.$2!));
      return;
    }
    if (res.$1 == null) {
      emit(const RecipeDetailsFailure(
        AppFailure(message: 'Recipe not found.'),
      ));
      return;
    }
    emit(RecipeDetailsLoaded(res.$1!));
  }

  @override
  Future<void> close() {
    _cancelToken?.cancel('RecipeDetailsBloc closed');
    return super.close();
  }
}
