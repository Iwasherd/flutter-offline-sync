import 'package:meta/meta.dart';

/// Counts for a "n changes waiting" indicator.
@immutable
class QueueSummary {
  const QueueSummary({
    this.pending = 0,
    this.retrying = 0,
    this.needsAttention = 0,
  });

  /// Waiting for delivery, including those waiting out a backoff.
  final int pending;

  /// The subset of [pending] that failed at least once.
  final int retrying;

  /// Stopped, waiting for a decision.
  final int needsAttention;

  bool get isEmpty => pending == 0 && needsAttention == 0;

  @override
  bool operator ==(Object other) =>
      other is QueueSummary &&
      other.pending == pending &&
      other.retrying == retrying &&
      other.needsAttention == needsAttention;

  @override
  int get hashCode => Object.hash(pending, retrying, needsAttention);

  @override
  String toString() =>
      'QueueSummary(pending: $pending, retrying: $retrying, '
      'needsAttention: $needsAttention)';
}
