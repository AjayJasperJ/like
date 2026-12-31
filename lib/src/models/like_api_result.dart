import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';

import 'package:like/src/models/like_error.dart';
import 'package:like/src/models/like_state_response.dart';

/// Generic result wrapper for API responses.
/// Note: Both 200 OK and 304 Not Modified are considered success states.
typedef ApiResult<T> = LikeApiResult<T>;

class LikeApiResult<T> {
  /// The data payload returned from the network or cache.
  final T? data;

  /// Error details if the request failed.
  final LikeError? error;

  /// Whether the request was successful.
  final bool isSuccess;

  /// Whether the data was retrieved from the local cache.
  final bool isFromCache;

  /// Whether the data was served from the stale-while-revalidate cache.
  final bool isFromStaleWhileRevalidate;

  /// Whether cached data replaced a failed request.
  final bool isCacheFallback;

  /// Legacy alias for [isCacheFallback].
  @Deprecated('Use isCacheFallback.')
  bool get isResiliencyFallback => isCacheFallback;

  /// Whether the response was an HTTP 304 Not Modified.
  final bool isFrom304;

  /// Optional background revalidation future populated during SWR
  /// (Stale-While-Revalidate) requests so callers like [LikeChangeNotifier]
  /// can update UI automatically when fresh network data arrives.
  final Future<LikeApiResult<T>>? revalidation;

  /// Convenience getter for checking error state.
  bool get isError => !isSuccess;

  LikeApiResult.success(
    this.data, {
    this.isFromCache = false,
    this.isFromStaleWhileRevalidate = false,
    bool isCacheFallback = false,
    @Deprecated('Use isCacheFallback.') bool isResiliencyFallback = false,
    this.isFrom304 = false,
    this.revalidation,
  }) : isCacheFallback = isCacheFallback || isResiliencyFallback,
       error = null,
       isSuccess = true;

  LikeApiResult.error(
    this.error, {
    this.isFromCache = false,
    this.isFromStaleWhileRevalidate = false,
    bool isCacheFallback = false,
    @Deprecated('Use isCacheFallback.') bool isResiliencyFallback = false,
    this.isFrom304 = false,
    this.revalidation,
  }) : isCacheFallback = isCacheFallback || isResiliencyFallback,
       data = null,
       isSuccess = false;

  /// `when()` lets you handle success or error elegantly
  R when<R>({
    required R Function(T data) onSuccess,
    required R Function(LikeError error) onError,
  }) {
    if (isSuccess) {
      return onSuccess(data as T);
    } else {
      if (error == null) throw Exception('API result failed but error is null');
      return onError(error!);
    }
  }

  /// Optional: `maybeWhen` allows partial handling
  R maybeWhen<R>({
    R Function(T data)? onSuccess,
    R Function(LikeError error)? onError,
    required R Function() orElse,
  }) {
    if (isSuccess && onSuccess != null) {
      return onSuccess(data as T);
    } else if (!isSuccess && onError != null && error != null) {
      return onError(error!);
    } else {
      return orElse();
    }
  }

  /// Maps the success data to a new type.
  LikeApiResult<R> mapSuccess<R>(R Function(T data) mapper) {
    final mappedRevalidation = revalidation?.then(
      (next) => next.mapSuccess(mapper),
    );
    if (isSuccess) {
      try {
        return LikeApiResult.success(
          mapper(data as T),
          isFromCache: isFromCache,
          isFromStaleWhileRevalidate: isFromStaleWhileRevalidate,
          isResiliencyFallback: isResiliencyFallback,
          isFrom304: isFrom304,
          revalidation: mappedRevalidation,
        );
      } catch (e) {
        // If mapping fails, consider it an error (parsing error)
        return LikeApiResult.error(
          LikeError(
            message: 'Mapping failed: $e',
            type: LikeApiErrorType.unknown,
          ),
          isFromCache: isFromCache,
          isFromStaleWhileRevalidate: isFromStaleWhileRevalidate,
          isResiliencyFallback: isResiliencyFallback,
          isFrom304: isFrom304,
          revalidation: mappedRevalidation,
        );
      }
    }
    return LikeApiResult.error(
      error,
      isFromCache: isFromCache,
      isFromStaleWhileRevalidate: isFromStaleWhileRevalidate,
      isResiliencyFallback: isResiliencyFallback,
      isFrom304: isFrom304,
      revalidation: mappedRevalidation,
    );
  }

  /// Maps the success data to a new type using a background isolate.
  /// Ideal for parsing large lists or complex models in the Repository layer.
  Future<LikeApiResult<R>> mapSuccessAsync<R>(
    LikeModelFactory<R> mapper,
  ) async {
    final mappedRevalidation = revalidation?.then(
      (next) => next.mapSuccessAsync(mapper),
    );
    if (isSuccess) {
      try {
        final dynamic rawData = data is Response
            ? (data as Response).data
            : data;

        final result = await compute<_IsolateMapperParams<R>, R>(
          _isolateMapper,
          _IsolateMapperParams<R>(rawData, mapper),
        );

        return LikeApiResult.success(
          result,
          isFromCache: isFromCache,
          isFromStaleWhileRevalidate: isFromStaleWhileRevalidate,
          isResiliencyFallback: isResiliencyFallback,
          isFrom304: isFrom304,
          revalidation: mappedRevalidation,
        );
      } catch (e) {
        return LikeApiResult.error(
          LikeError(
            message: 'Mapping failed: $e',
            type: LikeApiErrorType.parsing,
          ),
          isFromCache: isFromCache,
          isFromStaleWhileRevalidate: isFromStaleWhileRevalidate,
          isResiliencyFallback: isResiliencyFallback,
          isFrom304: isFrom304,
          revalidation: mappedRevalidation,
        );
      }
    }
    return LikeApiResult.error(
      error,
      isFromCache: isFromCache,
      isFromStaleWhileRevalidate: isFromStaleWhileRevalidate,
      isResiliencyFallback: isResiliencyFallback,
      isFrom304: isFrom304,
      revalidation: mappedRevalidation,
    );
  }

  /// Converts this result to a [LikeStateResponse].
  LikeStateResponse<T> toStateResponse() {
    final mappedRevalidation = revalidation?.then(
      (next) => next.toStateResponse(),
    );
    if (isSuccess) {
      if (isFromStaleWhileRevalidate) {
        return LikeStateResponse.staleWhileRevalidate(
          data as T,
          message: 'Serving from cache...',
          revalidation: mappedRevalidation,
        );
      }
      return LikeStateResponse.success(
        data as T,
        isFromCache: isFromCache,
        isFromStaleWhileRevalidate: isFromStaleWhileRevalidate,
        isResiliencyFallback: isResiliencyFallback,
        isFrom304: isFrom304,
        revalidation: mappedRevalidation,
      );
    } else {
      final err =
          error ??
          LikeError(message: 'Unknown error', type: LikeApiErrorType.unknown);
      return LikeStateResponse<T>.error(
        err,
        data: data,
        isFromCache: isFromCache,
        isFromStaleWhileRevalidate: isFromStaleWhileRevalidate,
        isResiliencyFallback: isResiliencyFallback,
        isFrom304: isFrom304,
      );
    }
  }
}

/// Extension to reduce boilerplate in repositories when dealing with Futures of results.
extension ApiResultFutureX on Future<ApiResult<Response>> {
  /// Maps a [Response] to a model [R] asynchronously in a background isolate.
  Future<ApiResult<R>> mapAsync<R>(LikeModelFactory<R> mapper) async {
    final result = await this;
    return await result.mapSuccessAsync(mapper);
  }

  /// Maps a [Response] to a model [R] synchronously on the main thread.
  Future<ApiResult<R>> mapSync<R>(LikeModelFactory<R> mapper) async {
    final result = await this;
    return result.mapSuccess((res) => mapper(res.data));
  }
}

/// Isolate mapper internal helpers
class _IsolateMapperParams<T> {
  final dynamic data;
  final LikeModelFactory<T> factory;
  _IsolateMapperParams(this.data, this.factory);
}

T _isolateMapper<T>(_IsolateMapperParams<T> params) {
  return params.factory(params.data);
}
