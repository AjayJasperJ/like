import 'package:like/src/diagnostics/like_redaction.dart';
import 'dart:async';
import 'dart:convert';
import 'package:like/src/services/internal/like_io_stub.dart'
    if (dart.library.io) 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:like/src/services/internal/like_paths_stub.dart'
    if (dart.library.io) 'internal/like_paths_io.dart'
    as like_paths;
import 'package:synchronized/synchronized.dart';
import 'package:like/src/core/like_constants.dart';

enum LikeLogLevel { info, warning, error, debug }

/// Professional logging service for the LIKE networking engine.
/// Supports disk logging, tiered console levels, and api event tracking.
/// Matches the exact logic and feature set of enterprise's LoggerService.
class LikeLogger {
  static File? _logFile;
  static final _lock = Lock();
  static final _logStream = StreamController<String>.broadcast();
  static Stream<String> get logStream => _logStream.stream;
  static const int _maxLogSize = 1024 * 1024 * 5; // 5MB

  static bool _isInitialized = false;

  /// Initializes the logging system.
  static Future<void> init() async {
    if (kReleaseMode || LikeConstants.disableFileLogging || kIsWeb) {
      _logFile = null;
      _isInitialized = true;
      return;
    }

    await _lock.synchronized(() async {
      if (_isInitialized) return;
      try {
        final dirPath = await like_paths.getDocsDirPath();
        if (dirPath == null) {
          _isInitialized = true;
          return;
        }
        final projectNamespace = LikeConstants.projectName
            .toLowerCase()
            .replaceAll(RegExp(r'[^a-z0-9_]'), '_');
        _logFile = File('$dirPath/${projectNamespace}_api_log.txt');
        if (!await _logFile!.exists()) {
          await _logFile!.create(recursive: true);
        }
        _isInitialized = true;
        if (LikeConstants.debugMode && !LikeConstants.silentConsole) {
          debugPrint('[LikeLogger] Initialized at: ${_logFile!.path}');
        }
      } catch (e) {
        if (LikeConstants.debugMode && !LikeConstants.silentConsole) {
          debugPrint('[LikeLogger] Initialization failed: $e');
        }
      }
    });
  }

  static Future<void> _ensureInitialized() async {
    if (!_isInitialized) {
      await init();
    }
  }

  /// Logs a generic message with metadata.
  static Future<void> log({
    required LikeLogLevel level,
    required String category,
    required String message,
    Map<String, dynamic>? details,
  }) async {
    if (kReleaseMode) return;
    await _ensureInitialized();

    final redact = LikeConstants.enableRedaction;
    if (redact) {
      message = LikeRedaction.message(message);
    }
    final timestampStr = DateTime.now().toIso8601String();
    final safeDetails = redact
        ? LikeRedaction.sanitize(
                details,
                sensitiveKeys: LikeConstants.current.sensitiveHeaders,
              )
              as Map<String, Object?>?
        : details;
    final entry = {
      'privacyVersion': 2,
      'timestamp': timestampStr,
      'level': level.name,
      'category': category,
      'message': message,
      if (details != null && details.isNotEmpty) 'details': safeDetails,
    };

    final jsonString = jsonEncode(entry, toEncodable: (o) => o.toString());
    await _writeLine(jsonString);
    _printToConsole(level, category, message, safeDetails, timestampStr);
  }

  /// Specialized API event logging.
  static Future<void> logApi(
    String endpoint, {
    required bool success,
    dynamic response,
    int? statusCode,
    String? requestId,
    String? method,
    dynamic requestHeaders,
    dynamic responseHeaders,
    dynamic requestBody,
    dynamic requestFields,
    dynamic requestQuery,
    bool? shrinkEndpointOnly,
    String? statusText,
  }) async {
    if (kReleaseMode) return;
    final redact = LikeConstants.enableRedaction;
    if (redact) {
      endpoint = LikeRedaction.endpoint(endpoint);
    }
    final shouldShrink = shrinkEndpointOnly ?? LikeConstants.compactApiLogs;
    final finalStatus = statusText ?? (success ? 'SUCCESS' : 'FAILED');

    final message = shouldShrink
        ? '$endpoint ${statusCode != null ? '[$statusCode] ' : ''}: $finalStatus'
        : '$endpoint | $finalStatus';

    await log(
      level: success ? LikeLogLevel.info : LikeLogLevel.error,
      category: 'api',
      message: message,
      details: {
        'success': success,
        'requestId': ?requestId,
        'statusCode': ?statusCode,
        'method': ?method,
        'requestHeaders': ?requestHeaders,
        'responseHeaders': ?responseHeaders,
        if (requestBody != null)
          'requestBody': (redact && kReleaseMode)
              ? LikeRedaction.omitted
              : requestBody,
        'requestFields': ?requestFields,
        'requestQuery': ?requestQuery,
        if (response != null)
          'response': redact
              ? LikeRedaction.apiPayload(response, release: kReleaseMode)
              : response,
        if (shouldShrink) 'shrink': true,
        'status': ?statusText,
      },
    );
  }

  /// Logs the start of an API request.
  static Future<void> logApiRequest(
    String endpoint, {
    required String requestId,
    String? method,
    dynamic headers,
    dynamic body,
    dynamic fields,
    dynamic query,
  }) async {
    if (kReleaseMode || LikeConstants.silentApiStartLogs) return;
    final redact = LikeConstants.enableRedaction;

    await log(
      level: LikeLogLevel.info,
      category: 'api',
      message:
          '${redact ? LikeRedaction.endpoint(endpoint) : endpoint} | STARTED',
      details: {
        'requestId': requestId,
        'method': ?method,
        'headers': ?headers,
        if (body != null)
          'body': (redact && kReleaseMode) ? LikeRedaction.omitted : body,
        'fields': ?fields,
        'query': ?query,
      },
    );
  }

  static Future<void> _writeLine(String line) async {
    if (kReleaseMode) return;
    _logStream.add(line);

    if (LikeConstants.disableFileLogging) return;

    await _lock.synchronized(() async {
      if (_logFile == null) return;
      try {
        if (await _logFile!.length() > _maxLogSize) {
          await _logFile!.writeAsString('', mode: FileMode.write);
        }
        await _logFile!.writeAsString(
          '$line\n',
          mode: FileMode.append,
          flush: true,
        );
      } catch (e) {
        debugPrint('[LikeLogger] Disk log error: $e');
      }
    });
  }

  static void _printToConsole(
    LikeLogLevel level,
    String category,
    String message,
    Map<String, dynamic>? details,
    String fullTimestamp,
  ) {
    if (!kDebugMode || LikeConstants.silentConsole) return;

    if (LikeConstants.silentSyncLogs &&
        ['sync', 'background_sync', 'offline_sync'].contains(category)) {
      return;
    }

    final isApi = category == 'api';
    final shouldShrink = LikeConstants.compactApiLogs;

    final colorCode = level == LikeLogLevel.error
        ? '31'
        : (level == LikeLogLevel.warning ? '33' : '32');
    final color = '\x1B[${colorCode}m';
    const reset = '\x1B[0m';
    final time = fullTimestamp.contains('T')
        ? fullTimestamp.split('T')[1].substring(0, 8)
        : fullTimestamp;

    debugPrint('$color[$time][$category] $message$reset');

    if (details != null && details.isNotEmpty && !(isApi && shouldShrink)) {
      try {
        final prettyJson = const JsonEncoder.withIndent('  ').convert(details);
        debugPrint('$color$prettyJson$reset');
      } catch (e) {
        debugPrint('$color$details$reset');
      }
    }
  }

  /// Sets up global Flutter and platform error tracking.
  static void initGlobalErrorHandling() {
    if (kReleaseMode) return;
    final originalOnError = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) {
      if (originalOnError != null) {
        originalOnError(details);
      } else {
        FlutterError.presentError(details);
      }
      log(
        level: LikeLogLevel.error,
        category: 'flutter_error',
        message: details.exceptionAsString(),
        details: {
          'library': details.library,
          'context': details.context?.toString(),
          'stack': details.stack?.toString(),
        },
      );
    };

    final originalPlatformOnError = PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = (error, stack) {
      log(
        level: LikeLogLevel.error,
        category: 'app_error',
        message: error.toString(),
        details: {'stack': stack.toString()},
      );
      if (originalPlatformOnError != null) {
        return originalPlatformOnError(error, stack);
      }
      return true;
    };
  }

  static Future<String> readLogs() async {
    if (kReleaseMode) return '';
    await _ensureInitialized();
    if (_logFile != null && await _logFile!.exists()) {
      final lines = await _logFile!.readAsLines();
      final safe = <String>[];
      for (final line in lines) {
        try {
          final value = jsonDecode(line);
          if (value is Map && value['privacyVersion'] == 2) {
            safe.add(line);
          }
        } catch (_) {
          // Historical or malformed unredacted entries are never exported.
        }
      }
      return safe.isEmpty ? '' : '${safe.join('\n')}\n';
    }
    return '';
  }

  static Future<void> clearLogs() async {
    if (kReleaseMode) return;
    await _ensureInitialized();
    if (_logFile != null && await _logFile!.exists()) {
      await _logFile!.writeAsString('');
    }
  }
}
