import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync/offline_sync.dart';

Mutation _mutation(MutationOperation op, Map<String, Object?> payload) =>
    Mutation(
      id: 1,
      collection: 'notes',
      entityId: 'a',
      operation: op,
      payload: payload,
      idempotencyKey: 'k',
      attempts: 1,
      state: MutationState.pending,
      createdAt: DateTime.utc(2026),
    );

ConflictContext _ctx(
  MutationOperation op,
  Map<String, Object?> payload, {
  Map<String, Object?>? base = const {'title': 't', 'body': 'b'},
  Map<String, Object?>? local,
  Map<String, Object?>? server = const {'title': 't', 'body': 'b'},
}) => ConflictContext(
  mutation: _mutation(op, payload),
  base: base,
  local: local ?? {...?base, ...payload},
  server: server,
  serverVersion: 5,
);

void main() {
  group('ServerWinsResolver', () {
    test('always accepts the server', () {
      expect(
        const ServerWinsResolver().resolve(
          _ctx(MutationOperation.update, {'a': 1}),
        ),
        isA<AcceptServer>(),
      );
    });
  });

  group('ClientWinsResolver', () {
    const resolver = ClientWinsResolver();

    test('replays an update', () {
      final r = resolver.resolve(
        _ctx(MutationOperation.update, {'title': 'x'}),
      );
      expect(r, isA<RetryWith>());
      expect((r as RetryWith).payload, {'title': 'x'});
      expect(r.operation, isNull);
    });

    test('re-creates an entity the server deleted', () {
      final r = resolver.resolve(
        _ctx(MutationOperation.update, {'title': 'x'}, server: null),
      );
      expect((r as RetryWith).operation, MutationOperation.create);
      expect(r.payload, {'title': 'x', 'body': 'b'});
    });

    test('a delete goes through, or is moot if already deleted', () {
      expect(
        resolver.resolve(_ctx(MutationOperation.delete, const {})),
        isA<RetryWith>(),
      );
      expect(
        resolver.resolve(
          _ctx(MutationOperation.delete, const {}, server: null),
        ),
        isA<AcceptServer>(),
      );
    });

    test('a create that collides cannot be replayed', () {
      expect(
        resolver.resolve(
          _ctx(MutationOperation.create, {'title': 'x'}, base: null),
        ),
        isA<AcceptServer>(),
      );
    });
  });

  group('ThreeWayMergeResolver', () {
    test('fields the server did not touch are replayed', () {
      final r = const ThreeWayMergeResolver().resolve(
        _ctx(
          MutationOperation.update,
          {'title': 'mine'},
          server: {'title': 't', 'body': 'theirs'},
        ),
      );
      expect((r as RetryWith).payload, {'title': 'mine'});
    });

    test('a field both changed to the same value needs no write', () {
      final r = const ThreeWayMergeResolver().resolve(
        _ctx(
          MutationOperation.update,
          {'title': 'same'},
          server: {'title': 'same', 'body': 'b'},
        ),
      );
      expect(r, isA<AcceptServer>());
    });

    group('a field both changed differently', () {
      final context = _ctx(
        MutationOperation.update,
        {'title': 'mine', 'body': 'my body'},
        server: {'title': 'theirs', 'body': 'b'},
      );

      test('preferLocal keeps the local value', () {
        final r = const ThreeWayMergeResolver().resolve(context);
        expect((r as RetryWith).payload, {'title': 'mine', 'body': 'my body'});
      });

      test('preferServer drops only the contested field', () {
        final r = const ThreeWayMergeResolver(
          onFieldConflict: FieldConflictPolicy.preferServer,
        ).resolve(context);
        expect((r as RetryWith).payload, {'body': 'my body'});
      });

      test('escalate hands it to a human', () {
        final r = const ThreeWayMergeResolver(
          onFieldConflict: FieldConflictPolicy.escalate,
        ).resolve(context);
        expect(r, isA<Escalate>());
      });
    });

    test('compares nested values by content', () {
      final r = const ThreeWayMergeResolver().resolve(
        _ctx(
          MutationOperation.update,
          {
            'tags': ['a', 'b'],
          },
          base: {
            'tags': ['a'],
          },
          server: {
            'tags': ['a', 'b'],
          },
        ),
      );
      expect(r, isA<AcceptServer>());
    });

    group('an update of an entity the server deleted', () {
      final context = _ctx(MutationOperation.update, {
        'title': 'x',
      }, server: null);

      test('escalates by default', () {
        expect(const ThreeWayMergeResolver().resolve(context), isA<Escalate>());
      });

      test('can accept the deletion', () {
        expect(
          const ThreeWayMergeResolver(
            onDeletedOnServer: DeletedOnServerPolicy.acceptDeletion,
          ).resolve(context),
          isA<AcceptServer>(),
        );
      });

      test('can re-create from the local copy', () {
        final r = const ThreeWayMergeResolver(
          onDeletedOnServer: DeletedOnServerPolicy.recreate,
        ).resolve(context);
        expect((r as RetryWith).operation, MutationOperation.create);
      });
    });
  });
}
