import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:meal_planner_app/features/favorites/data/favorites_repository.dart';
import 'package:meal_planner_app/features/recipes/domain/models/meal.dart';

sealed class FavoritesEvent extends Equatable {
  const FavoritesEvent();
  @override
  List<Object?> get props => [];
}

final class FavoritesLoadRequested extends FavoritesEvent {
  const FavoritesLoadRequested();
}

final class FavoriteToggled extends FavoritesEvent {
  final Meal meal;
  const FavoriteToggled(this.meal);
  @override
  List<Object?> get props => [meal];
}

final class FavoriteRemoved extends FavoritesEvent {
  final String mealId;
  const FavoriteRemoved(this.mealId);
  @override
  List<Object?> get props => [mealId];
}

final class FavoritesFilterChanged extends FavoritesEvent {
  final String query;
  final String? category;
  const FavoritesFilterChanged({this.query = '', this.category});
  @override
  List<Object?> get props => [query, category];
}

sealed class FavoritesState extends Equatable {
  const FavoritesState();
  @override
  List<Object?> get props => [];
}

final class FavoritesLoaded extends FavoritesState {
  final List<Meal> allFavorites;
  final List<Meal> filteredFavorites;
  final String query;
  final String? selectedCategory;

  const FavoritesLoaded({
    required this.allFavorites,
    required this.filteredFavorites,
    this.query = '',
    this.selectedCategory,
  });

  bool isFavorite(String id) => allFavorites.any((m) => m.id == id);

  @override
  List<Object?> get props =>
      [allFavorites, filteredFavorites, query, selectedCategory];
}

class FavoritesBloc extends Bloc<FavoritesEvent, FavoritesState> {
  final FavoritesRepository _repository;

  FavoritesBloc(this._repository)
      : super(FavoritesLoaded(
          allFavorites: _repository.getFavorites(),
          filteredFavorites: _repository.getFavorites(),
        )) {
    on<FavoritesLoadRequested>(_onLoad);
    on<FavoriteToggled>(_onToggle);
    on<FavoriteRemoved>(_onRemove);
    on<FavoritesFilterChanged>(_onFilter);
  }

  List<Meal> _applyFilter(List<Meal> all, String query, String? category) {
    final q = query.trim().toLowerCase();
    return all.where((m) {
      final matchesQuery = q.isEmpty || m.name.toLowerCase().contains(q);
      final matchesCat = category == null ||
          category.isEmpty ||
          m.category.toLowerCase() == category.toLowerCase();
      return matchesQuery && matchesCat;
    }).toList();
  }

  void _onLoad(FavoritesLoadRequested event, Emitter<FavoritesState> emit) {
    final all = _repository.getFavorites();
    final current = state as FavoritesLoaded;
    emit(FavoritesLoaded(
      allFavorites: all,
      filteredFavorites:
          _applyFilter(all, current.query, current.selectedCategory),
      query: current.query,
      selectedCategory: current.selectedCategory,
    ));
  }

  Future<void> _onToggle(
    FavoriteToggled event,
    Emitter<FavoritesState> emit,
  ) async {
    final all = await _repository.toggleFavorite(event.meal);
    final current = state as FavoritesLoaded;
    emit(FavoritesLoaded(
      allFavorites: all,
      filteredFavorites:
          _applyFilter(all, current.query, current.selectedCategory),
      query: current.query,
      selectedCategory: current.selectedCategory,
    ));
  }

  Future<void> _onRemove(
    FavoriteRemoved event,
    Emitter<FavoritesState> emit,
  ) async {
    final all = await _repository.removeFavorite(event.mealId);
    final current = state as FavoritesLoaded;
    emit(FavoritesLoaded(
      allFavorites: all,
      filteredFavorites:
          _applyFilter(all, current.query, current.selectedCategory),
      query: current.query,
      selectedCategory: current.selectedCategory,
    ));
  }

  void _onFilter(
    FavoritesFilterChanged event,
    Emitter<FavoritesState> emit,
  ) {
    final current = state as FavoritesLoaded;
    emit(FavoritesLoaded(
      allFavorites: current.allFavorites,
      filteredFavorites:
          _applyFilter(current.allFavorites, event.query, event.category),
      query: event.query,
      selectedCategory: event.category,
    ));
  }
}
