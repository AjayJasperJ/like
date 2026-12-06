import 'package:flutter/material.dart';
import 'package:like/src/models/like_error.dart';
import 'package:like/src/models/like_state_response.dart';

T? _castLikeData<T>(dynamic data, String widgetName) {
  if (data == null) return null;
  if (data is T) return data;
  try {
    return data as T;
  } catch (_) {
    assert(
      false,
      '$widgetName: Type cast failed. Expected $T, got ${data.runtimeType}. '
      'Check the generic type argument on $widgetName<T>.',
    );
    return null;
  }
}

R _resolveLikeState<T, R>({
  required String widgetName,
  required LikeStateResponse<dynamic> response,
  required R Function(
    T data,
    bool isRefreshing,
    bool isFromStaleWhileRevalidate,
  )
  onSuccess,
  required R Function()? onLoading,
  required R Function()? onIdle,
  required R Function(LikeError error)? onError,
  required R Function(String message, LikeError? error)? onException,
  required R defaultIdle,
  required R defaultLoading,
  required R defaultError,
  required R defaultException,
}) {
  switch (response.state) {
    case LikeState.idle:
      return onIdle?.call() ?? defaultIdle;

    case LikeState.loading:
      return onLoading?.call() ?? defaultLoading;

    case LikeState.success:
    case LikeState.refreshing:
    case LikeState.staleWhileRevalidate:
      final casted = _castLikeData<T>(response.data, widgetName);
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
      return onError?.call(err) ?? defaultError;

    case LikeState.exception:
      return onException?.call(response.message, response.error) ??
          defaultException;
  }
}

class _LikeListenerHost extends StatefulWidget {
  final LikeStateResponse<dynamic> Function() observe;
  final void Function(LikeStateResponse<dynamic> response) listener;
  final Widget Function(LikeStateResponse<dynamic> response) builder;

  const _LikeListenerHost({
    required this.observe,
    required this.listener,
    required this.builder,
  });

  @override
  State<_LikeListenerHost> createState() => _LikeListenerHostState();
}

class _LikeListenerHostState extends State<_LikeListenerHost> {
  LikeStateResponse<dynamic>? _lastNotifiedResponse;

  @override
  Widget build(BuildContext context) {
    final response = widget.observe();
    if (_lastNotifiedResponse != response) {
      _lastNotifiedResponse = response;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.listener(response);
      });
    }
    return widget.builder(response);
  }
}

/// # `LikeBuilder<T>`
///
/// A reactive Flutter widget designed to render UI directly
/// from immutable [LikeStateResponse] snapshots.
class LikeBuilder<T> extends StatelessWidget {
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

  const LikeBuilder({
    super.key,
    required this.observe,
    required this.onSuccess,
    this.onLoading,
    this.onIdle,
    this.onError,
    this.onException,
  });

  /// Stateful variant that also invokes [listener] post-frame whenever the observed state changes.
  const factory LikeBuilder.listener({
    Key? key,
    required LikeStateResponse<dynamic> Function() observe,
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
    required void Function(LikeStateResponse<dynamic> response) listener,
  }) = _LikeBuilderListener<T>;

  Widget _buildForResponse(LikeStateResponse<dynamic> response) {
    return _resolveLikeState<T, Widget>(
      widgetName: 'LikeBuilder',
      response: response,
      onSuccess: onSuccess,
      onLoading: onLoading,
      onIdle: onIdle,
      onError: onError,
      onException: onException,
      defaultIdle: const SizedBox.shrink(),
      defaultLoading: const Center(child: CircularProgressIndicator()),
      defaultError: const SizedBox.shrink(),
      defaultException: const SizedBox.shrink(),
    );
  }

  @override
  Widget build(BuildContext context) => _buildForResponse(observe());
}

class _LikeBuilderListener<T> extends LikeBuilder<T> {
  final void Function(LikeStateResponse<dynamic> response) listener;

  const _LikeBuilderListener({
    super.key,
    required super.observe,
    required super.onSuccess,
    super.onLoading,
    super.onIdle,
    super.onError,
    super.onException,
    required this.listener,
  });

  @override
  Widget build(BuildContext context) {
    return _LikeListenerHost(
      observe: observe,
      listener: listener,
      builder: _buildForResponse,
    );
  }
}

/// # `LikeSliverBuilder<T>`
///
/// A sliver-compatible version of [LikeBuilder] for rendering network lifecycle
/// states directly inside a [CustomScrollView].
class LikeSliverBuilder<T extends Object> extends StatelessWidget {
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

  const LikeSliverBuilder({
    super.key,
    required this.observe,
    required this.onSuccess,
    this.onLoading,
    this.onIdle,
    this.onError,
    this.onException,
  });

  /// Stateful variant that also invokes [listener] post-frame whenever the observed state changes.
  const factory LikeSliverBuilder.listener({
    Key? key,
    required LikeStateResponse<dynamic> Function() observe,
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
    required void Function(LikeStateResponse<dynamic> response) listener,
  }) = _LikeSliverBuilderListener<T>;

  Widget _buildForResponse(LikeStateResponse<dynamic> response) {
    final slivers = _resolveLikeState<T, List<Widget>>(
      widgetName: 'LikeSliverBuilder',
      response: response,
      onSuccess: onSuccess,
      onLoading: onLoading,
      onIdle: onIdle,
      onError: onError,
      onException: onException,
      defaultIdle: const [],
      defaultLoading: const [
        SliverFillRemaining(
          child: Center(child: CircularProgressIndicator()),
        ),
      ],
      defaultError: const [],
      defaultException: const [],
    );
    return SliverMainAxisGroup(slivers: slivers);
  }

  @override
  Widget build(BuildContext context) => _buildForResponse(observe());
}

class _LikeSliverBuilderListener<T extends Object>
    extends LikeSliverBuilder<T> {
  final void Function(LikeStateResponse<dynamic> response) listener;

  const _LikeSliverBuilderListener({
    super.key,
    required super.observe,
    required super.onSuccess,
    super.onLoading,
    super.onIdle,
    super.onError,
    super.onException,
    required this.listener,
  });

  @override
  Widget build(BuildContext context) {
    return _LikeListenerHost(
      observe: observe,
      listener: listener,
      builder: _buildForResponse,
    );
  }
}
