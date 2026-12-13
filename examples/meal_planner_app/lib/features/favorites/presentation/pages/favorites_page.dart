import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:like/like.dart';
import 'package:meal_planner_app/core/di/injection_container.dart';
import 'package:meal_planner_app/core/storage/local_storage_service.dart';
import 'package:meal_planner_app/core/di/injection_container.dart';
import 'package:meal_planner_app/core/storage/local_storage_service.dart';
import 'package:meal_planner_app/features/favorites/data/favorites_repository.dart';
import 'package:meal_planner_app/features/favorites/presentation/bloc/favorites_bloc.dart';
import 'package:meal_planner_app/features/recipes/presentation/pages/recipe_details_page.dart';

class FavoritesPage extends StatelessWidget {
  const FavoritesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Favorites')),
      body: BlocBuilder<FavoritesBloc, FavoritesState>(
        builder: (context, state) {
          final loaded = state as FavoritesLoaded;
          if (loaded.allFavorites.isEmpty) {
            return const Center(child: Text('No favorite recipes yet.'));
          }
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: TextField(
                  onChanged: (q) => context.read<FavoritesBloc>().add(
                        FavoritesFilterChanged(
                          query: q,
                          category: loaded.selectedCategory,
                        ),
                      ),
                  decoration: InputDecoration(
                    hintText: 'Search favorites...',
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: loaded.filteredFavorites.length,
                  itemBuilder: (_, i) {
                    final m = loaded.filteredFavorites[i];
                    return ListTile(
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LikeCacheImage(
                          imageUrl: m.thumbnail,
                          width: 56,
                          height: 56,
                          fit: BoxFit.cover,
                        ),
                      ),
                      title: Text(m.name),
                      subtitle: Text(m.category),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => context
                            .read<FavoritesBloc>()
                            .add(FavoriteRemoved(m.id)),
                      ),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => RecipeDetailsPage(
                            mealId: m.id,
                            initialTitle: m.name,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

Widget buildFavoritesFeature() {
  if (!sl.isRegistered<FavoritesRepository>()) {
    sl.registerLazySingleton<FavoritesRepository>(
      () => FavoritesRepository(sl<LocalStorageService>()),
    );
  }
  if (!sl.isRegistered<FavoritesBloc>()) {
    sl.registerFactory<FavoritesBloc>(
      () => FavoritesBloc(sl<FavoritesRepository>()),
    );
  }
  return BlocProvider(
    create: (_) => sl<FavoritesBloc>(),
    child: const FavoritesPage(),
  );
}
