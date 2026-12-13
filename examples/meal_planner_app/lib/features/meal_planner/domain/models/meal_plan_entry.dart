import 'package:equatable/equatable.dart';
import 'package:meal_planner_app/features/recipes/domain/models/meal.dart';

enum MealSlot { breakfast, lunch, dinner }

enum WeekDay {
  monday,
  tuesday,
  wednesday,
  thursday,
  friday,
  saturday,
  sunday,
}

/// A planned meal assigned to a specific [day] and [slot].
class MealPlanEntry extends Equatable {
  final WeekDay day;
  final MealSlot slot;
  final Meal meal;

  const MealPlanEntry({
    required this.day,
    required this.slot,
    required this.meal,
  });

  factory MealPlanEntry.fromJson(Map<String, dynamic> json) => MealPlanEntry(
        day: WeekDay.values.firstWhere(
          (d) => d.name == json['day'],
          orElse: () => WeekDay.monday,
        ),
        slot: MealSlot.values.firstWhere(
          (s) => s.name == json['slot'],
          orElse: () => MealSlot.dinner,
        ),
        meal: Meal.fromJson(json['meal'] as Map<String, dynamic>),
      );

  Map<String, dynamic> toJson() => {
        'day': day.name,
        'slot': slot.name,
        'meal': meal.toJson(),
      };

  @override
  List<Object?> get props => [day, slot, meal];
}
