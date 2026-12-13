import 'package:flutter/material.dart';
import 'package:meal_planner_app/core/network/meal_api_client.dart';
import 'package:meal_planner_app/core/storage/local_storage_service.dart';

/// Persists user preferences (theme) and coordinates cache clearing.
class SettingsRepository {
  static const _darkModeKey = 'is_dark_mode_v1';

  final LocalStorageService _storage;
  final MealApiClient _apiClient;

  SettingsRepository(this._storage, this._apiClient);

  ThemeMode getThemeMode() {
    final isDark = _storage.readBool(_darkModeKey);
    if (isDark == null) return ThemeMode.system;
    return isDark ? ThemeMode.dark : ThemeMode.light;
  }

  Future<ThemeMode> setDarkMode(bool isDark) async {
    await _storage.writeBool(_darkModeKey, isDark);
    return isDark ? ThemeMode.dark : ThemeMode.light;
  }

  Future<void> clearApiCache() => _apiClient.clearHttpCache();
}
