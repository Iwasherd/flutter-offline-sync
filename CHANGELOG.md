# Changelog

## 0.2.0

Fixes from a design review of the first release.

- **Fixed (data loss):** a write that was still waiting its turn in a run
  could be sent with stale content. An edit made while an earlier delivery was
  in flight is folded into the waiting row (it has no attempt yet), but the
  engine sent the copy it had read at the start of the run, then deleted the
  row that now held the newer edit. `OutboxStore.beginAttempt` now counts the
  attempt and returns the current row in one transaction, and the engine sends
  that row. A write cancelled in the meantime is skipped.
- **Fixed:** `SyncCoordinator` no longer lets an exception from a run escape
  `unawaited`. It reports `SyncEventKind.runFailed` to the new `observer`,
  returns `SyncOutcome.failed` from `syncNow`, and retries on a growing delay
  (`failureRetry`).
- **Fixed:** `PushRetryLater` could poll a write forever at the shortest
  interval. Answers are now counted per write (`Mutation.deferrals`), the wait
  grows with the count (a server hint can lengthen it, never shorten it) and a
  write is parked after `RetryPolicy.maxDeferrals` (default 100). They still do
  not cost attempts.
- **Fixed:** after a process was killed, the next run was skipped with no
  follow-up. A skipped run now reports `nextWakeAt` at the lease expiry, which
  the coordinator arms as its wake-up timer.
- **Added:** `SyncEngine.requestTimeout` (default 30 s) bounds every push and
  pull. A push that times out counts as an attempt (it may have arrived) and is
  retried under the same idempotency key.
- **Changed (schema 3):** `outbox.deferrals` column, with a migration step.
- **Changed:** `SyncEvent.kind` is the enum `SyncEventKind` instead of a string.
- **Changed:** the stores and tables (`OutboxStore`, `EntityStore`,
  `CursorStore`, `LeaseStore`, the Drift table classes) are no longer exported;
  `SyncDatabase`, `ChainKey` and `entityChainKey` are. `SyncEngine.outbox`,
  `entities` and `cursors` are marked `@internal`.
- **Removed:** the `PRAGMA foreign_keys` statement (the schema has no foreign
  keys) and the `dependency_overrides` block of `pubspec.yaml` (moved to
  `pubspec_overrides.yaml`).
- **Tests:** in-flight edit regression tests, a file-backed database test that
  "kills" a process mid-sync, retry-later bounds, timeouts, lease wake-up and
  coordinator failure handling; generated migration tests for every schema
  version.

## 0.1.0

First version: local-first reads, durable mutation queue with coalescing and
per-entity ordering, idempotency keys, conflict policies, pull cursors, drain
lease, triggers and a silent-push hook.
