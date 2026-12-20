import 'dart:math';

/// Exponential backoff with jitter: `initial * multiplier^(attempt-1)`, capped
/// at [max], plus a random share of up to [jitterRatio] on top.
///
/// Jitter is added on top of the base delay, never subtracted, so the delay is
/// never shorter than the schedule and a fleet of clients that failed together
/// does not retry in lockstep.
class Backoff {
  Backoff({
    this.initial = const Duration(seconds: 2),
    this.max = const Duration(minutes: 5),
    this.multiplier = 2,
    this.jitterRatio = 0.25,
    Random? random,
  }) : assert(multiplier >= 1),
       assert(jitterRatio >= 0),
       _random = random ?? Random();

  final Duration initial;
  final Duration max;
  final double multiplier;
  final double jitterRatio;
  final Random _random;

  /// The schedule's delay for the 1-based [attempt], before jitter.
  Duration baseDelay(int attempt) {
    final n = attempt < 1 ? 0 : attempt - 1;
    final micros = initial.inMicroseconds * pow(multiplier, min(n, 40));
    return Duration(
      microseconds: min(micros, max.inMicroseconds.toDouble()).round(),
    );
  }

  /// The delay to wait after the 1-based [attempt] failed.
  Duration delayFor(int attempt) {
    final base = baseDelay(attempt);
    final extra = (base.inMicroseconds * jitterRatio * _random.nextDouble())
        .round();
    return base + Duration(microseconds: extra);
  }
}

/// How many times a write is tried and how long to wait in between.
class RetryPolicy {
  RetryPolicy({this.maxAttempts = 8, this.maxDeferrals = 100, Backoff? backoff})
    : backoff = backoff ?? Backoff();

  /// After this many failed deliveries a write needs attention instead of
  /// being retried forever. Failures that never reached the server (offline,
  /// signed out) do not count.
  final int maxAttempts;

  /// After this many "retry later" answers (`PushRetryLater`) a write needs
  /// attention too. They do not cost attempts, so without this cap a server
  /// that always asks to retry would keep a write polling forever. With the
  /// default backoff cap (5 minutes) 100 deferrals span about eight hours,
  /// long enough for a deploy or a migration.
  final int maxDeferrals;
  final Backoff backoff;
}
