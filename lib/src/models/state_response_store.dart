import 'dart:collection';

import 'package:like/src/models/like_state_response.dart';

/// Framework-neutral keyed storage for [LikeStateResponse] snapshots.
///
/// Create a store where the state should live (for example, in a repository,
/// controller, notifier, or provider). Pass [onChanged] to connect writes to
/// your state-management system's rebuild or notification mechanism.
class StateResponseStore {
  StateResponseStore({this.onChanged});

  /// Called after [putState] or [reset] changes the stored state.
  final void Function()? onChanged;

  final Map<Object, LikeStateResponse<dynamic>> _responses = {};

  late final Map<Object, LikeStateResponse<dynamic>> _responsesView =
      UnmodifiableMapView(_responses);

  /// Read-only view of the current keyed responses.
  Map<Object, LikeStateResponse<dynamic>> get keyedResponses => _responsesView;

  /// Gets the response for [key], creating an idle response if absent.
  LikeStateResponse<T> stateOf<T>(
    Object key, {
    LikeStateResponse<T>? initialValue,
  }) {
    final existing = _responses[key];
    if (existing is LikeStateResponse<T>) return existing;

    final created = existing != null && existing.isIdle
        ? LikeStateResponse<T>.idle(message: existing.message)
        : (initialValue ?? LikeStateResponse<T>.idle());
    _responses[key] = created;
    return created;
  }

  /// Stores [response] under [key] and calls [onChanged].
  void putState<T>(Object key, LikeStateResponse<T> response) {
    _responses[key] = response;
    onChanged?.call();
  }

  /// Resets one [key], or all keys when [key] is omitted, to idle.
  void reset([Object? key, String? message]) {
    if (key != null) {
      if (_responses.containsKey(key)) {
        _responses[key] = LikeStateResponse<dynamic>.idle(message: message);
      }
    } else {
      _responses.updateAll(
        (_, _) => LikeStateResponse<dynamic>.idle(message: message),
      );
    }
    onChanged?.call();
  }
}
