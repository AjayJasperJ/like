import 'dart:async';

import 'package:dio/dio.dart';
import 'package:like/src/client/like_client.dart';
import 'package:like/src/client/like_http_client.dart';
import 'package:like/src/core/like_ars.dart';
import 'package:like/src/models/like_api_result.dart';
import 'package:like/src/models/like_paginated_response.dart';
import 'package:like/src/models/like_state_response.dart';

/// Mixin for `Bloc` and `Cubit` classes providing injectable `LikeHttpClient`
/// access, per-key `CancelToken` rotation, `LikeARS` orchestration, and
/// automatic cancellation on `close()`.
///
/// Works with any state-management class without requiring `ChangeNotifier` or
/// adding a `flutter_bloc` dependency to `package:like`.
mixin LikeBlocMixin {
  final Map<Object, CancelToken> _cancelTokens = {};
  final Map<Object, LikeStateResponse<dynamic>> _keyedResponses = {};
  final Map<Object, LikePaginatedResponse<dynamic>> _keyedPaginatedResponses =
      {};
  LikeHttpClient? _injectedClient;

  /// Returns the [LikeStateResponse<T>] for [key], initializing if absent.
  LikeStateResponse<T> stateOf<T>(
    Object key, {
    LikeStateResponse<T>? initialValue,
  }) {
    final existing = _keyedResponses[key];
    if (existing is LikeStateResponse<T>) return existing;
    return _keyedResponses[key] = initialValue ?? LikeStateResponse<T>.idle();
  }

  /// Stores [response] for [key].
  void putState<T>(Object key, LikeStateResponse<T> response) {
    _keyedResponses[key] = response;
  }

  /// Returns the [LikePaginatedResponse<T>] for [key], initializing if absent.
  LikePaginatedResponse<T> pagedOf<T>(
    Object key, {
    int pageSize = 10,
    LikePaginatedResponse<T>? initialValue,
  }) {
    final existing = _keyedPaginatedResponses[key];
    if (existing is LikePaginatedResponse<T>) return existing;
    return _keyedPaginatedResponses[key] =
        initialValue ?? LikePaginatedResponse<T>.idle(pageSize: pageSize);
  }

  /// Stores [response] for [key].
  void putPaged<T>(Object key, LikePaginatedResponse<T> response) {
    _keyedPaginatedResponses[key] = response;
  }

  /// Resets state for [key] (or all keys if omitted).
  void reset([Object? key, String? message]) {
    if (key != null) {
      _keyedResponses[key] = LikeStateResponse<dynamic>.idle(message: message);
      _keyedPaginatedResponses.remove(key);
    } else {
      _keyedResponses.clear();
      _keyedPaginatedResponses.clear();
    }
  }

  /// Cancels [cancelToken] if active.
  void cancel(CancelToken? cancelToken, [String? message]) {
    if (cancelToken != null && !cancelToken.isCancelled) {
      cancelToken.cancel(message ?? 'Cancelled');
    }
  }

  /// Shorthand for [runLikeState] using [stateOf] and [putState].
  Future<LikeStateResponse<T>> load<T>({
    required Object key,
    required Future<LikeApiResult<T>> Function(CancelToken ct, LikeARS ars)
        action,
    LikeStateResponse<T>? initialValue,
    LikeARS? ars,
    void Function(LikeStateResponse<T> next)? onUpdate,
  }) {
    final current = stateOf<T>(key, initialValue: initialValue);
    return runLikeState<T>(
      key: key,
      currentState: current,
      ars: ars,
      action: action,
      onUpdate: (next) {
        putState<T>(key, next);
        onUpdate?.call(next);
      },
    );
  }

  /// Injectable [LikeHttpClient] for this Bloc/Cubit (defaults to [LikeClient]).
  LikeHttpClient get likeClient => _injectedClient ??= LikeClient();

  /// Overrides [likeClient] for dependency injection or testing.
  set likeClient(LikeHttpClient client) => _injectedClient = client;

  /// Cancels any in-flight request for [key] and returns a fresh [CancelToken].
  CancelToken rotateCancelToken(Object key) {
    _cancelTokens[key]?.cancel('Superseded by newer request for $key');
    final token = CancelToken();
    _cancelTokens[key] = token;
    return token;
  }

  /// Cancels all in-flight requests. Call this in `Bloc.close()` / `Cubit.close()`.
  void cancelAllLikeRequests([String reason = 'Bloc/Cubit closed']) {
    for (final token in _cancelTokens.values) {
      if (!token.isCancelled) {
        token.cancel(reason);
      }
    }
    _cancelTokens.clear();
  }

  /// Executes an async [action] and emits [LikeStateResponse<T>] transitions
  /// via [onUpdate], respecting [ars.skip] and [CancelToken] rotation.
  Future<LikeStateResponse<T>> runLikeState<T>({
    required Object key,
    required LikeStateResponse<T> currentState,
    required void Function(LikeStateResponse<T> next) onUpdate,
    required Future<LikeApiResult<T>> Function(CancelToken ct, LikeARS ars)
        action,
    LikeARS? ars,
  }) async {
    final effectiveArs = ars ?? const LikeARS();
    if (effectiveArs.skip && currentState.isSuccess && !effectiveArs.refresh) {
      return currentState;
    }

    final token = rotateCancelToken(key);
    final loadingState = currentState.data != null
        ? LikeStateResponse<T>.refreshing(currentState.data as T)
        : LikeStateResponse<T>.loading();
    onUpdate(loadingState);

    final result = await action(token, effectiveArs);
    if (token.isCancelled) return currentState;

    final nextState = result.toStateResponse();
    onUpdate(nextState);
    return nextState;
  }
}
