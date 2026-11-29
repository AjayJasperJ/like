import 'package:flutter/material.dart';
import 'package:like/src/models/like_error.dart';
import 'package:like/src/models/like_state_response.dart';

T? _castSliverData<T extends Object>(dynamic data) {
  if (data == null) return null;
  if (data is T) return data;
  try {
    return data as T;
  } catch (_) {
    assert(
      false,
      'LikeSliverBuilder: Type cast failed. Expected $T, got ${data.runtimeType}. '
      'Check the generic type argument on LikeSliverBuilder<T>.',
    );
    return null;
  }
}

Widget _buildLikeSliverWidget<T extends Object>({
  required LikeStateResponse<dynamic> response,
  required List<Widget> Function(
    T data,
    bool isRefreshing,
    bool isFromStaleWhileRevalidate,
  )
  onSuccess,
  List<Widget> Function()? onLoading,
  List<Widget> Function()? onIdle,
  List<Widget> Function(LikeError error)? onError,
  List<Widget> Function(String message, LikeError? error)? onException,
}) {
  final List<Widget> slivers;
  switch (response.state) {
    case LikeState.idle:
      slivers = onIdle?.call() ?? const [];

    case LikeState.loading:
      slivers =
          onLoading?.call() ??
          const [
            SliverFillRemaining(
              child: Center(child: CircularProgressIndicator()),
            ),
          ];

    case LikeState.success:
    case LikeState.refreshing:
    case LikeState.staleWhileRevalidate:
      final casted = _castSliverData<T>(response.data);
      if (casted == null) {
        throw StateError(
          'Success/Refreshing/SWR state requires non-null data. '
          'Expected type: $T, Received: ${response.data?.runtimeType ?? "null"}',
        );
      }
      slivers = onSuccess(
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
      slivers = onError?.call(err) ?? const [];

    case LikeState.exception:
      slivers = onException?.call(response.message, response.error) ?? const [];
  }

  return SliverMainAxisGroup(slivers: slivers);
}

/// # `LikeSliverBuilder<T>`
///
/// A sliver-compatible version of [LikeBuilder] for rendering network lifecycle
/// states directly inside a [CustomScrollView].
class LikeSliverBuilder<T extends Object> extends StatefulWidget {
  /// Closure returning the current [LikeStateResponse] snapshot.
  final LikeStateResponse<dynamic> Function() observe;

  /// Builder called when data resolves successfully. Must return a list of slivers.
  final List<Widget> Function(
    T data,
    bool isRefreshing,
    bool isFromStaleWhileRevalidate,
  )
  onSuccess;

  /// Optional loading builder. Defaults to a centered loader inside `SliverFillRemaining`.
  final List<Widget> Function()? onLoading;

  /// Optional idle builder.
  final List<Widget> Function()? onIdle;

  /// Optional error builder.
  final List<Widget> Function(LikeError error)? onError;

  /// Optional exception builder.
  final List<Widget> Function(String message, LikeError? error)? onException;

  /// Optional side-effect callback triggered post-frame when state changes.
  final void Function(LikeStateResponse<dynamic> response)? listener;

  const LikeSliverBuilder({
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
  State<LikeSliverBuilder<T>> createState() => _LikeSliverBuilderState<T>();
}

class _LikeSliverBuilderState<T extends Object>
    extends State<LikeSliverBuilder<T>> {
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
    return _buildLikeSliverWidget<T>(
      response: response,
      onSuccess: widget.onSuccess,
      onLoading: widget.onLoading,
      onIdle: widget.onIdle,
      onError: widget.onError,
      onException: widget.onException,
    );
  }
}
