import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:like/src/services/internal/like_io_stub.dart'
    if (dart.library.io) 'dart:io';
import 'package:dio/dio.dart';
import 'package:like/src/models/like_error.dart';
import 'package:like/src/core/like_constants.dart';
import 'package:like/src/services/like_connectivity_manager.dart';

/// Handles conversion of various errors (Dio, Socket, etc.) into unified [LikeError].
/// Matches the exact categorization and user-friendly messaging logic of enterprise's ErrorHandler.
class LikeErrorHandler {
  /// Static entry point for error handling.
  static Future<LikeError> handle(dynamic error) async {
    if (error is DioException) {
      return await _handleDioError(error);
    } else if (error is SocketException) {
      final conn = LikeConnectivityManager();
      if (!conn.isInternetConnected) {
        return LikeError(
          message: 'No internet connection – Please check your network.',
          type: LikeApiErrorType.network,
        );
      } else {
        return LikeError(
          message: 'Network Error – Unable to connect to the server.',
          type: LikeApiErrorType.network,
        );
      }
    } else if (error is TimeoutException) {
      return LikeError(
        message: 'Request timed out – Please check your connection stability.',
        type: LikeApiErrorType.timeout,
      );
    } else if (error is HttpException) {
      return LikeError(
        message: 'HTTP Protocol Error: ${error.message}',
        type: LikeApiErrorType.network,
      );
    } else if (error is FormatException) {
      return LikeError(
        message: 'Bad response format',
        type: LikeApiErrorType.parsing,
      );
    } else if (error is TypeError) {
      return LikeError(
        message:
            'Type Mismatch Error – Failed to process server data structures.',
        type: LikeApiErrorType.parsing,
      );
    } else if (error is AssertionError) {
      return LikeError(
        message: 'Assertion Failed: ${error.message}',
        type: LikeApiErrorType.unknown,
      );
    } else {
      return LikeError(
        message: 'Unexpected error: $error',
        type: LikeApiErrorType.unknown,
      );
    }
  }

  static Future<LikeError> _handleDioError(DioException error) async {
    String defaultMsg = 'An error occurred';
    LikeApiErrorType type = LikeApiErrorType.unknown;
    int? code = error.response?.statusCode;
    String? transportReason;

    if (error.error == 'OFFLINE_QUEUED') {
      return _applyErrorPolicy(
        LikeError(
          message: 'Offline: Request queued for background sync.',
          type: LikeApiErrorType.offlineQueued,
          code: 202,
        ),
      );
    }

    if (error.response != null) {
      return await parseResponse(error.response!);
    }

    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        if (!LikeConnectivityManager().isInternetConnected) {
          defaultMsg = 'No internet connection – Please check your network.';
          type = LikeApiErrorType.network;
        } else {
          defaultMsg =
              'Request timed out – Please check your connection stability.';
          type = LikeApiErrorType.timeout;
        }
        break;
      case DioExceptionType.badCertificate:
        defaultMsg = 'Security Error – Invalid SSL certificate.';
        type = LikeApiErrorType.network;
        break;
      case DioExceptionType.badResponse:
        defaultMsg = 'Server Error – Invalid response received.';
        type = LikeApiErrorType.parsing;
        break;
      case DioExceptionType.cancel:
        defaultMsg = 'Request cancelled';
        type = LikeApiErrorType.cancelled;
        break;
      case DioExceptionType.connectionError:
        transportReason = kIsWeb ? 'web_connection_error' : 'connection_error';
        if (!LikeConnectivityManager().isInternetConnected) {
          defaultMsg = 'No internet connection – Unable to reach the server.';
          type = LikeApiErrorType.network;
        } else {
          defaultMsg = 'Connection Error – Unable to reach the server.';
          type = LikeApiErrorType.network;
        }
        break;
      case DioExceptionType.unknown:
        // On native platforms, network errors surface as SocketException.
        // On web, Dio wraps browser network failures differently —
        // SocketException is never thrown. We check both to stay safe.
        final isSocketLike =
            error.error is SocketException ||
            // Web fallback: treat any non-HTTP unknown error as a network error
            (kIsWeb &&
                error.response == null &&
                error.type == DioExceptionType.unknown);
        if (isSocketLike) {
          transportReason = kIsWeb
              ? 'web_opaque_network_error'
              : 'socket_exception';
          if (!LikeConnectivityManager().isInternetConnected) {
            defaultMsg = 'No internet connection – Please check your network.';
            type = LikeApiErrorType.network;
          } else {
            defaultMsg = 'Network Error – Unable to connect to the server.';
            type = LikeApiErrorType.network;
          }
        } else if (error.error is FormatException) {
          transportReason = 'format_exception';
          defaultMsg = 'Data Error – Specific format exception.';
          type = LikeApiErrorType.parsing;
        } else {
          transportReason = error.error?.runtimeType.toString();
          final msg = error.message;
          defaultMsg = msg != null && msg.isNotEmpty
              ? 'Something went wrong! $msg'
              : 'Something went wrong! please try again';
          type = LikeApiErrorType.unknown;
        }
        break;
    }

    return _applyErrorPolicy(
      LikeError(
        message: defaultMsg,
        type: type,
        code: code,
        transportReason: transportReason,
      ),
      isBadCertificate: error.type == DioExceptionType.badCertificate,
    );
  }

  static const Map<int, (String, LikeApiErrorType)> _httpStatusMap = {
    300: (
      'Multiple Choices – The request has more than one possible response.',
      LikeApiErrorType.badRequest,
    ),
    301: (
      'Moved Permanently – The resource has been permanently moved to a new URI.',
      LikeApiErrorType.badRequest,
    ),
    302: (
      'Moved Temporarily – The resource resides temporarily under a different URI.',
      LikeApiErrorType.badRequest,
    ),
    304: (
      'Not Modified – The resource has not changed since the last request.',
      LikeApiErrorType.badRequest,
    ),
    307: (
      'Temporary Redirect – The resource resides temporarily under a different URI.',
      LikeApiErrorType.badRequest,
    ),
    308: (
      'Permanent Redirect – The resource resides permanently under a different URI.',
      LikeApiErrorType.badRequest,
    ),
    400: (
      'Bad Request – The server could not understand your request.',
      LikeApiErrorType.badRequest,
    ),
    401: (
      'Unauthorized – Please log in again.',
      LikeApiErrorType.unauthorized,
    ),
    402: (
      'Payment Required – Access to this resource requires payment.',
      LikeApiErrorType.forbidden,
    ),
    403: (
      'Forbidden – You do not have permission for this action.',
      LikeApiErrorType.forbidden,
    ),
    404: (
      'Not Found – The requested resource was not found.',
      LikeApiErrorType.notFound,
    ),
    405: (
      'Method Not Allowed – The request method is not supported for this resource.',
      LikeApiErrorType.methodNotAllowed,
    ),
    406: (
      'Not Acceptable – The server cannot produce a response matching the requested headers.',
      LikeApiErrorType.badRequest,
    ),
    407: (
      'Proxy Authentication Required – You must first authenticate with the proxy.',
      LikeApiErrorType.unauthorized,
    ),
    408: (
      'Request Timeout – The server took too long to respond.',
      LikeApiErrorType.timeout,
    ),
    409: (
      'Conflict – The request conflicts with the current state of the server.',
      LikeApiErrorType.conflict,
    ),
    410: (
      'Gone – The requested resource is no longer available and will not return.',
      LikeApiErrorType.gone,
    ),
    411: (
      'Length Required – The Content-Length header field is not defined.',
      LikeApiErrorType.badRequest,
    ),
    412: (
      'Precondition Failed – Access to this resource has been denied.',
      LikeApiErrorType.badRequest,
    ),
    413: (
      'Payload Too Large – The request body exceeds the server limit.',
      LikeApiErrorType.payloadTooLarge,
    ),
    414: (
      'URI Too Long – The URI provided was too long for the server to process.',
      LikeApiErrorType.badRequest,
    ),
    415: (
      'Unsupported Media Type – The server does not support the request media format.',
      LikeApiErrorType.badRequest,
    ),
    416: (
      'Range Not Satisfiable – The request cannot be satisfied by the server.',
      LikeApiErrorType.badRequest,
    ),
    417: (
      'Expectation Failed – The expectation given in the Expect header could not be met.',
      LikeApiErrorType.badRequest,
    ),
    418: (
      'I\'m a teapot – The server refuses to brew coffee because it is a teapot.',
      LikeApiErrorType.badRequest,
    ),
    421: (
      'Misdirected Request – The server cannot produce a response.',
      LikeApiErrorType.badRequest,
    ),
    422: (
      'Validation Error – Please check your input.',
      LikeApiErrorType.badRequest,
    ),
    423: (
      'Locked – The resource that is being accessed is locked.',
      LikeApiErrorType.forbidden,
    ),
    424: (
      'Failed Dependency – The request failed due to failure of a previous request.',
      LikeApiErrorType.badRequest,
    ),
    425: (
      'Too Early – The server is unwilling to risk processing a request that might be replayed.',
      LikeApiErrorType.badRequest,
    ),
    426: (
      'Upgrade Required – The client should switch to a different protocol.',
      LikeApiErrorType.badRequest,
    ),
    428: (
      'Precondition Required – The origin server requires the request to be conditional.',
      LikeApiErrorType.badRequest,
    ),
    429: (
      'Too Many Requests – You’re sending requests too quickly.',
      LikeApiErrorType.rateLimit,
    ),
    431: (
      'Request Header Fields Too Large – The server is unwilling to process the request because header fields are too large.',
      LikeApiErrorType.badRequest,
    ),
    451: (
      'Unavailable For Legal Reasons – Access to the resource is blocked due to legal demands.',
      LikeApiErrorType.forbidden,
    ),
    500: (
      'Internal Server Error – Something went wrong on the server.',
      LikeApiErrorType.server,
    ),
    501: (
      'Not Implemented – The server does not support the functionality required.',
      LikeApiErrorType.server,
    ),
    502: (
      'Bad Gateway – The server received an invalid response.',
      LikeApiErrorType.serverUnavailable,
    ),
    503: (
      'Service Unavailable – The server is temporarily offline.',
      LikeApiErrorType.serverUnavailable,
    ),
    504: (
      'Gateway Timeout – The server is taking too long to respond.',
      LikeApiErrorType.timeout,
    ),
    505: (
      'HTTP Version Not Supported – The server does not support the HTTP version used.',
      LikeApiErrorType.server,
    ),
    507: (
      'Insufficient Storage – The server is unable to store the representation.',
      LikeApiErrorType.server,
    ),
    508: (
      'Loop Detected – The server detected an infinite loop while processing the request.',
      LikeApiErrorType.server,
    ),
    511: (
      'Network Authentication Required – The client needs to authenticate to gain network access.',
      LikeApiErrorType.unauthorized,
    ),
  };

  static Future<LikeError> parseResponse(Response res) async {
    final unpacker = LikeConstants.unpacker;
    final unpacked = unpacker.unpack(res.data);

    final entry = _httpStatusMap[res.statusCode];
    final defaultMsg =
        entry?.$1 ?? 'Unexpected HTTP error (${res.statusCode}).';
    final type = entry?.$2 ?? LikeApiErrorType.unknown;

    return _applyErrorPolicy(
      LikeError(
        message: unpacked.message.isNotEmpty ? unpacked.message : defaultMsg,
        type: type,
        code: res.statusCode,
        rawResponse: res.data,
      ),
    );
  }

  static const Set<LikeApiErrorType> _technicalErrorTypes = <LikeApiErrorType>{
    LikeApiErrorType.notFound,
    LikeApiErrorType.methodNotAllowed,
    LikeApiErrorType.server,
    LikeApiErrorType.serverUnavailable,
    LikeApiErrorType.parsing,
    LikeApiErrorType.badRequest,
    LikeApiErrorType.conflict,
    LikeApiErrorType.gone,
    LikeApiErrorType.unknown,
  };

  /// Masks technical errors to [LikeApiErrorType.unknown] when
  /// [LikeConstants.hideTechnicalErrors] is `true`, and applies any
  /// user-supplied [LikeConstants.customErrorMessages].
  static LikeError _applyErrorPolicy(
    LikeError error, {
    bool isBadCertificate = false,
  }) {
    final hideTechnical = LikeConstants.hideTechnicalErrors;
    final customMessages = LikeConstants.customErrorMessages;

    var mappedType = error.type;
    var mappedMessage = error.message;
    var rawResponse = error.rawResponse;
    var transportReason = error.transportReason;

    if (hideTechnical &&
        (isBadCertificate || _technicalErrorTypes.contains(error.type))) {
      mappedType = LikeApiErrorType.unknown;
      mappedMessage =
          customMessages[LikeApiErrorType.unknown] ??
          LikeConstants.technicalErrorMessage;
      rawResponse = null;
      transportReason = null;
    } else {
      mappedMessage = customMessages[mappedType] ?? mappedMessage;
    }

    return LikeError(
      message: mappedMessage,
      code: error.code,
      type: mappedType,
      rawResponse: rawResponse,
      transportReason: transportReason,
    );
  }
}
