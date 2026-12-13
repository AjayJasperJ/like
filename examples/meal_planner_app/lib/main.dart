import 'package:flutter/material.dart';
import 'package:meal_planner_app/app.dart';
import 'package:meal_planner_app/core/di/injection_container.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await configureDependencies();
  runApp(const MealPlannerApp());
}
