// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'meta_database.dart';

// ignore_for_file: type=lint
class $VaultMetaTableTable extends VaultMetaTable
    with TableInfo<$VaultMetaTableTable, VaultMetaRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $VaultMetaTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _formatVersionMeta = const VerificationMeta(
    'formatVersion',
  );
  @override
  late final GeneratedColumn<int> formatVersion = GeneratedColumn<int>(
    'format_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _vaultIdMeta = const VerificationMeta(
    'vaultId',
  );
  @override
  late final GeneratedColumn<String> vaultId = GeneratedColumn<String>(
    'vault_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kdfSaltMeta = const VerificationMeta(
    'kdfSalt',
  );
  @override
  late final GeneratedColumn<Uint8List> kdfSalt = GeneratedColumn<Uint8List>(
    'kdf_salt',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kdfParamsMeta = const VerificationMeta(
    'kdfParams',
  );
  @override
  late final GeneratedColumn<String> kdfParams = GeneratedColumn<String>(
    'kdf_params',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _wrappedKeyMasterMeta = const VerificationMeta(
    'wrappedKeyMaster',
  );
  @override
  late final GeneratedColumn<Uint8List> wrappedKeyMaster =
      GeneratedColumn<Uint8List>(
        'wrapped_key_master',
        aliasedName,
        false,
        type: DriftSqlType.blob,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _wrappedKeyRecoveryMeta =
      const VerificationMeta('wrappedKeyRecovery');
  @override
  late final GeneratedColumn<Uint8List> wrappedKeyRecovery =
      GeneratedColumn<Uint8List>(
        'wrapped_key_recovery',
        aliasedName,
        false,
        type: DriftSqlType.blob,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _biometricsEnabledMeta = const VerificationMeta(
    'biometricsEnabled',
  );
  @override
  late final GeneratedColumn<bool> biometricsEnabled = GeneratedColumn<bool>(
    'biometrics_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("biometrics_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    formatVersion,
    vaultId,
    kdfSalt,
    kdfParams,
    wrappedKeyMaster,
    wrappedKeyRecovery,
    biometricsEnabled,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'vault_meta';
  @override
  VerificationContext validateIntegrity(
    Insertable<VaultMetaRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('format_version')) {
      context.handle(
        _formatVersionMeta,
        formatVersion.isAcceptableOrUnknown(
          data['format_version']!,
          _formatVersionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_formatVersionMeta);
    }
    if (data.containsKey('vault_id')) {
      context.handle(
        _vaultIdMeta,
        vaultId.isAcceptableOrUnknown(data['vault_id']!, _vaultIdMeta),
      );
    } else if (isInserting) {
      context.missing(_vaultIdMeta);
    }
    if (data.containsKey('kdf_salt')) {
      context.handle(
        _kdfSaltMeta,
        kdfSalt.isAcceptableOrUnknown(data['kdf_salt']!, _kdfSaltMeta),
      );
    } else if (isInserting) {
      context.missing(_kdfSaltMeta);
    }
    if (data.containsKey('kdf_params')) {
      context.handle(
        _kdfParamsMeta,
        kdfParams.isAcceptableOrUnknown(data['kdf_params']!, _kdfParamsMeta),
      );
    } else if (isInserting) {
      context.missing(_kdfParamsMeta);
    }
    if (data.containsKey('wrapped_key_master')) {
      context.handle(
        _wrappedKeyMasterMeta,
        wrappedKeyMaster.isAcceptableOrUnknown(
          data['wrapped_key_master']!,
          _wrappedKeyMasterMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_wrappedKeyMasterMeta);
    }
    if (data.containsKey('wrapped_key_recovery')) {
      context.handle(
        _wrappedKeyRecoveryMeta,
        wrappedKeyRecovery.isAcceptableOrUnknown(
          data['wrapped_key_recovery']!,
          _wrappedKeyRecoveryMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_wrappedKeyRecoveryMeta);
    }
    if (data.containsKey('biometrics_enabled')) {
      context.handle(
        _biometricsEnabledMeta,
        biometricsEnabled.isAcceptableOrUnknown(
          data['biometrics_enabled']!,
          _biometricsEnabledMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  VaultMetaRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return VaultMetaRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      formatVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}format_version'],
      )!,
      vaultId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}vault_id'],
      )!,
      kdfSalt: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}kdf_salt'],
      )!,
      kdfParams: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kdf_params'],
      )!,
      wrappedKeyMaster: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}wrapped_key_master'],
      )!,
      wrappedKeyRecovery: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}wrapped_key_recovery'],
      )!,
      biometricsEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}biometrics_enabled'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $VaultMetaTableTable createAlias(String alias) {
    return $VaultMetaTableTable(attachedDatabase, alias);
  }
}

class VaultMetaRow extends DataClass implements Insertable<VaultMetaRow> {
  final int id;
  final int formatVersion;
  final String vaultId;
  final Uint8List kdfSalt;

  /// JSON from `KdfParams.toJson()`.
  final String kdfParams;

  /// `WrappedKey.toBytes()` of the vault key under the master key.
  final Uint8List wrappedKeyMaster;

  /// `WrappedKey.toBytes()` of the vault key under the recovery key.
  final Uint8List wrappedKeyRecovery;
  final bool biometricsEnabled;
  final DateTime createdAt;
  const VaultMetaRow({
    required this.id,
    required this.formatVersion,
    required this.vaultId,
    required this.kdfSalt,
    required this.kdfParams,
    required this.wrappedKeyMaster,
    required this.wrappedKeyRecovery,
    required this.biometricsEnabled,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['format_version'] = Variable<int>(formatVersion);
    map['vault_id'] = Variable<String>(vaultId);
    map['kdf_salt'] = Variable<Uint8List>(kdfSalt);
    map['kdf_params'] = Variable<String>(kdfParams);
    map['wrapped_key_master'] = Variable<Uint8List>(wrappedKeyMaster);
    map['wrapped_key_recovery'] = Variable<Uint8List>(wrappedKeyRecovery);
    map['biometrics_enabled'] = Variable<bool>(biometricsEnabled);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  VaultMetaTableCompanion toCompanion(bool nullToAbsent) {
    return VaultMetaTableCompanion(
      id: Value(id),
      formatVersion: Value(formatVersion),
      vaultId: Value(vaultId),
      kdfSalt: Value(kdfSalt),
      kdfParams: Value(kdfParams),
      wrappedKeyMaster: Value(wrappedKeyMaster),
      wrappedKeyRecovery: Value(wrappedKeyRecovery),
      biometricsEnabled: Value(biometricsEnabled),
      createdAt: Value(createdAt),
    );
  }

  factory VaultMetaRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return VaultMetaRow(
      id: serializer.fromJson<int>(json['id']),
      formatVersion: serializer.fromJson<int>(json['formatVersion']),
      vaultId: serializer.fromJson<String>(json['vaultId']),
      kdfSalt: serializer.fromJson<Uint8List>(json['kdfSalt']),
      kdfParams: serializer.fromJson<String>(json['kdfParams']),
      wrappedKeyMaster: serializer.fromJson<Uint8List>(
        json['wrappedKeyMaster'],
      ),
      wrappedKeyRecovery: serializer.fromJson<Uint8List>(
        json['wrappedKeyRecovery'],
      ),
      biometricsEnabled: serializer.fromJson<bool>(json['biometricsEnabled']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'formatVersion': serializer.toJson<int>(formatVersion),
      'vaultId': serializer.toJson<String>(vaultId),
      'kdfSalt': serializer.toJson<Uint8List>(kdfSalt),
      'kdfParams': serializer.toJson<String>(kdfParams),
      'wrappedKeyMaster': serializer.toJson<Uint8List>(wrappedKeyMaster),
      'wrappedKeyRecovery': serializer.toJson<Uint8List>(wrappedKeyRecovery),
      'biometricsEnabled': serializer.toJson<bool>(biometricsEnabled),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  VaultMetaRow copyWith({
    int? id,
    int? formatVersion,
    String? vaultId,
    Uint8List? kdfSalt,
    String? kdfParams,
    Uint8List? wrappedKeyMaster,
    Uint8List? wrappedKeyRecovery,
    bool? biometricsEnabled,
    DateTime? createdAt,
  }) => VaultMetaRow(
    id: id ?? this.id,
    formatVersion: formatVersion ?? this.formatVersion,
    vaultId: vaultId ?? this.vaultId,
    kdfSalt: kdfSalt ?? this.kdfSalt,
    kdfParams: kdfParams ?? this.kdfParams,
    wrappedKeyMaster: wrappedKeyMaster ?? this.wrappedKeyMaster,
    wrappedKeyRecovery: wrappedKeyRecovery ?? this.wrappedKeyRecovery,
    biometricsEnabled: biometricsEnabled ?? this.biometricsEnabled,
    createdAt: createdAt ?? this.createdAt,
  );
  VaultMetaRow copyWithCompanion(VaultMetaTableCompanion data) {
    return VaultMetaRow(
      id: data.id.present ? data.id.value : this.id,
      formatVersion: data.formatVersion.present
          ? data.formatVersion.value
          : this.formatVersion,
      vaultId: data.vaultId.present ? data.vaultId.value : this.vaultId,
      kdfSalt: data.kdfSalt.present ? data.kdfSalt.value : this.kdfSalt,
      kdfParams: data.kdfParams.present ? data.kdfParams.value : this.kdfParams,
      wrappedKeyMaster: data.wrappedKeyMaster.present
          ? data.wrappedKeyMaster.value
          : this.wrappedKeyMaster,
      wrappedKeyRecovery: data.wrappedKeyRecovery.present
          ? data.wrappedKeyRecovery.value
          : this.wrappedKeyRecovery,
      biometricsEnabled: data.biometricsEnabled.present
          ? data.biometricsEnabled.value
          : this.biometricsEnabled,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('VaultMetaRow(')
          ..write('id: $id, ')
          ..write('formatVersion: $formatVersion, ')
          ..write('vaultId: $vaultId, ')
          ..write('kdfSalt: $kdfSalt, ')
          ..write('kdfParams: $kdfParams, ')
          ..write('wrappedKeyMaster: $wrappedKeyMaster, ')
          ..write('wrappedKeyRecovery: $wrappedKeyRecovery, ')
          ..write('biometricsEnabled: $biometricsEnabled, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    formatVersion,
    vaultId,
    $driftBlobEquality.hash(kdfSalt),
    kdfParams,
    $driftBlobEquality.hash(wrappedKeyMaster),
    $driftBlobEquality.hash(wrappedKeyRecovery),
    biometricsEnabled,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is VaultMetaRow &&
          other.id == this.id &&
          other.formatVersion == this.formatVersion &&
          other.vaultId == this.vaultId &&
          $driftBlobEquality.equals(other.kdfSalt, this.kdfSalt) &&
          other.kdfParams == this.kdfParams &&
          $driftBlobEquality.equals(
            other.wrappedKeyMaster,
            this.wrappedKeyMaster,
          ) &&
          $driftBlobEquality.equals(
            other.wrappedKeyRecovery,
            this.wrappedKeyRecovery,
          ) &&
          other.biometricsEnabled == this.biometricsEnabled &&
          other.createdAt == this.createdAt);
}

class VaultMetaTableCompanion extends UpdateCompanion<VaultMetaRow> {
  final Value<int> id;
  final Value<int> formatVersion;
  final Value<String> vaultId;
  final Value<Uint8List> kdfSalt;
  final Value<String> kdfParams;
  final Value<Uint8List> wrappedKeyMaster;
  final Value<Uint8List> wrappedKeyRecovery;
  final Value<bool> biometricsEnabled;
  final Value<DateTime> createdAt;
  const VaultMetaTableCompanion({
    this.id = const Value.absent(),
    this.formatVersion = const Value.absent(),
    this.vaultId = const Value.absent(),
    this.kdfSalt = const Value.absent(),
    this.kdfParams = const Value.absent(),
    this.wrappedKeyMaster = const Value.absent(),
    this.wrappedKeyRecovery = const Value.absent(),
    this.biometricsEnabled = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  VaultMetaTableCompanion.insert({
    this.id = const Value.absent(),
    required int formatVersion,
    required String vaultId,
    required Uint8List kdfSalt,
    required String kdfParams,
    required Uint8List wrappedKeyMaster,
    required Uint8List wrappedKeyRecovery,
    this.biometricsEnabled = const Value.absent(),
    required DateTime createdAt,
  }) : formatVersion = Value(formatVersion),
       vaultId = Value(vaultId),
       kdfSalt = Value(kdfSalt),
       kdfParams = Value(kdfParams),
       wrappedKeyMaster = Value(wrappedKeyMaster),
       wrappedKeyRecovery = Value(wrappedKeyRecovery),
       createdAt = Value(createdAt);
  static Insertable<VaultMetaRow> custom({
    Expression<int>? id,
    Expression<int>? formatVersion,
    Expression<String>? vaultId,
    Expression<Uint8List>? kdfSalt,
    Expression<String>? kdfParams,
    Expression<Uint8List>? wrappedKeyMaster,
    Expression<Uint8List>? wrappedKeyRecovery,
    Expression<bool>? biometricsEnabled,
    Expression<DateTime>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (formatVersion != null) 'format_version': formatVersion,
      if (vaultId != null) 'vault_id': vaultId,
      if (kdfSalt != null) 'kdf_salt': kdfSalt,
      if (kdfParams != null) 'kdf_params': kdfParams,
      if (wrappedKeyMaster != null) 'wrapped_key_master': wrappedKeyMaster,
      if (wrappedKeyRecovery != null)
        'wrapped_key_recovery': wrappedKeyRecovery,
      if (biometricsEnabled != null) 'biometrics_enabled': biometricsEnabled,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  VaultMetaTableCompanion copyWith({
    Value<int>? id,
    Value<int>? formatVersion,
    Value<String>? vaultId,
    Value<Uint8List>? kdfSalt,
    Value<String>? kdfParams,
    Value<Uint8List>? wrappedKeyMaster,
    Value<Uint8List>? wrappedKeyRecovery,
    Value<bool>? biometricsEnabled,
    Value<DateTime>? createdAt,
  }) {
    return VaultMetaTableCompanion(
      id: id ?? this.id,
      formatVersion: formatVersion ?? this.formatVersion,
      vaultId: vaultId ?? this.vaultId,
      kdfSalt: kdfSalt ?? this.kdfSalt,
      kdfParams: kdfParams ?? this.kdfParams,
      wrappedKeyMaster: wrappedKeyMaster ?? this.wrappedKeyMaster,
      wrappedKeyRecovery: wrappedKeyRecovery ?? this.wrappedKeyRecovery,
      biometricsEnabled: biometricsEnabled ?? this.biometricsEnabled,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (formatVersion.present) {
      map['format_version'] = Variable<int>(formatVersion.value);
    }
    if (vaultId.present) {
      map['vault_id'] = Variable<String>(vaultId.value);
    }
    if (kdfSalt.present) {
      map['kdf_salt'] = Variable<Uint8List>(kdfSalt.value);
    }
    if (kdfParams.present) {
      map['kdf_params'] = Variable<String>(kdfParams.value);
    }
    if (wrappedKeyMaster.present) {
      map['wrapped_key_master'] = Variable<Uint8List>(wrappedKeyMaster.value);
    }
    if (wrappedKeyRecovery.present) {
      map['wrapped_key_recovery'] = Variable<Uint8List>(
        wrappedKeyRecovery.value,
      );
    }
    if (biometricsEnabled.present) {
      map['biometrics_enabled'] = Variable<bool>(biometricsEnabled.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('VaultMetaTableCompanion(')
          ..write('id: $id, ')
          ..write('formatVersion: $formatVersion, ')
          ..write('vaultId: $vaultId, ')
          ..write('kdfSalt: $kdfSalt, ')
          ..write('kdfParams: $kdfParams, ')
          ..write('wrappedKeyMaster: $wrappedKeyMaster, ')
          ..write('wrappedKeyRecovery: $wrappedKeyRecovery, ')
          ..write('biometricsEnabled: $biometricsEnabled, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

class $SettingsTableTable extends SettingsTable
    with TableInfo<$SettingsTableTable, SettingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SettingsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<SettingRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  SettingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SettingRow(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $SettingsTableTable createAlias(String alias) {
    return $SettingsTableTable(attachedDatabase, alias);
  }
}

class SettingRow extends DataClass implements Insertable<SettingRow> {
  final String key;
  final String value;
  const SettingRow({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  SettingsTableCompanion toCompanion(bool nullToAbsent) {
    return SettingsTableCompanion(key: Value(key), value: Value(value));
  }

  factory SettingRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SettingRow(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  SettingRow copyWith({String? key, String? value}) =>
      SettingRow(key: key ?? this.key, value: value ?? this.value);
  SettingRow copyWithCompanion(SettingsTableCompanion data) {
    return SettingRow(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SettingRow(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SettingRow &&
          other.key == this.key &&
          other.value == this.value);
}

class SettingsTableCompanion extends UpdateCompanion<SettingRow> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const SettingsTableCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SettingsTableCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<SettingRow> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SettingsTableCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return SettingsTableCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SettingsTableCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$MetaDatabase extends GeneratedDatabase {
  _$MetaDatabase(QueryExecutor e) : super(e);
  $MetaDatabaseManager get managers => $MetaDatabaseManager(this);
  late final $VaultMetaTableTable vaultMetaTable = $VaultMetaTableTable(this);
  late final $SettingsTableTable settingsTable = $SettingsTableTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    vaultMetaTable,
    settingsTable,
  ];
  @override
  DriftDatabaseOptions get options =>
      const DriftDatabaseOptions(storeDateTimeAsText: true);
}

typedef $$VaultMetaTableTableCreateCompanionBuilder =
    VaultMetaTableCompanion Function({
      Value<int> id,
      required int formatVersion,
      required String vaultId,
      required Uint8List kdfSalt,
      required String kdfParams,
      required Uint8List wrappedKeyMaster,
      required Uint8List wrappedKeyRecovery,
      Value<bool> biometricsEnabled,
      required DateTime createdAt,
    });
typedef $$VaultMetaTableTableUpdateCompanionBuilder =
    VaultMetaTableCompanion Function({
      Value<int> id,
      Value<int> formatVersion,
      Value<String> vaultId,
      Value<Uint8List> kdfSalt,
      Value<String> kdfParams,
      Value<Uint8List> wrappedKeyMaster,
      Value<Uint8List> wrappedKeyRecovery,
      Value<bool> biometricsEnabled,
      Value<DateTime> createdAt,
    });

class $$VaultMetaTableTableFilterComposer
    extends Composer<_$MetaDatabase, $VaultMetaTableTable> {
  $$VaultMetaTableTableFilterComposer({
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

  ColumnFilters<int> get formatVersion => $composableBuilder(
    column: $table.formatVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get vaultId => $composableBuilder(
    column: $table.vaultId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get kdfSalt => $composableBuilder(
    column: $table.kdfSalt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kdfParams => $composableBuilder(
    column: $table.kdfParams,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get wrappedKeyMaster => $composableBuilder(
    column: $table.wrappedKeyMaster,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get wrappedKeyRecovery => $composableBuilder(
    column: $table.wrappedKeyRecovery,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get biometricsEnabled => $composableBuilder(
    column: $table.biometricsEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$VaultMetaTableTableOrderingComposer
    extends Composer<_$MetaDatabase, $VaultMetaTableTable> {
  $$VaultMetaTableTableOrderingComposer({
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

  ColumnOrderings<int> get formatVersion => $composableBuilder(
    column: $table.formatVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get vaultId => $composableBuilder(
    column: $table.vaultId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get kdfSalt => $composableBuilder(
    column: $table.kdfSalt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kdfParams => $composableBuilder(
    column: $table.kdfParams,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get wrappedKeyMaster => $composableBuilder(
    column: $table.wrappedKeyMaster,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get wrappedKeyRecovery => $composableBuilder(
    column: $table.wrappedKeyRecovery,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get biometricsEnabled => $composableBuilder(
    column: $table.biometricsEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$VaultMetaTableTableAnnotationComposer
    extends Composer<_$MetaDatabase, $VaultMetaTableTable> {
  $$VaultMetaTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get formatVersion => $composableBuilder(
    column: $table.formatVersion,
    builder: (column) => column,
  );

  GeneratedColumn<String> get vaultId =>
      $composableBuilder(column: $table.vaultId, builder: (column) => column);

  GeneratedColumn<Uint8List> get kdfSalt =>
      $composableBuilder(column: $table.kdfSalt, builder: (column) => column);

  GeneratedColumn<String> get kdfParams =>
      $composableBuilder(column: $table.kdfParams, builder: (column) => column);

  GeneratedColumn<Uint8List> get wrappedKeyMaster => $composableBuilder(
    column: $table.wrappedKeyMaster,
    builder: (column) => column,
  );

  GeneratedColumn<Uint8List> get wrappedKeyRecovery => $composableBuilder(
    column: $table.wrappedKeyRecovery,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get biometricsEnabled => $composableBuilder(
    column: $table.biometricsEnabled,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$VaultMetaTableTableTableManager
    extends
        RootTableManager<
          _$MetaDatabase,
          $VaultMetaTableTable,
          VaultMetaRow,
          $$VaultMetaTableTableFilterComposer,
          $$VaultMetaTableTableOrderingComposer,
          $$VaultMetaTableTableAnnotationComposer,
          $$VaultMetaTableTableCreateCompanionBuilder,
          $$VaultMetaTableTableUpdateCompanionBuilder,
          (
            VaultMetaRow,
            BaseReferences<_$MetaDatabase, $VaultMetaTableTable, VaultMetaRow>,
          ),
          VaultMetaRow,
          PrefetchHooks Function()
        > {
  $$VaultMetaTableTableTableManager(
    _$MetaDatabase db,
    $VaultMetaTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$VaultMetaTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$VaultMetaTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$VaultMetaTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> formatVersion = const Value.absent(),
                Value<String> vaultId = const Value.absent(),
                Value<Uint8List> kdfSalt = const Value.absent(),
                Value<String> kdfParams = const Value.absent(),
                Value<Uint8List> wrappedKeyMaster = const Value.absent(),
                Value<Uint8List> wrappedKeyRecovery = const Value.absent(),
                Value<bool> biometricsEnabled = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
              }) => VaultMetaTableCompanion(
                id: id,
                formatVersion: formatVersion,
                vaultId: vaultId,
                kdfSalt: kdfSalt,
                kdfParams: kdfParams,
                wrappedKeyMaster: wrappedKeyMaster,
                wrappedKeyRecovery: wrappedKeyRecovery,
                biometricsEnabled: biometricsEnabled,
                createdAt: createdAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int formatVersion,
                required String vaultId,
                required Uint8List kdfSalt,
                required String kdfParams,
                required Uint8List wrappedKeyMaster,
                required Uint8List wrappedKeyRecovery,
                Value<bool> biometricsEnabled = const Value.absent(),
                required DateTime createdAt,
              }) => VaultMetaTableCompanion.insert(
                id: id,
                formatVersion: formatVersion,
                vaultId: vaultId,
                kdfSalt: kdfSalt,
                kdfParams: kdfParams,
                wrappedKeyMaster: wrappedKeyMaster,
                wrappedKeyRecovery: wrappedKeyRecovery,
                biometricsEnabled: biometricsEnabled,
                createdAt: createdAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$VaultMetaTableTable, VaultMetaRow>(table),
                  BaseReferences<
                    _$MetaDatabase,
                    $VaultMetaTableTable,
                    VaultMetaRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$VaultMetaTableTableProcessedTableManager =
    ProcessedTableManager<
      _$MetaDatabase,
      $VaultMetaTableTable,
      VaultMetaRow,
      $$VaultMetaTableTableFilterComposer,
      $$VaultMetaTableTableOrderingComposer,
      $$VaultMetaTableTableAnnotationComposer,
      $$VaultMetaTableTableCreateCompanionBuilder,
      $$VaultMetaTableTableUpdateCompanionBuilder,
      (
        VaultMetaRow,
        BaseReferences<_$MetaDatabase, $VaultMetaTableTable, VaultMetaRow>,
      ),
      VaultMetaRow,
      PrefetchHooks Function()
    >;
typedef $$SettingsTableTableCreateCompanionBuilder =
    SettingsTableCompanion Function({
      required String key,
      required String value,
      Value<int> rowid,
    });
typedef $$SettingsTableTableUpdateCompanionBuilder =
    SettingsTableCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> rowid,
    });

class $$SettingsTableTableFilterComposer
    extends Composer<_$MetaDatabase, $SettingsTableTable> {
  $$SettingsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SettingsTableTableOrderingComposer
    extends Composer<_$MetaDatabase, $SettingsTableTable> {
  $$SettingsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SettingsTableTableAnnotationComposer
    extends Composer<_$MetaDatabase, $SettingsTableTable> {
  $$SettingsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$SettingsTableTableTableManager
    extends
        RootTableManager<
          _$MetaDatabase,
          $SettingsTableTable,
          SettingRow,
          $$SettingsTableTableFilterComposer,
          $$SettingsTableTableOrderingComposer,
          $$SettingsTableTableAnnotationComposer,
          $$SettingsTableTableCreateCompanionBuilder,
          $$SettingsTableTableUpdateCompanionBuilder,
          (
            SettingRow,
            BaseReferences<_$MetaDatabase, $SettingsTableTable, SettingRow>,
          ),
          SettingRow,
          PrefetchHooks Function()
        > {
  $$SettingsTableTableTableManager(_$MetaDatabase db, $SettingsTableTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SettingsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SettingsTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SettingsTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => SettingsTableCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => SettingsTableCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SettingsTableTable, SettingRow>(table),
                  BaseReferences<
                    _$MetaDatabase,
                    $SettingsTableTable,
                    SettingRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SettingsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$MetaDatabase,
      $SettingsTableTable,
      SettingRow,
      $$SettingsTableTableFilterComposer,
      $$SettingsTableTableOrderingComposer,
      $$SettingsTableTableAnnotationComposer,
      $$SettingsTableTableCreateCompanionBuilder,
      $$SettingsTableTableUpdateCompanionBuilder,
      (
        SettingRow,
        BaseReferences<_$MetaDatabase, $SettingsTableTable, SettingRow>,
      ),
      SettingRow,
      PrefetchHooks Function()
    >;

class $MetaDatabaseManager {
  final _$MetaDatabase _db;
  $MetaDatabaseManager(this._db);
  $$VaultMetaTableTableTableManager get vaultMetaTable =>
      $$VaultMetaTableTableTableManager(_db, _db.vaultMetaTable);
  $$SettingsTableTableTableManager get settingsTable =>
      $$SettingsTableTableTableManager(_db, _db.settingsTable);
}
