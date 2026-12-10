part of 'like_change_notifier.dart';

extension _LikeChangeNotifierPagination on LikeChangeNotifier {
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
        : nextToken(effectiveCt);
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
    _notify();

    LikePaginatedResponse<T> commit(LikePaginatedResponse<T> nextState) {
      if (!_isDisposed) {
        onUpdate(nextState);
        _notify();
      }
      return nextState;
    }

    LikePaginatedResponse<T> handleFailure(
      LikeError? error,
      String fallbackMsg,
    ) {
      final err =
          error ??
          LikeError(message: fallbackMsg, type: LikeApiErrorType.unknown);
      if (err.type == LikeApiErrorType.cancelled) return commit(fallback);
      return commit(loadingSnapshot.applyError(err, page: effectivePage));
    }

    try {
      final raw = await invoke(next);
      if (checkObsolete()) return fallback;

      final dynamic payload;
      if (raw is LikeApiResult) {
        if (!raw.isSuccess) {
          return handleFailure(raw.error, 'Could not load page $page');
        }
        payload = raw.data;
      } else if (raw is LikeStateResponse) {
        if (!raw.isSuccess) {
          return handleFailure(raw.error, raw.message);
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
      final exceptionState = loadingSnapshot.applyException(
        'Something went wrong. Please try again.',
        error: e,
        page: effectivePage,
      );
      return checkObsolete() ? exceptionState : commit(exceptionState);
    }
  }
}
