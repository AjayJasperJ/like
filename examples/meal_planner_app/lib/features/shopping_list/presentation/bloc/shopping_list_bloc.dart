import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:meal_planner_app/features/meal_planner/domain/models/meal_plan_entry.dart';
import 'package:meal_planner_app/features/shopping_list/data/shopping_list_repository.dart';
import 'package:meal_planner_app/features/shopping_list/domain/models/shopping_item.dart';

sealed class ShoppingListEvent extends Equatable {
  const ShoppingListEvent();
  @override
  List<Object?> get props => [];
}

final class ShoppingListGeneratedFromPlan extends ShoppingListEvent {
  final List<MealPlanEntry> entries;
  const ShoppingListGeneratedFromPlan(this.entries);
  @override
  List<Object?> get props => [entries];
}

final class ShoppingItemAdded extends ShoppingListEvent {
  final String name;
  final String measure;
  const ShoppingItemAdded({required this.name, this.measure = ''});
  @override
  List<Object?> get props => [name, measure];
}

final class ShoppingItemToggled extends ShoppingListEvent {
  final String id;
  const ShoppingItemToggled(this.id);
  @override
  List<Object?> get props => [id];
}

final class ShoppingItemRemoved extends ShoppingListEvent {
  final String id;
  const ShoppingItemRemoved(this.id);
  @override
  List<Object?> get props => [id];
}

final class ShoppingCompletedCleared extends ShoppingListEvent {
  const ShoppingCompletedCleared();
}

final class ShoppingListState extends Equatable {
  final List<ShoppingItem> items;
  const ShoppingListState({this.items = const []});
  @override
  List<Object?> get props => [items];
}

class ShoppingListBloc extends Bloc<ShoppingListEvent, ShoppingListState> {
  final ShoppingListRepository _repository;

  ShoppingListBloc(this._repository)
      : super(ShoppingListState(items: _repository.getItems())) {
    on<ShoppingListGeneratedFromPlan>((event, emit) async {
      final items = await _repository.generateFromPlan(event.entries);
      emit(ShoppingListState(items: items));
    });
    on<ShoppingItemAdded>((event, emit) async {
      if (event.name.trim().isEmpty) return;
      final items = await _repository.addManualItem(event.name, event.measure);
      emit(ShoppingListState(items: items));
    });
    on<ShoppingItemToggled>((event, emit) async {
      final items = await _repository.togglePurchased(event.id);
      emit(ShoppingListState(items: items));
    });
    on<ShoppingItemRemoved>((event, emit) async {
      final items = await _repository.removeItem(event.id);
      emit(ShoppingListState(items: items));
    });
    on<ShoppingCompletedCleared>((event, emit) async {
      final items = await _repository.clearCompleted();
      emit(ShoppingListState(items: items));
    });
  }
}
