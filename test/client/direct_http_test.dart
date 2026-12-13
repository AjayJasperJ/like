import 'dart:typed_data';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:like/like.dart' as http;
import 'package:like/testing.dart' hide LikeApiResult, LikeClient;

import '../support/hive_test_harness.dart';
import '../support/test_fixtures.dart';

void main() {
  final harness = HiveTestHarness();

  setUp(() async {
    http.resetDirectHttpClient();
    await harness.setUp(config: TestFixtures.defaultTestConfig());
    LikeConnectivityManager().debugConfigure(
      interfaceCheck: () async => <ConnectivityResult>[ConnectivityResult.wifi],
      internetCheck: (_, _) async => true,
      serverCheck: (_, _, _) async => true,
    );
  });

  tearDown(() async {
    http.resetDirectHttpClient();
    await harness.tearDown();
  });

  group('direct_http top-level shortcuts', () {
    test(
      'http.get/query/post/put/patch/delete/multipart work via setDirectHttpClient and explicit client',
      () async {
        final recorded = <(String, String)>[];
        final (client, _) = createMockScopedClient(
          handler: (options, _, _) {
            recorded.add((options.method, options.path));
            return MockHttpClientAdapter.jsonResponse(<String, dynamic>{
              'method': options.method,
              'path': options.path,
            });
          },
        );
        addTearDown(client.dispose);

        http.setDirectHttpClient(client);

        final getRes = await http.get('/items', disableCache: true);
        expect(getRes.isSuccess, isTrue);
        expect(recorded.last.$1, 'GET');

        final queryRes = await http.query(
          '/search',
          body: <String, dynamic>{'q': 'like'},
          disableCache: true,
        );
        expect(queryRes.isSuccess, isTrue);
        expect(recorded.last.$1, 'QUERY');

        final postRes = await http.post(
          '/items',
          body: <String, dynamic>{'name': 'a'},
        );
        expect(postRes.isSuccess, isTrue);
        expect(recorded.last.$1, 'POST');

        final putRes = await http.put(
          '/items/1',
          body: <String, dynamic>{'name': 'b'},
        );
        expect(putRes.isSuccess, isTrue);
        expect(recorded.last.$1, 'PUT');

        final patchRes = await http.patch(
          '/items/1',
          body: <String, dynamic>{'name': 'c'},
        );
        expect(patchRes.isSuccess, isTrue);
        expect(recorded.last.$1, 'PATCH');

        final delRes = await http.delete('/items/1');
        expect(delRes.isSuccess, isTrue);
        expect(recorded.last.$1, 'DELETE');

        final mpRes = await http.multipart(
          '/upload',
          fields: const <String, String>{'tag': 'avatar'},
          files: <MultipartBytesFile>[
            MultipartBytesFile(
              field: 'file',
              bytes: Uint8List.fromList(<int>[1, 2, 3]),
              filename: 'a.bin',
            ),
          ],
        );
        expect(mpRes.isSuccess, isTrue);
        expect(recorded.last.$1, 'POST');

        // Explicit client override works even when default client is reset
        http.resetDirectHttpClient();
        final explicitRes = await http.get(
          '/explicit',
          disableCache: true,
          client: client,
        );
        expect(explicitRes.isSuccess, isTrue);
        expect(recorded.last.$2, '/explicit');

        // Lazy default LikeClient() creation when no client is passed
        final defaultRes = await http.get(
          '/lazy-default',
          disableCache: true,
          timeout: const Duration(milliseconds: 10),
        );
        expect(defaultRes, isA<http.LikeApiResult<http.Response>>());
      },
    );
  });
}
