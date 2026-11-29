import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:like/src/core/like_ars.dart';
import 'package:like/src/models/like_error.dart';
import 'package:like/src/models/like_state_response.dart';
import 'package:like/src/models/like_sync_event.dart';
import 'package:like/src/client/like_client.dart';
import 'package:like/src/services/like_sync_manager.dart';
import 'package:like/src/models/like_sync_task.dart';
import 'package:like/src/models/like_event.dart';
import 'package:like/src/services/like_pipeline.dart';

class _LikeTrackedState<T> {
  final Object key;
  LikeStateResponse<T> value;
  CancelToken? ct;
  bool autoResync;
  LikeSyncPriority syncPriority;
  String? endpointPath;
  Map<String, dynamic>? activeQuery;
  Future<void> Function()? refreshAction;

  _LikeTrackedState({
    required this.key,
    required this.value,
    this.autoResync = false,
    this.syncPriority = LikeSyncPriority.normal,
    this.endpointPath,
    this.activeQuery,
  });
}

class _LikePipelineStateBinding {
  final Object key;
  final String? Function() getEndpointPath;
  final String? Function() getCleanEndpointPath;
  final Map<String, dynamic> Function() getActiveQuery;
  final bool exactQueryMatch;
  final void Function(dynamic rawData) processAndAssign;

  _LikePipelineStateBinding({
    required this.key,
    required this.getEndpointPath,
    required this.getCleanEndpointPath,
    required this.getActiveQuery,
    required this.exactQueryMatch,
    required this.processAndAssign,
  });

  @override
  bool operator ==(Object other) =>
      other is _LikePipelineStateBinding && other.key == key;

  @override
  int get hashCode => key.hashCode;
}

/// A mixin that provides automatic reconnection, data pipeline binding, and state management for Notifiers.
mixin LikeStateMixin on ChangeNotifier {
  StreamSubscription<String>? _refreshSubscription;
  StreamSubscription<LikeSyncEvent>? _syncSubscription;
  StreamSubscription<LikeEvent>? _pipelineSubscription;
  final Set<_LikeGranularSyncTask> _granularTasks = {};
  final Map<Object, _LikeTrackedState<dynamic>> _registeredStates = {};
  final Set<_LikePipelineStateBinding> _pipelineBindings = {};
  bool _isDisposed = false;

  /// Helper to extract clean path from an endpoint, URI, or key without extra list allocations.
  static String _cleanPath(String input) {
    var working = input;
    final pipeIdx = working.indexOf('|');
    if (pipeIdx != -1) {
      working = working.substring(pipeIdx + 1);
    }
    if (working.startsWith('http://') || working.startsWith('https://')) {
      final uri = Uri.tryParse(working);
      if (uri != null) return uri.path;
    } else {
      final colonIdx = working.indexOf(':');
      if (colonIdx != -1) {
        working = working.substring(colonIdx + 1);
      }
    }
    final qIdx = working.indexOf('?');
    return qIdx == -1 ? working : working.substring(0, qIdx);
  }

  /// Hook for manual refresh signals.
  void onAutoRefresh(String path) {}

  /// Whether the provider is in a state that requires a retry/sync.
  bool get shouldRetry => false;

  /// Default priority for sync tasks from this provider.
  LikeSyncPriority get syncPriority => LikeSyncPriority.critical;

  /// Legacy reconnection hook (override in custom providers if needed).
  Future<void> onReconnect() async {}

  /// Initializes the auto-reconnect and synchronization logic.
  void _initAutoReconnect({bool registerInitialTask = false}) {
    if (registerInitialTask) {
      LikeSyncManager().registerTask(
        _LikeProviderSyncTask(this, isInitial: true),
      );
    }

    _refreshSubscription = LikeClient().refreshStream.listen((path) {
      if (_isDisposed) return;
      if (path == 'reconnected') {
        LikeSyncManager().registerTask(_LikeProviderSyncTask(this));
        return;
      }

      onAutoRefresh(path);
      if (_granularTasks.isEmpty) return;

      final cleanPath = _cleanPath(path);
      for (final task in _granularTasks) {
        if (task.endpoint != null) {
          final targetEndpoint = task.endpoint!;
          if (cleanPath == targetEndpoint ||
              (cleanPath.startsWith(targetEndpoint) &&
                  cleanPath.length > targetEndpoint.length &&
                  cleanPath[targetEndpoint.length] == '/')) {
            if (task.condition()) {
              LikeSyncManager().registerTask(task);
            }
          }
        }
      }
    });

    _syncSubscription = LikeClient().syncStream.listen((event) {
      if (_isDisposed || _registeredStates.isEmpty) return;

      final cleanPath = _cleanPath(event.path);
      for (final tracked in _registeredStates.values) {
        if (tracked.autoResync &&
            tracked.endpointPath != null &&
            tracked.refreshAction != null) {
          final statePath = _cleanPath(tracked.endpointPath!);

          if (cleanPath == statePath ||
              (cleanPath.startsWith(statePath) &&
                  cleanPath.length > statePath.length &&
                  cleanPath[statePath.length] == '/')) {
            final overlap = _checkQueryOverlap(
              tracked.activeQuery ?? const {},
              event.payload,
            );
            if (overlap) {
              final isSuccess =
                  tracked.value.isSuccess ||
                  tracked.value.isRefreshing ||
                  tracked.value.isStaleWhileRevalidate;
              if (isSuccess) {
                LikeSyncManager().registerTask(_LikeStateSyncTask(tracked));
              }
            }
          }
        }
      }
    });

    _pipelineSubscription = LikePipeline().stream.listen((event) {
      if (_isDisposed || _pipelineBindings.isEmpty) return;

      final cleanIncomingPath = _cleanPath(event.key);
      final eventQuery = event.response.requestOptions.queryParameters;
      bool handled = false;

      for (final binding in _pipelineBindings) {
        final rawStatePath =
            binding.getCleanEndpointPath() ?? binding.getEndpointPath();
        if (rawStatePath == null) continue;
        final statePath = _cleanPath(rawStatePath);

        if (cleanIncomingPath == statePath) {
          final overlap = _checkQueryOverlap(
            binding.getActiveQuery(),
            eventQuery,
            exact: binding.exactQueryMatch,
          );

          if (overlap) {
            try {
              binding.processAndAssign(event.data);
              handled = true;
            } catch (_) {
              debugPrint('AutoReconnect pipeline mapping failed.');
            }
          }
        }
      }

      if (handled && !_isDisposed) {
        notifyListeners();
      }
    });
  }

  /// Registers a specific API call to be automatically refreshed when its data source updates.
  void syncWith<T>({
    required String endpoint,
    required Future<void> Function() action,
    required ValueGetter<LikeStateResponse<T>> state,
    required ValueGetter<CancelToken?> cancelToken,
    LikeSyncPriority priority = LikeSyncPriority.normal,
  }) {
    if (_refreshSubscription == null && _syncSubscription == null) {
      _initAutoReconnect();
    }

    final task = _LikeGranularSyncTask(
      providerId: runtimeType.toString(),
      endpoint: endpoint,
      priority: priority,
      action: action,
      condition: () =>
          state().isSuccess || _regularRetry(state(), cancelToken()),
      recoveryCondition: () => _regularRetry(state(), cancelToken()),
    );
    _granularTasks.add(task);

    if (task.condition()) {
      LikeSyncManager().registerTask(task);
    }
  }

  /// Helper to determine if a state requires a refresh (error, exception, or resiliency fallback).
  bool _regularRetry(LikeStateResponse? state, CancelToken? cancelToken) {
    if (state == null || state.isIdle) return false;

    bool needsRefresh =
        state.isError || state.isException || state.isResiliencyFallback;

    if (cancelToken == null) return needsRefresh;
    return needsRefresh && !cancelToken.isCancelled;
  }

  /// Cancels the provided [cancelToken] if active.
  void _cancelTokenNow(CancelToken? cancelToken, String? message) {
    if (cancelToken?.isCancelled == false && cancelToken != null) {
      cancelToken.cancel(message ?? 'Request cancelled');
    }
  }

  /// Rotates the [cancelToken] by cancelling the old one and returning a new instance.
  CancelToken _newCT(CancelToken? cancelToken) {
    _cancelTokenNow(cancelToken, 'Old Request cancelled');
    return CancelToken();
  }

  /// State execution wrapper managing the lifecycle of a [LikeStateResponse<T>] field on the provider.
  Future<LikeStateResponse<T>> fetch<T>({
    required LikeStateResponse<T> state,
    required void Function(LikeStateResponse<T> next) onUpdate,
    Object? key,
    LikeARS? ars,
    bool autoResync = false,
    LikeSyncPriority priority = LikeSyncPriority.normal,
    bool disableRequestCancellation = false,
    bool exactQueryMatch = false,
    String? endpointPath,
    Map<String, dynamic>? activeQuery,
    T Function(dynamic json)? mapper,
    required Future<LikeStateResponse<T>> Function(CancelToken ct, LikeARS ars)
    action,
  }) async {
    if (_refreshSubscription == null &&
        _syncSubscription == null &&
        _pipelineSubscription == null) {
      _initAutoReconnect();
    }

    final stateKey = key ?? T;
    final tracked =
        (_registeredStates[stateKey] as _LikeTrackedState<T>?) ??
        _LikeTrackedState<T>(key: stateKey, value: state);
    tracked.value = state;
    _registeredStates[stateKey] = tracked;
    if (endpointPath != null) tracked.endpointPath = endpointPath;
    if (activeQuery != null) tracked.activeQuery = activeQuery;

    if (mapper != null) {
      _pipelineBindings.removeWhere((b) => b.key == stateKey);
      _pipelineBindings.add(
        _LikePipelineStateBinding(
          key: stateKey,
          getEndpointPath: () => tracked.endpointPath,
          getCleanEndpointPath: () => tracked.endpointPath != null
              ? _cleanPath(tracked.endpointPath!)
              : null,
          getActiveQuery: () => tracked.activeQuery ?? const {},
          exactQueryMatch: exactQueryMatch,
          processAndAssign: (rawData) {
            if (tracked.value.isLoading || tracked.value.isRefreshing) return;
            final mappedData = mapper(rawData);
            final next = LikeStateResponse<T>.success(
              mappedData,
              isFromCache: false,
            );
            tracked.value = next;
            onUpdate(next);
          },
        ),
      );
    }

    tracked.autoResync = autoResync;
    tracked.syncPriority = priority;
    tracked.refreshAction = () => fetch<T>(
      state: tracked.value,
      onUpdate: onUpdate,
      key: stateKey,
      ars: const LikeARS(refresh: true),
      autoResync: autoResync,
      priority: priority,
      disableRequestCancellation: disableRequestCancellation,
      exactQueryMatch: exactQueryMatch,
      endpointPath: endpointPath,
      activeQuery: activeQuery,
      mapper: mapper,
      action: action,
    );

    return await _fetcher<T>(
      ars: ars,
      ct: tracked.ct,
      onRotate: (next) => tracked.ct = next,
      onUpdate: (newState) {
        tracked.value = newState;
        onUpdate(newState);
      },
      disableRequestCancellation: disableRequestCancellation,
      isObsolete: (next) => _isDisposed || tracked.ct != next,
      action: action,
      previousState: state,
    );
  }

  /// Primary orchestration method handling the fetch lifecycle.
  Future<LikeStateResponse<T>> _fetcher<T>({
    LikeARS? ars,
    required CancelToken? ct,
    required void Function(CancelToken next) onRotate,
    required Future<LikeStateResponse<T>> Function(CancelToken ct, LikeARS ars)
    action,
    required void Function(LikeStateResponse<T> state) onUpdate,
    bool disableRequestCancellation = false,
    bool Function(CancelToken next)? isObsolete,
    LikeStateResponse<T>? previousState,
  }) async {
    ars ??= const LikeARS();

    final LikeStateResponse<T>? resolvedPreviousState = previousState;
    final T? currentData = resolvedPreviousState?.data;

    if (ars.skip &&
        resolvedPreviousState != null &&
        resolvedPreviousState.isSuccess &&
        resolvedPreviousState.data != null) {
      return resolvedPreviousState;
    }

    final next = disableRequestCancellation
        ? (ct ?? CancelToken())
        : _newCT(ct);
    onRotate(next);

    bool checkObsolete() {
      if (_isDisposed) return true;
      if (isObsolete != null) {
        return isObsolete(next);
      }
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
      if (ars.refresh || useSilentLoading) {
        if (currentData != null) {
          onUpdate(LikeStateResponse<T>.refreshing(currentData));
        }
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
        if (!checkObsolete() && !_isDisposed) {
          onUpdate(fallbackState);
          notifyListeners();
        }
        return fallbackState;
      }

      if (!checkObsolete()) {
        onUpdate(result);
        if (!_isDisposed) notifyListeners();
      }
      return result;
    } catch (e) {
      final isCancel = e is DioException && CancelToken.isCancel(e);
      final obsolete = checkObsolete();

      if (isCancel) {
        if (!obsolete) {
          onUpdate(fallbackState);
          if (!_isDisposed) notifyListeners();
        }
        return fallbackState;
      }

      const userMsg = 'Something went wrong. Please try again.';
      if (obsolete) {
        return LikeStateResponse<T>.exception(userMsg, error: e);
      }

      final exception = LikeStateResponse<T>.exception(userMsg, error: e);
      onUpdate(exception);
      if (!_isDisposed) notifyListeners();
      return exception;
    }
  }

  /// Convenience method to return existing successful data or fetch it.
  FutureOr<T> loadOrFetch<T>(
    LikeStateResponse<T> response,
    Future<LikeStateResponse<T>> Function() fetcher,
  ) {
    if (response.isSuccess && response.data != null) {
      return response.data!;
    }
    return fetcher().then((result) {
      if (result.data != null) return result.data!;
      throw result.error ??
          LikeError(message: result.message, type: LikeApiErrorType.unknown);
    });
  }

  /// Checks if query parameters of a state overlap with a sync event payload.
  bool _checkQueryOverlap(
    Map<String, dynamic> stateQuery,
    Map<String, dynamic> eventPayload, {
    bool exact = false,
  }) {
    if (exact) {
      if (stateQuery.length != eventPayload.length) return false;
      for (final key in stateQuery.keys) {
        if (stateQuery[key]?.toString() != eventPayload[key]?.toString()) {
          return false;
        }
      }
      return true;
    }

    if (stateQuery.isEmpty || eventPayload.isEmpty) return true;

    for (final entry in eventPayload.entries) {
      final key = entry.key;
      final eventVal = entry.value;

      if (stateQuery.containsKey(key)) {
        final stateVal = stateQuery[key];
        if (stateVal?.toString() != eventVal?.toString()) {
          return false;
        }
      }
    }

    return true;
  }

  @override
  void dispose() {
    _isDisposed = true;
    _refreshSubscription?.cancel();
    _syncSubscription?.cancel();
    _pipelineSubscription?.cancel();
    _granularTasks.clear();
    _pipelineBindings.clear();
    for (final tracked in _registeredStates.values) {
      _cancelTokenNow(tracked.ct, 'Provider disposed');
      tracked.ct = null;
    }
    _registeredStates.clear();
    super.dispose();
  }
}

/// Shorter alias for [LikeStateMixin].
typedef StateMixin = LikeStateMixin;

class _LikeProviderSyncTask extends LikeSyncTask {
  final LikeStateMixin _mixin;
  final bool isInitial;

  _LikeProviderSyncTask(this._mixin, {this.isInitial = false});

  @override
  String get id => 'provider_legacy_sync_${_mixin.runtimeType.toString()}';

  @override
  LikeSyncPriority get priority => _mixin.syncPriority;

  @override
  bool get isRecovery {
    if (!isInitial && _mixin.shouldRetry) return true;
    for (final tracked in _mixin._registeredStates.values) {
      if (tracked.autoResync &&
          _mixin._regularRetry(tracked.value, tracked.ct)) {
        return true;
      }
    }
    return false;
  }

  @override
  Future<void> run() async {
    if (_mixin._isDisposed) return;
    if (_mixin.shouldRetry) {
      await _mixin.onReconnect();
    }

    for (final task in _mixin._granularTasks) {
      if (task.condition()) {
        LikeSyncManager().registerTask(task);
      }
    }

    for (final tracked in _mixin._registeredStates.values) {
      if (tracked.autoResync && tracked.refreshAction != null) {
        if (_mixin._regularRetry(tracked.value, tracked.ct)) {
          LikeSyncManager().registerTask(_LikeStateSyncTask(tracked));
        }
      }
    }
  }
}

class _LikeGranularSyncTask extends LikeSyncTask {
  final String providerId;
  @override
  final String? endpoint;
  @override
  final LikeSyncPriority priority;
  final Future<void> Function() action;
  final bool Function() condition;
  final bool Function()? recoveryCondition;

  _LikeGranularSyncTask({
    required this.providerId,
    this.endpoint,
    required this.priority,
    required this.action,
    required this.condition,
    this.recoveryCondition,
  });

  @override
  String get id => endpoint != null
      ? 'sync_$endpoint'
      : 'granular_sync_${providerId}_${action.hashCode}';

  @override
  bool get isRecovery => recoveryCondition?.call() ?? condition();

  @override
  Future<void> run() async {
    if (condition()) {
      await action();
    }
  }
}

class _LikeStateSyncTask extends LikeSyncTask {
  final _LikeTrackedState<dynamic> state;

  _LikeStateSyncTask(this.state);

  @override
  String get id => 'state_sync_${state.key.hashCode}';

  @override
  LikeSyncPriority get priority => state.syncPriority;

  @override
  bool get isRecovery => false;

  @override
  Future<void> run() async {
    if (state.refreshAction != null) {
      await state.refreshAction!();
    }
  }
}
