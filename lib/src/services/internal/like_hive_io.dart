import 'package:hive_flutter/hive_flutter.dart';

/// Initializes Hive in the platform application documents directory.
Future<void> initLikeHive(String subDir) => Hive.initFlutter(subDir);
