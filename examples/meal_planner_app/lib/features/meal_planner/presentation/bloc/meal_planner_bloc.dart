import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:meal_planner_app/features/meal_planner/data/meal_planner_repository.dart';
import 'package:meal_planner_app/features/meal_planner/domain/models/meal_plan_entry.dart';
import 'package:meal_planner_app/features/recipes/domain/models/meal.dart';

sealed class MealPlannerEvent extends Equatable {
  const MealPlannerEvent();
  @override
  List<Object?> get props => [];
}

final class MealPlannerLoadedEvent extends MealPlannerEvent {
  const MealPlannerLoadedEvent();
}

final class MealAssignedToSlot extends MealPlannerEvent {
  final WeekDay day;
  final MealSlot slot;
  final Meal meal;

  const MealAssignedToSlot({
    required this.day,
    required this.slot,
    required this.meal,
  });

  @override
  List<Object?> get props => [day, slot, meal];
}

final class MealRemovedFromSlot extends MealPlannerEvent {
  final WeekDay day;
  final MealSlot slot;

  const MealRemovedFromSlot({required this.day, required this.slot});

  @override
  List<Object?> get props => [day, slot];
}

final class MealPlannerState extends Equatable {
  final List<MealPlanEntry> entries;

  const MealPlannerState({this.entries = const []});

  MealPlanEntry? entryFor(WeekDay day, MealSlot slot) {
    for (final e in entries) {
      if (e.day == day && e.slot == slot) return e;
    }
    return null;
  }

  @override
  List<Object?> get props => [entries];
}

class MealPlannerBloc extends Bloc<MealPlannerEvent, MealPlannerState> {
  final MealPlannerRepository _repository;

  MealPlannerBloc(this._repository)
      : super(MealPlannerState(entries: _repository.getEntries())) {
    on<MealPlannerLoadedEvent>((event, emit) {
      emit(MealPlannerState(entries: _repository.getEntries()));
    });
    on<MealAssignedToSlot>((event, emit) async {
      final updated = await _repository.assignMeal(
        day: event.day,
        slot: event.slot,
        meal: event.meal,
      );
      emit(MealPlannerState(entries: updated));
    });
    on<MealRemovedFromSlot>((event, emit) async {
      final updated = await _repository.removeMeal(
        day: event.day,
        slot: event.slot,
      );
      emit(MealPlannerState(entries: updated));
    });
  }
}
