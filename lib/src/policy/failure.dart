import 'dart:async';

/// What a transport failure means for the write that hit it.
enum FailureKind {
  /// The request never reached the server. The write is fine; stop the run
  /// and wait for connectivity. Does not count as an attempt.
  offline,

  /// The server could not answer right now (timeout, 429, 5xx). Retry with
  /// backoff; counts as an attempt.
  transient,

  /// The session is invalid. Stop the run until the user signs in again. Does
  /// not count as an attempt.
  unauthorized,

  /// The server will not take this write as it is. It needs attention.
  permanent,
}

/// The exception transports throw (or wrap their own errors in).
class SyncRemoteException implements Exception {
  const SyncRemoteException({
    this.statusCode,
    this.code,
    this.retryAfter,
    this.offline = false,
  });

  /// No connection: DNS failure, refused, no route.
  const SyncRemoteException.offline() : this(offline: true);

  /// An HTTP error answer.
  const SyncRemoteException.http(
    int this.statusCode, {
    this.code,
    this.retryAfter,
  }) : offline = false;

  final int? statusCode;

  /// The server's stable error code, if it sent one.
  final String? code;

  /// From a `Retry-After` header.
  final Duration? retryAfter;
  final bool offline;

  @override
  String toString() =>
      'SyncRemoteException(status: $statusCode, code: $code, '
      'offline: $offline)';
}

/// Maps whatever the transport threw to a [FailureKind], a stable code and an
/// optional server-requested delay.
abstract interface class FailureClassifier {
  FailureKind classify(Object error);

  /// A short code safe to store and log. Never a message or response body,
  /// which may carry personal data.
  String codeOf(Object error);

  Duration? retryAfterOf(Object error);
}

/// HTTP-flavoured defaults.
///
/// * no connection: [FailureKind.offline];
/// * 401: [FailureKind.unauthorized];
/// * timeouts, 408, 425, 429 and 5xx: [FailureKind.transient];
/// * other 4xx and malformed data: [FailureKind.permanent];
/// * anything unknown: transient, because retrying is bounded by the retry
///   limit and giving up on a write loses user data.
class DefaultFailureClassifier implements FailureClassifier {
  const DefaultFailureClassifier();

  static final _stableCode = RegExp(r'^[A-Z][A-Z0-9_]{0,79}$');

  @override
  FailureKind classify(Object error) {
    if (error is SyncRemoteException) {
      if (error.offline) return FailureKind.offline;
      final status = error.statusCode;
      if (status == null) return FailureKind.transient;
      if (status == 401) return FailureKind.unauthorized;
      if (status == 408 || status == 425 || status == 429 || status >= 500) {
        return FailureKind.transient;
      }
      return FailureKind.permanent;
    }
    if (error is TimeoutException) return FailureKind.transient;
    if (error is FormatException ||
        error is TypeError ||
        error is ArgumentError) {
      return FailureKind.permanent;
    }
    return FailureKind.transient;
  }

  @override
  String codeOf(Object error) {
    if (error is SyncRemoteException) {
      final code = error.code;
      if (code != null && _stableCode.hasMatch(code)) return code;
      if (error.offline) return 'NETWORK_UNAVAILABLE';
      final status = error.statusCode;
      return status == null ? 'SYNC_FAILED' : 'HTTP_$status';
    }
    if (error is TimeoutException) return 'TIMEOUT';
    if (classify(error) == FailureKind.permanent) return 'INVALID_MUTATION';
    return 'SYNC_FAILED';
  }

  @override
  Duration? retryAfterOf(Object error) =>
      error is SyncRemoteException ? error.retryAfter : null;
}
