import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:http_parser/http_parser.dart';
import 'package:like/testing.dart';

typedef RecordedRequestHandler =
    FutureOr<ResponseBody> Function(
      RequestOptions options,
      Stream<Uint8List>? requestStream,
      Future<void>? cancelFuture,
    );

/// Deterministic [HttpClientAdapter] for isolated unit and integration tests.
class MockHttpClientAdapter implements HttpClientAdapter {
  MockHttpClientAdapter([RecordedRequestHandler? handler])
    : _handler = handler ?? ((_, _, _) => jsonResponse({'ok': true}));

  RecordedRequestHandler _handler;
  final List<RequestOptions> requests = <RequestOptions>[];
  bool closed = false;

  void onRequest(RecordedRequestHandler handler) {
    _handler = handler;
  }

  static ResponseBody jsonResponse(
    Object? body, {
    int statusCode = 200,
    Map<String, List<String>>? headers,
  }) {
    final encoded = body is String ? body : jsonEncode(body);
    return ResponseBody.fromString(
      encoded,
      statusCode,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
        ...?headers,
      },
    );
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return await _handler(options, requestStream, cancelFuture);
  }

  @override
  void close({bool force = false}) {
    closed = true;
  }
}

/// Reusable test data fixtures aligned with Document 02 (`DATA-NET-0001`..`0045`).
abstract final class TestFixtures {
  // DATA-NET-0001
  static const String baseUrl = 'https://api.example.test';

  // DATA-NET-0002
  static const Map<String, dynamic> validArsJson = <String, dynamic>{
    'staleWhileRevalidate': true,
    'refresh': false,
    'verifySSL': false,
    'suppressErrors': false,
  };

  // DATA-NET-0003
  static const Map<String, dynamic> malformedArsJson = <String, dynamic>{
    'refresh': 'yes',
    'verifySSL': 1,
  };

  // DATA-NET-0004
  static LikeAuthConfig authConfig({
    FutureOr<String?> Function()? getToken,
    FutureOr<String?> Function()? refreshToken,
    FutureOr<void> Function({int? statusCode, bool force})? onLogout,
    FutureOr<String?> Function()? getApiKey,
  }) {
    return LikeAuthConfig(
      getToken: getToken ?? () async => 'tok_1',
      refreshToken: refreshToken ?? () async => 'tok_2',
      onLogout: onLogout ?? ({int? statusCode, bool force = false}) {},
      getApiKey: getApiKey ?? () => 'key_1',
    );
  }

  // DATA-NET-0005
  static LikeClientConfig scopedClientConfig({
    String baseUrl = baseUrl,
    LikeSessionScope sessionScope = const LikeSessionScope(
      environment: 'prod',
      accountId: 'u_42',
    ),
    LikeAuthConfig? authConfig,
    List<Interceptor>? interceptors,
    bool? verifySSL,
    String? sslCertSha256,
    bool? enableApiHeaderLog,
  }) {
    return LikeClientConfig(
      sessionScope: sessionScope,
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 5),
      authConfig: authConfig,
      interceptors: interceptors,
      verifySSL: verifySSL,
      sslCertSha256: sslCertSha256,
      enableApiHeaderLog: enableApiHeaderLog,
    );
  }

  // DATA-NET-0006
  static LikeConfig defaultTestConfig({
    String projectName = 'Like Test App!',
    String baseUrl = baseUrl,
    Map<String, String> extraBaseUrls = const <String, String>{},
    bool cacheOnOffline = false,
    bool cacheOnError = false,
    bool cacheOnException = false,
    bool mockEnabled = false,
    bool rateLimitEnabled = true,
    bool autoRetryRateLimit = true,
    bool offlineSyncEnabled = true,
    Duration initTimeout = const Duration(seconds: 15),
  }) {
    return LikeConfig(
      projectName: projectName,
      baseUrl: baseUrl,
      extraBaseUrls: extraBaseUrls,
      enableLogging: false,
      disableFileLogging: true,
      silentConsole: true,
      cacheOnOffline: cacheOnOffline,
      cacheOnError: cacheOnError,
      cacheOnException: cacheOnException,
      mockEnabled: mockEnabled,
      rateLimitEnabled: rateLimitEnabled,
      autoRetryRateLimit: autoRetryRateLimit,
      offlineSyncEnabled: offlineSyncEnabled,
      initTimeout: initTimeout,
    );
  }

  // DATA-NET-0007
  static LikeConfig boundaryConfig() {
    return LikeConfig(
      projectName: 'Boundary',
      baseUrl: baseUrl,
      enableLogging: false,
      disableFileLogging: true,
      maxAutoRetries: 0,
      retryDelays: const <int>[],
      cacheTTL: 0,
      maxL1CacheItems: 1,
      maxInFlightRequests: 1,
      sessionStaleTTL: 0,
      computeThresholdKB: 0,
    );
  }

  // DATA-NET-0012
  static List<MultipartBytesFile> multipartFiles() {
    return <MultipartBytesFile>[
      MultipartBytesFile(
        field: 'avatar',
        bytes: Uint8List.fromList(<int>[137, 80, 78, 71]),
        filename: 'a.png',
        contentType: MediaType('image', 'png'),
      ),
    ];
  }

  // DATA-NET-0013
  static const LikeRequestConfig requestConfigOverride = LikeRequestConfig(
    cacheTags: <String>['posts'],
    invalidates: <String>['posts'],
    idempotencyKey: 'op-123',
    namedBaseUrl: 'alt',
    maxAutoRetries: 1,
  );

  // DATA-NET-0020 (>100 KB)
  static String largeJsonPayload() {
    return jsonEncode(
      List<Map<String, dynamic>>.generate(
        2500,
        (int i) => <String, dynamic>{'id': i, 'payload': 'x' * 40},
      ),
    );
  }

  // DATA-NET-0028
  static const Map<String, dynamic> sensitivePayload = <String, dynamic>{
    'Authorization': 'Bearer abc',
    'password': '123',
    'nested': <String, dynamic>{'refresh_token': 'rt', 'safe': 'ok'},
  };

  // DATA-NET-0035
  static Map<String, dynamic> paginatedMap({
    int page = 1,
    int totalPages = 3,
    String? nextCursor = 'cur_2',
    bool hasNext = true,
  }) {
    return <String, dynamic>{
      'items': <Map<String, dynamic>>[
        <String, dynamic>{'id': page * 2 - 1},
        <String, dynamic>{'id': page * 2},
      ],
      'totalPages': totalPages,
      'totalContent': totalPages * 2,
      'nextCursor': nextCursor,
      'hasNext': hasNext,
    };
  }

  // DATA-NET-0045
  static List<LikeStateResponse<String>> widgetStateSequence() {
    return <LikeStateResponse<String>>[
      LikeStateResponse<String>.idle(),
      LikeStateResponse<String>.loading(),
      LikeStateResponse<String>.success('A'),
      LikeStateResponse<String>.refreshing('A'),
      LikeStateResponse<String>.staleWhileRevalidate('A'),
      LikeStateResponse<String>.error(
        LikeError(message: 'Failed', type: LikeApiErrorType.server, code: 500),
      ),
      LikeStateResponse<String>.exception('boom'),
    ];
  }
}

/// Resets global package singletons cleanly between tests.
Future<void> resetAllLikeGlobals({bool closeBoxes = true}) async {
  LikeAuthInterceptor.resetGlobalState();
  LikeOfflineSyncManager().dispose();
  await LikeConnectivityManager().reset();
  await LikeSyncManager().reset();
  MockController().reset();
  AppCacheManager.reset();
  LikeClient.reset();
  await LikeService.reset(closeBoxes: closeBoxes);
  LikeConstants.reset();
}

/// Helper to create a minimal [LikeClient.scoped] wired to [MockHttpClientAdapter].
(LikeClient, MockHttpClientAdapter) createMockScopedClient({
  LikeClientConfig? config,
  RecordedRequestHandler? handler,
}) {
  final adapter = MockHttpClientAdapter(handler);
  final client = LikeClient.scoped(config ?? TestFixtures.scopedClientConfig());
  client.dio.httpClientAdapter = adapter;
  return (client, adapter);
}

/// Captures `debugPrint` output during a synchronous callback.
List<String> captureDebugPrints(void Function() action) {
  final previous = debugPrint;
  final lines = <String>[];
  debugPrint = (String? message, {int? wrapWidth}) {
    if (message != null) {
      lines.add(message);
    }
  };
  try {
    action();
  } finally {
    debugPrint = previous;
  }
  return lines;
}
