import 'package:like/src/client/internal/like_worker.dart';
import 'package:flutter/foundation.dart';

/// Internal utility for high-performance data mapping using isolates.
class LikeMapper {
  /// Maps data to a model, using [compute] if the data size is likely large.
  /// thresholdKB is used to decide if the operation should be offloaded to an isolate.
  static Future<T> map<T>(
    dynamic data,
    T Function(dynamic) parser, {
    int thresholdKB = 50,
  }) async {
    // If data is null or threshold is negative (force main thread), just parse.
    if (data == null || thresholdKB < 0) {
      return parser(data);
    }

    final thresholdBytes = thresholdKB * 1024;
    if ((data is Map || data is List) &&
        _exceedsThreshold(data, thresholdBytes)) {
      // We use compute for large payloads to keep the main thread smooth.
      // Note: parser must be a top-level or static function to work with compute.
      try {
        return await runInLikeWorker(_parseInIsolate, _MapperTask(data, parser));
      } catch (e) {
        // Fallback to main thread if compute fails (e.g. non-sendable parser)
        return parser(data);
      }
    }

    return parser(data);
  }

  static bool _exceedsThreshold(dynamic value, int thresholdBytes) {
    if (thresholdBytes <= 0) return true;
    return _remainingBudget(value, 0, thresholdBytes) <= 0;
  }

  static int _remainingBudget(dynamic node, int depth, int remaining) {
    if (remaining <= 0) return 0;
    if (depth > 16) return remaining;
    if (node is String) {
      return remaining - (node.length + 2);
    }
    if (node is Map) {
      var budget = remaining - 2;
      if (budget <= 0) return 0;
      for (final entry in node.entries) {
        budget -= entry.key.toString().length + 4;
        if (budget <= 0) return 0;
        budget = _remainingBudget(entry.value, depth + 1, budget);
        if (budget <= 0) return 0;
      }
      return budget;
    }
    if (node is List) {
      var budget = remaining - 2;
      if (budget <= 0) return 0;
      for (final item in node) {
        budget -= 2;
        if (budget <= 0) return 0;
        budget = _remainingBudget(item, depth + 1, budget);
        if (budget <= 0) return 0;
      }
      return budget;
    }
    return remaining - 8;
  }

  static T _parseInIsolate<T>(_MapperTask<T> task) {
    return task.parser(task.data);
  }
}

class _MapperTask<T> {
  final dynamic data;
  final T Function(dynamic) parser;
  _MapperTask(this.data, this.parser);
}
