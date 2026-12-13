import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:like/like.dart';
import 'package:meal_planner_app/features/categories/presentation/bloc/category_bloc.dart';
import 'package:meal_planner_app/core/di/injection_container.dart';
import 'package:meal_planner_app/features/recipes/data/recipe_repository.dart';
import 'package:meal_planner_app/features/recipes/presentation/bloc/recipe_search_bloc.dart';
import 'package:meal_planner_app/features/recipes/presentation/pages/recipe_details_page.dart';

class DiscoverPage extends StatefulWidget {
  const DiscoverPage({super.key});

  @override
  State<DiscoverPage> createState() => _DiscoverPageState();
}

class _DiscoverPageState extends State<DiscoverPage> {
  final _controller = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      context.read<RecipeSearchBloc>().add(RecipeSearchQueryChanged(value));
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Discover Recipes')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _controller,
              onChanged: _onChanged,
              decoration: InputDecoration(
                hintText: 'Search meals (e.g. Arrabiata)...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _controller.clear();
                    context
                        .read<RecipeSearchBloc>()
                        .add(const RecipeSearchQueryChanged(''));
                  },
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          BlocBuilder<CategoryBloc, CategoryState>(
            builder: (context, catState) {
              if (catState is! CategoryLoaded) return const SizedBox.shrink();
              return SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    ...catState.categories.take(8).map(
                          (c) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: FilterChip(
                              label: Text(c.name),
                              onSelected: (_) => context
                                  .read<RecipeSearchBloc>()
                                  .add(RecipeFilterRequested(category: c.name)),
                            ),
                          ),
                        ),
                    ...catState.areas.take(6).map(
                          (a) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ActionChip(
                              label: Text(a),
                              onPressed: () => context
                                  .read<RecipeSearchBloc>()
                                  .add(RecipeFilterRequested(area: a)),
                            ),
                          ),
                        ),
                  ],
                ),
              );
            },
          ),
          Expanded(
            child: BlocBuilder<RecipeSearchBloc, RecipeSearchState>(
              builder: (context, state) {
                if (state is RecipeSearchLoading) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (state is RecipeSearchFailure) {
                  return Center(child: Text(state.failure.message));
                }
                if (state is RecipeSearchEmpty) {
                  return Center(
                    child: Text('No recipes found for "${state.activeLabel}".'),
                  );
                }
                if (state is RecipeSearchSuccess) {
                  return ListView.builder(
                    itemCount: state.results.length,
                    itemBuilder: (_, i) {
                      final m = state.results[i];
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
                  );
                }
                if (state.history.isEmpty) {
                  return const Center(
                    child: Text('Search by name or tap a category/cuisine.'),
                  );
                }
                return ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Recent Searches',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        TextButton(
                          onPressed: () => context
                              .read<RecipeSearchBloc>()
                              .add(const RecipeSearchHistoryCleared()),
                          child: const Text('Clear'),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 8,
                      children: state.history
                          .map(
                            (term) => ActionChip(
                              label: Text(term),
                              onPressed: () {
                                _controller.text = term;
                                context
                                    .read<RecipeSearchBloc>()
                                    .add(RecipeSearchQueryChanged(term));
                              },
                            ),
                          )
                          .toList(),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

Widget buildDiscoverFeature() {
  if (!sl.isRegistered<RecipeSearchBloc>()) {
    sl.registerFactory<RecipeSearchBloc>(
      () => RecipeSearchBloc(sl<RecipeRepository>()),
    );
  }
  return BlocProvider(
    create: (_) => sl<RecipeSearchBloc>(),
    child: const DiscoverPage(),
  );
}
