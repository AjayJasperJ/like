import 'package:flutter/material.dart';
import 'package:like/src/models/like_error.dart';
import 'package:like/src/models/like_state_response.dart';

T? _castLikeData<T>(dynamic data) {
  if (data == null) return null;
  if (data is T) return data;
  try {
    return data as T;
  } catch (_) {
    assert(
      false,
      'LikeBuilder: Type cast failed. Expected $T, got ${data.runtimeType}. '
      'Check the generic type argument on LikeBuilder<T>.',
    );
    return null;
  }
}

Widget _buildLikeStateWidget<T>({
  required LikeStateResponse<dynamic> response,
  required Widget Function(
    T data,
    bool isRefreshing,
    bool isFromStaleWhileRevalidate,
  )
  onSuccess,
  Widget Function()? onLoading,
  Widget Function()? onIdle,
  Widget Function(LikeError error)? onError,
  Widget Function(String message, LikeError? error)? onException,
}) {
  switch (response.state) {
    case LikeState.idle:
      return onIdle?.call() ?? const SizedBox.shrink();

    case LikeState.loading:
      return onLoading?.call() ??
          const Center(child: CircularProgressIndicator());

    case LikeState.success:
    case LikeState.refreshing:
    case LikeState.staleWhileRevalidate:
      final casted = _castLikeData<T>(response.data);
      if (casted == null) {
        throw StateError(
          'Success/Refreshing/SWR state requires non-null data. '
          'Expected type: $T, Received: ${response.data?.runtimeType ?? "null"}',
        );
      }
      return onSuccess(
        casted,
        response.state == LikeState.refreshing,
        response.state == LikeState.staleWhileRevalidate ||
            response.isFromStaleWhileRevalidate,
      );

    case LikeState.error:
      final err =
          response.error ??
          LikeError(
            message: response.message,
            type: response.errorType ?? LikeApiErrorType.unknown,
          );
      return onError?.call(err) ?? const SizedBox.shrink();

    case LikeState.exception:
      return onException?.call(response.message, response.error) ??
          const SizedBox.shrink();
  }
}

/// # `LikeBuilder<T>`
///
/// A reactive Flutter widget designed to render UI directly
/// from immutable [LikeStateResponse] snapshots.
class LikeBuilder<T> extends StatefulWidget {
  /// Closure returning the current [LikeStateResponse] snapshot.
  final LikeStateResponse<dynamic> Function() observe;

  /// Builder called when data is available (`success`, `refreshing`, or `staleWhileRevalidate`).
  final Widget Function(
    T data,
    bool isRefreshing,
    bool isFromStaleWhileRevalidate,
  )
  onSuccess;

  /// Optional builder for [LikeState.loading]. Defaults to a centered [CircularProgressIndicator].
  final Widget Function()? onLoading;

  /// Optional builder for [LikeState.idle]. Defaults to [SizedBox.shrink].
  final Widget Function()? onIdle;

  /// Optional builder for [LikeState.error].
  final Widget Function(LikeError error)? onError;

  /// Optional builder for [LikeState.exception].
  final Widget Function(String message, LikeError? error)? onException;

  /// Optional side-effect callback triggered post-frame whenever the observed state changes.
  final void Function(LikeStateResponse<dynamic> response)? listener;

  const LikeBuilder({
    super.key,
    required this.observe,
    required this.onSuccess,
    this.onLoading,
    this.onIdle,
    this.onError,
    this.onException,
    this.listener,
  });

  @override
  State<LikeBuilder<T>> createState() => _LikeBuilderState<T>();
}

class _LikeBuilderState<T> extends State<LikeBuilder<T>> {
  LikeStateResponse<dynamic>? _lastNotifiedResponse;

  void _notifyListenerIfNeeded(LikeStateResponse<dynamic> response) {
    if (widget.listener != null && _lastNotifiedResponse != response) {
      _lastNotifiedResponse = response;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.listener!(response);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final response = widget.observe();
    _notifyListenerIfNeeded(response);
    return _buildLikeStateWidget<T>(
      response: response,
      onSuccess: widget.onSuccess,
      onLoading: widget.onLoading,
      onIdle: widget.onIdle,
      onError: widget.onError,
      onException: widget.onException,
    );
  }
}
