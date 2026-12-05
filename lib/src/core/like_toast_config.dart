part of 'like_config.dart';

/// Configuration for user toast/notification callbacks in the LIKE network engine.
///
/// Setting any custom callback handler completely overrides/bypasses the engine's default
/// ScaffoldMessenger message for that event, executing only the provided custom function.
class LikeToastConfig {
  /// Callback triggered when internet connection is established/restored.
  final void Function(String message)? connected;

  /// Callback triggered when internet connection is lost.
  final void Function(String message)? disconnected;

  /// Callback triggered when an API origin transitions to slow network quality.
  /// Repeated slow samples are suppressed until that origin recovers.
  final void Function(String message)? slowInternet;

  /// Callback triggered during background queue synchronization.
  final void Function(String message, double progress)? resync;

  /// Callback triggered when an offline action is queued.
  final void Function(String message)? actionQueued;

  /// Callback triggered when local offline cache data is served.
  final void Function(String message)? cacheUse;

  /// Callback triggered during Stale-While-Revalidate background fetch.
  final void Function(String message)? swrUse;

  const LikeToastConfig({
    this.connected,
    this.disconnected,
    this.slowInternet,
    this.resync,
    this.actionQueued,
    this.cacheUse,
    this.swrUse,
  });
}
