import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:like/like.dart';
import 'package:meal_planner_app/core/error/app_failure.dart';
import 'package:meal_planner_app/features/recipes/data/recipe_repository.dart';
import 'package:meal_planner_app/features/recipes/domain/models/meal.dart';

sealed class RecipeSearchEvent extends Equatable {
  const RecipeSearchEvent();
  @override
  List<Object?> get props => [];
}

final class RecipeSearchQueryChanged extends RecipeSearchEvent {
  final String query;
  const RecipeSearchQueryChanged(this.query);
  @override
  List<Object?> get props => [query];
}

final class RecipeSearchByLetterRequested extends RecipeSearchEvent {
  final String letter;
  const RecipeSearchByLetterRequested(this.letter);
  @override
  List<Object?> get props => [letter];
}

final class RecipeFilterRequested extends RecipeSearchEvent {
  final String? category;
  final String? area;
  final String? ingredient;
  const RecipeFilterRequested({this.category, this.area, this.ingredient});
  @override
  List<Object?> get props => [category, area, ingredient];
}

final class RecipeSearchHistoryLoaded extends RecipeSearchEvent {
  const RecipeSearchHistoryLoaded();
}

final class RecipeSearchHistoryCleared extends RecipeSearchEvent {
  const RecipeSearchHistoryCleared();
}

sealed class RecipeSearchState extends Equatable {
  final List<String> history;
  const RecipeSearchState({this.history = const []});
  @override
  List<Object?> get props => [history];
}

final class RecipeSearchInitial extends RecipeSearchState {
  const RecipeSearchInitial({super.history});
}

final class RecipeSearchLoading extends RecipeSearchState {
  const RecipeSearchLoading({super.history});
}

final class RecipeSearchSuccess extends RecipeSearchState {
  final List<MealSummary> results;
  final String activeLabel;
  const RecipeSearchSuccess({
    required this.results,
    required this.activeLabel,
    super.history,
  });
  @override
  List<Object?> get props => [results, activeLabel, history];
}

final class RecipeSearchEmpty extends RecipeSearchState {
  final String activeLabel;
  const RecipeSearchEmpty({required this.activeLabel, super.history});
  @override
  List<Object?> get props => [activeLabel, history];
}

final class RecipeSearchFailure extends RecipeSearchState {
  final AppFailure failure;
  const RecipeSearchFailure({required this.failure, super.history});
  @override
  List<Object?> get props => [failure, history];
}

class RecipeSearchBloc extends Bloc<RecipeSearchEvent, RecipeSearchState> {
  final RecipeRepository _repository;
  CancelToken? _cancelToken;

  RecipeSearchBloc(this._repository)
      : super(RecipeSearchInitial(history: _repository.getSearchHistory())) {
    on<RecipeSearchQueryChanged>(_onQueryChanged);
    on<RecipeSearchByLetterRequested>(_onLetterRequested);
    on<RecipeFilterRequested>(_onFilterRequested);
    on<RecipeSearchHistoryLoaded>(_onHistoryLoaded);
    on<RecipeSearchHistoryCleared>(_onHistoryCleared);
  }

  CancelToken _rotateToken() {
    _cancelToken?.cancel('Superseded by newer search');
    final token = CancelToken();
    _cancelToken = token;
    return token;
  }

  Future<void> _onQueryChanged(
    RecipeSearchQueryChanged event,
    Emitter<RecipeSearchState> emit,
  ) async {
    final q = event.query.trim();
    if (q.isEmpty) {
      emit(RecipeSearchInitial(history: _repository.getSearchHistory()));
      return;
    }

    final token = _rotateToken();
    emit(RecipeSearchLoading(history: _repository.getSearchHistory()));

    final res = await _repository.searchByName(q, cancelToken: token);
    if (token.isCancelled) return;

    final history = _repository.getSearchHistory();
    if (res.$2 != null) {
      emit(RecipeSearchFailure(failure: res.$2!, history: history));
      return;
    }

    final meals = (res.$1 ?? const []).map((m) => m.toSummary()).toList();
    if (meals.isEmpty) {
      emit(RecipeSearchEmpty(activeLabel: q, history: history));
    } else {
      emit(RecipeSearchSuccess(results: meals, activeLabel: q, history: history));
    }
  }

  Future<void> _onLetterRequested(
    RecipeSearchByLetterRequested event,
    Emitter<RecipeSearchState> emit,
  ) async {
    final token = _rotateToken();
    emit(RecipeSearchLoading(history: state.history));

    final res =
        await _repository.searchByFirstLetter(event.letter, cancelToken: token);
    if (token.isCancelled) return;

    if (res.$2 != null) {
      emit(RecipeSearchFailure(failure: res.$2!, history: state.history));
      return;
    }
    final meals = (res.$1 ?? const []).map((m) => m.toSummary()).toList();
    if (meals.isEmpty) {
      emit(RecipeSearchEmpty(
        activeLabel: 'Letter ${event.letter.toUpperCase()}',
        history: state.history,
      ));
    } else {
      emit(RecipeSearchSuccess(
        results: meals,
        activeLabel: 'Letter ${event.letter.toUpperCase()}',
        history: state.history,
      ));
    }
  }

  Future<void> _onFilterRequested(
    RecipeFilterRequested event,
    Emitter<RecipeSearchState> emit,
  ) async {
    final token = _rotateToken();
    emit(RecipeSearchLoading(history: state.history));

    final res = await _repository.filterBy(
      category: event.category,
      area: event.area,
      ingredient: event.ingredient,
      cancelToken: token,
    );
    if (token.isCancelled) return;

    if (res.$2 != null) {
      emit(RecipeSearchFailure(failure: res.$2!, history: state.history));
      return;
    }
    final label = event.category ?? event.area ?? event.ingredient ?? 'Filtered';
    final meals = res.$1 ?? const [];
    if (meals.isEmpty) {
      emit(RecipeSearchEmpty(activeLabel: label, history: state.history));
    } else {
      emit(RecipeSearchSuccess(
        results: meals,
        activeLabel: label,
        history: state.history,
      ));
    }
  }

  void _onHistoryLoaded(
    RecipeSearchHistoryLoaded event,
    Emitter<RecipeSearchState> emit,
  ) {
    emit(RecipeSearchInitial(history: _repository.getSearchHistory()));
  }

  Future<void> _onHistoryCleared(
    RecipeSearchHistoryCleared event,
    Emitter<RecipeSearchState> emit,
  ) async {
    await _repository.clearSearchHistory();
    emit(const RecipeSearchInitial(history: []));
  }

  @override
  Future<void> close() {
    _cancelToken?.cancel('RecipeSearchBloc closed');
    return super.close();
  }
}
