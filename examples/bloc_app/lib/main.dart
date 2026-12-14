import 'package:flutter/material.dart';
import 'package:like/like.dart';
import 'paginated_bloc_example.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await LikeService.init(
      config: LikeConfig(
        projectName: 'like_bloc_paginated',
        baseUrl: 'https://dummyjson.com',
        compactApiLogs: true,
      ),
    );
    runApp(const PaginatedFeedApp());
  } catch (_) {
    runApp(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Unable to open local storage. Please retry.'),
                FilledButton(onPressed: main, child: const Text('Retry')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
