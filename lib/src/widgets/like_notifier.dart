import 'package:flutter/services.dart';
import 'package:like/src/models/like_error.dart';
import 'package:like/src/models/like_state_response.dart';

T? _castNotifierData<T extends Object>(dynamic data) {
  if (data == null) return null;
  if (data is T) return data;
  try {
    return data as T;
  } catch (_) {
    return null;
  }
}

/// # `likeNotifier<T>`
///
/// Async action handler for routing [LikeStateResponse] snapshots to
/// [onInit], [onSuccess], [onError], and [onException] callbacks.
///
/// Set [enableHaptics] to `true` to trigger `HapticFeedback` on
/// `success` (light), `error` (medium), and `exception` (heavy).
Future<void> likeNotifier<T extends Object>({
  required LikeStateResponse<dynamic> response,
  Future<void> Function(LikeState state)? onInit,
  Future<void> Function(T data)? onSuccess,
  Future<void> Function(LikeError error)? onError,
  Future<void> Function(String message)? onException,
  bool enableHaptics = false,
}) async {
  if (onInit != null) {
    await onInit(response.state);
  }

  switch (response.state) {
    case LikeState.idle:
    case LikeState.loading:
      break;

    case LikeState.success:
    case LikeState.refreshing:
    case LikeState.staleWhileRevalidate:
      if (onSuccess != null) {
        final data = _castNotifierData<T>(response.data);
        if (data != null) {
          await onSuccess(data);
        }
      }

      if (response.state == LikeState.success && enableHaptics) {
        HapticFeedback.lightImpact();
      }
      break;

    case LikeState.error:
      final error =
          response.error ??
          LikeError(
            message: response.message,
            type: response.errorType ?? LikeApiErrorType.unknown,
            code: response.code,
          );

      await onError?.call(error);

      if (enableHaptics) {
        HapticFeedback.mediumImpact();
      }
      break;

    case LikeState.exception:
      await onException?.call(response.message);

      if (enableHaptics) {
        HapticFeedback.heavyImpact();
      }
      break;
  }
}
