import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:like/like.dart';
import 'package:meal_planner_app/core/di/injection_container.dart';
import 'package:meal_planner_app/features/favorites/presentation/bloc/favorites_bloc.dart';
import 'package:meal_planner_app/features/meal_planner/domain/models/meal_plan_entry.dart';
import 'package:meal_planner_app/features/meal_planner/presentation/bloc/meal_planner_bloc.dart';
import 'package:meal_planner_app/features/recently_viewed/presentation/bloc/recently_viewed_bloc.dart';
import 'package:meal_planner_app/features/recipes/domain/models/meal.dart';
import 'package:meal_planner_app/features/recipes/presentation/bloc/recipe_details_bloc.dart';

class RecipeDetailsPage extends StatelessWidget {
  final String mealId;
  final String? initialTitle;

  const RecipeDetailsPage({
    super.key,
    required this.mealId,
    this.initialTitle,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<RecipeDetailsBloc>()..add(RecipeDetailsRequested(mealId)),
      child: Scaffold(
        appBar: AppBar(title: Text(initialTitle ?? 'Recipe Details')),
        body: BlocConsumer<RecipeDetailsBloc, RecipeDetailsState>(
          listener: (context, state) {
            if (state is RecipeDetailsLoaded) {
              context
                  .read<RecentlyViewedBloc>()
                  .add(RecentlyViewedRecorded(state.meal.toSummary()));
            }
          },
          builder: (context, state) {
            if (state is RecipeDetailsLoading || state is RecipeDetailsInitial) {
              return const Center(child: CircularProgressIndicator());
            }
            if (state is RecipeDetailsFailure) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(state.failure.message),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => context
                          .read<RecipeDetailsBloc>()
                          .add(RecipeDetailsRequested(mealId)),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              );
            }
            final meal = (state as RecipeDetailsLoaded).meal;
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: LikeCacheImage(
                    imageUrl: meal.thumbnail,
                    height: 220,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        meal.name,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ),
                    BlocBuilder<FavoritesBloc, FavoritesState>(
                      builder: (context, favState) {
                        final isFav = favState is FavoritesLoaded &&
                            favState.isFavorite(meal.id);
                        return IconButton(
                          icon: Icon(
                            isFav ? Icons.favorite : Icons.favorite_border,
                            color: isFav ? Colors.red : null,
                          ),
                          onPressed: () => context
                              .read<FavoritesBloc>()
                              .add(FavoriteToggled(meal)),
                        );
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.calendar_month),
                      tooltip: 'Add to Meal Plan',
                      onPressed: () => _showAssignDialog(context, meal),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    if (meal.category.isNotEmpty) Chip(label: Text(meal.category)),
                    if (meal.area.isNotEmpty) Chip(label: Text(meal.area)),
                    ...meal.tags.map((t) => Chip(label: Text('#$t'))),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'Ingredients',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                ...meal.ingredients.map(
                  (ing) => ListTile(
                    dense: true,
                    leading: const Icon(Icons.check_circle_outline, size: 18),
                    title: Text(ing.ingredient),
                    trailing: Text(ing.measure),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Instructions',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(meal.instructions),
                if (meal.youtubeUrl != null) ...[
                  const SizedBox(height: 12),
                  Text('YouTube: ${meal.youtubeUrl}'),
                ],
                if (meal.sourceUrl != null) ...[
                  const SizedBox(height: 6),
                  Text('Source: ${meal.sourceUrl}'),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _showAssignDialog(BuildContext context, Meal meal) async {
    var selectedDay = WeekDay.monday;
    var selectedSlot = MealSlot.dinner;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Assign to Meal Plan'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<WeekDay>(
                initialValue: selectedDay,
                decoration: const InputDecoration(labelText: 'Day'),
                items: WeekDay.values
                    .map((d) => DropdownMenuItem(value: d, child: Text(d.name)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => selectedDay = v);
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<MealSlot>(
                initialValue: selectedSlot,
                decoration: const InputDecoration(labelText: 'Slot'),
                items: MealSlot.values
                    .map((s) => DropdownMenuItem(value: s, child: Text(s.name)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => selectedSlot = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                context.read<MealPlannerBloc>().add(
                      MealAssignedToSlot(
                        day: selectedDay,
                        slot: selectedSlot,
                        meal: meal,
                      ),
                    );
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Added ${meal.name} to ${selectedDay.name} ${selectedSlot.name}',
                    ),
                  ),
                );
              },
              child: const Text('Assign'),
            ),
          ],
        ),
      ),
    );
  }
}
