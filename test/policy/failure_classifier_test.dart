import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync/offline_sync.dart';

void main() {
  const classifier = DefaultFailureClassifier();

  FailureKind kind(Object e) => classifier.classify(e);

  test('no connection is offline', () {
    expect(kind(const SyncRemoteException.offline()), FailureKind.offline);
  });

  test('401 is unauthorized', () {
    expect(kind(const SyncRemoteException.http(401)), FailureKind.unauthorized);
  });

  test('timeouts, 408, 425, 429 and 5xx are transient', () {
    expect(kind(TimeoutException('slow')), FailureKind.transient);
    for (final status in [408, 425, 429, 500, 502, 503, 504]) {
      expect(kind(SyncRemoteException.http(status)), FailureKind.transient);
    }
  });

  test('other 4xx and malformed data are permanent', () {
    for (final status in [400, 403, 404, 422]) {
      expect(kind(SyncRemoteException.http(status)), FailureKind.permanent);
    }
    expect(kind(const FormatException('bad')), FailureKind.permanent);
  });

  test('an unknown error is retried, not dropped', () {
    expect(kind(StateError('boom')), FailureKind.transient);
  });

  group('codes are stable and carry no message text', () {
    test('uses a well-formed server code', () {
      expect(
        classifier.codeOf(
          const SyncRemoteException.http(422, code: 'VALIDATION_FAILED'),
        ),
        'VALIDATION_FAILED',
      );
    });

    test('ignores a free-form code and falls back to the status', () {
      expect(
        classifier.codeOf(
          const SyncRemoteException.http(500, code: 'jane@example.com failed'),
        ),
        'HTTP_500',
      );
    });

    test('names offline and timeouts', () {
      expect(
        classifier.codeOf(const SyncRemoteException.offline()),
        'NETWORK_UNAVAILABLE',
      );
      expect(classifier.codeOf(TimeoutException('x')), 'TIMEOUT');
    });
  });

  test('retry-after is passed through', () {
    expect(
      classifier.retryAfterOf(
        const SyncRemoteException.http(429, retryAfter: Duration(seconds: 9)),
      ),
      const Duration(seconds: 9),
    );
  });
}
