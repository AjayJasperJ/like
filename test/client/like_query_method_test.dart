import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart';
import 'package:like/src/services/like_connectivity_manager.dart';

import '../support/hive_test_harness.dart';

class _RealHttpOverrides extends HttpOverrides {}

class _QueryService extends LikeBaseApiService {
  _QueryService(LikeHttpClient client) : super(client: client);
}

void main() {
  final harness = HiveTestHarness();

  tearDown(() async {
    await harness.tearDown();
  });

  group('HTTP QUERY method (RFC 10008) full GET parity', () {
    test(
      '1. Sends QUERY with body, isolates cache keys by body, and supports sessionStale, singleFetch, SWR, ETag 304, and BaseApiService',
      () async {
        var hits = 0;
        final requests = <Map<String, dynamic>>[];

        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));
        unawaited(
          server.forEach((HttpRequest request) async {
            hits++;
            final bodyText = await utf8.decoder.bind(request).join();
            final parsedBody = bodyText.isEmpty
                ? null
                : jsonDecode(bodyText) as Map<String, dynamic>;
            final ifNoneMatch = request.headers.value('if-none-match');
            requests.add(<String, dynamic>{
              'method': request.method,
              'path': request.uri.path,
              'body': parsedBody,
              'ifNoneMatch': ifNoneMatch,
            });

            if (ifNoneMatch == '"etag-q1"') {
              request.response.statusCode = HttpStatus.notModified;
              await request.response.close();
              return;
            }

            request.response.statusCode = HttpStatus.ok;
            request.response.headers.contentType = ContentType.json;
            request.response.headers.set('etag', '"etag-q1"');
            request.response.write(
              jsonEncode(<String, dynamic>{
                'method': request.method,
                'filter': parsedBody,
                'hit': hits,
              }),
            );
            await request.response.close();
          }),
        );

        final baseUrl = 'http://127.0.0.1:${server.port}';
        await harness.setUp(
          config: LikeConfig(
            projectName: 'query_method_test',
            baseUrl: baseUrl,
            enableLogging: false,
            silentConsole: true,
            staleWhileRevalidateEnabled: true,
          ),
        );

        final prevOverrides = HttpOverrides.current;
        HttpOverrides.global = _RealHttpOverrides();
        addTearDown(() => HttpOverrides.global = prevOverrides);

        LikeConnectivityManager().debugConfigure(
          interfaceCheck: () async => <ConnectivityResult>[
            ConnectivityResult.wifi,
          ],
          internetCheck: (_, _) async => true,
          serverCheck: (_, _, _) async => true,
        );

        final client = LikeClient(baseUrl: baseUrl);
        addTearDown(client.dispose);
        final service = _QueryService(client);

        // 1. Initial QUERY with body {'b': 2, 'a': 1}
        final r1 = await service.query(
          '/search',
          body: <String, dynamic>{'b': 2, 'a': 1},
          ars: const LikeARS(sessionStale: true),
        );
        expect(r1.isSuccess, isTrue);
        expect(r1.isFromCache, isFalse);
        expect(r1.data?.data['method'], 'QUERY');
        expect(hits, 1);

        // 2. Canonicalized body {'a': 1, 'b': 2} hits L1 sessionStale cache (0 new hits)
        final r2 = await client.query(
          '/search',
          body: <String, dynamic>{'a': 1, 'b': 2},
          ars: const LikeARS(sessionStale: true),
        );
        expect(r2.isSuccess, isTrue);
        expect(r2.isFromCache, isTrue);
        expect(hits, 1);

        // 3. Different body {'a': 99} does NOT collide -> hits server
        final r3 = await client.query(
          '/search',
          body: <String, dynamic>{'a': 99},
          ars: const LikeARS(singleFetch: true),
        );
        expect(r3.isSuccess, isTrue);
        expect(r3.isFromCache, isFalse);
        expect(r3.data?.data['filter'], <String, dynamic>{'a': 99});
        expect(hits, 2);

        // 4. Repeat {'a': 99} with singleFetch hits cache
        final r4 = await client.query(
          '/search',
          body: <String, dynamic>{'a': 99},
          ars: const LikeARS(singleFetch: true),
        );
        expect(r4.isSuccess, isTrue);
        expect(r4.isFromCache, isTrue);
        expect(hits, 2);

        // 5. ETag 304 resolution for QUERY (resetSessionStale forces network check with If-None-Match)
        final r5 = await client.query(
          '/search',
          body: <String, dynamic>{'a': 1, 'b': 2},
          ars: const LikeARS(resetSessionStale: true),
        );
        expect(r5.isSuccess, isTrue);
        expect(r5.isFrom304, isTrue);
        expect(r5.isFromCache, isTrue);
        expect(requests.last['ifNoneMatch'], '"etag-q1"');
        expect(hits, 3);

        // 6. SWR returns cached immediately and triggers background refresh
        final r6 = await client.query(
          '/search',
          body: <String, dynamic>{'a': 1, 'b': 2},
          ars: const LikeARS(staleWhileRevalidate: true),
        );
        expect(r6.isSuccess, isTrue);
        expect(r6.isFromStaleWhileRevalidate, isTrue);
        await Future<void>.delayed(const Duration(milliseconds: 100));
        expect(hits, 4);
      },
    );

    test(
      '2. Safe retry works on QUERY transport failures and deduplication cancels earlier in-flight QUERY',
      () async {
        var attempt = 0;
        var slowStarted = Completer<void>();

        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));
        unawaited(
          server.forEach((HttpRequest request) async {
            attempt++;
            if (request.uri.path == '/retry-query' && attempt == 1) {
              // Drop socket abruptly on first attempt to trigger safe retry.
              final socket = await request.response.detachSocket(
                writeHeaders: false,
              );
              socket.destroy();
              return;
            }
            if (request.uri.path == '/slow-query') {
              if (!slowStarted.isCompleted) slowStarted.complete();
              await Future<void>.delayed(const Duration(milliseconds: 250));
            }
            request.response.statusCode = HttpStatus.ok;
            request.response.headers.contentType = ContentType.json;
            request.response.write(jsonEncode(<String, dynamic>{'ok': true}));
            await request.response.close();
          }),
        );

        final baseUrl = 'http://127.0.0.1:${server.port}';
        await harness.setUp(
          config: LikeConfig(
            projectName: 'query_retry_dedup',
            baseUrl: baseUrl,
            enableLogging: false,
            silentConsole: true,
            maxAutoRetries: 1,
            retryDelays: const <int>[0],
          ),
        );

        final prevOverrides = HttpOverrides.current;
        HttpOverrides.global = _RealHttpOverrides();
        addTearDown(() => HttpOverrides.global = prevOverrides);

        LikeConnectivityManager().debugConfigure(
          interfaceCheck: () async => <ConnectivityResult>[
            ConnectivityResult.wifi,
          ],
          internetCheck: (_, _) async => true,
          serverCheck: (_, _, _) async => true,
        );

        final client = LikeClient(baseUrl: baseUrl);
        addTearDown(client.dispose);

        // 1. Safe retry on QUERY
        final retryRes = await client.query(
          '/retry-query',
          body: <String, dynamic>{'q': 'retry'},
          ars: const LikeARS(disableCache: true),
        );
        expect(retryRes.isSuccess, isTrue);
        expect(attempt, 2);

        // 2. Deduplication cancels earlier in-flight QUERY with same body
        final f1 = client.query(
          '/slow-query',
          body: <String, dynamic>{'q': 'same'},
          ars: const LikeARS(deduplicate: true, disableCache: true),
        );
        await slowStarted.future;
        final f2 = client.query(
          '/slow-query',
          body: <String, dynamic>{'q': 'same'},
          ars: const LikeARS(deduplicate: true, disableCache: true),
        );

        final results = await Future.wait([f1, f2]);
        expect(results[0].isSuccess, isFalse);
        expect(results[0].error?.type, LikeApiErrorType.cancelled);
        expect(results[1].isSuccess, isTrue);
      },
    );
  });
}
