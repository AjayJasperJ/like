import 'package:like/src/models/like_api_result.dart';
import 'package:like/src/models/like_error.dart';
import 'package:like/src/models/like_paginated_response.dart';
import 'package:like/src/models/like_state_response.dart';

typedef PaginatedStateListener<T> = void Function(
  LikePaginatedResponse<T> response,
);

/// Maps page and cursor requests into immutable pagination state updates.
///
/// The caller owns state storage and notifications. Use [onStateChanged] to
/// assign the new snapshot, emit it from a Bloc, update a Riverpod Notifier,
/// write to a ValueNotifier, or call setState.
class PaginatedResponseMapper {
  const PaginatedResponseMapper._();

  /// Runs a page-based request and emits loading/refreshing then result state.
  ///
  /// [request] receives the requested 1-based page and configured page size.
  /// Its result may be a [LikeApiResult], [LikeStateResponse], raw list,
  /// [PaginationTool], or supported map payload.
  static Future<LikePaginatedResponse<T>> run<T>({
    required Future<dynamic> Function(int page, int limit) request,
    required PaginatedStateListener<T> onStateChanged,
    LikePaginatedResponse<T>? previousState,
    int page = 1,
    bool refresh = false,
    bool overwrite = false,
    List<T> Function(dynamic data)? itemExtractor,
    bool Function()? isCurrent,
  }) async {
    final previous = previousState ?? LikePaginatedResponse<T>.idle();
    if (page > 1 &&
        !overwrite &&
        (!previous.hasMore || previous.isLoadingMore)) {
      return previous;
    }

    bool canUpdate() => isCurrent?.call() ?? true;
    final loading = previous.startLoad(
      page: page,
      refresh: refresh,
      overwrite: overwrite,
    );
    if (canUpdate()) onStateChanged(loading);

    try {
      final raw = await request(page, previous.pageSize);
      if (!canUpdate()) return previous;

      final payload = _payloadOrThrow(raw);
      final next = loading.applyPayload(
        payload: payload,
        page: page,
        overwrite: overwrite,
        itemExtractor: itemExtractor,
      );
      onStateChanged(next);
      return next;
    } on _PageRequestFailure catch (failure) {
      final next = loading.applyError(failure.error, page: page);
      if (canUpdate()) onStateChanged(next);
      return next;
    } catch (error) {
      final next = loading.applyException(
        'Something went wrong. Please try again.',
        error: error,
        page: page,
      );
      if (canUpdate()) onStateChanged(next);
      return next;
    }
  }

  /// Runs a cursor-based request and emits loading/refreshing then result state.
  static Future<LikePaginatedResponse<T>> runCursor<T>({
    required Future<dynamic> Function(String? cursor, int limit) request,
    required PaginatedStateListener<T> onStateChanged,
    LikePaginatedResponse<T>? previousState,
    bool refresh = false,
    String? initialCursor,
    List<T> Function(dynamic data)? itemExtractor,
    bool Function()? isCurrent,
  }) async {
    final previous = previousState ?? LikePaginatedResponse<T>.idle();
    final effectiveRefresh = refresh;
    if (!effectiveRefresh &&
        previous.hasData &&
        (!previous.hasMore || previous.isLoadingMore)) {
      return previous;
    }

    bool canUpdate() => isCurrent?.call() ?? true;
    final cursor = effectiveRefresh
        ? initialCursor
        : (previous.nextCursor ?? initialCursor);
    final page = effectiveRefresh ? 1 : previous.currentPage + 1;
    final loading = previous.startLoad(
      page: page,
      refresh: effectiveRefresh,
    );
    if (canUpdate()) onStateChanged(loading);

    try {
      final raw = await request(cursor, previous.pageSize);
      if (!canUpdate()) return previous;

      final payload = _payloadOrThrow(raw);
      final next = loading.applyCursorPayload(
        payload: payload,
        refresh: effectiveRefresh,
        itemExtractor: itemExtractor,
      );
      onStateChanged(next);
      return next;
    } on _PageRequestFailure catch (failure) {
      final next = loading.applyError(failure.error, page: page);
      if (canUpdate()) onStateChanged(next);
      return next;
    } catch (error) {
      final next = loading.applyException(
        'Something went wrong. Please try again.',
        error: error,
        page: page,
      );
      if (canUpdate()) onStateChanged(next);
      return next;
    }
  }

  static dynamic _payloadOrThrow(dynamic raw) {
    if (raw is LikeApiResult) {
      if (!raw.isSuccess) {
        throw _PageRequestFailure(
          raw.error ??
              LikeError(
                message: 'Pagination request failed',
                type: LikeApiErrorType.unknown,
              ),
        );
      }
      return raw.data;
    }
    if (raw is LikeStateResponse) {
      if (!raw.isSuccess) {
        throw _PageRequestFailure(
          raw.error ??
              LikeError(
                message: raw.message,
                type: LikeApiErrorType.unknown,
              ),
        );
      }
      return raw.data;
    }
    return raw;
  }
}

class _PageRequestFailure implements Exception {
  const _PageRequestFailure(this.error);

  final LikeError error;
}
