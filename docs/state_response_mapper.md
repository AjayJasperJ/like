# StateResponseMapper

`StateResponseMapper` maps a request into `LikeStateResponse` lifecycle updates without requiring a specific state management package. Your callback decides how each update is stored and when the UI rebuilds.

The request must return `Future<LikeApiResult<T>>`.

```dart
import 'package:like/like.dart';

Future<LikeApiResult<User>> getUser() => api.getUser();
```

## Basic use

```dart
LikeStateResponse<User> userState = LikeStateResponse<User>.idle();

Future<void> loadUser() async {
  userState = await StateResponseMapper.run<User>(
    previousState: userState,
    request: getUser,
    onStateChanged: (next) {
      userState = next;
      // Tell your state management to rebuild here.
    },
  );
}
```

The callback receives `loading`, then the request result. When `refresh` is true and previous data exists, it receives `refreshing` with that data first. Successful stale-while-revalidate responses can emit a later fresh success. If the request throws, it emits an exception response.

## Provider / ChangeNotifier

```dart
Future<void> loadUser() async {
  userState = await StateResponseMapper.run<User>(
    previousState: userState,
    request: getUser,
    onStateChanged: (next) {
      userState = next;
      notifyListeners();
    },
  );
}
```

## Riverpod Notifier

```dart
Future<void> loadUser() async {
  state = await StateResponseMapper.run<User>(
    previousState: state,
    request: getUser,
    onStateChanged: (next) => state = next,
  );
}
```

## Bloc / Cubit

```dart
Future<void> loadUser() async {
  await StateResponseMapper.run<User>(
    previousState: state,
    request: getUser,
    onStateChanged: emit,
  );
}
```

## GetX

```dart
Future<void> loadUser() async {
  userState.value = await StateResponseMapper.run<User>(
    previousState: userState.value,
    request: getUser,
    onStateChanged: (next) => userState.value = next,
  );
}
```

## ValueNotifier

```dart
final userState = ValueNotifier<LikeStateResponse<User>>(
  LikeStateResponse<User>.idle(),
);

Future<void> loadUser() async {
  userState.value = await StateResponseMapper.run<User>(
    previousState: userState.value,
    request: getUser,
    onStateChanged: (next) => userState.value = next,
  );
}
```

## StatefulWidget / setState

```dart
LikeStateResponse<User> userState = LikeStateResponse<User>.idle();

Future<void> loadUser() async {
  await StateResponseMapper.run<User>(
    previousState: userState,
    request: getUser,
    onStateChanged: (next) {
      if (!mounted) return;
      setState(() => userState = next);
    },
  );
}
```

## Ignore updates from an obsolete request

Pass `isCurrent` when your app tracks request generations. The mapper still returns the request result, but skips callback updates after `isCurrent` becomes false.

```dart
final generation = ++_userRequestGeneration;

await StateResponseMapper.run<User>(
  previousState: userState,
  request: getUser,
  isCurrent: () => generation == _userRequestGeneration,
  onStateChanged: (next) {
    userState = next;
    notifyListeners();
  },
);
```

`StateResponseMapper` does not own your state, call `notifyListeners`, or depend on Provider, Riverpod, Bloc, or GetX. The callback is the adapter to your chosen state management.
