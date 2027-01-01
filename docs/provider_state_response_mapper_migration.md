# Migrate Provider from LikeChangeNotifier to StateResponseMapper

This guide replaces the `LikeChangeNotifier` mixin in a Provider
(`ChangeNotifier`) state owner with `StateResponseMapper`. It keeps
`LikeStateResponse<T>` as the UI-facing state while making the provider own
storage, notifications, request ordering, and disposal.

`StateResponseMapper` is a lifecycle mapper, not a provider or a state
container. It emits immutable snapshots through a callback. Provider stores
those snapshots and calls `notifyListeners()`.

## What changes

| Concern | `LikeChangeNotifier` | `StateResponseMapper` |
| --- | --- | --- |
| State storage | Optional keyed maps or fields | Your provider's fields or maps |
| Loading and result transitions | `load` / `run` | `StateResponseMapper.run` |
| Provider notification | Mixin notifies automatically | Callback assigns state and notifies |
| Old request handling | Rotates and cancels `CancelToken` values | `isCurrent` suppresses obsolete state updates |
| Request policy | Accepts `LikeARS` | `refresh` controls refresh-state behavior |
| Pagination | Mixin has keyed and field pagination methods | Use `PaginatedResponseMapper` separately |

The mapper does not automatically cancel transport, rotate tokens, or implement
all `LikeARS` options. If a request must be cancelled, manage its
`CancelToken` in the provider or the service. For `skip` behavior, check the
current successful state before starting the request. Use `isCurrent` to keep
late responses from replacing newer state.

## Before: mixin-managed keyed state

A typical keyed request might look like this:

```dart
class ProfileProvider extends ChangeNotifier with LikeChangeNotifier {
  ProfileProvider(this._http);

  final LikeHttpClient _http;

  LikeStateResponse<User> userState(String id) =>
      stateOf<User>('user:$id');

  Future<void> loadUser(String id) => load<User>(
        key: 'user:$id',
        action: (ct, ars) => _http.get(
          '/users/$id',
          cancelToken: ct,
          ars: ars,
        ).mapSync(User.fromJson),
      );
}
```

The mixin stores the keyed response, emits lifecycle states, and notifies
listeners. The provider does not visibly own those steps.

## After: provider-owned keyed state

Use a typed map when the provider still needs independent state per key:

```dart
class ProfileProvider extends ChangeNotifier {
  ProfileProvider(this._repository);

  final ProfileRepository _repository;
  final Map<String, LikeStateResponse<User>> _users = {};
  final Map<String, int> _userGenerations = {};

  LikeStateResponse<User> userState(String id) =>
      _users[id] ?? LikeStateResponse<User>.idle();

  Future<void> loadUser(String id, {bool refresh = false}) async {
    final previous = userState(id);
    if (!refresh && previous.isSuccess && previous.data != null) return;

    final generation = (_userGenerations[id] ?? 0) + 1;
    _userGenerations[id] = generation;

    await StateResponseMapper.run<User>(
      previousState: previous,
      refresh: refresh,
      request: () => _repository.getUser(id),
      isCurrent: () => _userGenerations[id] == generation,
      onStateChanged: (next) {
        _users[id] = next;
        notifyListeners();
      },
    );
  }

  void resetUser(String id) {
    _userGenerations[id] = (_userGenerations[id] ?? 0) + 1;
    _users.remove(id);
    notifyListeners();
  }
}
```

The repository method in this example returns
`Future<LikeApiResult<User>>`. Keep the repository and service contracts the
same during the migration when possible. If a request is already in flight when
a newer one starts, the generation check prevents the old one from updating
Provider state. It does not stop the old network request; pass and cancel a
Dio `CancelToken` in your own provider/repository request flow if transport
cancellation is required.

A refresh with existing data emits a refreshing snapshot containing that data.
A normal load emits loading. The mapper then emits the mapped result, and can
emit a later successful SWR revalidation. Your callback must assign and notify
for every transition.

## Field-based state

For a single response, keep a field rather than introducing a map:

```dart
class AccountProvider extends ChangeNotifier {
  AccountProvider(this._repository);

  final AccountRepository _repository;
  LikeStateResponse<Account> account = LikeStateResponse<Account>.idle();
  int _generation = 0;

  Future<void> loadAccount({bool refresh = false}) async {
    final generation = ++_generation;

    await StateResponseMapper.run<Account>(
      previousState: account,
      refresh: refresh,
      request: _repository.getAccount,
      isCurrent: () => generation == _generation,
      onStateChanged: (next) {
        account = next;
        notifyListeners();
      },
    );
  }

  void reset() {
    _generation++; // Ignore a completion from the previous request.
    account = LikeStateResponse<Account>.idle();
    notifyListeners();
  }
}
```

## Migration steps

1. Remove `with LikeChangeNotifier` from the Provider class.
2. Replace `stateOf<T>(key)` reads with a typed field or a typed map and an
   idle fallback.
3. Replace `load<T>` or `run<T>` with `StateResponseMapper.run<T>`.
4. Move state assignment and `notifyListeners()` into `onStateChanged`.
5. Add a generation per independent request key and pass `isCurrent` so an old
   request cannot overwrite newer state.
6. Replace `reset(key)` with a provider method that invalidates that key's
   generation and resets or removes its state.
7. Decide explicitly whether transport cancellation is needed. The mapper does
   not cancel requests.
8. Migrate page and cursor state separately with
   `PaginatedResponseMapper.run` or `runCursor`; do not replace pagination
   with `StateResponseMapper.run`.

## UI usage

Provider consumers can continue reading the same `LikeStateResponse<T>`
snapshots. For example:

```dart
Selector<ProfileProvider, LikeStateResponse<User>>(
  selector: (_, provider) => provider.userState(userId),
  builder: (context, state, _) => LikeBuilder<User>(
    observe: () => state,
    onLoading: () => const CircularProgressIndicator(),
    onSuccess: (user, isRefreshing, isFromSWR) => Text(user.name),
    onError: (error) => Text(error.message),
  ),
)
```

The UI can keep `LikeBuilder` and `LikeStateResponse` pattern handling. The
migration changes who stores and publishes the response, not the response
model.

## API shape

```dart
StateResponseMapper.run<T>({
  required Future<LikeApiResult<T>> Function() request,
  required void Function(LikeStateResponse<T> next) onStateChanged,
  LikeStateResponse<T>? previousState,
  bool refresh = false,
  bool Function()? isCurrent,
});
```

See [StateResponseMapper](state_response_mapper.md) for lifecycle details and
other state-library adapters. See
[PaginatedResponseMapper](paginated_response_mapper.md) for page and cursor
requests.
