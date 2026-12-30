/// Minimal HTTPS-capable HTTP profile without cache, offline sync, or auth policy.
library;

export 'package:like_core/like_core.dart';
export 'src/client/like_http_lite.dart';
export 'package:dio/dio.dart'
    show
        CancelToken,
        Dio,
        HttpClientAdapter,
        Interceptor,
        ProgressCallback,
        Response;
