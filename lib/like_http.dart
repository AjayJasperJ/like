/// Lightweight direct HTTP entrypoint for `like` without Hive, connectivity,
/// offline sync, or image-cache dependencies.
library;

export 'src/client/like_http_lite.dart';
export 'src/core/like_data_unpacker.dart';
export 'src/core/like_multipart_file.dart';
export 'src/models/like_api_result.dart';
export 'src/models/like_error.dart';
export 'package:dio/dio.dart'
    show CancelToken, Interceptor, ProgressCallback, Response;
