import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:like/like_http.dart' as http;

void main() {
  // Optional: set a shared baseUrl once so every call can use short paths.
  http.setLikeHttpClient(
    http.LikeHttpLiteClient(baseUrl: 'https://dummyjson.com'),
  );
  runApp(const DirectHttpApp());
}

class DirectHttpApp extends StatelessWidget {
  const DirectHttpApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: 'LIKE Direct HTTP',
      home: DirectHttpPage(),
    );
  }
}

class DirectHttpPage extends StatefulWidget {
  const DirectHttpPage({super.key});

  @override
  State<DirectHttpPage> createState() => _DirectHttpPageState();
}

class _DirectHttpPageState extends State<DirectHttpPage> {
  String _resultText = 'Tap any button below to make an API call.';
  bool _isLoading = false;

  // 1. Simple GET request
  Future<void> _fetchProduct() async {
    await _performRequest(() => http.get('/products/1'));
  }

  // 2. Simple POST request
  Future<void> _createProduct() async {
    await _performRequest(
      () => http.post('/products/add', body: const {'title': 'LIKE Lite'}),
    );
  }

  // 3. Simple PATCH request
  Future<void> _updateProduct() async {
    await _performRequest(
      () => http.patch('/products/1', body: const {'title': 'Updated Title'}),
    );
  }

  // 4. Simple DELETE request
  Future<void> _deleteProduct() async {
    await _performRequest(() => http.delete('/products/1'));
  }

  // 5. Simple QUERY request (with query parameters)
  Future<void> _queryProducts() async {
    await _performRequest(
      () => http.query(
        '/products/search',
        query: const {'q': 'phone'},
      ),
    );
  }

  // 6. Simple Multipart upload
  Future<void> _uploadMultipart() async {
    await _performRequest(
      () => http.multipart(
        '/products/add',
        fields: const {'title': 'Uploaded Item'},
        files: [
          http.MultipartBytesFile(
            field: 'file',
            bytes: Uint8List.fromList([1, 2, 3, 4]),
            filename: 'demo.bin',
          ),
        ],
      ),
    );
  }

  Future<void> _performRequest(
    Future<http.LikeApiResult<http.Response>> Function() request,
  ) async {
    setState(() => _isLoading = true);

    final result = await request();
    if (!mounted) return;

    setState(() {
      _isLoading = false;
      if (result.isSuccess) {
        _resultText =
            'Success (${result.data?.statusCode}):\n${result.data?.data}';
      } else {
        _resultText =
            'Error (${result.error?.type}):\n${result.error?.message}';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Direct HTTP Example')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton(
                  onPressed: _isLoading ? null : _fetchProduct,
                  child: const Text('GET'),
                ),
                ElevatedButton(
                  onPressed: _isLoading ? null : _createProduct,
                  child: const Text('POST'),
                ),
                ElevatedButton(
                  onPressed: _isLoading ? null : _updateProduct,
                  child: const Text('PATCH'),
                ),
                ElevatedButton(
                  onPressed: _isLoading ? null : _deleteProduct,
                  child: const Text('DELETE'),
                ),
                ElevatedButton(
                  onPressed: _isLoading ? null : _queryProducts,
                  child: const Text('QUERY'),
                ),
                ElevatedButton(
                  onPressed: _isLoading ? null : _uploadMultipart,
                  child: const Text('MULTIPART'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (_isLoading) const LinearProgressIndicator(),
            const SizedBox(height: 12),
            Expanded(
              child: SingleChildScrollView(child: Text(_resultText)),
            ),
          ],
        ),
      ),
    );
  }
}
