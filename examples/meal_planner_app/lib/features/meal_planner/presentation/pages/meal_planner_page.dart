import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:meal_planner_app/core/di/injection_container.dart';
import 'package:meal_planner_app/core/storage/local_storage_service.dart';
import 'package:meal_planner_app/features/meal_planner/data/meal_planner_repository.dart';
import 'package:meal_planner_app/features/meal_planner/domain/models/meal_plan_entry.dart';
import 'package:meal_planner_app/features/meal_planner/presentation/bloc/meal_planner_bloc.dart';
import 'package:meal_planner_app/features/recipes/presentation/pages/recipe_details_page.dart';
import 'package:meal_planner_app/features/shopping_list/presentation/bloc/shopping_list_bloc.dart';
import 'package:meal_planner_app/features/shopping_list/presentation/pages/shopping_list_page.dart';

class MealPlannerPage extends StatelessWidget {
  const MealPlannerPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Weekly Meal Planner'),
        actions: [
          IconButton(
            icon: const Icon(Icons.shopping_cart_outlined),
            tooltip: 'Shopping List',
            onPressed: () {
              final entries = context.read<MealPlannerBloc>().state.entries;
              context
                  .read<ShoppingListBloc>()
                  .add(ShoppingListGeneratedFromPlan(entries));
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ShoppingListPage()),
              );
            },
          ),
        ],
      ),
      body: BlocBuilder<MealPlannerBloc, MealPlannerState>(
        builder: (context, state) {
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: WeekDay.values.length,
            itemBuilder: (_, idx) {
              final day = WeekDay.values[idx];
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        day.name.toUpperCase(),
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const Divider(),
                      ...MealSlot.values.map((slot) {
                        final entry = state.entryFor(day, slot);
                        return ListTile(
                          dense: true,
                          title: Text(slot.name.toUpperCase()),
                          subtitle: Text(
                            entry?.meal.name ?? 'Not planned (assign from recipe)',
                          ),
                          trailing: entry == null
                              ? null
                              : IconButton(
                                  icon: const Icon(Icons.close),
                                  onPressed: () =>
                                      context.read<MealPlannerBloc>().add(
                                            MealRemovedFromSlot(
                                              day: day,
                                              slot: slot,
                                            ),
                                          ),
                                ),
                          onTap: entry == null
                              ? null
                              : () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => RecipeDetailsPage(
                                        mealId: entry.meal.id,
                                        initialTitle: entry.meal.name,
                                      ),
                                    ),
                                  ),
                        );
                      }),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

Widget buildMealPlannerFeature() {
  if (!sl.isRegistered<MealPlannerRepository>()) {
    sl.registerLazySingleton<MealPlannerRepository>(
      () => MealPlannerRepository(sl<LocalStorageService>()),
    );
  }
  if (!sl.isRegistered<MealPlannerBloc>()) {
    sl.registerFactory<MealPlannerBloc>(
      () => MealPlannerBloc(sl<MealPlannerRepository>()),
    );
  }
  return BlocProvider(
    create: (_) => sl<MealPlannerBloc>(),
    child: const MealPlannerPage(),
  );
}
