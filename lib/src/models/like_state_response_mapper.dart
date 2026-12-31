import 'dart:async';

import 'package:like/src/models/like_api_result.dart';
import 'package:like/src/models/like_state_response.dart';

typedef LikeStateListener<T> = void Function(LikeStateResponse<T> response);

/// Runs a request and maps its lifecycle to [LikeStateResponse] snapshots.
///
/// State management packages provide [onStateChanged]. The mapper does not
/// depend on Flutter notifiers or call a framework-specific rebuild method.
class StateResponseMapper {
  const StateResponseMapper._();

  /// Emits loading/refreshing, request completion, and SWR revalidation states.
  ///
  /// [onStateChanged] is called for each state transition. The caller owns
  /// storage and rebuild behavior (for example, `state = next`, `emit(next)`,
  /// or `notifyListeners()`). [isCurrent] can reject stale request updates.
  static Future<LikeStateResponse<T>> run<T>({
    required Future<LikeApiResult<T>> Function() request,
    required LikeStateListener<T> onStateChanged,
    LikeStateResponse<T>? previousState,
    bool refresh = false,
    bool Function()? isCurrent,
  }) async {
    bool canUpdate() => isCurrent?.call() ?? true;

    final previousData = previousState?.data;
    final initial = refresh && previousData != null
        ? LikeStateResponse<T>.refreshing(
            previousData,
            isFromCache: previousState?.isFromCache ?? false,
          )
        : LikeStateResponse<T>.loading();
    if (canUpdate()) onStateChanged(initial);

    try {
      final result = await request();
      final response = LikeStateResponse<T>.fromResult(result);
      if (canUpdate()) onStateChanged(response);

      final revalidation = response.revalidation;
      if (revalidation != null) {
        unawaited(
          revalidation.then((fresh) {
            if (canUpdate() && fresh.isSuccess) onStateChanged(fresh);
          }, onError: (_, _) {}),
        );
      }
      return response;
    } catch (error) {
      final response = LikeStateResponse<T>.exception(
        'Something went wrong. Please try again.',
        error: error,
      );
      if (canUpdate()) onStateChanged(response);
      return response;
    }
  }
}
