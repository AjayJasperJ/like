# Using `LikeClient` Directly (Without `LikeQuery` or `LikeScreenMixin`)

If you already use **BLoC / Cubit**, **Riverpod**, or **Provider** with your own state layer, you can use `LikeService.init` + `LikeClient` for networking, L1/L2/SWR caching, and durable offline mutations without using `LikeQuery`, `LikeScreenMixin`, or `LikeBuilder`.

```dart
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:like/like.dart';

class OrdersCubit extends Cubit<List<Order>> {
  final LikeHttpClient _client;
  OrdersCubit(this._client) : super(const []);

  Future<void> loadOrders() async {
    final result = await _client.query<List<Order>>(
      '/orders',
      ars: const LikeARS(staleWhileRevalidate: true),
      unpack: (json) => (json as List).map(Order.fromJson).toList(),
    );
    if (result.isSuccess && result.data != null) {
      emit(result.data!);
    }
  }

  Future<void> createOrder(Map<String, dynamic> payload) async {
    final result = await _client.post(
      '/orders',
      body: payload,
      ars: const LikeARS(offlineSync: true),
    );
    if (result.error?.type == LikeApiErrorType.offlineQueued) {
      // Queued in Hive; replays automatically on reconnect.
    }
  }
}
```

## Using `BaseApiService` in a Repository

If you prefer a typed service class, extend `BaseApiService`:

```dart
class OrderService extends BaseApiService {
  Future<LikeApiResult<List<Order>>> fetchOrders(CancelToken ct) =>
      get<List<Order>>(
        '/orders',
        cancelToken: ct,
        ars: const LikeARS(staleWhileRevalidate: true),
        unpack: (json) => (json as List).map(Order.fromJson).toList(),
      );
}
```
