import 'package:meta/meta.dart';

import '../json.dart';
import 'mutation.dart';

/// An entity as the UI sees it: server state with local edits applied.
@immutable
class CachedEntity {
  const CachedEntity({
    required this.ref,
    required this.data,
    required this.dirty,
    required this.updatedAt,
    this.base,
    this.version,
  });

  final EntityRef ref;

  /// What to show.
  final JsonMap data;

  /// The last state the server confirmed; null if it has never seen this
  /// entity.
  final JsonMap? base;

  /// The server version of [base].
  final int? version;

  /// A local change is queued and not yet acknowledged.
  final bool dirty;
  final DateTime updatedAt;

  String get id => ref.id;

  @override
  String toString() => 'CachedEntity($ref, v$version, dirty: $dirty)';
}
