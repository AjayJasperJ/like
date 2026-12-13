import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:meal_planner_app/core/di/injection_container.dart';
import 'package:meal_planner_app/core/theme/app_theme.dart';
import 'package:meal_planner_app/core/widgets/deferred_feature_view.dart';
import 'package:meal_planner_app/features/categories/presentation/bloc/category_bloc.dart';
import 'package:meal_planner_app/features/favorites/presentation/pages/favorites_page.dart'
    deferred as favorites;
import 'package:meal_planner_app/features/home/presentation/bloc/home_bloc.dart';
import 'package:meal_planner_app/features/home/presentation/pages/home_page.dart';
import 'package:meal_planner_app/features/meal_planner/presentation/pages/meal_planner_page.dart'
    deferred as meal_planner;
import 'package:meal_planner_app/features/recently_viewed/presentation/bloc/recently_viewed_bloc.dart';
import 'package:meal_planner_app/features/recipes/presentation/pages/discover_page.dart'
    deferred as discover;
import 'package:meal_planner_app/features/settings/presentation/pages/settings_page.dart'
    deferred as settings;

class MealPlannerApp extends StatelessWidget {
  const MealPlannerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => sl<HomeBloc>()..add(const HomeLoadRequested()),
        ),
        BlocProvider(
          create: (_) => sl<CategoryBloc>()..add(const CategoriesLoadRequested()),
        ),
        BlocProvider(create: (_) => sl<RecentlyViewedBloc>()),
      ],
      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: sl<ValueNotifier<ThemeMode>>(),
        builder: (context, themeMode, _) => MaterialApp(
          title: 'LIKE Meal Planner',
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: themeMode,
          home: const _MainShell(),
        ),
      ),
    );
  }
}

class _MainShell extends StatefulWidget {
  const _MainShell();

  @override
  State<_MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<_MainShell> {
  int _index = 0;
  final Set<int> _visitedTabs = {0};

  void _selectTab(int i) {
    setState(() {
      _index = i;
      _visitedTabs.add(i);
    });
  }

  Widget _buildTab(int index) {
    if (!_visitedTabs.contains(index)) {
      return const SizedBox.shrink();
    }
    return switch (index) {
      0 => HomePage(onOpenDiscover: () => _selectTab(1)),
      1 => DeferredFeatureView(
          featureKey: 'discover',
          loadingLabel: 'Discover',
          loadLibrary: discover.loadLibrary,
          builder: (_) => discover.buildDiscoverFeature(),
        ),
      2 => DeferredFeatureView(
          featureKey: 'meal_planner',
          loadingLabel: 'Meal Planner',
          loadLibrary: meal_planner.loadLibrary,
          builder: (_) => meal_planner.buildMealPlannerFeature(),
        ),
      3 => DeferredFeatureView(
          featureKey: 'favorites',
          loadingLabel: 'Favorites',
          loadLibrary: favorites.loadLibrary,
          builder: (_) => favorites.buildFavoritesFeature(),
        ),
      4 => DeferredFeatureView(
          featureKey: 'settings',
          loadingLabel: 'Settings',
          loadLibrary: settings.loadLibrary,
          builder: (_) => settings.buildSettingsFeature(),
        ),
      _ => const SizedBox.shrink(),
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: List<Widget>.generate(5, _buildTab),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _selectTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            label: 'Discover',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            label: 'Planner',
          ),
          NavigationDestination(
            icon: Icon(Icons.favorite_border),
            label: 'Favorites',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
