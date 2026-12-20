import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync/offline_sync.dart';

void main() {
  group('Backoff', () {
    test('doubles from the initial delay up to the cap', () {
      final backoff = Backoff(
        initial: const Duration(seconds: 2),
        max: const Duration(seconds: 30),
        jitterRatio: 0,
      );
      expect(
        [for (var i = 1; i <= 7; i++) backoff.delayFor(i).inSeconds],
        [2, 4, 8, 16, 30, 30, 30],
      );
    });

    test('jitter only ever adds, within the ratio', () {
      final backoff = Backoff(
        initial: const Duration(seconds: 10),
        jitterRatio: 0.25,
        random: Random(7),
      );
      for (var i = 0; i < 200; i++) {
        final d = backoff.delayFor(1);
        expect(d, greaterThanOrEqualTo(const Duration(seconds: 10)));
        expect(d, lessThanOrEqualTo(const Duration(milliseconds: 12500)));
      }
    });

    test('is deterministic for a seeded random', () {
      final a = Backoff(random: Random(3));
      final b = Backoff(random: Random(3));
      expect(
        [for (var i = 1; i < 6; i++) a.delayFor(i)],
        [for (var i = 1; i < 6; i++) b.delayFor(i)],
      );
    });

    test('survives absurd attempt counts', () {
      final backoff = Backoff(jitterRatio: 0);
      expect(backoff.delayFor(10000), backoff.max);
      expect(backoff.delayFor(0), backoff.initial);
    });
  });
}
