import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:like/like.dart';

/// Domain entity for a paginated post item.
class PostItem {
  final int id;
  final String title;

  const PostItem({required this.id, required this.title});

  factory PostItem.fromJson(Map<String, dynamic> json) => PostItem(
    id: (json['id'] as num?)?.toInt() ?? 0,
    title: (json['title'] ?? '').toString(),
  );
}

/// Repository abstraction (Dependency Inversion Principle).
abstract interface class PostRepository {
  Future<LikeApiResult<List<PostItem>>> fetchPage({
    required int page,
    required int limit,
    required CancelToken cancelToken,
    LikeARS? ars,
  });
}

/// Concrete repository backed by `BaseApiService` (`package:like`).
class LikePostRepository extends BaseApiService implements PostRepository {
  LikePostRepository({super.client});

  @override
  Future<LikeApiResult<List<PostItem>>> fetchPage({
    required int page,
    required int limit,
    required CancelToken cancelToken,
    LikeARS? ars,
  }) async {
    final res = await get(
      'https://jsonplaceholder.typicode.com/posts',
      query: {'_limit': limit, '_page': page},
      cancelToken: cancelToken,
      ars: ars ?? const LikeARS(checkAvailability: true),
    );
    return res.mapSuccess((response) {
      final list = response.data as List<dynamic>? ?? const [];
      return list
          .whereType<Map<String, dynamic>>()
          .map(PostItem.fromJson)
          .toList();
    });
  }
}

sealed class PostFeedEvent {
  const PostFeedEvent();
}

final class PostFeedStarted extends PostFeedEvent {
  final bool refresh;
  const PostFeedStarted({this.refresh = false});
}

final class PostFeedNextPageRequested extends PostFeedEvent {
  const PostFeedNextPageRequested();
}

/// Strictly `Bloc` (no `Cubit`) using `LikeBlocMixin` for CancelToken lifecycle.
class PostFeedBloc extends Bloc<PostFeedEvent, LikePaginatedResponse<PostItem>>
    with LikeBlocMixin {
  final PostRepository _repository;
  static const int _pageSize = 15;

  PostFeedBloc(this._repository)
    : super(LikePaginatedResponse<PostItem>.idle(pageSize: _pageSize)) {
    on<PostFeedStarted>(_onStarted);
    on<PostFeedNextPageRequested>(_onNextPage);
  }

  Future<void> _onStarted(
    PostFeedStarted event,
    Emitter<LikePaginatedResponse<PostItem>> emit,
  ) async {
    final token = rotateCancelToken('feed');
    emit(
      LikePaginatedResponse<PostItem>(
        response: LikeStateResponse.loading(),
        pagination: state.pagination,
      ),
    );
    final res = await _repository.fetchPage(
      page: 1,
      limit: _pageSize,
      cancelToken: token,
      ars: LikeARS(refresh: event.refresh, checkAvailability: true),
    );
    if (token.isCancelled) return;
    if (res.isSuccess && res.data != null) {
      emit(
        LikePaginatedResponse<PostItem>(
          response: LikeStateResponse.success(res.data!),
          pagination: state.pagination.updatePage(
            pageData: res.data!,
            page: 1,
            limit: _pageSize,
            append: false,
          ),
        ),
      );
    } else if (res.error != null) {
      emit(state.applyError(res.error!));
    }
  }

  Future<void> _onNextPage(
    PostFeedNextPageRequested event,
    Emitter<LikePaginatedResponse<PostItem>> emit,
  ) async {
    if (!state.hasMore || state.isLoading || state.isLoadingMore) return;
    final nextPage = state.currentPage + 1;
    final token = rotateCancelToken('feed');
    emit(
      LikePaginatedResponse<PostItem>(
        response: LikeStateResponse.loading(),
        pagination: state.pagination,
      ),
    );

    final res = await _repository.fetchPage(
      page: nextPage,
      limit: _pageSize,
      cancelToken: token,
    );
    if (token.isCancelled) return;
    if (res.isSuccess && res.data != null) {
      emit(
        LikePaginatedResponse<PostItem>(
          response: LikeStateResponse.success(res.data!),
          pagination: state.pagination.updatePage(
            pageData: res.data!,
            page: nextPage,
            limit: _pageSize,
            append: true,
          ),
        ),
      );
    } else if (res.error != null) {
      emit(state.applyError(res.error!));
    }
  }

  @override
  Future<void> close() {
    cancelAllLikeRequests('PostFeedBloc closed');
    return super.close();
  }
}

final class PostDetailRequested {
  final int id;
  const PostDetailRequested(this.id);
}

/// Additional `LikeStateResponse<PostItem>` Bloc using `LikeBlocMixin.load`.
class PostDetailBloc extends Bloc<PostDetailRequested, LikeStateResponse<PostItem>>
    with LikeBlocMixin {
  PostDetailBloc() : super(LikeStateResponse<PostItem>.idle()) {
    on<PostDetailRequested>((event, emit) async {
      await load<PostItem>(
        key: 'post_${event.id}',
        ars: const LikeARS(staleWhileRevalidate: true),
        onUpdate: emit,
        action: (ct, ars) async {
          final res = await likeClient.get(
            'https://jsonplaceholder.typicode.com/posts/${event.id}',
            cancelToken: ct,
            ars: ars,
          );
          return res.mapSuccess(
            (r) => PostItem.fromJson(r.data as Map<String, dynamic>),
          );
        },
      );
    });
  }

  @override
  Future<void> close() {
    cancelAllLikeRequests('PostDetailBloc closed');
    return super.close();
  }
}

class PaginatedFeedApp extends StatelessWidget {
  const PaginatedFeedApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (_) => PostFeedBloc(LikePostRepository())
              ..add(const PostFeedStarted()),
          ),
          BlocProvider(
            create: (_) => PostDetailBloc()..add(const PostDetailRequested(1)),
          ),
        ],
        child: const _PaginatedFeedScreen(),
      ),
    );
  }
}

class _PaginatedFeedScreen extends StatelessWidget {
  const _PaginatedFeedScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Paginated Feed (BLoC + LIKE)'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(32),
          child: BlocBuilder<PostDetailBloc, LikeStateResponse<PostItem>>(
            builder: (context, detail) => Padding(
              padding: const EdgeInsets.only(bottom: 8, left: 16, right: 16),
              child: Text(
                detail.data != null
                    ? 'Featured #${detail.data!.id}: ${detail.data!.title}'
                    : (detail.isLoading ? 'Loading featured...' : 'Featured'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
      ),
      body: BlocBuilder<PostFeedBloc, LikePaginatedResponse<PostItem>>(
        builder: (context, state) {
          if (state.isLoading && state.items.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (state.isError && state.items.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(state.error?.message ?? 'Error'),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => context.read<PostFeedBloc>().add(
                      const PostFeedStarted(refresh: true),
                    ),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () async => context.read<PostFeedBloc>().add(
              const PostFeedStarted(refresh: true),
            ),
            child: LikeInfiniteScroll(
              onLoadMore: () => context.read<PostFeedBloc>().add(
                const PostFeedNextPageRequested(),
              ),
              hasMore: state.hasMore,
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                itemCount: (state.pagination.listData?.length ?? 0) +
                    (state.isLoadingMore ? 1 : 0),
                itemBuilder: (_, i) {
                  final items = state.pagination.listData ?? const [];
                  if (i >= items.length) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final item = items[i];
                  return ListTile(
                    leading: CircleAvatar(child: Text('${item.id}')),
                    title: Text(item.title),
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}
