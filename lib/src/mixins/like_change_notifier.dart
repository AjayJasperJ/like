import 'dart:async';
import 'dart:collection';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:like/src/core/like_ars.dart';
import 'package:like/src/models/like_api_result.dart';
import 'package:like/src/models/like_error.dart';
import 'package:like/src/models/like_paginated_response.dart';
import 'package:like/src/models/like_state_response.dart';

part 'like_change_notifier_pagination.dart';

typedef LikeNotifier = LikeChangeNotifier;

/// Lightweight [ChangeNotifier] mixin for managing keyed and field-based
/// [LikeStateResponse] / [LikePaginatedResponse] lifecycles with automatic
/// [CancelToken] rotation, cancellation revert, SWR updates, and `dispose()` cleanup.
mixin LikeChangeNotifier on ChangeNotifier {
  final Map<Object, LikeStateResponse<dynamic>> _keyedResponses = {};
  final Map<Object, LikePaginatedResponse<dynamic>> _keyedPaginatedResponses =
      {};
  late final Map<Object, LikeStateResponse<dynamic>> _keyedResponsesView =
      UnmodifiableMapView(_keyedResponses);
  late final Map<Object, LikePaginatedResponse<dynamic>>
  _keyedPaginatedResponsesView = UnmodifiableMapView(_keyedPaginatedResponses);
  final Map<Object, CancelToken> _responseTokens = {};
  bool _isDisposed = false;

  /// Read-only view of [LikeStateResponse] snapshots stored by key via
  /// [stateOf], [putState], [load], or [loadState].
  Map<Object, LikeStateResponse<dynamic>> get keyedResponses =>
      _keyedResponsesView;

  /// Read-only view of [LikePaginatedResponse] snapshots stored by key via
  /// [pagedOf], [putPaged], [loadPaged], or [loadCursor].
  Map<Object, LikePaginatedResponse<dynamic>> get keyedPaginatedResponses =>
      _keyedPaginatedResponsesView;

  /// Returns the [LikeStateResponse<T>] associated with [key], initializing it
  /// with [initialValue] (or `LikeStateResponse<T>.idle()`) if absent.
  LikeStateResponse<T> stateOf<T>(
    Object key, {
    LikeStateResponse<T>? initialValue,
  }) {
    final existing = _keyedResponses[key];
    if (existing is LikeStateResponse<T>) {
      return existing;
    }
    final created = existing != null && existing.isIdle
        ? LikeStateResponse<T>.idle(message: existing.message)
        : (initialValue ?? LikeStateResponse<T>.idle());
    _keyedResponses[key] = created;
    return created;
  }

  /// Stores [response] under [key] in [keyedResponses] and notifies listeners.
  void putState<T>(Object key, LikeStateResponse<T> response) {
    _keyedResponses[key] = response;
    if (!_isDisposed) notifyListeners();
  }

  /// Returns the [LikePaginatedResponse<T>] associated with [key], initializing
  /// it with [initialValue] (or `LikePaginatedResponse<T>.idle(pageSize: pageSize)`)
  /// if absent.
  LikePaginatedResponse<T> pagedOf<T>(
    Object key, {
    int pageSize = 10,
    LikePaginatedResponse<T>? initialValue,
  }) {
    final existing = _keyedPaginatedResponses[key];
    if (existing is LikePaginatedResponse<T>) {
      return existing;
    }
    final created = existing != null && existing.isIdle
        ? LikePaginatedResponse<T>.idle(
            pageSize: pageSize,
            message: existing.response.message,
          )
        : (initialValue ?? LikePaginatedResponse<T>.idle(pageSize: pageSize));
    _keyedPaginatedResponses[key] = created;
    return created;
  }

  /// Stores [response] under [key] in [keyedPaginatedResponses] and notifies listeners.
  void putPaged<T>(Object key, LikePaginatedResponse<T> response) {
    _keyedPaginatedResponses[key] = response;
    if (!_isDisposed) notifyListeners();
  }

  /// Resets the state for [key] (or all registered states if [key] is omitted)
  /// back to its initial `idle` state and cancels matching tokens.
  void reset([Object? key, String? message]) {
    if (key != null) {
      if (_keyedResponses.containsKey(key)) {
        _keyedResponses[key] = LikeStateResponse<dynamic>.idle(
          message: message,
        );
      }
      final existingPaginated = _keyedPaginatedResponses[key];
      if (existingPaginated != null) {
        _keyedPaginatedResponses[key] = existingPaginated.toInitState(
          message: message,
        );
      }
      cancel(_responseTokens.remove(key), message);
      cancel(_responseTokens.remove((#paginated, key)), message);
    } else {
      _keyedResponses.updateAll(
        (_, _) => LikeStateResponse<dynamic>.idle(message: message),
      );
      _keyedPaginatedResponses.updateAll(
        (_, value) => value.toInitState(message: message),
      );
      for (final token in _responseTokens.values) {
        cancel(token, message);
      }
      _responseTokens.clear();
    }
    if (!_isDisposed) notifyListeners();
  }

  /// Cancels [cancelToken] if it is non-null and not already cancelled.
  void cancel(CancelToken? cancelToken, [String? message]) {
    if (cancelToken != null && !cancelToken.isCancelled) {
      cancelToken.cancel(message ?? 'Request cancelled');
    }
  }

  /// Cancels [cancelToken] and returns a fresh [CancelToken].
  CancelToken nextToken(CancelToken? cancelToken, [String? message]) {
    cancel(cancelToken, message ?? 'Old Request cancelled');
    return CancelToken();
  }

  /// Executes [action] returning [LikeApiResult<T>] for [key] in [keyedResponses].
  Future<LikeStateResponse<T>> load<T>({
    required Object key,
    LikeStateResponse<T>? initialValue,
    LikeARS? ars,
    bool disableRequestCancellation = false,
    required Future<LikeApiResult<T>> Function(CancelToken ct, LikeARS ars)
    action,
  }) {
    return loadState<T>(
      key: key,
      initialValue: initialValue,
      ars: ars,
      disableRequestCancellation: disableRequestCancellation,
      action: (ct, effectiveArs) async {
        final result = await action(ct, effectiveArs);
        return result.toStateResponse();
      },
    );
  }

  /// Executes [action] returning [LikeStateResponse<T>] for [key] in [keyedResponses].
  Future<LikeStateResponse<T>> loadState<T>({
    required Object key,
    LikeStateResponse<T>? initialValue,
    LikeARS? ars,
    bool disableRequestCancellation = false,
    required Future<LikeStateResponse<T>> Function(CancelToken ct, LikeARS ars)
    action,
  }) {
    final current = stateOf<T>(key, initialValue: initialValue);
    return runState<T>(
      key: key,
      state: current,
      onUpdate: (next) => _keyedResponses[key] = next,
      ars: ars,
      disableRequestCancellation: disableRequestCancellation,
      action: action,
    );
  }

  /// Executes page-based pagination for [key] in [keyedPaginatedResponses].
  Future<LikePaginatedResponse<T>> loadPaged<T>({
    required Object key,
    required Future<dynamic> Function(int page, int limit, CancelToken ct)
    action,
    int page = 1,
    int pageSize = 10,
    bool refresh = false,
    bool overwrite = false,
    LikePaginatedResponse<T>? initialValue,
    LikeARS? ars,
    bool disableRequestCancellation = false,
    List<T> Function(dynamic data)? itemExtractor,
  }) {
    final current = pagedOf<T>(
      key,
      pageSize: pageSize,
      initialValue: initialValue,
    );
    return runPaged<T>(
      key: key,
      state: current,
      onUpdate: (next) => _keyedPaginatedResponses[key] = next,
      action: action,
      page: page,
      refresh: refresh,
      overwrite: overwrite,
      ars: ars,
      disableRequestCancellation: disableRequestCancellation,
      itemExtractor: itemExtractor,
    );
  }

  /// Executes cursor-based pagination for [key] in [keyedPaginatedResponses].
  Future<LikePaginatedResponse<T>> loadCursor<T>({
    required Object key,
    required Future<dynamic> Function(String? cursor, int limit, CancelToken ct)
    action,
    int pageSize = 10,
    bool refresh = false,
    String? initialCursor,
    LikePaginatedResponse<T>? initialValue,
    LikeARS? ars,
    bool disableRequestCancellation = false,
    List<T> Function(dynamic data)? itemExtractor,
  }) {
    final current = pagedOf<T>(
      key,
      pageSize: pageSize,
      initialValue: initialValue,
    );
    return runCursor<T>(
      key: key,
      state: current,
      onUpdate: (next) => _keyedPaginatedResponses[key] = next,
      action: action,
      refresh: refresh,
      initialCursor: initialCursor,
      ars: ars,
      disableRequestCancellation: disableRequestCancellation,
      itemExtractor: itemExtractor,
    );
  }

  /// Executes a [LikeApiResult<T>] action against an explicit [state] / [onUpdate].
  Future<LikeStateResponse<T>> run<T>({
    LikeStateResponse<T>? state,
    LikeStateResponse<T>? previousState,
    required void Function(LikeStateResponse<T> next) onUpdate,
    Object? key,
    CancelToken? ct,
    void Function(CancelToken next)? onRotate,
    LikeARS? ars,
    bool disableRequestCancellation = false,
    bool Function(CancelToken next)? isObsolete,
    required Future<LikeApiResult<T>> Function(CancelToken ct, LikeARS ars)
    action,
  }) {
    return runState<T>(
      state: state,
      previousState: previousState,
      onUpdate: onUpdate,
      key: key,
      ct: ct,
      onRotate: onRotate,
      ars: ars,
      disableRequestCancellation: disableRequestCancellation,
      isObsolete: isObsolete,
      action: (cancelToken, effectiveArs) async {
        final result = await action(cancelToken, effectiveArs);
        return result.toStateResponse();
      },
    );
  }

  /// Executes a [LikeStateResponse<T>] action against an explicit [state] / [onUpdate],
  /// managing [CancelToken] rotation, SWR updates, and cancellation revert.
  Future<LikeStateResponse<T>> runState<T>({
    LikeStateResponse<T>? state,
    LikeStateResponse<T>? previousState,
    required void Function(LikeStateResponse<T> next) onUpdate,
    Object? key,
    CancelToken? ct,
    void Function(CancelToken next)? onRotate,
    LikeARS? ars,
    bool disableRequestCancellation = false,
    bool Function(CancelToken next)? isObsolete,
    required Future<LikeStateResponse<T>> Function(CancelToken ct, LikeARS ars)
    action,
  }) async {
    final resolvedPreviousState = state ?? previousState;
    if (_isDisposed) {
      return resolvedPreviousState ?? LikeStateResponse<T>.idle();
    }
    ars ??= const LikeARS();

    final currentData = resolvedPreviousState?.data;

    if (ars.skip &&
        resolvedPreviousState != null &&
        resolvedPreviousState.isSuccess &&
        resolvedPreviousState.data != null) {
      return resolvedPreviousState;
    }

    final tokenKey = key ?? T;
    final effectiveCt =
        ct ?? (onRotate == null ? _responseTokens[tokenKey] : null);
    final next = disableRequestCancellation
        ? (effectiveCt ?? CancelToken())
        : nextToken(effectiveCt);
    if (onRotate != null) {
      onRotate(next);
    } else {
      _responseTokens[tokenKey] = next;
    }

    bool checkObsolete() {
      if (_isDisposed) return true;
      if (isObsolete != null) return isObsolete(next);
      if (onRotate == null) return _responseTokens[tokenKey] != next;
      return false;
    }

    final LikeStateResponse<T> fallbackState;
    if (resolvedPreviousState != null) {
      if (resolvedPreviousState.isRefreshing) {
        final data = resolvedPreviousState.data;
        fallbackState = data != null
            ? LikeStateResponse<T>.success(data)
            : LikeStateResponse<T>.idle();
      } else if (resolvedPreviousState.isLoading) {
        fallbackState = LikeStateResponse<T>.idle();
      } else {
        fallbackState = resolvedPreviousState;
      }
    } else {
      fallbackState = currentData != null
          ? LikeStateResponse<T>.success(currentData)
          : LikeStateResponse<T>.idle();
    }

    try {
      final useSilentLoading = ars.checkAvailability && currentData != null;
      if ((ars.refresh && currentData != null) || useSilentLoading) {
        onUpdate(LikeStateResponse<T>.refreshing(currentData));
      } else {
        onUpdate(LikeStateResponse<T>.loading());
      }
      if (!_isDisposed) notifyListeners();

      final result = await runZoned(
        () => action(next, ars!),
        zoneValues: <Object?, Object?>{
          #likeActiveCancelToken: next,
          #likeActiveArs: ars,
        },
      );

      final isCancelledResult =
          result.isError && result.error?.type == LikeApiErrorType.cancelled;
      if (isCancelledResult) {
        final obsolete = checkObsolete();
        if (!obsolete && !_isDisposed) {
          onUpdate(fallbackState);
          notifyListeners();
        }
        return fallbackState;
      }

      if (!checkObsolete()) {
        onUpdate(result);
        if (!_isDisposed) notifyListeners();
        final revalidation = result.revalidation;
        if (revalidation != null) {
          unawaited(
            revalidation.then((fresh) {
              if (checkObsolete() || _isDisposed) return;
              if (fresh.isSuccess) {
                onUpdate(fresh);
                notifyListeners();
              }
            }, onError: (_, _) {}),
          );
        }
      }
      return result;
    } catch (e) {
      final isCancel = e is DioException && CancelToken.isCancel(e);
      final obsolete = checkObsolete();

      if (isCancel) {
        if (!obsolete && !_isDisposed) {
          onUpdate(fallbackState);
          notifyListeners();
        }
        return fallbackState;
      }

      const userMsg = 'Something went wrong. Please try again.';
      final exception = LikeStateResponse<T>.exception(userMsg, error: e);
      if (!obsolete) {
        onUpdate(exception);
        if (!_isDisposed) notifyListeners();
      }
      return exception;
    }
  }

  /// Executes a page-based paginated request against an explicit [state] / [onUpdate].
  Future<LikePaginatedResponse<T>> runPaged<T>({
    required LikePaginatedResponse<T> state,
    required void Function(LikePaginatedResponse<T> next) onUpdate,
    required Future<dynamic> Function(int page, int limit, CancelToken ct)
    action,
    int page = 1,
    bool refresh = false,
    bool overwrite = false,
    Object? key,
    CancelToken? ct,
    void Function(CancelToken next)? onRotate,
    LikeARS? ars,
    bool disableRequestCancellation = false,
    List<T> Function(dynamic data)? itemExtractor,
  }) {
    final isFirstPage = page == 1;
    if (!isFirstPage && !overwrite && (!state.hasMore || state.isLoadingMore)) {
      return Future.value(state);
    }
    return _executePaginatedResponse<T>(
      state: state,
      onUpdate: onUpdate,
      page: isFirstPage ? 1 : page,
      refresh: refresh,
      overwrite: overwrite,
      cursorMode: false,
      key: key,
      ct: ct,
      onRotate: onRotate,
      ars: ars,
      disableRequestCancellation: disableRequestCancellation,
      itemExtractor: itemExtractor,
      invoke: (cancelToken) => action(page, state.pageSize, cancelToken),
    );
  }

  /// Executes a cursor-based paginated request against an explicit [state] / [onUpdate].
  Future<LikePaginatedResponse<T>> runCursor<T>({
    required LikePaginatedResponse<T> state,
    required void Function(LikePaginatedResponse<T> next) onUpdate,
    required Future<dynamic> Function(String? cursor, int limit, CancelToken ct)
    action,
    bool refresh = false,
    String? initialCursor,
    Object? key,
    CancelToken? ct,
    void Function(CancelToken next)? onRotate,
    LikeARS? ars,
    bool disableRequestCancellation = false,
    List<T> Function(dynamic data)? itemExtractor,
  }) {
    final isRefresh = refresh || (ars?.refresh ?? false);
    final effectiveCursor = isRefresh
        ? initialCursor
        : (state.nextCursor ?? initialCursor);
    if (!isRefresh && state.hasData && (!state.hasMore || state.isLoadingMore)) {
      return Future.value(state);
    }
    return _executePaginatedResponse<T>(
      state: state,
      onUpdate: onUpdate,
      page: isRefresh ? 1 : state.currentPage + 1,
      refresh: isRefresh,
      overwrite: false,
      cursorMode: true,
      key: key,
      ct: ct,
      onRotate: onRotate,
      ars: ars,
      disableRequestCancellation: disableRequestCancellation,
      itemExtractor: itemExtractor,
      invoke: (cancelToken) =>
          action(effectiveCursor, state.pageSize, cancelToken),
    );
  }

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    for (final token in _responseTokens.values) {
      cancel(token, 'Provider disposed');
    }
    _responseTokens.clear();
    _keyedResponses.clear();
    _keyedPaginatedResponses.clear();
    super.dispose();
  }
}
