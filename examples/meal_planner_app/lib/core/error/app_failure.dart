import 'package:equatable/equatable.dart';
import 'package:like/like.dart';

/// User-friendly failure representation for network, storage, and parsing errors.
class AppFailure extends Equatable {
  final String message;
  final bool isNetworkIssue;
  final bool isCancelled;

  const AppFailure({
    required this.message,
    this.isNetworkIssue = false,
    this.isCancelled = false,
  });

  factory AppFailure.fromLikeError(LikeError? error) {
    if (error == null) {
      return const AppFailure(message: 'Something went wrong. Please try again.');
    }
    final raw = error.message;
    final lower = raw.toLowerCase();
    final isCancelled = lower.contains('cancel');
    final isNetwork = lower.contains('socket') ||
        lower.contains('connection') ||
        lower.contains('timeout') ||
        lower.contains('network');
    return AppFailure(
      message: isCancelled
          ? 'Request was cancelled.'
          : (raw.isNotEmpty ? raw : 'Unable to complete request.'),
      isNetworkIssue: isNetwork,
      isCancelled: isCancelled,
    );
  }

  @override
  List<Object?> get props => [message, isNetworkIssue, isCancelled];
}
