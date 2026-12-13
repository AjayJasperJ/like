import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Local persistence wrapper for application data and user preferences.
class LocalStorageService {
  final SharedPreferences _prefs;

  LocalStorageService(this._prefs);

  Future<void> writeJsonList(String key, List<Map<String, dynamic>> items) async {
    await _prefs.setString(key, jsonEncode(items));
  }

  List<Map<String, dynamic>> readJsonList(String key) {
    final raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw);
    if (decoded is! List) return [];
    return decoded.whereType<Map<String, dynamic>>().toList();
  }

  Future<void> writeStringList(String key, List<String> items) async {
    await _prefs.setStringList(key, items);
  }

  List<String> readStringList(String key) => _prefs.getStringList(key) ?? [];

  Future<void> writeBool(String key, bool value) => _prefs.setBool(key, value);

  bool? readBool(String key) => _prefs.getBool(key);

  Future<void> remove(String key) => _prefs.remove(key);
}
