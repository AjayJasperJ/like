import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:like/src/services/app_cache_manager_io.dart';

void main() {
  late HttpServer server;
  late String baseUrl;
  int requestCount = 0;

  setUpAll(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    baseUrl = 'http://${server.address.address}:${server.port}';
    server.listen((req) async {
      requestCount++;
      if (req.uri.path == '/fail') {
        req.response.statusCode = 404;
        await req.response.close();
        return;
      }
      req.response.statusCode = 200;
      req.response.add([137, 80, 78, 71, 13, 10, 26, 10]);
      await req.response.close();
    });
  });

  tearDownAll(() async {
    await AppCacheManager.clear();
    await server.close(force: true);
  });

  test('AppCacheManager caches, hits disk, removes, and clears', () async {
    await AppCacheManager.clear();
    requestCount = 0;

    final manager = AppCacheManager();
    final f1 = await manager.getSingleFile('$baseUrl/img.png');
    expect(await f1.exists(), isTrue);
    expect(requestCount, 1);

    // Second fetch hits disk cache
    final f2 = await manager.getSingleFile('$baseUrl/img.png');
    expect(f2.path, f1.path);
    expect(requestCount, 1);

    // Remove single entry
    await AppCacheManager.remove('$baseUrl/img.png');
    expect(await f1.exists(), isFalse);

    // Error status throws HttpException
    await expectLater(
      manager.getSingleFile('$baseUrl/fail'),
      throwsA(isA<HttpException>()),
    );
  });
}
