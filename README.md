# offline_sync

An offline-first sync engine for Flutter, built on [Drift](https://drift.simonbinder.eu).

The UI only ever talks to a local SQLite database. Writes are applied to it
immediately and queued in a durable outbox; a sync engine delivers them when
the network allows and pulls server changes back. The interesting part is not
the happy path but everything around it: lost responses, retries, conflicts,
two isolates draining the same queue, and an OS that gives a background task
twenty seconds.

```dart
final notes = sync.store.collection('notes');

// Local-first read: emits the cache now, refreshes in the background.
StreamBuilder(stream: notes.watchAll(), builder: ...);

// Optimistic write: visible at once, delivered whenever possible.
await notes.create(notes.newId(), {'title': 'Buy milk', 'done': false});
await notes.update(id, {'done': true});
await notes.delete(id);
```

## What is in the box

| Concern | Where |
|---|---|
| Local-first reads, optimistic writes | `OfflineStore`, `Collection` |
| Durable mutation queue, coalescing, ordering | internal (`OutboxStore`) |
| Entity cache with a confirmed base for 3-way merge | internal (`EntityStore`) |
| Push, pull, single-flight, retries | `SyncEngine` |
| Retry policy, backoff with jitter, failure classification | `RetryPolicy`, `Backoff`, `FailureClassifier` |
| Idempotency keys, version preconditions | `PushRequest`, `SyncRemote` |
| Conflict resolution policies | `ConflictResolver` and three built-ins |
| Cross-isolate drain lease | internal (`LeaseStore`) |
| Drift schema, versioned migrations, migration tests | `SyncDatabase`, `drift_schemas/` |
| Connectivity, lifecycle, local-write, backoff-expiry triggers | `SyncCoordinator` |
| Silent-push / background-task hook | `SilentPushHandler`, `runBackgroundSync` |
| In-memory server with versions, idempotency and fault injection | `package:offline_sync/testing.dart` |

The package has no HTTP client, no auth and no messaging dependency. You
implement one interface, `SyncRemote`, over whatever transport you have.

## Architecture

```mermaid
flowchart LR
    UI[Widgets] -->|watchAll / get| Store[OfflineStore<br/>Collection]
    UI -->|create / update / delete| Store

    subgraph Local["Drift database (SQLite)"]
        Cache[(entity_cache<br/>data + base + version)]
        Outbox[(outbox<br/>payload, idempotency key,<br/>attempts, next attempt)]
        Cursors[(sync_cursors)]
        Lease[(drain_lease)]
    end

    Store -->|one transaction| Cache
    Store -->|one transaction| Outbox
    Cache -->|reactive query| UI

    subgraph Triggers
        Conn[Connectivity]
        Life[App lifecycle]
        Wake[Backoff timer]
        Push[Silent push / background task]
    end
    Conn --> Coord[SyncCoordinator]
    Life --> Coord
    Wake --> Coord
    Store -->|local write, debounced| Coord
    Coord --> Engine
    Push --> Engine

    Engine[SyncEngine<br/>single-flight, lease] -->|1. push heads of chains| Remote
    Engine -->|2. pull pages| Remote
    Engine --> Outbox
    Engine --> Cache
    Engine --> Cursors
    Engine --> Lease
    Remote[[SyncRemote<br/>your transport]] <--> Server[(Server)]
```

A sync run is **push, then pull**. Pushing first means a pull never overwrites
a change that is about to be delivered, and every write is sent against the
freshest server version the cache knows.

## Design decisions and trade-offs

**The cache is the only thing the UI reads.** A write is one Drift transaction
that updates the cache row and appends to the outbox, so the screen changes in
the same frame and a crash can never leave one without the other. Entities are
stored as JSON documents. That keeps the engine generic (a "collection" is a
string) at the price of typed columns: derive typed models from the stream, or
fork the table. I chose generality because the interesting logic is in the
queue, not in the schema.

**Delivery is at-least-once; idempotency makes it effectively once.** A timeout
after the server applied a write is indistinguishable from one before. So every
mutation carries a UUID idempotency key, fixed for its lifetime, and the server
must answer a repeated key with the first outcome. `InMemoryServer` implements
that contract and a test drops the response of an applied write to prove the
retry does not apply twice.

**A write that may have left the device is immutable.** An attempt is counted
*before* the request is sent. While `attempts == 0` and no backoff is pending,
a new edit to the same entity is coalesced into the queued write
(create+update becomes one create, create+delete cancels out, update+delete
becomes a delete) and gets a new key. Once an attempt started, later edits queue
behind it instead, because changing the payload under the same key would break
idempotency.

The freeze has to be decided at the moment of sending, not when the queue was
read. The engine reads the queue once per pass and delivers one write at a
time, so a write that waits its turn can still be edited in place by the user
while an earlier request is on the wire. `OutboxStore.beginAttempt` therefore
counts the attempt and returns the row *as it is now* in one transaction, and
the engine builds the request from that row, never from its earlier read. (A
first version sent the stale copy and then deleted the row that held the newer
edit; `test/engine/in_flight_edit_test.dart` pins the fix.) A write that was
cancelled meanwhile comes back as `null` and is skipped.

**Failures are classified, and not all of them cost an attempt.**

| Kind | Examples | Effect |
|---|---|---|
| offline | no route, DNS failure | stop the run, attempt refunded, no backoff: connectivity will restart it |
| unauthorized | 401 | stop the run, attempt refunded, wait for sign-in |
| transient | timeout (including the per-request `requestTimeout`), 408/425/429, 5xx | attempt counted, exponential backoff with jitter, honours `Retry-After` |
| permanent | other 4xx, malformed data | write parked as `needsAttention`, payload kept |

After `maxAttempts` transient failures a write is parked too, never dropped.
A server that answers `PushRetryLater` ("not ready yet", for example during a
migration) does not charge the budget either, but it is counted separately on
the write (`deferrals`): the wait grows exponentially, a server hint can make
it longer but never shorter than that schedule, and after `maxDeferrals`
(default 100, about eight hours at the 5-minute cap) the write is parked. An
unbounded refund would let one misbehaving endpoint be polled at the shortest
interval forever.
Days offline cannot exhaust a retry budget because offline failures are
refunded. Stored failure codes are stable identifiers (`HTTP_503`,
`VALIDATION_FAILED`), never response bodies, which may contain personal data.
The transport must only report "offline" when the request provably did not
leave the device.

**Ordering is per chain, not global.** Writes to one entity are delivered in
order and only the head of a chain is eligible. If it is backing off or parked,
everything behind it waits; other entities proceed. A `chainKey` callback lets
a child (a comment) share its parent's chain so it cannot overtake the
parent's create.

**Conflicts are detected by version, resolved by policy.** An update carries the
server version the cache knew (`If-Match` semantics). If the server moved on, it
answers with a conflict and its current copy. The cache keeps the last
server-confirmed state (`base`) next to the optimistic one, so a
`ConflictResolver` sees all three sides:

* `ThreeWayMergeResolver` (default): a patch field is replayed unless both
  sides changed it to different values; those are settled by a per-field
  policy (prefer local, prefer server, or escalate). Two people editing
  different fields never lose each other's work.
* `ServerWinsResolver`, `ClientWinsResolver`: whole-entity policies.
* Escalation parks the write with a snapshot of the server's copy, and
  `resolveConflict(keepMine | keepTheirs)` settles it later.

A rebased write is a new request (new key, fresh attempts), retried within the
same run at most `maxConflictRetries` times so two clients cannot ping-pong
forever. A pull never overwrites an entity with queued writes; that is what
lets the user keep editing offline, and it is why the difference shows up as a
conflict at push time rather than as silent data loss.

**One run at a time, and never lose a trigger.** `sync()` is single-flight:
calls that arrive while a run is active merge into one follow-up run, so a
burst of triggers costs at most two runs. Across isolates (the app and a
background task open the same SQLite file) a lease row in the database, taken
and renewed in a transaction, keeps two engines from draining at once. It
expires by itself if its holder is killed, and a run that finds the lease held
reports `nextWakeAt` at its expiry, so the coordinator wakes up then instead of
waiting for some other trigger. Every push and pull is bounded by
`requestTimeout` (30 s by default); a hung request would otherwise hold the
lease until it expired. A run can also be given a time
`budget` and stops between writes, never in the middle of one.

**Triggers decide *when*, the engine decides *what*.** `SyncCoordinator` syncs on
start, on reconnect, on resume (throttled), after local writes (debounced) and
when the earliest backoff expires, the timer that actually retries a failed
write while the app sits idle. Connectivity from the OS is only a hint: if the
transport says offline while the OS says online (captive portal), the
coordinator probes again on a growing delay. If a run throws, the coordinator
reports `SyncEventKind.runFailed` to its `observer` and retries on a growing
delay; runs are fired with `unawaited`, so an exception that escaped would
otherwise stop all syncing until the next external trigger.

**Background sync is an interface.** `SilentPushHandler` is the seam between "the
OS woke the app" and the engine. The package has no messaging dependency; you
forward your push or WorkManager callback to
`runBackgroundSync(open, message: ...)`, which builds the whole stack in the
background isolate over the same SQLite file, runs a bounded sync of the
collections the push names (`{"sync": "notes,tags"}`), reports
`newData | noData | failed` for the platform, and always closes the database.
Silent pushes are best effort, so the app also syncs on resume.

**Honest limits.** Writes are delivered one request each (no batching), and
`dueHeads` reads the whole outbox and decides in Dart: fine for a person's
offline edits, not for tens of thousands of rows. There is no attachment or
upload handling and no pruning of old tombstones.

## Schema and migrations

`SyncDatabase` is at schema version 3. Frozen snapshots live in
`drift_schemas/`; `sync_database.steps.dart` is generated from them and drives
`stepByStep`. Version 2 added idempotency keys, base versions, backoff and
conflict snapshots to `outbox`, plus the `drain_lease` table; version 3 added
the `deferrals` counter. The migration
backfills a deterministic `legacy-<id>` key for rows queued under version 1
before building the unique index, so the index never sees duplicates.
`test/database/migration_test.dart` upgrades populated v1 and v2 databases and
checks the data, the keys and the schema.

## Run it

The example is a small notes app with a network switch, a status chip, a
"simulate silent push" action and a conflict you can create by editing a note
"on another device" while offline.

```sh
cd example
flutter run
```

Toggle the network off, tick or add some notes, then turn it on again and
watch the queue drain.

## Test it

```sh
flutter pub get
flutter analyze
flutter test                     # 140+ tests, in-memory SQLite, no network
cd example && flutter test       # widget test of the demo app
```

The tests use fake clocks and a seeded `Backoff`, so retry timing is asserted
exactly. They cover: coalescing and the "frozen after an attempt" rule, a lost
response replayed under the same key, backoff schedule and `Retry-After`,
attempts that must not be charged, conflict policies end to end, pagination and
cursors, single-flight coalescing, the cross-engine lease (including takeover
after expiry), edits made while a push is in flight, a process killed mid-sync
on a file-backed database, bounded "retry later", request timeouts, time
budgets, the coordinator's triggers and failure handling under `fake_async`, and
the migrations with data.

## Developing

Generated code (`*.g.dart`, `sync_database.steps.dart`, `test/generated_migrations/`)
is committed.

```sh
dart run build_runner build
```

To add a schema version, bump `schemaVersion`, then run
`dart run drift_dev make-migrations` and fill in the new `fromNToN+1` step.
With Flutter 3.41 the SDK pins `meta`, which caps `drift_dev` at 2.34.0, and
its migration verifier only compiles against the matching `drift`. That is why
`pubspec_overrides.yaml` (checked in, applied by `pub` to this checkout only)
pins `drift` to 2.34.0 for this package's own build and tests; the library's
`pubspec.yaml` stays clean, and apps depending on `offline_sync` resolve the
latest compatible `drift`.

## Using it in an app

1. Implement `SyncRemote` over your HTTP client. Send
   `PushRequest.idempotencyKey` as `Idempotency-Key` and `baseVersion` as
   `If-Match`; map 409/412 to `PushConflict`, and throw
   `SyncRemoteException` for transport failures.
2. Open `SyncDatabase` over your executor (`drift_flutter`, WAL mode if a
   background isolate will share the file).
3. Build a `SyncEngine`, wrap it in `OfflineSync`, call `start()`.
4. Read through `store.collection(name)`, write through it, show
   `engine.phase` and `store.watchQueue()` in your UI.

## License

MIT. See [LICENSE](LICENSE).
