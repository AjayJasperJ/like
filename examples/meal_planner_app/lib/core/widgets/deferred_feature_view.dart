import 'package:flutter/material.dart';

/// Reusable widget that loads a Dart deferred library once, caches the
/// in-flight/completed future, and renders a loading, error+retry, or loaded
/// feature widget without blocking the rest of the application.
class DeferredFeatureView extends StatefulWidget {
  final String featureKey;
  final String loadingLabel;
  final Future<void> Function() loadLibrary;
  final WidgetBuilder builder;

  const DeferredFeatureView({
    super.key,
    required this.featureKey,
    required this.loadingLabel,
    required this.loadLibrary,
    required this.builder,
  });

  /// Cache of module load futures keyed by [featureKey] so repeat navigations
  /// never trigger duplicate `loadLibrary()` calls.
  static final Map<String, Future<void>> _moduleCache = {};

  static Future<void> _ensureLoaded(
    String key,
    Future<void> Function() loader,
  ) {
    return _moduleCache.putIfAbsent(key, () async {
      try {
        await loader();
      } catch (e) {
        _moduleCache.remove(key);
        rethrow;
      }
    });
  }

  @override
  State<DeferredFeatureView> createState() => _DeferredFeatureViewState();
}

class _DeferredFeatureViewState extends State<DeferredFeatureView> {
  late Future<void> _loadFuture;

  @override
  void initState() {
    super.initState();
    _loadFuture = DeferredFeatureView._ensureLoaded(
      widget.featureKey,
      widget.loadLibrary,
    );
  }

  void _retry() {
    setState(() {
      _loadFuture = DeferredFeatureView._ensureLoaded(
        widget.featureKey,
        widget.loadLibrary,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _loadFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off_outlined, size: 48),
                    const SizedBox(height: 12),
                    Text(
                      'Failed to load ${widget.loadingLabel}',
                      style: Theme.of(context).textTheme.titleMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${snapshot.error}',
                      style: Theme.of(context).textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _retry,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            );
          }
          return AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: widget.builder(context),
          );
        }

        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 12),
              Text(
                'Loading ${widget.loadingLabel}...',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        );
      },
    );
  }
}
