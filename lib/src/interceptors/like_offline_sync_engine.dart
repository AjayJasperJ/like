part of 'like_offline_sync_interceptor.dart';

extension _LikeOfflineSyncEngine on LikeOfflineSyncInterceptor {
  Future<void> _queueRequest(RequestOptions options) async {
    if (!_ensureIdempotencyKey(options)) {
      throw ArgumentError('Invalid idempotency key');
    }
    final origin = LikeConnectivityManager.canonicalOrigin(
      options.uri.toString(),
    );
    if (origin == null) throw ArgumentError('Offline action requires an absolute HTTP(S) origin');
    if (LikeSessionIdentity.hasSensitiveUrlParameter(options.uri)) {
      throw ArgumentError(
        'Offline actions with credential-like URL parameters cannot be persisted; send credentials in headers.',
      );
    }
    final encodedBody = await codec.encode(options.data);
    if (!LikeSessionIdentity.isCurrent(options)) {
      throw StateError('Session changed before queue persistence');
    }
    final stableId = _stableId(options, origin);
    var added = false;

    await _lock.synchronized(() async {
      final exists = _queueBox.values.any(
        (value) => value is Map && value['id'] == stableId,
      );
      if (exists) return;

      final now = DateTime.now();
      await _queueBox.add(<String, dynamic>{
        'version': LikeOfflineSyncInterceptor.queueSchemaVersion,
        'scope':
            options.extra[LikeSessionIdentity.scopeKey] ?? currentSession().key,
        'withAuth': options.extra['withAuth'] == true,
        'invalidates': options.extra['like.invalidates'] ?? const <String>[],
        'id': stableId,
        'origin': origin,
        'eligible': true,
        // Keep the legacy path for schema compatibility, but replay through the
        // absolute, origin-bound URL so one client can safely drain work queued
        // for multiple backends.
        'path': options.path,
        'url': options.uri.toString(),
        'method': options.method.toUpperCase(),
        'body': encodedBody,
        'status': 'pending',
        'synthetic': options.extra['like.synthetic'] == true,
        'query': const <String, dynamic>{}, // Already preserved in the full URI.
        'headers': Map<String, dynamic>.from(options.headers)
          ..removeWhere(
            (name, _) => const {
              'authorization',
              'x-api-key',
              'cookie',
            }.contains(name.toLowerCase()),
          ),
        'contentType': options.contentType,
        'createdAt': now.toIso8601String(),
        // Legacy readers used this field.
        'timestamp': now.toIso8601String(),
        'attempts': 0,
        'maxAttempts': LikeOfflineSyncInterceptor._maximumReplayAttempts,
        'nextAttemptAt': now.toIso8601String(),
        'lastFailure': null,
      });
      added = true;
    });

    if (added) {
      const msg =
          'Action saved offline. Will sync when connection is restored.';
      final customCb = LikeConstants.current.toastConfig?.actionQueued;
      try {
        if (customCb != null) {
          customCb(msg);
        } else {
          LikeUtils.showToast(
          message: 'Action saved offline',
          submessage: 'Will sync when connection is restored.',
            type: LikeToastStyle.info,
          );
        }
      } catch (_) {
        // Presentation failure must not undo an acknowledged durable write.
      }
    }
  }

  static String _stableId(RequestOptions options, String origin) {
    final source = jsonEncode(<String, Object?>{
      'origin': origin,
      'scope': options.extra[LikeSessionIdentity.scopeKey],
      'method': options.method.toUpperCase(),
      'path': options.uri.path,
      'operation': options.extra['like.operationId'] ??= const Uuid().v4(),
    });
    return sha256.convert(utf8.encode(source)).toString();
  }

  dynamic _castToMapStringDynamic(dynamic data) {
    if (data is Map) {
      return data.map<String, dynamic>(
        (key, value) =>
            MapEntry(key.toString(), _castToMapStringDynamic(value)),
      );
    }
    if (data is List) {
      return data.map(_castToMapStringDynamic).toList();
    }
    return data;
  }

  Future<void> _recordFailure(
    dynamic key,
    Map<String, dynamic> task,
    Object error,
  ) async {
    if (_queueBox.get(key) == null) return;
    final attempts = ((task['attempts'] as int?) ?? 0) + 1;
    final maximum =
        (task['maxAttempts'] as int?) ??
        LikeOfflineSyncInterceptor._maximumReplayAttempts;

    if (error is DioException && error.response != null) {
      final code = error.response!.statusCode ?? 0;
      if (code >= 400 && code < 500 && code != 408 && code != 429) {
        task['status'] = 'failed';
        task['lastFailure'] = 'HTTP $code';
        await _lock.synchronized(() async {
          if (_queueBox.containsKey(key)) {
            await _queueBox.put(key, task);
          }
        });
        return;
      }
    }

    final delay =
        LikeOfflineSyncInterceptor._replayDelays[(attempts - 1).clamp(
          0,
          LikeOfflineSyncInterceptor._replayDelays.length - 1,
        )];
    task['attempts'] = attempts.clamp(0, maximum);
    task['status'] = attempts >= maximum ? 'failed' : 'pending';
    task['lastFailure'] = error is DioException
        ? '${error.type.name}:${error.response?.statusCode ?? 0}'
        : 'Replay body unavailable';
    task['nextAttemptAt'] = DateTime.now().add(delay).toIso8601String();
    await _lock.synchronized(() async {
      if (_queueBox.containsKey(key)) {
        await _queueBox.put(key, task);
      }
    });
    await LikeLogger.log(
      level: LikeLogLevel.error,
      category: 'offline_sync',
      message: 'Sync failed: ${task['method']} ${task['path']} - $error',
    );
  }

  Future<void> _drain(String? origin, CancelToken token) async {
    final keys = queueKeys
      ..sort((a, b) {
        final left = (_queueBox.get(a) as Map)['createdAt'] as String? ?? '';
        final right = (_queueBox.get(b) as Map)['createdAt'] as String? ?? '';
        return left.compareTo(right);
      });
    final failedOrigins = <String?>{};
    Object? firstFailure;
    StackTrace? firstStackTrace;

    for (final key in keys) {
      if (token.isCancelled) break;
      final raw = _queueBox.get(key);
      if (raw is! Map) continue;
      final task = Map<String, dynamic>.from(raw);
      final taskOrigin = task['origin'] as String?;
      final eligible =
          task['eligible'] != false &&
          !(task['synthetic'] == true &&
              (kReleaseMode || !LikeConstants.mockEnabled));
      if (failedOrigins.contains(taskOrigin)) continue;
      if (!eligible ||
          task['scope'] != currentSession().key ||
          (origin != null && taskOrigin != origin)) {
        continue;
      }
      if (taskOrigin != null &&
          !LikeConnectivityManager().isOriginAvailable(taskOrigin)) {
        continue;
      }
      final attempts = (task['attempts'] as int?) ?? 0;
      final maximum =
          (task['maxAttempts'] as int?) ??
          LikeOfflineSyncInterceptor._maximumReplayAttempts;
      if (attempts >= maximum || task['status'] == 'failed') {
        failedOrigins.add(taskOrigin);
        continue;
      }
      final nextAttempt = DateTime.tryParse(
        task['nextAttemptAt'] as String? ?? '',
      );
      if (nextAttempt != null && nextAttempt.isAfter(DateTime.now())) continue;

      try {
        await syncSingle(key, cancelToken: token);
      } catch (error, stackTrace) {
        if (error is DioException && CancelToken.isCancel(error)) break;
        failedOrigins.add(taskOrigin);
        firstFailure ??= error;
        firstStackTrace ??= stackTrace;
      }
    }

    if (firstFailure != null) {
      Error.throwWithStackTrace(firstFailure, firstStackTrace!);
    }
  }
}
