import 'dart:async';
import 'dart:isolate';

import 'package:flutter/foundation.dart';

class _WorkerRequest {
  final int id;
  final dynamic fn;
  final dynamic arg;
  final SendPort replyPort;
  const _WorkerRequest(this.id, this.fn, this.arg, this.replyPort);
}

class _WorkerResponse {
  final int id;
  final dynamic result;
  final Object? error;
  final StackTrace? stackTrace;
  const _WorkerResponse(this.id, this.result, [this.error, this.stackTrace]);
}

/// Persistent single worker [Isolate] on IO platforms to avoid spawning
/// multiple isolates during concurrent large-payload responses.
class _LikeWorkerPool {
  static SendPort? _sendPort;
  static Future<SendPort>? _starting;
  static int _nextId = 0;

  static Future<SendPort> _ensureStarted() {
    if (_sendPort != null) return Future.value(_sendPort!);
    if (_starting != null) return _starting!;

    final completer = Completer<SendPort>();
    _starting = completer.future;

    final readyPort = ReceivePort();
    Isolate.spawn(_workerMain, readyPort.sendPort).then((_) {
      readyPort.listen((msg) {
        if (msg is SendPort) {
          _sendPort = msg;
          readyPort.close();
          if (!completer.isCompleted) completer.complete(msg);
        }
      });
    }).catchError((Object e, StackTrace st) {
      readyPort.close();
      _starting = null;
      if (!completer.isCompleted) completer.completeError(e, st);
    });

    return completer.future;
  }

  static void _workerMain(SendPort mainPort) {
    final inbox = ReceivePort();
    mainPort.send(inbox.sendPort);
    inbox.listen((message) {
      if (message is _WorkerRequest) {
        try {
          final res = message.fn(message.arg);
          if (res is Future) {
            res.then(
              (v) => message.replyPort.send(_WorkerResponse(message.id, v)),
              onError: (Object e, StackTrace st) =>
                  message.replyPort.send(_WorkerResponse(message.id, null, e, st)),
            );
          } else {
            message.replyPort.send(_WorkerResponse(message.id, res));
          }
        } catch (e, st) {
          message.replyPort.send(_WorkerResponse(message.id, null, e, st));
        }
      }
    });
  }

  static Future<R> run<Q, R>(ComputeCallback<Q, R> fn, Q arg) async {
    final port = await _ensureStarted();
    final id = _nextId++;
    final reply = ReceivePort();
    final completer = Completer<R>();
    reply.listen((msg) {
      if (msg is _WorkerResponse && msg.id == id) {
        reply.close();
        if (msg.error != null) {
          completer.completeError(msg.error!, msg.stackTrace);
        } else {
          completer.complete(msg.result as R);
        }
      }
    });
    port.send(_WorkerRequest(id, fn, arg, reply.sendPort));
    return completer.future;
  }
}

/// Runs [fn] with [arg] on the persistent worker isolate.
Future<R> runInLikeWorker<Q, R>(ComputeCallback<Q, R> fn, Q arg) {
  return _LikeWorkerPool.run(fn, arg);
}
