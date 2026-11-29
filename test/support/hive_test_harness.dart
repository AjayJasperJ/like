import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:like/testing.dart';

import 'test_fixtures.dart';

/// Manages isolated temporary Hive & path_provider directories for IO tests.
class HiveTestHarness {
  Directory? _tempDir;
  bool _pathProviderMocked = false;

  static const MethodChannel _pathProviderChannel = MethodChannel(
    'plugins.flutter.io/path_provider',
  );
  static const MethodChannel _connectivityChannel = MethodChannel(
    'dev.fluttercommunity.plus/connectivity',
  );
  static const MethodChannel _connectivityStatusChannel = MethodChannel(
    'dev.fluttercommunity.plus/connectivity_status',
  );

  String get path => _tempDir!.path;

  Future<void> setUp({LikeConfig? config, bool initLikeService = true}) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    _tempDir = await Directory.systemTemp.createTemp('like_test_');

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProviderChannel, (
          MethodCall call,
        ) async {
          return _tempDir!.path;
        });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_connectivityChannel, (
          MethodCall call,
        ) async {
          return <String>['wifi'];
        });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_connectivityStatusChannel, (
          MethodCall call,
        ) async {
          return null;
        });
    _pathProviderMocked = true;

    await resetAllLikeGlobals(closeBoxes: true);
    Hive.init(_tempDir!.path);

    if (initLikeService) {
      await LikeService.init(
        config: config ?? TestFixtures.defaultTestConfig(),
      );
    }
  }

  Future<void> tearDown() async {
    await resetAllLikeGlobals(closeBoxes: true);
    try {
      await Hive.close();
    } catch (_) {}

    if (_pathProviderMocked) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_pathProviderChannel, null);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_connectivityChannel, null);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_connectivityStatusChannel, null);
      _pathProviderMocked = false;
    }

    if (_tempDir != null && await _tempDir!.exists()) {
      try {
        await _tempDir!.delete(recursive: true);
      } catch (_) {}
      _tempDir = null;
    }
  }
}
