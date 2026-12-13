import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:meal_planner_app/features/recently_viewed/data/recently_viewed_repository.dart';
import 'package:meal_planner_app/features/recipes/domain/models/meal.dart';

sealed class RecentlyViewedEvent extends Equatable {
  const RecentlyViewedEvent();
  @override
  List<Object?> get props => [];
}

final class RecentlyViewedRecorded extends RecentlyViewedEvent {
  final MealSummary meal;
  const RecentlyViewedRecorded(this.meal);
  @override
  List<Object?> get props => [meal];
}

final class RecentlyViewedRemoved extends RecentlyViewedEvent {
  final String mealId;
  const RecentlyViewedRemoved(this.mealId);
  @override
  List<Object?> get props => [mealId];
}

final class RecentlyViewedCleared extends RecentlyViewedEvent {
  const RecentlyViewedCleared();
}

final class RecentlyViewedState extends Equatable {
  final List<MealSummary> items;
  const RecentlyViewedState({this.items = const []});
  @override
  List<Object?> get props => [items];
}

class RecentlyViewedBloc
    extends Bloc<RecentlyViewedEvent, RecentlyViewedState> {
  final RecentlyViewedRepository _repository;

  RecentlyViewedBloc(this._repository)
      : super(RecentlyViewedState(items: _repository.getRecentlyViewed())) {
    on<RecentlyViewedRecorded>((event, emit) async {
      final items = await _repository.recordView(event.meal);
      emit(RecentlyViewedState(items: items));
    });
    on<RecentlyViewedRemoved>((event, emit) async {
      final items = await _repository.removeItem(event.mealId);
      emit(RecentlyViewedState(items: items));
    });
    on<RecentlyViewedCleared>((event, emit) async {
      await _repository.clearHistory();
      emit(const RecentlyViewedState(items: []));
    });
  }
}
