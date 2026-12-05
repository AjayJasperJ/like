import 'package:flutter/material.dart';
import 'package:like/like.dart';

/// Minimal example demonstrating [LikeService], [LikeClient],
/// [LikeChangeNotifier], and [LikeBuilder].
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LikeService.init(
    config: LikeConfig(
      projectName: 'like_example',
      baseUrl: 'https://jsonplaceholder.typicode.com',
    ),
  );
  runApp(const Like(authConfig: LikeAuthConfig(), child: LikeExampleApp()));
}

class PostProvider extends ChangeNotifier with LikeChangeNotifier {
  final LikeClient _client = LikeClient();

  LikeStateResponse<List<dynamic>> get postsState =>
      stateOf<List<dynamic>>('posts');

  Future<void> loadPosts({bool refresh = false}) async {
    await load<List<dynamic>>(
      key: 'posts',
      ars: LikeARS(refresh: refresh),
      action: (_, ars) async {
        final res = await _client.get('/posts', ars: ars);
        if (res.isSuccess) {
          return LikeApiResult.success(res.data?.data as List<dynamic>);
        }
        return LikeApiResult.error(res.error);
      },
    );
  }
}

class LikeExampleApp extends StatefulWidget {
  const LikeExampleApp({super.key});

  @override
  State<LikeExampleApp> createState() => _LikeExampleAppState();
}

class _LikeExampleAppState extends State<LikeExampleApp> {
  final PostProvider _provider = PostProvider();

  @override
  void initState() {
    super.initState();
    _provider.loadPosts();
  }

  @override
  void dispose() {
    _provider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text('LIKE Example')),
        body: ListenableBuilder(
          listenable: _provider,
          builder: (context, _) => LikeBuilder<List<dynamic>>(
            observe: () => _provider.postsState,
            onLoading: () => const Center(child: CircularProgressIndicator()),
            onError: (err) => Center(child: Text(err.message)),
            onSuccess: (posts, isRefreshing, _) => ListView.builder(
              itemCount: posts.length,
              itemBuilder: (_, i) {
                final item = posts[i] as Map<String, dynamic>;
                return ListTile(title: Text(item['title']?.toString() ?? ''));
              },
            ),
          ),
        ),
      ),
    );
  }
}
