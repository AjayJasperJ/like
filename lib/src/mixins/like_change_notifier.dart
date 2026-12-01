import 'dart:async';
import 'dart:collection';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:like/src/client/like_websocket_client.dart';
import 'package:like/src/core/like_ars.dart';
import 'package:like/src/core/like_auth_config.dart';
import 'package:like/src/models/like_api_result.dart';
import 'package:like/src/models/like_error.dart';
import 'package:like/src/models/like_paginated_response.dart';
import 'package:like/src/models/like_state_response.dart';

/// Lightweight [ChangeNotifier] mixin for individual request execution.
///
/// Provides [fetchResponse], [fetchResponseResult], [fetchPaginatedResponse],
/// [fetcher], [fetcherResult], and [CancelToken] rotation/cleanup
/// without any automatic resync, background sync, or pipeline subscriptions.
mixin LikeChangeNotifier on ChangeNotifier {
  final Map<Object, LikeStateResponse<dynamic>> _keyedResponses = {};
  final Map<Object, LikePaginatedResponse<dynamic>> _keyedPaginatedResponses =
      {};
  late final Map<Object, LikeStateResponse<dynamic>> _keyedResponsesView =
      UnmodifiableMapView(_keyedResponses);
  late final Map<Object, LikePaginatedResponse<dynamic>>
  _keyedPaginatedResponsesView = UnmodifiableMapView(_keyedPaginatedResponses);
  final Map<Object, CancelToken> _responseTokens = {};
  final Map<Object, LikeWebSocketClient> _sockets = {};
  final Map<Object, StreamSubscription<dynamic>> _socketMsgSubs = {};
  final Map<Object, StreamSubscription<bool>> _socketConnSubs = {};
  bool _isDisposed = false;

  /// Read-only view of [LikeStateResponse] snapshots stored by key via
  /// [getResponseByKey], [setResponseByKey], or [fetchResponseByKey].
  Map<Object, LikeStateResponse<dynamic>> get keyedResponses =>
      _keyedResponsesView;

  /// Read-only view of [LikePaginatedResponse] snapshots stored by key via
  /// [getPaginatedResponseByKey], [setPaginatedResponseByKey],
  /// [fetchPaginatedResponseByKey], or [fetchPaginatedCursorResponseByKey].
  Map<Object, LikePaginatedResponse<dynamic>> get keyedPaginatedResponses =>
      _keyedPaginatedResponsesView;

  /// Returns the [LikeStateResponse<T>] associated with [key], initializing it
  /// with [initialValue] (or `LikeStateResponse<T>.idle()`) if absent.
  LikeStateResponse<T> getResponseByKey<T>(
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
  void setResponseByKey<T>(Object key, LikeStateResponse<T> response) {
    _keyedResponses[key] = response;
    if (!_isDisposed) notifyListeners();
  }

  /// Returns the [LikePaginatedResponse<T>] associated with [key], initializing
  /// it with [initialValue] (or `LikePaginatedResponse<T>.idle(pageSize: pageSize)`)
  /// if absent.
  LikePaginatedResponse<T> getPaginatedResponseByKey<T>(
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
  void setPaginatedResponseByKey<T>(
    Object key,
    LikePaginatedResponse<T> response,
  ) {
    _keyedPaginatedResponses[key] = response;
    if (!_isDisposed) notifyListeners();
  }

  /// Resets the state for [key] (or all registered states if [key] is omitted)
  /// back to its initial `idle` state.
  void toInitState([Object? key, String? message]) {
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
      cancelTokenNow(_responseTokens.remove(key), message);
      cancelTokenNow(_responseTokens.remove((#paginated, key)), message);
    } else {
      _keyedResponses.updateAll(
        (_, _) => LikeStateResponse<dynamic>.idle(message: message),
      );
      _keyedPaginatedResponses.updateAll(
        (_, value) => value.toInitState(message: message),
      );
      for (final token in _responseTokens.values) {
        cancelTokenNow(token, message);
      }
      _responseTokens.clear();
    }
    if (!_isDisposed) notifyListeners();
  }

  /// Cancels [cancelToken] if it is non-null and not already cancelled.
  void cancelTokenNow(CancelToken? cancelToken, [String? message]) {
    if (cancelToken != null && !cancelToken.isCancelled) {
      cancelToken.cancel(message ?? 'Request cancelled');
    }
  }

  /// Cancels [cancelToken] and returns a fresh [CancelToken].
  CancelToken newCT(CancelToken? cancelToken, [String? message]) {
    cancelTokenNow(cancelToken, message ?? 'Old Request cancelled');
    return CancelToken();
  }

  /// Executes [action] against a plain immutable [LikeStateResponse<T>] field,
  /// calling [onUpdate] and `notifyListeners()` on each lifecycle transition.
  ///
  /// When [ct] and [onRotate] are omitted, [LikeChangeNotifier] manages
  /// [CancelToken] rotation and disposal automatically under [key] (or [T]).
  Future<LikeStateResponse<T>> fetchResponse<T>({
    required LikeStateResponse<T> state,
    required void Function(LikeStateResponse<T> next) onUpdate,
    Object? key,
    CancelToken? ct,
    void Function(CancelToken next)? onRotate,
    LikeARS? ars,
    bool disableRequestCancellation = false,
    required Future<LikeStateResponse<T>> Function(CancelToken ct, LikeARS ars)
    action,
  }) {
    final tokenKey = key ?? T;
    final effectiveCt = ct ?? _responseTokens[tokenKey];
    return fetcher<T>(
      ars: ars,
      ct: effectiveCt,
      onRotate: onRotate ?? (next) => _responseTokens[tokenKey] = next,
      onUpdate: onUpdate,
      disableRequestCancellation: disableRequestCancellation,
      isObsolete: (next) =>
          onRotate == null ? _responseTokens[tokenKey] != next : false,
      previousState: state,
      action: action,
    );
  }

  /// Streamlined [fetchResponse] that unwraps [LikeApiResult] via `toStateResponse()`.
  Future<LikeStateResponse<T>> fetchResponseResult<T>({
    required LikeStateResponse<T> state,
    required void Function(LikeStateResponse<T> next) onUpdate,
    Object? key,
    CancelToken? ct,
    void Function(CancelToken next)? onRotate,
    LikeARS? ars,
    bool disableRequestCancellation = false,
    required Future<LikeApiResult<T>> Function(CancelToken ct, LikeARS ars)
    action,
  }) {
    return fetchResponse<T>(
      state: state,
      onUpdate: onUpdate,
      key: key,
      ct: ct,
      onRotate: onRotate,
      ars: ars,
      disableRequestCancellation: disableRequestCancellation,
      action: (cancelToken, effectiveArs) async {
        final result = await action(cancelToken, effectiveArs);
        return result.toStateResponse();
      },
    );
  }

  /// Executes [action] for the keyed [LikeStateResponse<T>] stored under [key]
  /// in [keyedResponses], automatically updating the map and notifying listeners.
  Future<LikeStateResponse<T>> fetchResponseByKey<T>({
    required Object key,
    LikeStateResponse<T>? initialValue,
    LikeARS? ars,
    bool disableRequestCancellation = false,
    required Future<LikeStateResponse<T>> Function(CancelToken ct, LikeARS ars)
    action,
  }) {
    final current = getResponseByKey<T>(key, initialValue: initialValue);
    return fetchResponse<T>(
      key: key,
      state: current,
      onUpdate: (next) => _keyedResponses[key] = next,
      ars: ars,
      disableRequestCancellation: disableRequestCancellation,
      action: action,
    );
  }

  /// Streamlined [fetchResponseByKey] that unwraps [LikeApiResult] via `toStateResponse()`.
  Future<LikeStateResponse<T>> fetchResponseResultByKey<T>({
    required Object key,
    LikeStateResponse<T>? initialValue,
    LikeARS? ars,
    bool disableRequestCancellation = false,
    required Future<LikeApiResult<T>> Function(CancelToken ct, LikeARS ars)
    action,
  }) {
    return fetchResponseByKey<T>(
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

  /// Executes a page-based paginated request against an immutable
  /// [LikePaginatedResponse<T>] snapshot, calling [onUpdate] and
  /// `notifyListeners()` on each transition.
  Future<LikePaginatedResponse<T>> fetchPaginatedResponse<T>({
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

  /// Keyed wrapper around [fetchPaginatedResponse] using [keyedPaginatedResponses].
  Future<LikePaginatedResponse<T>> fetchPaginatedResponseByKey<T>({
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
    final current = getPaginatedResponseByKey<T>(
      key,
      pageSize: pageSize,
      initialValue: initialValue,
    );
    return fetchPaginatedResponse<T>(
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

  /// Executes a cursor-based paginated request against an immutable
  /// [LikePaginatedResponse<T>] snapshot, calling [onUpdate] and
  /// `notifyListeners()` on each transition.
  Future<LikePaginatedResponse<T>> fetchPaginatedCursorResponse<T>({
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
    final effectiveCursor = refresh
        ? initialCursor
        : (state.nextCursor ?? initialCursor);
    if (!refresh && state.hasData && (!state.hasMore || state.isLoadingMore)) {
      return Future.value(state);
    }
    return _executePaginatedResponse<T>(
      state: state,
      onUpdate: onUpdate,
      page: refresh ? 1 : state.currentPage + 1,
      refresh: refresh,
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

  /// Keyed wrapper around [fetchPaginatedCursorResponse] using
  /// [keyedPaginatedResponses].
  Future<LikePaginatedResponse<T>> fetchPaginatedCursorResponseByKey<T>({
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
    final current = getPaginatedResponseByKey<T>(
      key,
      pageSize: pageSize,
      initialValue: initialValue,
    );
    return fetchPaginatedCursorResponse<T>(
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

  Future<LikePaginatedResponse<T>> _executePaginatedResponse<T>({
    required LikePaginatedResponse<T> state,
    required void Function(LikePaginatedResponse<T> next) onUpdate,
    required int page,
    required bool refresh,
    required bool overwrite,
    required bool cursorMode,
    required Future<dynamic> Function(CancelToken ct) invoke,
    Object? key,
    CancelToken? ct,
    void Function(CancelToken next)? onRotate,
    LikeARS? ars,
    bool disableRequestCancellation = false,
    List<T> Function(dynamic data)? itemExtractor,
  }) async {
    if (_isDisposed) return state;
    ars ??= const LikeARS();
    if (ars.skip && state.isSuccess && state.hasData && !refresh && page == 1) {
      return state;
    }

    final tokenKey = key != null ? (#paginated, key) : LikePaginatedResponse<T>;
    final effectiveCt = ct ?? _responseTokens[tokenKey];
    final next = disableRequestCancellation
        ? (effectiveCt ?? CancelToken())
        : newCT(effectiveCt);
    if (onRotate != null) {
      onRotate(next);
    } else {
      _responseTokens[tokenKey] = next;
    }

    bool checkObsolete() {
      if (_isDisposed) return true;
      if (onRotate == null) return _responseTokens[tokenKey] != next;
      return false;
    }

    final effectivePage = cursorMode ? (refresh ? 1 : 2) : page;
    final fallback = state;
    final loadingSnapshot = state.startLoad(
      page: effectivePage,
      refresh: refresh,
      overwrite: overwrite,
    );
    onUpdate(loadingSnapshot);
    if (!_isDisposed) notifyListeners();

    LikePaginatedResponse<T> commit(LikePaginatedResponse<T> nextState) {
      if (!_isDisposed) {
        onUpdate(nextState);
        notifyListeners();
      }
      return nextState;
    }

    try {
      final raw = await invoke(next);
      if (checkObsolete()) return fallback;

      final dynamic payload;
      if (raw is LikeApiResult) {
        if (!raw.isSuccess) {
          final err =
              raw.error ??
              LikeError(
                message: 'Could not load page $page',
                type: LikeApiErrorType.unknown,
              );
          if (err.type == LikeApiErrorType.cancelled) return commit(fallback);
          return commit(loadingSnapshot.applyError(err, page: effectivePage));
        }
        payload = raw.data;
      } else if (raw is LikeStateResponse) {
        if (!raw.isSuccess) {
          final err =
              raw.error ??
              LikeError(message: raw.message, type: LikeApiErrorType.unknown);
          if (err.type == LikeApiErrorType.cancelled) return commit(fallback);
          return commit(loadingSnapshot.applyError(err, page: effectivePage));
        }
        payload = raw.data;
      } else {
        payload = raw;
      }

      final updated = cursorMode
          ? loadingSnapshot.applyCursorPayload(
              payload: payload,
              refresh: refresh,
              itemExtractor: itemExtractor,
            )
          : loadingSnapshot.applyPayload(
              payload: payload,
              page: page,
              overwrite: overwrite,
              itemExtractor: itemExtractor,
            );
      return commit(updated);
    } catch (e) {
      final isCancel = e is DioException && CancelToken.isCancel(e);
      if (isCancel) {
        if (!checkObsolete()) return commit(fallback);
        return fallback;
      }
      if (!checkObsolete()) {
        return commit(
          loadingSnapshot.applyException(
            'Something went wrong. Please try again.',
            error: e,
            page: effectivePage,
          ),
        );
      }
      return loadingSnapshot.applyException(
        'Something went wrong. Please try again.',
        error: e,
        page: effectivePage,
      );
    }
  }

  /// Low-level paginated orchestrator managing [CancelToken] rotation,
  /// loading/load-more/refreshing states, obsolete-call suppression, and
  /// cancellation revert for [LikePaginatedResponse<T>].
  Future<LikePaginatedResponse<T>> paginatedFetcher<T>({
    required LikePaginatedResponse<T> state,
    required void Function(LikePaginatedResponse<T> next) onUpdate,
    required Future<dynamic> Function(CancelToken ct) action,
    int page = 1,
    bool refresh = false,
    bool overwrite = false,
    bool cursorMode = false,
    Object? key,
    CancelToken? ct,
    void Function(CancelToken next)? onRotate,
    LikeARS? ars,
    bool disableRequestCancellation = false,
    List<T> Function(dynamic data)? itemExtractor,
  }) {
    return _executePaginatedResponse<T>(
      state: state,
      onUpdate: onUpdate,
      page: page,
      refresh: refresh,
      overwrite: overwrite,
      cursorMode: cursorMode,
      invoke: action,
      key: key,
      ct: ct,
      onRotate: onRotate,
      ars: ars,
      disableRequestCancellation: disableRequestCancellation,
      itemExtractor: itemExtractor,
    );
  }

  /// Low-level request orchestrator managing [CancelToken] rotation,
  /// loading/refreshing states, obsolete-call suppression, and cancellation revert.
  ///
  /// You can either pass [ct] + [onRotate] explicitly, or pass [key] (defaulting
  /// to [T]) to let [LikeChangeNotifier] manage token rotation and disposal.
  Future<LikeStateResponse<T>> fetcher<T>({
    LikeARS? ars,
    Object? key,
    CancelToken? ct,
    void Function(CancelToken next)? onRotate,
    required Future<LikeStateResponse<T>> Function(CancelToken ct, LikeARS ars)
    action,
    required void Function(LikeStateResponse<T> state) onUpdate,
    bool disableRequestCancellation = false,
    bool Function(CancelToken next)? isObsolete,
    LikeStateResponse<T>? previousState,
  }) async {
    if (_isDisposed) {
      return previousState ?? LikeStateResponse<T>.idle();
    }
    ars ??= const LikeARS();

    final resolvedPreviousState = previousState;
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
        : newCT(effectiveCt);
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

  /// Streamlined [fetcher] that unwraps [LikeApiResult] via `toStateResponse()`.
  Future<LikeStateResponse<T>> fetcherResult<T>({
    LikeARS? ars,
    Object? key,
    CancelToken? ct,
    void Function(CancelToken next)? onRotate,
    required Future<LikeApiResult<T>> Function(CancelToken ct, LikeARS ars)
    action,
    required void Function(LikeStateResponse<T> state) onUpdate,
    bool disableRequestCancellation = false,
    bool Function(CancelToken next)? isObsolete,
    LikeStateResponse<T>? previousState,
  }) {
    return fetcher<T>(
      ars: ars,
      key: key,
      ct: ct,
      onRotate: onRotate,
      onUpdate: onUpdate,
      disableRequestCancellation: disableRequestCancellation,
      isObsolete: isObsolete,
      previousState: previousState,
      action: (cancelToken, effectiveArs) async {
        final result = await action(cancelToken, effectiveArs);
        return result.toStateResponse();
      },
    );
  }

  /// Whether the managed [LikeWebSocketClient] under [key] is currently open.
  bool isSocketConnected([Object key = #defaultSocket]) =>
      _sockets[key]?.isConnected ?? false;

  /// Returns the managed [LikeWebSocketClient] for [key], if connected.
  LikeWebSocketClient? getSocket([Object key = #defaultSocket]) =>
      _sockets[key];

  /// Connects and manages a [LikeWebSocketClient] under [key] (defaulting to
  /// `#defaultSocket`), automatically cancelling subscriptions and disposing the
  /// socket when this notifier is disposed.
  Future<LikeWebSocketClient> connectSocket({
    required String url,
    Object key = #defaultSocket,
    void Function(dynamic event)? onMessage,
    void Function(bool connected)? onConnectionChange,
    FutureOr<String?> Function()? getToken,
    FutureOr<String?> Function()? authTicketSupplier,
    FutureOr<void> Function(LikeWebSocketClient client, String token)?
    onConnectedAuth,
    bool useQueryToken = false,
    LikeAuthConfig? authConfig,
    Duration reconnectInterval = const Duration(seconds: 5),
    Duration maxReconnectInterval = const Duration(seconds: 60),
    int? maxReconnectAttempts,
    Duration pingInterval = const Duration(seconds: 30),
    String pingPayload = '{"type":"ping"}',
    bool pauseWhenBackgrounded = true,
    bool queueOfflineMessages = true,
    int maxPendingMessages = 50,
    Duration? pongTimeout,
  }) async {
    await disconnectSocket(key);
    final client = LikeWebSocketClient(
      url: url,
      getToken: getToken,
      authTicketSupplier: authTicketSupplier,
      onConnectedAuth: onConnectedAuth,
      useQueryToken: useQueryToken,
      authConfig: authConfig,
      reconnectInterval: reconnectInterval,
      maxReconnectInterval: maxReconnectInterval,
      maxReconnectAttempts: maxReconnectAttempts,
      pingInterval: pingInterval,
      pingPayload: pingPayload,
      pauseWhenBackgrounded: pauseWhenBackgrounded,
      queueOfflineMessages: queueOfflineMessages,
      maxPendingMessages: maxPendingMessages,
      pongTimeout: pongTimeout,
    );

    if (_isDisposed) {
      client.dispose();
      return client;
    }

    _sockets[key] = client;
    _socketConnSubs[key] = client.connectionChanges.listen((connected) {
      if (_isDisposed) return;
      onConnectionChange?.call(connected);
      notifyListeners();
    });
    if (onMessage != null) {
      _socketMsgSubs[key] = client.messages.listen((event) {
        if (_isDisposed) return;
        onMessage(event);
      });
    }

    await client.connect();
    return client;
  }

  /// Sends [message] through the managed [LikeWebSocketClient] under [key].
  Future<void> sendSocket(
    dynamic message, {
    Object key = #defaultSocket,
  }) async {
    await _sockets[key]?.send(message);
  }

  /// Disconnects and disposes the managed [LikeWebSocketClient] under [key].
  Future<void> disconnectSocket([Object key = #defaultSocket]) async {
    await _socketMsgSubs.remove(key)?.cancel();
    await _socketConnSubs.remove(key)?.cancel();
    final existing = _sockets.remove(key);
    if (existing != null) {
      existing.dispose();
      if (!_isDisposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    for (final sub in _socketMsgSubs.values) {
      sub.cancel();
    }
    _socketMsgSubs.clear();
    for (final sub in _socketConnSubs.values) {
      sub.cancel();
    }
    _socketConnSubs.clear();
    for (final socket in _sockets.values) {
      socket.dispose();
    }
    _sockets.clear();
    for (final token in _responseTokens.values) {
      cancelTokenNow(token, 'Provider disposed');
    }
    _responseTokens.clear();
    _keyedResponses.clear();
    _keyedPaginatedResponses.clear();
    super.dispose();
  }
}
