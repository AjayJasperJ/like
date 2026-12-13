import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:like/like.dart';
import 'package:meal_planner_app/features/home/presentation/bloc/home_bloc.dart';
import 'package:meal_planner_app/features/recently_viewed/presentation/bloc/recently_viewed_bloc.dart';
import 'package:meal_planner_app/features/recipes/presentation/pages/recipe_details_page.dart';

class HomePage extends StatefulWidget {
  final VoidCallback onOpenDiscover;

  const HomePage({super.key, required this.onOpenDiscover});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with LikeScreenMixin<HomePage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Meal Planner'),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: widget.onOpenDiscover,
          ),
          IconButton(
            icon: const Icon(Icons.casino_outlined),
            tooltip: 'Random Meal',
            onPressed: () =>
                context.read<HomeBloc>().add(const HomeRandomMealRequested()),
          ),
        ],
      ),
      body: BlocBuilder<HomeBloc, StateResponse<HomeData>>(
        builder: (context, state) => LikeBuilder<HomeData>(
          observe: () => state,
          onIdle: () => const Center(child: CircularProgressIndicator()),
          onError: (error) => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(error.message),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () =>
                      context.read<HomeBloc>().add(const HomeLoadRequested()),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
          onSuccess: (loaded, _, _) => RefreshIndicator(
            onRefresh: () async =>
                context.read<HomeBloc>().add(const HomeLoadRequested()),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (loaded.randomMeal != null) ...[
                  Text(
                    'Random Discovery',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => RecipeDetailsPage(
                            mealId: loaded.randomMeal!.id,
                            initialTitle: loaded.randomMeal!.name,
                          ),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          LikeCacheImage(
                            imageUrl: loaded.randomMeal!.thumbnail,
                            height: 160,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          ),
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(
                              loaded.randomMeal!.name,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                Text(
                  'Popular Categories',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 44,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: loaded.categories.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, i) => ActionChip(
                      label: Text(loaded.categories[i].name),
                      onPressed: widget.onOpenDiscover,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                BlocBuilder<RecentlyViewedBloc, RecentlyViewedState>(
                  builder: (context, recent) {
                    if (recent.items.isEmpty) return const SizedBox.shrink();
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Recently Viewed',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 130,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: recent.items.length,
                            separatorBuilder: (_, _) => const SizedBox(width: 8),
                            itemBuilder: (_, i) {
                              final m = recent.items[i];
                              return SizedBox(
                                width: 120,
                                child: Card(
                                  clipBehavior: Clip.antiAlias,
                                  child: InkWell(
                                    onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => RecipeDetailsPage(
                                          mealId: m.id,
                                          initialTitle: m.name,
                                        ),
                                      ),
                                    ),
                                    child: Column(
                                      children: [
                                        Expanded(
                                          child: LikeCacheImage(
                                            imageUrl: m.thumbnail,
                                            width: double.infinity,
                                            fit: BoxFit.cover,
                                          ),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.all(4),
                                          child: Text(
                                            m.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                    );
                  },
                ),
                Text(
                  'Featured Seafood',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                ...loaded.featuredMeals.map(
                  (m) => ListTile(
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
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => RecipeDetailsPage(
                          mealId: m.id,
                          initialTitle: m.name,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
