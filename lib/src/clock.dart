/// Source of "now". Injected everywhere time matters so tests can control it.
typedef Clock = DateTime Function();

/// The wall clock, in UTC.
DateTime systemClock() => DateTime.now().toUtc();
