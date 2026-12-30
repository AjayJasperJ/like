/// Basic HTTP profile with caller-owned interceptors and optional bearer token injection.
library;

export 'package:like_core/like_core.dart';
export 'package:dio/dio.dart'
    show CancelToken, Dio, HttpClientAdapter, Interceptor, ProgressCallback, Response;
export 'src/like_basic_client.dart';
