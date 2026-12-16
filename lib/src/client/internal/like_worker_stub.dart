import 'package:flutter/foundation.dart';

/// Runs [fn] with [arg] using `compute` on Web/WASM platforms.
Future<R> runInLikeWorker<Q, R>(ComputeCallback<Q, R> fn, Q arg) {
  return compute(fn, arg);
}
