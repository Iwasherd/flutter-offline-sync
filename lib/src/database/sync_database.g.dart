// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sync_database.dart';

// ignore_for_file: type=lint
class $OutboxTable extends Outbox with TableInfo<$OutboxTable, OutboxRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OutboxTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _collectionMeta = const VerificationMeta(
    'collection',
  );
  @override
  late final GeneratedColumn<String> collection = GeneratedColumn<String>(
    'collection',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entityIdMeta = const VerificationMeta(
    'entityId',
  );
  @override
  late final GeneratedColumn<String> entityId = GeneratedColumn<String>(
    'entity_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<MutationOperation, String>
  operation = GeneratedColumn<String>(
    'operation',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  ).withConverter<MutationOperation>($OutboxTable.$converteroperation);
  static const VerificationMeta _payloadMeta = const VerificationMeta(
    'payload',
  );
  @override
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
    'payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _attemptsMeta = const VerificationMeta(
    'attempts',
  );
  @override
  late final GeneratedColumn<int> attempts = GeneratedColumn<int>(
    'attempts',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  late final GeneratedColumnWithTypeConverter<MutationState, String> state =
      GeneratedColumn<String>(
        'state',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<MutationState>($OutboxTable.$converterstate);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> createdAt =
      GeneratedColumn<int>(
        'created_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($OutboxTable.$convertercreatedAt);
  static const VerificationMeta _idempotencyKeyMeta = const VerificationMeta(
    'idempotencyKey',
  );
  @override
  late final GeneratedColumn<String> idempotencyKey = GeneratedColumn<String>(
    'idempotency_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _baseVersionMeta = const VerificationMeta(
    'baseVersion',
  );
  @override
  late final GeneratedColumn<int> baseVersion = GeneratedColumn<int>(
    'base_version',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime?, int> nextAttemptAt =
      GeneratedColumn<int>(
        'next_attempt_at',
        aliasedName,
        true,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
      ).withConverter<DateTime?>($OutboxTable.$converternextAttemptAtn);
  static const VerificationMeta _failureCodeMeta = const VerificationMeta(
    'failureCode',
  );
  @override
  late final GeneratedColumn<String> failureCode = GeneratedColumn<String>(
    'failure_code',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _conflictSnapshotMeta = const VerificationMeta(
    'conflictSnapshot',
  );
  @override
  late final GeneratedColumn<String> conflictSnapshot = GeneratedColumn<String>(
    'conflict_snapshot',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _deferralsMeta = const VerificationMeta(
    'deferrals',
  );
  @override
  late final GeneratedColumn<int> deferrals = GeneratedColumn<int>(
    'deferrals',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    collection,
    entityId,
    operation,
    payload,
    attempts,
    state,
    createdAt,
    idempotencyKey,
    baseVersion,
    nextAttemptAt,
    failureCode,
    conflictSnapshot,
    deferrals,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'outbox';
  @override
  VerificationContext validateIntegrity(
    Insertable<OutboxRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('collection')) {
      context.handle(
        _collectionMeta,
        collection.isAcceptableOrUnknown(data['collection']!, _collectionMeta),
      );
    } else if (isInserting) {
      context.missing(_collectionMeta);
    }
    if (data.containsKey('entity_id')) {
      context.handle(
        _entityIdMeta,
        entityId.isAcceptableOrUnknown(data['entity_id']!, _entityIdMeta),
      );
    } else if (isInserting) {
      context.missing(_entityIdMeta);
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    if (data.containsKey('attempts')) {
      context.handle(
        _attemptsMeta,
        attempts.isAcceptableOrUnknown(data['attempts']!, _attemptsMeta),
      );
    }
    if (data.containsKey('idempotency_key')) {
      context.handle(
        _idempotencyKeyMeta,
        idempotencyKey.isAcceptableOrUnknown(
          data['idempotency_key']!,
          _idempotencyKeyMeta,
        ),
      );
    }
    if (data.containsKey('base_version')) {
      context.handle(
        _baseVersionMeta,
        baseVersion.isAcceptableOrUnknown(
          data['base_version']!,
          _baseVersionMeta,
        ),
      );
    }
    if (data.containsKey('failure_code')) {
      context.handle(
        _failureCodeMeta,
        failureCode.isAcceptableOrUnknown(
          data['failure_code']!,
          _failureCodeMeta,
        ),
      );
    }
    if (data.containsKey('conflict_snapshot')) {
      context.handle(
        _conflictSnapshotMeta,
        conflictSnapshot.isAcceptableOrUnknown(
          data['conflict_snapshot']!,
          _conflictSnapshotMeta,
        ),
      );
    }
    if (data.containsKey('deferrals')) {
      context.handle(
        _deferralsMeta,
        deferrals.isAcceptableOrUnknown(data['deferrals']!, _deferralsMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  OutboxRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OutboxRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      collection: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}collection'],
      )!,
      entityId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_id'],
      )!,
      operation: $OutboxTable.$converteroperation.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}operation'],
        )!,
      ),
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
      attempts: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempts'],
      )!,
      state: $OutboxTable.$converterstate.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}state'],
        )!,
      ),
      createdAt: $OutboxTable.$convertercreatedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}created_at'],
        )!,
      ),
      idempotencyKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}idempotency_key'],
      )!,
      baseVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}base_version'],
      ),
      nextAttemptAt: $OutboxTable.$converternextAttemptAtn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}next_attempt_at'],
        ),
      ),
      failureCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}failure_code'],
      ),
      conflictSnapshot: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}conflict_snapshot'],
      ),
      deferrals: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deferrals'],
      )!,
    );
  }

  @override
  $OutboxTable createAlias(String alias) {
    return $OutboxTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<MutationOperation, String, String>
  $converteroperation = const EnumNameConverter<MutationOperation>(
    MutationOperation.values,
  );
  static JsonTypeConverter2<MutationState, String, String> $converterstate =
      const EnumNameConverter<MutationState>(MutationState.values);
  static TypeConverter<DateTime, int> $convertercreatedAt =
      const EpochMillisConverter();
  static TypeConverter<DateTime, int> $converternextAttemptAt =
      const EpochMillisConverter();
  static TypeConverter<DateTime?, int?> $converternextAttemptAtn =
      NullAwareTypeConverter.wrap($converternextAttemptAt);
}

class OutboxRow extends DataClass implements Insertable<OutboxRow> {
  final int id;
  final String collection;
  final String entityId;
  final MutationOperation operation;

  /// JSON object: the entity for a create, a patch for an update.
  final String payload;
  final int attempts;
  final MutationState state;
  final DateTime createdAt;

  /// Sent with every delivery attempt; unique, so a write is never queued twice.
  final String idempotencyKey;

  /// The server version this write was made against. Null for a create.
  final int? baseVersion;

  /// Earliest time of the next delivery attempt (retry backoff).
  final DateTime? nextAttemptAt;

  /// Stable, payload-free reason a write needs attention.
  final String? failureCode;

  /// JSON of the server's copy at the time of an unresolved conflict.
  final String? conflictSnapshot;

  /// How often the server answered "retry later". Counted apart from
  /// [attempts] (those answers do not charge the retry budget), so a server
  /// that never stops saying it can still not keep a write polling forever.
  final int deferrals;
  const OutboxRow({
    required this.id,
    required this.collection,
    required this.entityId,
    required this.operation,
    required this.payload,
    required this.attempts,
    required this.state,
    required this.createdAt,
    required this.idempotencyKey,
    this.baseVersion,
    this.nextAttemptAt,
    this.failureCode,
    this.conflictSnapshot,
    required this.deferrals,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['collection'] = Variable<String>(collection);
    map['entity_id'] = Variable<String>(entityId);
    {
      map['operation'] = Variable<String>(
        $OutboxTable.$converteroperation.toSql(operation),
      );
    }
    map['payload'] = Variable<String>(payload);
    map['attempts'] = Variable<int>(attempts);
    {
      map['state'] = Variable<String>(
        $OutboxTable.$converterstate.toSql(state),
      );
    }
    {
      map['created_at'] = Variable<int>(
        $OutboxTable.$convertercreatedAt.toSql(createdAt),
      );
    }
    map['idempotency_key'] = Variable<String>(idempotencyKey);
    if (!nullToAbsent || baseVersion != null) {
      map['base_version'] = Variable<int>(baseVersion);
    }
    if (!nullToAbsent || nextAttemptAt != null) {
      map['next_attempt_at'] = Variable<int>(
        $OutboxTable.$converternextAttemptAtn.toSql(nextAttemptAt),
      );
    }
    if (!nullToAbsent || failureCode != null) {
      map['failure_code'] = Variable<String>(failureCode);
    }
    if (!nullToAbsent || conflictSnapshot != null) {
      map['conflict_snapshot'] = Variable<String>(conflictSnapshot);
    }
    map['deferrals'] = Variable<int>(deferrals);
    return map;
  }

  OutboxCompanion toCompanion(bool nullToAbsent) {
    return OutboxCompanion(
      id: Value(id),
      collection: Value(collection),
      entityId: Value(entityId),
      operation: Value(operation),
      payload: Value(payload),
      attempts: Value(attempts),
      state: Value(state),
      createdAt: Value(createdAt),
      idempotencyKey: Value(idempotencyKey),
      baseVersion: baseVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(baseVersion),
      nextAttemptAt: nextAttemptAt == null && nullToAbsent
          ? const Value.absent()
          : Value(nextAttemptAt),
      failureCode: failureCode == null && nullToAbsent
          ? const Value.absent()
          : Value(failureCode),
      conflictSnapshot: conflictSnapshot == null && nullToAbsent
          ? const Value.absent()
          : Value(conflictSnapshot),
      deferrals: Value(deferrals),
    );
  }

  factory OutboxRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OutboxRow(
      id: serializer.fromJson<int>(json['id']),
      collection: serializer.fromJson<String>(json['collection']),
      entityId: serializer.fromJson<String>(json['entityId']),
      operation: $OutboxTable.$converteroperation.fromJson(
        serializer.fromJson<String>(json['operation']),
      ),
      payload: serializer.fromJson<String>(json['payload']),
      attempts: serializer.fromJson<int>(json['attempts']),
      state: $OutboxTable.$converterstate.fromJson(
        serializer.fromJson<String>(json['state']),
      ),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      idempotencyKey: serializer.fromJson<String>(json['idempotencyKey']),
      baseVersion: serializer.fromJson<int?>(json['baseVersion']),
      nextAttemptAt: serializer.fromJson<DateTime?>(json['nextAttemptAt']),
      failureCode: serializer.fromJson<String?>(json['failureCode']),
      conflictSnapshot: serializer.fromJson<String?>(json['conflictSnapshot']),
      deferrals: serializer.fromJson<int>(json['deferrals']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'collection': serializer.toJson<String>(collection),
      'entityId': serializer.toJson<String>(entityId),
      'operation': serializer.toJson<String>(
        $OutboxTable.$converteroperation.toJson(operation),
      ),
      'payload': serializer.toJson<String>(payload),
      'attempts': serializer.toJson<int>(attempts),
      'state': serializer.toJson<String>(
        $OutboxTable.$converterstate.toJson(state),
      ),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'idempotencyKey': serializer.toJson<String>(idempotencyKey),
      'baseVersion': serializer.toJson<int?>(baseVersion),
      'nextAttemptAt': serializer.toJson<DateTime?>(nextAttemptAt),
      'failureCode': serializer.toJson<String?>(failureCode),
      'conflictSnapshot': serializer.toJson<String?>(conflictSnapshot),
      'deferrals': serializer.toJson<int>(deferrals),
    };
  }

  OutboxRow copyWith({
    int? id,
    String? collection,
    String? entityId,
    MutationOperation? operation,
    String? payload,
    int? attempts,
    MutationState? state,
    DateTime? createdAt,
    String? idempotencyKey,
    Value<int?> baseVersion = const Value.absent(),
    Value<DateTime?> nextAttemptAt = const Value.absent(),
    Value<String?> failureCode = const Value.absent(),
    Value<String?> conflictSnapshot = const Value.absent(),
    int? deferrals,
  }) => OutboxRow(
    id: id ?? this.id,
    collection: collection ?? this.collection,
    entityId: entityId ?? this.entityId,
    operation: operation ?? this.operation,
    payload: payload ?? this.payload,
    attempts: attempts ?? this.attempts,
    state: state ?? this.state,
    createdAt: createdAt ?? this.createdAt,
    idempotencyKey: idempotencyKey ?? this.idempotencyKey,
    baseVersion: baseVersion.present ? baseVersion.value : this.baseVersion,
    nextAttemptAt: nextAttemptAt.present
        ? nextAttemptAt.value
        : this.nextAttemptAt,
    failureCode: failureCode.present ? failureCode.value : this.failureCode,
    conflictSnapshot: conflictSnapshot.present
        ? conflictSnapshot.value
        : this.conflictSnapshot,
    deferrals: deferrals ?? this.deferrals,
  );
  OutboxRow copyWithCompanion(OutboxCompanion data) {
    return OutboxRow(
      id: data.id.present ? data.id.value : this.id,
      collection: data.collection.present
          ? data.collection.value
          : this.collection,
      entityId: data.entityId.present ? data.entityId.value : this.entityId,
      operation: data.operation.present ? data.operation.value : this.operation,
      payload: data.payload.present ? data.payload.value : this.payload,
      attempts: data.attempts.present ? data.attempts.value : this.attempts,
      state: data.state.present ? data.state.value : this.state,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      idempotencyKey: data.idempotencyKey.present
          ? data.idempotencyKey.value
          : this.idempotencyKey,
      baseVersion: data.baseVersion.present
          ? data.baseVersion.value
          : this.baseVersion,
      nextAttemptAt: data.nextAttemptAt.present
          ? data.nextAttemptAt.value
          : this.nextAttemptAt,
      failureCode: data.failureCode.present
          ? data.failureCode.value
          : this.failureCode,
      conflictSnapshot: data.conflictSnapshot.present
          ? data.conflictSnapshot.value
          : this.conflictSnapshot,
      deferrals: data.deferrals.present ? data.deferrals.value : this.deferrals,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OutboxRow(')
          ..write('id: $id, ')
          ..write('collection: $collection, ')
          ..write('entityId: $entityId, ')
          ..write('operation: $operation, ')
          ..write('payload: $payload, ')
          ..write('attempts: $attempts, ')
          ..write('state: $state, ')
          ..write('createdAt: $createdAt, ')
          ..write('idempotencyKey: $idempotencyKey, ')
          ..write('baseVersion: $baseVersion, ')
          ..write('nextAttemptAt: $nextAttemptAt, ')
          ..write('failureCode: $failureCode, ')
          ..write('conflictSnapshot: $conflictSnapshot, ')
          ..write('deferrals: $deferrals')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    collection,
    entityId,
    operation,
    payload,
    attempts,
    state,
    createdAt,
    idempotencyKey,
    baseVersion,
    nextAttemptAt,
    failureCode,
    conflictSnapshot,
    deferrals,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OutboxRow &&
          other.id == this.id &&
          other.collection == this.collection &&
          other.entityId == this.entityId &&
          other.operation == this.operation &&
          other.payload == this.payload &&
          other.attempts == this.attempts &&
          other.state == this.state &&
          other.createdAt == this.createdAt &&
          other.idempotencyKey == this.idempotencyKey &&
          other.baseVersion == this.baseVersion &&
          other.nextAttemptAt == this.nextAttemptAt &&
          other.failureCode == this.failureCode &&
          other.conflictSnapshot == this.conflictSnapshot &&
          other.deferrals == this.deferrals);
}

class OutboxCompanion extends UpdateCompanion<OutboxRow> {
  final Value<int> id;
  final Value<String> collection;
  final Value<String> entityId;
  final Value<MutationOperation> operation;
  final Value<String> payload;
  final Value<int> attempts;
  final Value<MutationState> state;
  final Value<DateTime> createdAt;
  final Value<String> idempotencyKey;
  final Value<int?> baseVersion;
  final Value<DateTime?> nextAttemptAt;
  final Value<String?> failureCode;
  final Value<String?> conflictSnapshot;
  final Value<int> deferrals;
  const OutboxCompanion({
    this.id = const Value.absent(),
    this.collection = const Value.absent(),
    this.entityId = const Value.absent(),
    this.operation = const Value.absent(),
    this.payload = const Value.absent(),
    this.attempts = const Value.absent(),
    this.state = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.idempotencyKey = const Value.absent(),
    this.baseVersion = const Value.absent(),
    this.nextAttemptAt = const Value.absent(),
    this.failureCode = const Value.absent(),
    this.conflictSnapshot = const Value.absent(),
    this.deferrals = const Value.absent(),
  });
  OutboxCompanion.insert({
    this.id = const Value.absent(),
    required String collection,
    required String entityId,
    required MutationOperation operation,
    required String payload,
    this.attempts = const Value.absent(),
    required MutationState state,
    required DateTime createdAt,
    this.idempotencyKey = const Value.absent(),
    this.baseVersion = const Value.absent(),
    this.nextAttemptAt = const Value.absent(),
    this.failureCode = const Value.absent(),
    this.conflictSnapshot = const Value.absent(),
    this.deferrals = const Value.absent(),
  }) : collection = Value(collection),
       entityId = Value(entityId),
       operation = Value(operation),
       payload = Value(payload),
       state = Value(state),
       createdAt = Value(createdAt);
  static Insertable<OutboxRow> custom({
    Expression<int>? id,
    Expression<String>? collection,
    Expression<String>? entityId,
    Expression<String>? operation,
    Expression<String>? payload,
    Expression<int>? attempts,
    Expression<String>? state,
    Expression<int>? createdAt,
    Expression<String>? idempotencyKey,
    Expression<int>? baseVersion,
    Expression<int>? nextAttemptAt,
    Expression<String>? failureCode,
    Expression<String>? conflictSnapshot,
    Expression<int>? deferrals,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (collection != null) 'collection': collection,
      if (entityId != null) 'entity_id': entityId,
      if (operation != null) 'operation': operation,
      if (payload != null) 'payload': payload,
      if (attempts != null) 'attempts': attempts,
      if (state != null) 'state': state,
      if (createdAt != null) 'created_at': createdAt,
      if (idempotencyKey != null) 'idempotency_key': idempotencyKey,
      if (baseVersion != null) 'base_version': baseVersion,
      if (nextAttemptAt != null) 'next_attempt_at': nextAttemptAt,
      if (failureCode != null) 'failure_code': failureCode,
      if (conflictSnapshot != null) 'conflict_snapshot': conflictSnapshot,
      if (deferrals != null) 'deferrals': deferrals,
    });
  }

  OutboxCompanion copyWith({
    Value<int>? id,
    Value<String>? collection,
    Value<String>? entityId,
    Value<MutationOperation>? operation,
    Value<String>? payload,
    Value<int>? attempts,
    Value<MutationState>? state,
    Value<DateTime>? createdAt,
    Value<String>? idempotencyKey,
    Value<int?>? baseVersion,
    Value<DateTime?>? nextAttemptAt,
    Value<String?>? failureCode,
    Value<String?>? conflictSnapshot,
    Value<int>? deferrals,
  }) {
    return OutboxCompanion(
      id: id ?? this.id,
      collection: collection ?? this.collection,
      entityId: entityId ?? this.entityId,
      operation: operation ?? this.operation,
      payload: payload ?? this.payload,
      attempts: attempts ?? this.attempts,
      state: state ?? this.state,
      createdAt: createdAt ?? this.createdAt,
      idempotencyKey: idempotencyKey ?? this.idempotencyKey,
      baseVersion: baseVersion ?? this.baseVersion,
      nextAttemptAt: nextAttemptAt ?? this.nextAttemptAt,
      failureCode: failureCode ?? this.failureCode,
      conflictSnapshot: conflictSnapshot ?? this.conflictSnapshot,
      deferrals: deferrals ?? this.deferrals,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (collection.present) {
      map['collection'] = Variable<String>(collection.value);
    }
    if (entityId.present) {
      map['entity_id'] = Variable<String>(entityId.value);
    }
    if (operation.present) {
      map['operation'] = Variable<String>(
        $OutboxTable.$converteroperation.toSql(operation.value),
      );
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    if (attempts.present) {
      map['attempts'] = Variable<int>(attempts.value);
    }
    if (state.present) {
      map['state'] = Variable<String>(
        $OutboxTable.$converterstate.toSql(state.value),
      );
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(
        $OutboxTable.$convertercreatedAt.toSql(createdAt.value),
      );
    }
    if (idempotencyKey.present) {
      map['idempotency_key'] = Variable<String>(idempotencyKey.value);
    }
    if (baseVersion.present) {
      map['base_version'] = Variable<int>(baseVersion.value);
    }
    if (nextAttemptAt.present) {
      map['next_attempt_at'] = Variable<int>(
        $OutboxTable.$converternextAttemptAtn.toSql(nextAttemptAt.value),
      );
    }
    if (failureCode.present) {
      map['failure_code'] = Variable<String>(failureCode.value);
    }
    if (conflictSnapshot.present) {
      map['conflict_snapshot'] = Variable<String>(conflictSnapshot.value);
    }
    if (deferrals.present) {
      map['deferrals'] = Variable<int>(deferrals.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OutboxCompanion(')
          ..write('id: $id, ')
          ..write('collection: $collection, ')
          ..write('entityId: $entityId, ')
          ..write('operation: $operation, ')
          ..write('payload: $payload, ')
          ..write('attempts: $attempts, ')
          ..write('state: $state, ')
          ..write('createdAt: $createdAt, ')
          ..write('idempotencyKey: $idempotencyKey, ')
          ..write('baseVersion: $baseVersion, ')
          ..write('nextAttemptAt: $nextAttemptAt, ')
          ..write('failureCode: $failureCode, ')
          ..write('conflictSnapshot: $conflictSnapshot, ')
          ..write('deferrals: $deferrals')
          ..write(')'))
        .toString();
  }
}

class $EntityCacheTable extends EntityCache
    with TableInfo<$EntityCacheTable, EntityRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EntityCacheTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _collectionMeta = const VerificationMeta(
    'collection',
  );
  @override
  late final GeneratedColumn<String> collection = GeneratedColumn<String>(
    'collection',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entityIdMeta = const VerificationMeta(
    'entityId',
  );
  @override
  late final GeneratedColumn<String> entityId = GeneratedColumn<String>(
    'entity_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dataMeta = const VerificationMeta('data');
  @override
  late final GeneratedColumn<String> data = GeneratedColumn<String>(
    'data',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _baseMeta = const VerificationMeta('base');
  @override
  late final GeneratedColumn<String> base = GeneratedColumn<String>(
    'base',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dirtyMeta = const VerificationMeta('dirty');
  @override
  late final GeneratedColumn<bool> dirty = GeneratedColumn<bool>(
    'dirty',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("dirty" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _deletedMeta = const VerificationMeta(
    'deleted',
  );
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
    'deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> updatedAt =
      GeneratedColumn<int>(
        'updated_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($EntityCacheTable.$converterupdatedAt);
  @override
  List<GeneratedColumn> get $columns => [
    collection,
    entityId,
    data,
    base,
    version,
    dirty,
    deleted,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'entity_cache';
  @override
  VerificationContext validateIntegrity(
    Insertable<EntityRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('collection')) {
      context.handle(
        _collectionMeta,
        collection.isAcceptableOrUnknown(data['collection']!, _collectionMeta),
      );
    } else if (isInserting) {
      context.missing(_collectionMeta);
    }
    if (data.containsKey('entity_id')) {
      context.handle(
        _entityIdMeta,
        entityId.isAcceptableOrUnknown(data['entity_id']!, _entityIdMeta),
      );
    } else if (isInserting) {
      context.missing(_entityIdMeta);
    }
    if (data.containsKey('data')) {
      context.handle(
        _dataMeta,
        this.data.isAcceptableOrUnknown(data['data']!, _dataMeta),
      );
    } else if (isInserting) {
      context.missing(_dataMeta);
    }
    if (data.containsKey('base')) {
      context.handle(
        _baseMeta,
        base.isAcceptableOrUnknown(data['base']!, _baseMeta),
      );
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('dirty')) {
      context.handle(
        _dirtyMeta,
        dirty.isAcceptableOrUnknown(data['dirty']!, _dirtyMeta),
      );
    }
    if (data.containsKey('deleted')) {
      context.handle(
        _deletedMeta,
        deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {collection, entityId};
  @override
  EntityRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return EntityRow(
      collection: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}collection'],
      )!,
      entityId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_id'],
      )!,
      data: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}data'],
      )!,
      base: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}base'],
      ),
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      ),
      dirty: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}dirty'],
      )!,
      deleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}deleted'],
      )!,
      updatedAt: $EntityCacheTable.$converterupdatedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}updated_at'],
        )!,
      ),
    );
  }

  @override
  $EntityCacheTable createAlias(String alias) {
    return $EntityCacheTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $converterupdatedAt =
      const EpochMillisConverter();
}

class EntityRow extends DataClass implements Insertable<EntityRow> {
  final String collection;
  final String entityId;

  /// JSON object: what the user sees (server state plus local edits).
  final String data;

  /// JSON object: the last state the server confirmed. The common ancestor
  /// of a three-way merge. Null for an entity the server has not seen.
  final String? base;

  /// The server version of [base]. Null for an entity the server has not seen.
  final int? version;

  /// A queued write exists for this entity. A pull does not overwrite it.
  final bool dirty;

  /// A queued delete exists: hidden from reads until the server confirms.
  final bool deleted;
  final DateTime updatedAt;
  const EntityRow({
    required this.collection,
    required this.entityId,
    required this.data,
    this.base,
    this.version,
    required this.dirty,
    required this.deleted,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['collection'] = Variable<String>(collection);
    map['entity_id'] = Variable<String>(entityId);
    map['data'] = Variable<String>(data);
    if (!nullToAbsent || base != null) {
      map['base'] = Variable<String>(base);
    }
    if (!nullToAbsent || version != null) {
      map['version'] = Variable<int>(version);
    }
    map['dirty'] = Variable<bool>(dirty);
    map['deleted'] = Variable<bool>(deleted);
    {
      map['updated_at'] = Variable<int>(
        $EntityCacheTable.$converterupdatedAt.toSql(updatedAt),
      );
    }
    return map;
  }

  EntityCacheCompanion toCompanion(bool nullToAbsent) {
    return EntityCacheCompanion(
      collection: Value(collection),
      entityId: Value(entityId),
      data: Value(data),
      base: base == null && nullToAbsent ? const Value.absent() : Value(base),
      version: version == null && nullToAbsent
          ? const Value.absent()
          : Value(version),
      dirty: Value(dirty),
      deleted: Value(deleted),
      updatedAt: Value(updatedAt),
    );
  }

  factory EntityRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return EntityRow(
      collection: serializer.fromJson<String>(json['collection']),
      entityId: serializer.fromJson<String>(json['entityId']),
      data: serializer.fromJson<String>(json['data']),
      base: serializer.fromJson<String?>(json['base']),
      version: serializer.fromJson<int?>(json['version']),
      dirty: serializer.fromJson<bool>(json['dirty']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'collection': serializer.toJson<String>(collection),
      'entityId': serializer.toJson<String>(entityId),
      'data': serializer.toJson<String>(data),
      'base': serializer.toJson<String?>(base),
      'version': serializer.toJson<int?>(version),
      'dirty': serializer.toJson<bool>(dirty),
      'deleted': serializer.toJson<bool>(deleted),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  EntityRow copyWith({
    String? collection,
    String? entityId,
    String? data,
    Value<String?> base = const Value.absent(),
    Value<int?> version = const Value.absent(),
    bool? dirty,
    bool? deleted,
    DateTime? updatedAt,
  }) => EntityRow(
    collection: collection ?? this.collection,
    entityId: entityId ?? this.entityId,
    data: data ?? this.data,
    base: base.present ? base.value : this.base,
    version: version.present ? version.value : this.version,
    dirty: dirty ?? this.dirty,
    deleted: deleted ?? this.deleted,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  EntityRow copyWithCompanion(EntityCacheCompanion data) {
    return EntityRow(
      collection: data.collection.present
          ? data.collection.value
          : this.collection,
      entityId: data.entityId.present ? data.entityId.value : this.entityId,
      data: data.data.present ? data.data.value : this.data,
      base: data.base.present ? data.base.value : this.base,
      version: data.version.present ? data.version.value : this.version,
      dirty: data.dirty.present ? data.dirty.value : this.dirty,
      deleted: data.deleted.present ? data.deleted.value : this.deleted,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('EntityRow(')
          ..write('collection: $collection, ')
          ..write('entityId: $entityId, ')
          ..write('data: $data, ')
          ..write('base: $base, ')
          ..write('version: $version, ')
          ..write('dirty: $dirty, ')
          ..write('deleted: $deleted, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    collection,
    entityId,
    data,
    base,
    version,
    dirty,
    deleted,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is EntityRow &&
          other.collection == this.collection &&
          other.entityId == this.entityId &&
          other.data == this.data &&
          other.base == this.base &&
          other.version == this.version &&
          other.dirty == this.dirty &&
          other.deleted == this.deleted &&
          other.updatedAt == this.updatedAt);
}

class EntityCacheCompanion extends UpdateCompanion<EntityRow> {
  final Value<String> collection;
  final Value<String> entityId;
  final Value<String> data;
  final Value<String?> base;
  final Value<int?> version;
  final Value<bool> dirty;
  final Value<bool> deleted;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const EntityCacheCompanion({
    this.collection = const Value.absent(),
    this.entityId = const Value.absent(),
    this.data = const Value.absent(),
    this.base = const Value.absent(),
    this.version = const Value.absent(),
    this.dirty = const Value.absent(),
    this.deleted = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  EntityCacheCompanion.insert({
    required String collection,
    required String entityId,
    required String data,
    this.base = const Value.absent(),
    this.version = const Value.absent(),
    this.dirty = const Value.absent(),
    this.deleted = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : collection = Value(collection),
       entityId = Value(entityId),
       data = Value(data),
       updatedAt = Value(updatedAt);
  static Insertable<EntityRow> custom({
    Expression<String>? collection,
    Expression<String>? entityId,
    Expression<String>? data,
    Expression<String>? base,
    Expression<int>? version,
    Expression<bool>? dirty,
    Expression<bool>? deleted,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (collection != null) 'collection': collection,
      if (entityId != null) 'entity_id': entityId,
      if (data != null) 'data': data,
      if (base != null) 'base': base,
      if (version != null) 'version': version,
      if (dirty != null) 'dirty': dirty,
      if (deleted != null) 'deleted': deleted,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  EntityCacheCompanion copyWith({
    Value<String>? collection,
    Value<String>? entityId,
    Value<String>? data,
    Value<String?>? base,
    Value<int?>? version,
    Value<bool>? dirty,
    Value<bool>? deleted,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return EntityCacheCompanion(
      collection: collection ?? this.collection,
      entityId: entityId ?? this.entityId,
      data: data ?? this.data,
      base: base ?? this.base,
      version: version ?? this.version,
      dirty: dirty ?? this.dirty,
      deleted: deleted ?? this.deleted,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (collection.present) {
      map['collection'] = Variable<String>(collection.value);
    }
    if (entityId.present) {
      map['entity_id'] = Variable<String>(entityId.value);
    }
    if (data.present) {
      map['data'] = Variable<String>(data.value);
    }
    if (base.present) {
      map['base'] = Variable<String>(base.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (dirty.present) {
      map['dirty'] = Variable<bool>(dirty.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(
        $EntityCacheTable.$converterupdatedAt.toSql(updatedAt.value),
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EntityCacheCompanion(')
          ..write('collection: $collection, ')
          ..write('entityId: $entityId, ')
          ..write('data: $data, ')
          ..write('base: $base, ')
          ..write('version: $version, ')
          ..write('dirty: $dirty, ')
          ..write('deleted: $deleted, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncCursorsTable extends SyncCursors
    with TableInfo<$SyncCursorsTable, SyncCursor> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncCursorsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _collectionMeta = const VerificationMeta(
    'collection',
  );
  @override
  late final GeneratedColumn<String> collection = GeneratedColumn<String>(
    'collection',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cursorMeta = const VerificationMeta('cursor');
  @override
  late final GeneratedColumn<String> cursor = GeneratedColumn<String>(
    'cursor',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> lastSyncedAt =
      GeneratedColumn<int>(
        'last_synced_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($SyncCursorsTable.$converterlastSyncedAt);
  @override
  List<GeneratedColumn> get $columns => [collection, cursor, lastSyncedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_cursors';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncCursor> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('collection')) {
      context.handle(
        _collectionMeta,
        collection.isAcceptableOrUnknown(data['collection']!, _collectionMeta),
      );
    } else if (isInserting) {
      context.missing(_collectionMeta);
    }
    if (data.containsKey('cursor')) {
      context.handle(
        _cursorMeta,
        cursor.isAcceptableOrUnknown(data['cursor']!, _cursorMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {collection};
  @override
  SyncCursor map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncCursor(
      collection: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}collection'],
      )!,
      cursor: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cursor'],
      ),
      lastSyncedAt: $SyncCursorsTable.$converterlastSyncedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}last_synced_at'],
        )!,
      ),
    );
  }

  @override
  $SyncCursorsTable createAlias(String alias) {
    return $SyncCursorsTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $converterlastSyncedAt =
      const EpochMillisConverter();
}

class SyncCursor extends DataClass implements Insertable<SyncCursor> {
  final String collection;

  /// Opaque server token; null before the first pull completes.
  final String? cursor;
  final DateTime lastSyncedAt;
  const SyncCursor({
    required this.collection,
    this.cursor,
    required this.lastSyncedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['collection'] = Variable<String>(collection);
    if (!nullToAbsent || cursor != null) {
      map['cursor'] = Variable<String>(cursor);
    }
    {
      map['last_synced_at'] = Variable<int>(
        $SyncCursorsTable.$converterlastSyncedAt.toSql(lastSyncedAt),
      );
    }
    return map;
  }

  SyncCursorsCompanion toCompanion(bool nullToAbsent) {
    return SyncCursorsCompanion(
      collection: Value(collection),
      cursor: cursor == null && nullToAbsent
          ? const Value.absent()
          : Value(cursor),
      lastSyncedAt: Value(lastSyncedAt),
    );
  }

  factory SyncCursor.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncCursor(
      collection: serializer.fromJson<String>(json['collection']),
      cursor: serializer.fromJson<String?>(json['cursor']),
      lastSyncedAt: serializer.fromJson<DateTime>(json['lastSyncedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'collection': serializer.toJson<String>(collection),
      'cursor': serializer.toJson<String?>(cursor),
      'lastSyncedAt': serializer.toJson<DateTime>(lastSyncedAt),
    };
  }

  SyncCursor copyWith({
    String? collection,
    Value<String?> cursor = const Value.absent(),
    DateTime? lastSyncedAt,
  }) => SyncCursor(
    collection: collection ?? this.collection,
    cursor: cursor.present ? cursor.value : this.cursor,
    lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
  );
  SyncCursor copyWithCompanion(SyncCursorsCompanion data) {
    return SyncCursor(
      collection: data.collection.present
          ? data.collection.value
          : this.collection,
      cursor: data.cursor.present ? data.cursor.value : this.cursor,
      lastSyncedAt: data.lastSyncedAt.present
          ? data.lastSyncedAt.value
          : this.lastSyncedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncCursor(')
          ..write('collection: $collection, ')
          ..write('cursor: $cursor, ')
          ..write('lastSyncedAt: $lastSyncedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(collection, cursor, lastSyncedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncCursor &&
          other.collection == this.collection &&
          other.cursor == this.cursor &&
          other.lastSyncedAt == this.lastSyncedAt);
}

class SyncCursorsCompanion extends UpdateCompanion<SyncCursor> {
  final Value<String> collection;
  final Value<String?> cursor;
  final Value<DateTime> lastSyncedAt;
  final Value<int> rowid;
  const SyncCursorsCompanion({
    this.collection = const Value.absent(),
    this.cursor = const Value.absent(),
    this.lastSyncedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncCursorsCompanion.insert({
    required String collection,
    this.cursor = const Value.absent(),
    required DateTime lastSyncedAt,
    this.rowid = const Value.absent(),
  }) : collection = Value(collection),
       lastSyncedAt = Value(lastSyncedAt);
  static Insertable<SyncCursor> custom({
    Expression<String>? collection,
    Expression<String>? cursor,
    Expression<int>? lastSyncedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (collection != null) 'collection': collection,
      if (cursor != null) 'cursor': cursor,
      if (lastSyncedAt != null) 'last_synced_at': lastSyncedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncCursorsCompanion copyWith({
    Value<String>? collection,
    Value<String?>? cursor,
    Value<DateTime>? lastSyncedAt,
    Value<int>? rowid,
  }) {
    return SyncCursorsCompanion(
      collection: collection ?? this.collection,
      cursor: cursor ?? this.cursor,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (collection.present) {
      map['collection'] = Variable<String>(collection.value);
    }
    if (cursor.present) {
      map['cursor'] = Variable<String>(cursor.value);
    }
    if (lastSyncedAt.present) {
      map['last_synced_at'] = Variable<int>(
        $SyncCursorsTable.$converterlastSyncedAt.toSql(lastSyncedAt.value),
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncCursorsCompanion(')
          ..write('collection: $collection, ')
          ..write('cursor: $cursor, ')
          ..write('lastSyncedAt: $lastSyncedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DrainLeaseTable extends DrainLease
    with TableInfo<$DrainLeaseTable, DrainLeaseData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DrainLeaseTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _holderMeta = const VerificationMeta('holder');
  @override
  late final GeneratedColumn<String> holder = GeneratedColumn<String>(
    'holder',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> expiresAt =
      GeneratedColumn<int>(
        'expires_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($DrainLeaseTable.$converterexpiresAt);
  @override
  List<GeneratedColumn> get $columns => [id, holder, expiresAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'drain_lease';
  @override
  VerificationContext validateIntegrity(
    Insertable<DrainLeaseData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('holder')) {
      context.handle(
        _holderMeta,
        holder.isAcceptableOrUnknown(data['holder']!, _holderMeta),
      );
    } else if (isInserting) {
      context.missing(_holderMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DrainLeaseData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DrainLeaseData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      holder: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}holder'],
      )!,
      expiresAt: $DrainLeaseTable.$converterexpiresAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}expires_at'],
        )!,
      ),
    );
  }

  @override
  $DrainLeaseTable createAlias(String alias) {
    return $DrainLeaseTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $converterexpiresAt =
      const EpochMillisConverter();
}

class DrainLeaseData extends DataClass implements Insertable<DrainLeaseData> {
  final int id;
  final String holder;
  final DateTime expiresAt;
  const DrainLeaseData({
    required this.id,
    required this.holder,
    required this.expiresAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['holder'] = Variable<String>(holder);
    {
      map['expires_at'] = Variable<int>(
        $DrainLeaseTable.$converterexpiresAt.toSql(expiresAt),
      );
    }
    return map;
  }

  DrainLeaseCompanion toCompanion(bool nullToAbsent) {
    return DrainLeaseCompanion(
      id: Value(id),
      holder: Value(holder),
      expiresAt: Value(expiresAt),
    );
  }

  factory DrainLeaseData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DrainLeaseData(
      id: serializer.fromJson<int>(json['id']),
      holder: serializer.fromJson<String>(json['holder']),
      expiresAt: serializer.fromJson<DateTime>(json['expiresAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'holder': serializer.toJson<String>(holder),
      'expiresAt': serializer.toJson<DateTime>(expiresAt),
    };
  }

  DrainLeaseData copyWith({int? id, String? holder, DateTime? expiresAt}) =>
      DrainLeaseData(
        id: id ?? this.id,
        holder: holder ?? this.holder,
        expiresAt: expiresAt ?? this.expiresAt,
      );
  DrainLeaseData copyWithCompanion(DrainLeaseCompanion data) {
    return DrainLeaseData(
      id: data.id.present ? data.id.value : this.id,
      holder: data.holder.present ? data.holder.value : this.holder,
      expiresAt: data.expiresAt.present ? data.expiresAt.value : this.expiresAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DrainLeaseData(')
          ..write('id: $id, ')
          ..write('holder: $holder, ')
          ..write('expiresAt: $expiresAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, holder, expiresAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DrainLeaseData &&
          other.id == this.id &&
          other.holder == this.holder &&
          other.expiresAt == this.expiresAt);
}

class DrainLeaseCompanion extends UpdateCompanion<DrainLeaseData> {
  final Value<int> id;
  final Value<String> holder;
  final Value<DateTime> expiresAt;
  const DrainLeaseCompanion({
    this.id = const Value.absent(),
    this.holder = const Value.absent(),
    this.expiresAt = const Value.absent(),
  });
  DrainLeaseCompanion.insert({
    this.id = const Value.absent(),
    required String holder,
    required DateTime expiresAt,
  }) : holder = Value(holder),
       expiresAt = Value(expiresAt);
  static Insertable<DrainLeaseData> custom({
    Expression<int>? id,
    Expression<String>? holder,
    Expression<int>? expiresAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (holder != null) 'holder': holder,
      if (expiresAt != null) 'expires_at': expiresAt,
    });
  }

  DrainLeaseCompanion copyWith({
    Value<int>? id,
    Value<String>? holder,
    Value<DateTime>? expiresAt,
  }) {
    return DrainLeaseCompanion(
      id: id ?? this.id,
      holder: holder ?? this.holder,
      expiresAt: expiresAt ?? this.expiresAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (holder.present) {
      map['holder'] = Variable<String>(holder.value);
    }
    if (expiresAt.present) {
      map['expires_at'] = Variable<int>(
        $DrainLeaseTable.$converterexpiresAt.toSql(expiresAt.value),
      );
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DrainLeaseCompanion(')
          ..write('id: $id, ')
          ..write('holder: $holder, ')
          ..write('expiresAt: $expiresAt')
          ..write(')'))
        .toString();
  }
}

abstract class _$SyncDatabase extends GeneratedDatabase {
  _$SyncDatabase(QueryExecutor e) : super(e);
  $SyncDatabaseManager get managers => $SyncDatabaseManager(this);
  late final $OutboxTable outbox = $OutboxTable(this);
  late final $EntityCacheTable entityCache = $EntityCacheTable(this);
  late final $SyncCursorsTable syncCursors = $SyncCursorsTable(this);
  late final $DrainLeaseTable drainLease = $DrainLeaseTable(this);
  late final Index outboxIdempotencyKey = Index(
    'outbox_idempotency_key',
    'CREATE UNIQUE INDEX outbox_idempotency_key ON outbox (idempotency_key)',
  );
  late final Index outboxEntity = Index(
    'outbox_entity',
    'CREATE INDEX outbox_entity ON outbox (collection, entity_id)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    outbox,
    entityCache,
    syncCursors,
    drainLease,
    outboxIdempotencyKey,
    outboxEntity,
  ];
}

typedef $$OutboxTableCreateCompanionBuilder =
    OutboxCompanion Function({
      Value<int> id,
      required String collection,
      required String entityId,
      required MutationOperation operation,
      required String payload,
      Value<int> attempts,
      required MutationState state,
      required DateTime createdAt,
      Value<String> idempotencyKey,
      Value<int?> baseVersion,
      Value<DateTime?> nextAttemptAt,
      Value<String?> failureCode,
      Value<String?> conflictSnapshot,
      Value<int> deferrals,
    });
typedef $$OutboxTableUpdateCompanionBuilder =
    OutboxCompanion Function({
      Value<int> id,
      Value<String> collection,
      Value<String> entityId,
      Value<MutationOperation> operation,
      Value<String> payload,
      Value<int> attempts,
      Value<MutationState> state,
      Value<DateTime> createdAt,
      Value<String> idempotencyKey,
      Value<int?> baseVersion,
      Value<DateTime?> nextAttemptAt,
      Value<String?> failureCode,
      Value<String?> conflictSnapshot,
      Value<int> deferrals,
    });

class $$OutboxTableFilterComposer
    extends Composer<_$SyncDatabase, $OutboxTable> {
  $$OutboxTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get collection => $composableBuilder(
    column: $table.collection,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<MutationOperation, MutationOperation, String>
  get operation => $composableBuilder(
    column: $table.operation,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<MutationState, MutationState, String>
  get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get createdAt =>
      $composableBuilder(
        column: $table.createdAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<String> get idempotencyKey => $composableBuilder(
    column: $table.idempotencyKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get baseVersion => $composableBuilder(
    column: $table.baseVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime?, DateTime, int> get nextAttemptAt =>
      $composableBuilder(
        column: $table.nextAttemptAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<String> get failureCode => $composableBuilder(
    column: $table.failureCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get conflictSnapshot => $composableBuilder(
    column: $table.conflictSnapshot,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deferrals => $composableBuilder(
    column: $table.deferrals,
    builder: (column) => ColumnFilters(column),
  );
}

class $$OutboxTableOrderingComposer
    extends Composer<_$SyncDatabase, $OutboxTable> {
  $$OutboxTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get collection => $composableBuilder(
    column: $table.collection,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get operation => $composableBuilder(
    column: $table.operation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get idempotencyKey => $composableBuilder(
    column: $table.idempotencyKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get baseVersion => $composableBuilder(
    column: $table.baseVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get nextAttemptAt => $composableBuilder(
    column: $table.nextAttemptAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get failureCode => $composableBuilder(
    column: $table.failureCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get conflictSnapshot => $composableBuilder(
    column: $table.conflictSnapshot,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deferrals => $composableBuilder(
    column: $table.deferrals,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$OutboxTableAnnotationComposer
    extends Composer<_$SyncDatabase, $OutboxTable> {
  $$OutboxTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get collection => $composableBuilder(
    column: $table.collection,
    builder: (column) => column,
  );

  GeneratedColumn<String> get entityId =>
      $composableBuilder(column: $table.entityId, builder: (column) => column);

  GeneratedColumnWithTypeConverter<MutationOperation, String> get operation =>
      $composableBuilder(column: $table.operation, builder: (column) => column);

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);

  GeneratedColumn<int> get attempts =>
      $composableBuilder(column: $table.attempts, builder: (column) => column);

  GeneratedColumnWithTypeConverter<MutationState, String> get state =>
      $composableBuilder(column: $table.state, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get idempotencyKey => $composableBuilder(
    column: $table.idempotencyKey,
    builder: (column) => column,
  );

  GeneratedColumn<int> get baseVersion => $composableBuilder(
    column: $table.baseVersion,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<DateTime?, int> get nextAttemptAt =>
      $composableBuilder(
        column: $table.nextAttemptAt,
        builder: (column) => column,
      );

  GeneratedColumn<String> get failureCode => $composableBuilder(
    column: $table.failureCode,
    builder: (column) => column,
  );

  GeneratedColumn<String> get conflictSnapshot => $composableBuilder(
    column: $table.conflictSnapshot,
    builder: (column) => column,
  );

  GeneratedColumn<int> get deferrals =>
      $composableBuilder(column: $table.deferrals, builder: (column) => column);
}

class $$OutboxTableTableManager
    extends
        RootTableManager<
          _$SyncDatabase,
          $OutboxTable,
          OutboxRow,
          $$OutboxTableFilterComposer,
          $$OutboxTableOrderingComposer,
          $$OutboxTableAnnotationComposer,
          $$OutboxTableCreateCompanionBuilder,
          $$OutboxTableUpdateCompanionBuilder,
          (OutboxRow, BaseReferences<_$SyncDatabase, $OutboxTable, OutboxRow>),
          OutboxRow,
          PrefetchHooks Function()
        > {
  $$OutboxTableTableManager(_$SyncDatabase db, $OutboxTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OutboxTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OutboxTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OutboxTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> collection = const Value.absent(),
                Value<String> entityId = const Value.absent(),
                Value<MutationOperation> operation = const Value.absent(),
                Value<String> payload = const Value.absent(),
                Value<int> attempts = const Value.absent(),
                Value<MutationState> state = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<String> idempotencyKey = const Value.absent(),
                Value<int?> baseVersion = const Value.absent(),
                Value<DateTime?> nextAttemptAt = const Value.absent(),
                Value<String?> failureCode = const Value.absent(),
                Value<String?> conflictSnapshot = const Value.absent(),
                Value<int> deferrals = const Value.absent(),
              }) => OutboxCompanion(
                id: id,
                collection: collection,
                entityId: entityId,
                operation: operation,
                payload: payload,
                attempts: attempts,
                state: state,
                createdAt: createdAt,
                idempotencyKey: idempotencyKey,
                baseVersion: baseVersion,
                nextAttemptAt: nextAttemptAt,
                failureCode: failureCode,
                conflictSnapshot: conflictSnapshot,
                deferrals: deferrals,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String collection,
                required String entityId,
                required MutationOperation operation,
                required String payload,
                Value<int> attempts = const Value.absent(),
                required MutationState state,
                required DateTime createdAt,
                Value<String> idempotencyKey = const Value.absent(),
                Value<int?> baseVersion = const Value.absent(),
                Value<DateTime?> nextAttemptAt = const Value.absent(),
                Value<String?> failureCode = const Value.absent(),
                Value<String?> conflictSnapshot = const Value.absent(),
                Value<int> deferrals = const Value.absent(),
              }) => OutboxCompanion.insert(
                id: id,
                collection: collection,
                entityId: entityId,
                operation: operation,
                payload: payload,
                attempts: attempts,
                state: state,
                createdAt: createdAt,
                idempotencyKey: idempotencyKey,
                baseVersion: baseVersion,
                nextAttemptAt: nextAttemptAt,
                failureCode: failureCode,
                conflictSnapshot: conflictSnapshot,
                deferrals: deferrals,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$OutboxTableProcessedTableManager =
    ProcessedTableManager<
      _$SyncDatabase,
      $OutboxTable,
      OutboxRow,
      $$OutboxTableFilterComposer,
      $$OutboxTableOrderingComposer,
      $$OutboxTableAnnotationComposer,
      $$OutboxTableCreateCompanionBuilder,
      $$OutboxTableUpdateCompanionBuilder,
      (OutboxRow, BaseReferences<_$SyncDatabase, $OutboxTable, OutboxRow>),
      OutboxRow,
      PrefetchHooks Function()
    >;
typedef $$EntityCacheTableCreateCompanionBuilder =
    EntityCacheCompanion Function({
      required String collection,
      required String entityId,
      required String data,
      Value<String?> base,
      Value<int?> version,
      Value<bool> dirty,
      Value<bool> deleted,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$EntityCacheTableUpdateCompanionBuilder =
    EntityCacheCompanion Function({
      Value<String> collection,
      Value<String> entityId,
      Value<String> data,
      Value<String?> base,
      Value<int?> version,
      Value<bool> dirty,
      Value<bool> deleted,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$EntityCacheTableFilterComposer
    extends Composer<_$SyncDatabase, $EntityCacheTable> {
  $$EntityCacheTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get collection => $composableBuilder(
    column: $table.collection,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get data => $composableBuilder(
    column: $table.data,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get base => $composableBuilder(
    column: $table.base,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get updatedAt =>
      $composableBuilder(
        column: $table.updatedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );
}

class $$EntityCacheTableOrderingComposer
    extends Composer<_$SyncDatabase, $EntityCacheTable> {
  $$EntityCacheTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get collection => $composableBuilder(
    column: $table.collection,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get data => $composableBuilder(
    column: $table.data,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get base => $composableBuilder(
    column: $table.base,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$EntityCacheTableAnnotationComposer
    extends Composer<_$SyncDatabase, $EntityCacheTable> {
  $$EntityCacheTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get collection => $composableBuilder(
    column: $table.collection,
    builder: (column) => column,
  );

  GeneratedColumn<String> get entityId =>
      $composableBuilder(column: $table.entityId, builder: (column) => column);

  GeneratedColumn<String> get data =>
      $composableBuilder(column: $table.data, builder: (column) => column);

  GeneratedColumn<String> get base =>
      $composableBuilder(column: $table.base, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<bool> get dirty =>
      $composableBuilder(column: $table.dirty, builder: (column) => column);

  GeneratedColumn<bool> get deleted =>
      $composableBuilder(column: $table.deleted, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$EntityCacheTableTableManager
    extends
        RootTableManager<
          _$SyncDatabase,
          $EntityCacheTable,
          EntityRow,
          $$EntityCacheTableFilterComposer,
          $$EntityCacheTableOrderingComposer,
          $$EntityCacheTableAnnotationComposer,
          $$EntityCacheTableCreateCompanionBuilder,
          $$EntityCacheTableUpdateCompanionBuilder,
          (
            EntityRow,
            BaseReferences<_$SyncDatabase, $EntityCacheTable, EntityRow>,
          ),
          EntityRow,
          PrefetchHooks Function()
        > {
  $$EntityCacheTableTableManager(_$SyncDatabase db, $EntityCacheTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$EntityCacheTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$EntityCacheTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$EntityCacheTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> collection = const Value.absent(),
                Value<String> entityId = const Value.absent(),
                Value<String> data = const Value.absent(),
                Value<String?> base = const Value.absent(),
                Value<int?> version = const Value.absent(),
                Value<bool> dirty = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EntityCacheCompanion(
                collection: collection,
                entityId: entityId,
                data: data,
                base: base,
                version: version,
                dirty: dirty,
                deleted: deleted,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String collection,
                required String entityId,
                required String data,
                Value<String?> base = const Value.absent(),
                Value<int?> version = const Value.absent(),
                Value<bool> dirty = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => EntityCacheCompanion.insert(
                collection: collection,
                entityId: entityId,
                data: data,
                base: base,
                version: version,
                dirty: dirty,
                deleted: deleted,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$EntityCacheTableProcessedTableManager =
    ProcessedTableManager<
      _$SyncDatabase,
      $EntityCacheTable,
      EntityRow,
      $$EntityCacheTableFilterComposer,
      $$EntityCacheTableOrderingComposer,
      $$EntityCacheTableAnnotationComposer,
      $$EntityCacheTableCreateCompanionBuilder,
      $$EntityCacheTableUpdateCompanionBuilder,
      (EntityRow, BaseReferences<_$SyncDatabase, $EntityCacheTable, EntityRow>),
      EntityRow,
      PrefetchHooks Function()
    >;
typedef $$SyncCursorsTableCreateCompanionBuilder =
    SyncCursorsCompanion Function({
      required String collection,
      Value<String?> cursor,
      required DateTime lastSyncedAt,
      Value<int> rowid,
    });
typedef $$SyncCursorsTableUpdateCompanionBuilder =
    SyncCursorsCompanion Function({
      Value<String> collection,
      Value<String?> cursor,
      Value<DateTime> lastSyncedAt,
      Value<int> rowid,
    });

class $$SyncCursorsTableFilterComposer
    extends Composer<_$SyncDatabase, $SyncCursorsTable> {
  $$SyncCursorsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get collection => $composableBuilder(
    column: $table.collection,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cursor => $composableBuilder(
    column: $table.cursor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get lastSyncedAt =>
      $composableBuilder(
        column: $table.lastSyncedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );
}

class $$SyncCursorsTableOrderingComposer
    extends Composer<_$SyncDatabase, $SyncCursorsTable> {
  $$SyncCursorsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get collection => $composableBuilder(
    column: $table.collection,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cursor => $composableBuilder(
    column: $table.cursor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastSyncedAt => $composableBuilder(
    column: $table.lastSyncedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncCursorsTableAnnotationComposer
    extends Composer<_$SyncDatabase, $SyncCursorsTable> {
  $$SyncCursorsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get collection => $composableBuilder(
    column: $table.collection,
    builder: (column) => column,
  );

  GeneratedColumn<String> get cursor =>
      $composableBuilder(column: $table.cursor, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get lastSyncedAt =>
      $composableBuilder(
        column: $table.lastSyncedAt,
        builder: (column) => column,
      );
}

class $$SyncCursorsTableTableManager
    extends
        RootTableManager<
          _$SyncDatabase,
          $SyncCursorsTable,
          SyncCursor,
          $$SyncCursorsTableFilterComposer,
          $$SyncCursorsTableOrderingComposer,
          $$SyncCursorsTableAnnotationComposer,
          $$SyncCursorsTableCreateCompanionBuilder,
          $$SyncCursorsTableUpdateCompanionBuilder,
          (
            SyncCursor,
            BaseReferences<_$SyncDatabase, $SyncCursorsTable, SyncCursor>,
          ),
          SyncCursor,
          PrefetchHooks Function()
        > {
  $$SyncCursorsTableTableManager(_$SyncDatabase db, $SyncCursorsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncCursorsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncCursorsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncCursorsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> collection = const Value.absent(),
                Value<String?> cursor = const Value.absent(),
                Value<DateTime> lastSyncedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncCursorsCompanion(
                collection: collection,
                cursor: cursor,
                lastSyncedAt: lastSyncedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String collection,
                Value<String?> cursor = const Value.absent(),
                required DateTime lastSyncedAt,
                Value<int> rowid = const Value.absent(),
              }) => SyncCursorsCompanion.insert(
                collection: collection,
                cursor: cursor,
                lastSyncedAt: lastSyncedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncCursorsTableProcessedTableManager =
    ProcessedTableManager<
      _$SyncDatabase,
      $SyncCursorsTable,
      SyncCursor,
      $$SyncCursorsTableFilterComposer,
      $$SyncCursorsTableOrderingComposer,
      $$SyncCursorsTableAnnotationComposer,
      $$SyncCursorsTableCreateCompanionBuilder,
      $$SyncCursorsTableUpdateCompanionBuilder,
      (
        SyncCursor,
        BaseReferences<_$SyncDatabase, $SyncCursorsTable, SyncCursor>,
      ),
      SyncCursor,
      PrefetchHooks Function()
    >;
typedef $$DrainLeaseTableCreateCompanionBuilder =
    DrainLeaseCompanion Function({
      Value<int> id,
      required String holder,
      required DateTime expiresAt,
    });
typedef $$DrainLeaseTableUpdateCompanionBuilder =
    DrainLeaseCompanion Function({
      Value<int> id,
      Value<String> holder,
      Value<DateTime> expiresAt,
    });

class $$DrainLeaseTableFilterComposer
    extends Composer<_$SyncDatabase, $DrainLeaseTable> {
  $$DrainLeaseTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get holder => $composableBuilder(
    column: $table.holder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get expiresAt =>
      $composableBuilder(
        column: $table.expiresAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );
}

class $$DrainLeaseTableOrderingComposer
    extends Composer<_$SyncDatabase, $DrainLeaseTable> {
  $$DrainLeaseTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get holder => $composableBuilder(
    column: $table.holder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get expiresAt => $composableBuilder(
    column: $table.expiresAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DrainLeaseTableAnnotationComposer
    extends Composer<_$SyncDatabase, $DrainLeaseTable> {
  $$DrainLeaseTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get holder =>
      $composableBuilder(column: $table.holder, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get expiresAt =>
      $composableBuilder(column: $table.expiresAt, builder: (column) => column);
}

class $$DrainLeaseTableTableManager
    extends
        RootTableManager<
          _$SyncDatabase,
          $DrainLeaseTable,
          DrainLeaseData,
          $$DrainLeaseTableFilterComposer,
          $$DrainLeaseTableOrderingComposer,
          $$DrainLeaseTableAnnotationComposer,
          $$DrainLeaseTableCreateCompanionBuilder,
          $$DrainLeaseTableUpdateCompanionBuilder,
          (
            DrainLeaseData,
            BaseReferences<_$SyncDatabase, $DrainLeaseTable, DrainLeaseData>,
          ),
          DrainLeaseData,
          PrefetchHooks Function()
        > {
  $$DrainLeaseTableTableManager(_$SyncDatabase db, $DrainLeaseTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DrainLeaseTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DrainLeaseTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DrainLeaseTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> holder = const Value.absent(),
                Value<DateTime> expiresAt = const Value.absent(),
              }) => DrainLeaseCompanion(
                id: id,
                holder: holder,
                expiresAt: expiresAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String holder,
                required DateTime expiresAt,
              }) => DrainLeaseCompanion.insert(
                id: id,
                holder: holder,
                expiresAt: expiresAt,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DrainLeaseTableProcessedTableManager =
    ProcessedTableManager<
      _$SyncDatabase,
      $DrainLeaseTable,
      DrainLeaseData,
      $$DrainLeaseTableFilterComposer,
      $$DrainLeaseTableOrderingComposer,
      $$DrainLeaseTableAnnotationComposer,
      $$DrainLeaseTableCreateCompanionBuilder,
      $$DrainLeaseTableUpdateCompanionBuilder,
      (
        DrainLeaseData,
        BaseReferences<_$SyncDatabase, $DrainLeaseTable, DrainLeaseData>,
      ),
      DrainLeaseData,
      PrefetchHooks Function()
    >;

class $SyncDatabaseManager {
  final _$SyncDatabase _db;
  $SyncDatabaseManager(this._db);
  $$OutboxTableTableManager get outbox =>
      $$OutboxTableTableManager(_db, _db.outbox);
  $$EntityCacheTableTableManager get entityCache =>
      $$EntityCacheTableTableManager(_db, _db.entityCache);
  $$SyncCursorsTableTableManager get syncCursors =>
      $$SyncCursorsTableTableManager(_db, _db.syncCursors);
  $$DrainLeaseTableTableManager get drainLease =>
      $$DrainLeaseTableTableManager(_db, _db.drainLease);
}
