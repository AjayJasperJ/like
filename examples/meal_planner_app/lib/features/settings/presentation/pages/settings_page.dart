import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:meal_planner_app/core/di/injection_container.dart';
import 'package:meal_planner_app/core/network/meal_api_client.dart';
import 'package:meal_planner_app/core/storage/local_storage_service.dart';
import 'package:meal_planner_app/features/recently_viewed/presentation/bloc/recently_viewed_bloc.dart';
import 'package:meal_planner_app/features/settings/data/settings_repository.dart';
import 'package:meal_planner_app/features/recipes/presentation/bloc/recipe_search_bloc.dart';
import 'package:meal_planner_app/features/settings/presentation/bloc/settings_bloc.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: BlocBuilder<SettingsBloc, SettingsState>(
        builder: (context, state) {
          final isDark = state.themeMode == ThemeMode.dark;
          return ListView(
            children: [
              SwitchListTile(
                title: const Text('Dark Mode'),
                value: isDark,
                onChanged: (v) =>
                    context.read<SettingsBloc>().add(SettingsThemeToggled(v)),
              ),
              ListTile(
                leading: const Icon(Icons.cached),
                title: const Text('Clear API & Image Cache'),
                onTap: () {
                  context
                      .read<SettingsBloc>()
                      .add(const SettingsCacheCleared());
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('API & image cache cleared')),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.history),
                title: const Text('Clear Search History'),
                onTap: () {
                  context
                      .read<RecipeSearchBloc>()
                      .add(const RecipeSearchHistoryCleared());
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Search history cleared')),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.visibility_off_outlined),
                title: const Text('Clear Recently Viewed'),
                onTap: () {
                  context
                      .read<RecentlyViewedBloc>()
                      .add(const RecentlyViewedCleared());
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Recently viewed cleared')),
                  );
                },
              ),
              const AboutListTile(
                icon: Icon(Icons.info_outline),
                applicationName: 'LIKE Meal Planner',
                applicationVersion: '1.0.0',
              ),
            ],
          );
        },
      ),
    );
  }
}

Widget buildSettingsFeature() {
  if (!sl.isRegistered<SettingsRepository>()) {
    sl.registerLazySingleton<SettingsRepository>(
      () => SettingsRepository(
        sl<LocalStorageService>(),
        sl<MealApiClient>(),
      ),
    );
  }
  if (!sl.isRegistered<SettingsBloc>()) {
    sl.registerFactory<SettingsBloc>(
      () => SettingsBloc(sl<SettingsRepository>()),
    );
  }
  return BlocProvider(
    create: (_) => sl<SettingsBloc>(),
    child: const SettingsPage(),
  );
}
