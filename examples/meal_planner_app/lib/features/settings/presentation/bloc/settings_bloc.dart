import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:meal_planner_app/features/settings/data/settings_repository.dart';

sealed class SettingsEvent extends Equatable {
  const SettingsEvent();
  @override
  List<Object?> get props => [];
}

final class SettingsThemeToggled extends SettingsEvent {
  final bool isDark;
  const SettingsThemeToggled(this.isDark);
  @override
  List<Object?> get props => [isDark];
}

final class SettingsCacheCleared extends SettingsEvent {
  const SettingsCacheCleared();
}

final class SettingsState extends Equatable {
  final ThemeMode themeMode;
  final bool cacheCleared;

  const SettingsState({
    this.themeMode = ThemeMode.system,
    this.cacheCleared = false,
  });

  @override
  List<Object?> get props => [themeMode, cacheCleared];
}

class SettingsBloc extends Bloc<SettingsEvent, SettingsState> {
  final SettingsRepository _repository;

  SettingsBloc(this._repository)
      : super(SettingsState(themeMode: _repository.getThemeMode())) {
    on<SettingsThemeToggled>((event, emit) async {
      final mode = await _repository.setDarkMode(event.isDark);
      emit(SettingsState(themeMode: mode));
    });
    on<SettingsCacheCleared>((event, emit) async {
      await _repository.clearApiCache();
      emit(SettingsState(themeMode: state.themeMode, cacheCleared: true));
    });
  }
}
