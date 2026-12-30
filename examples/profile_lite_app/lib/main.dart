import 'package:flutter/material.dart';
import 'package:like_lite/like_lite.dart' as http;

void main() => runApp(const ProfileApp());

class ProfileApp extends StatefulWidget {
  const ProfileApp({super.key});
  @override
  State<ProfileApp> createState() => _ProfileAppState();
}

class _ProfileAppState extends State<ProfileApp> {
  late final http.LikeHttpLiteClient client = http.LikeHttpLiteClient(
    baseUrl: 'https://httpbin.org',
  );
  String status = 'Ready';
  Future<void> fetch() async {
    final result = await client.request('GET', '/get');
    if (mounted) {
      setState(() => status = result.isSuccess ? 'Success' : 'Request error');
    }
  }

  @override
  void dispose() {
    client.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      appBar: AppBar(title: const Text('LIKE like_lite')),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(status),
            ElevatedButton(onPressed: fetch, child: const Text('Request')),
          ],
        ),
      ),
    ),
  );
}
