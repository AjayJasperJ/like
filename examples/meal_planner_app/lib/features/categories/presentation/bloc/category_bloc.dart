import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:meal_planner_app/core/error/app_failure.dart';
import 'package:meal_planner_app/features/recipes/data/recipe_repository.dart';
import 'package:meal_planner_app/features/recipes/domain/models/meal.dart';

sealed class CategoryEvent extends Equatable {
  const CategoryEvent();
  @override
  List<Object?> get props => [];
}

final class CategoriesLoadRequested extends CategoryEvent {
  const CategoriesLoadRequested();
}

sealed class CategoryState extends Equatable {
  const CategoryState();
  @override
  List<Object?> get props => [];
}

final class CategoryInitial extends CategoryState {
  const CategoryInitial();
}

final class CategoryLoading extends CategoryState {
  const CategoryLoading();
}

final class CategoryLoaded extends CategoryState {
  final List<MealCategory> categories;
  final List<String> areas;
  final List<String> ingredients;

  const CategoryLoaded({
    required this.categories,
    required this.areas,
    required this.ingredients,
  });

  @override
  List<Object?> get props => [categories, areas, ingredients];
}

final class CategoryFailure extends CategoryState {
  final AppFailure failure;
  const CategoryFailure(this.failure);
  @override
  List<Object?> get props => [failure];
}

class CategoryBloc extends Bloc<CategoryEvent, CategoryState> {
  final RecipeRepository _repository;

  CategoryBloc(this._repository) : super(const CategoryInitial()) {
    on<CategoriesLoadRequested>(_onLoadRequested);
  }

  Future<void> _onLoadRequested(
    CategoriesLoadRequested event,
    Emitter<CategoryState> emit,
  ) async {
    emit(const CategoryLoading());
    final results = await Future.wait([
      _repository.getCategories(),
      _repository.listAreas(),
      _repository.listIngredients(),
    ]);

    final catRes = results[0] as (List<MealCategory>?, AppFailure?);
    final areaRes = results[1] as (List<String>?, AppFailure?);
    final ingRes = results[2] as (List<String>?, AppFailure?);

    final err = catRes.$2 ?? areaRes.$2 ?? ingRes.$2;
    if (err != null && (catRes.$1?.isEmpty ?? true)) {
      emit(CategoryFailure(err));
      return;
    }

    emit(CategoryLoaded(
      categories: catRes.$1 ?? const [],
      areas: areaRes.$1 ?? const [],
      ingredients: ingRes.$1 ?? const [],
    ));
  }
}
