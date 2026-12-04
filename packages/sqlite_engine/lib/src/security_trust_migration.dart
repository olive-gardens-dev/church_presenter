import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite/sqflite.dart';

import 'sqlite_runtime.dart';

/// Outcome status of a legacy `security_trust.db` migration check.
enum SecurityTrustMigrationStatus {
  notNeeded,
  migrated,
  alreadyMigrated,
}

/// Structured result describing what migration action occurred.
class SecurityTrustMigrationReport {
  final SecurityTrustMigrationStatus status;
  final String canonicalPath;
  final String? legacyPath;
  final String? backupPath;
  final String? receiptPath;
  final Map<String, int> tableRowCounts;
  final String? snapshotSha256;

  const SecurityTrustMigrationReport({
    required this.status,
    required this.canonicalPath,
    this.legacyPath,
    this.backupPath,
    this.receiptPath,
    this.tableRowCounts = const {},
    this.snapshotSha256,
  });
}

/// Base exception thrown when `security_trust.db` migration fails safely.
class SecurityTrustMigrationException implements Exception {
  final String message;

  SecurityTrustMigrationException(this.message);

  @override
  String toString() => 'SecurityTrustMigrationException: $message';
}

/// Fail-closed exception thrown when conflicting legacy and canonical DBs exist.
class SecurityTrustMigrationConflictException
    extends SecurityTrustMigrationException {
  final String canonicalPath;
  final String legacyPath;

  SecurityTrustMigrationConflictException({
    required this.canonicalPath,
    required this.legacyPath,
    required String details,
  }) : super(details);

  @override
  String toString() => 'SecurityTrustMigrationConflictException: $message';
}

/// Safely and idempotently migrates legacy macOS `security_trust.db` to the
/// canonical `path_provider` location using transactionally consistent SQLite
/// snapshots, verified backups, integrity/schema checks, and fail-closed
/// conflict/divergence detection.
class SecurityTrustMigrator {
  SecurityTrustMigrator._();

  static const int _receiptVersion = 2;
  static const String _sqliteHeaderPrefix = 'SQLite format 3\u0000';
  static const Map<String, List<String>> _expectedBaseSchema = {
    'roles': ['id', 'name', 'permissions'],
    'operators': ['id', 'name', 'username', 'roleId', 'isActive'],
    'devices': [
      'id',
      'name',
      'deviceType',
      'ipAddress',
      'linkedUserId',
      'isBlocked',
      'pairedAt',
    ],
    'audit_logs': ['id', 'command', 'deviceId', 'operatorId', 'timestamp'],
  };
  static const List<String> _appendOnlyBaselineTables = [
    'roles',
    'operators',
    'audit_logs',
  ];

  static final Map<String, Future<SecurityTrustMigrationReport>> _inFlight = {};

  /// Migrates [legacyPath] to [canonicalPath] when safe, preserving all rows.
  ///
  /// - Fresh install (`!legacy.exists`): returns [SecurityTrustMigrationStatus.notNeeded].
  /// - First legacy upgrade (`legacy.exists && !canonical.exists`): verifies
  ///   SQLite header, integrity, and schema; captures a transactionally
  ///   consistent standalone SQLite snapshot (`VACUUM INTO`) including any
  ///   committed WAL data (failing closed if locked/busy/inconsistent); verifies
  ///   snapshot integrity, schema, and exact logical content parity; creates a
  ///   checksum- and integrity-verified backup from that snapshot before moving;
  ///   atomically renames staging to [canonicalPath]; and records a v2 receipt.
  ///   The legacy source is never deleted or modified.
  /// - Repeated runs after migration: verifies the receipt and checks both
  ///   legacy and canonical logical database content (including WAL-committed
  ///   data), failing closed on any divergence or integrity failure.
  static Future<SecurityTrustMigrationReport> migrateIfNeeded({
    required String canonicalPath,
    String? legacyPath,
    String? backupDirectoryPath,
    String? receiptPath,
    DatabaseFactory? databaseFactory,
    int busyTimeoutMs = SqliteRuntime.defaultBusyTimeoutMs,
  }) {
    final flightKey = normalize(absolute(canonicalPath));
    final existing = _inFlight[flightKey];
    if (existing != null) {
      return existing;
    }

    final future = _runMigration(
      canonicalPath: canonicalPath,
      legacyPath: legacyPath,
      backupDirectoryPath: backupDirectoryPath,
      receiptPath: receiptPath,
      databaseFactory: databaseFactory,
      busyTimeoutMs: busyTimeoutMs,
    );
    _inFlight[flightKey] = future;
    return future.whenComplete(() => _inFlight.remove(flightKey));
  }

  /// Marks the migration receipt as accepted by the runtime after
  /// [SecurityTrustDatabase.open] has independently verified the canonical DB.
  static Future<void> markAccepted({
    required String canonicalPath,
    required String legacyPath,
    required String receiptPath,
  }) async {
    final receiptFile = File(receiptPath);
    if (!await receiptFile.exists()) return;

    final raw = await receiptFile.readAsString();
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw SecurityTrustMigrationConflictException(
        canonicalPath: canonicalPath,
        legacyPath: legacyPath,
        details: 'Migration receipt at $receiptPath is malformed.',
      );
    }
    if (decoded['legacyPath'] != legacyPath ||
        decoded['canonicalPath'] != canonicalPath) {
      throw SecurityTrustMigrationConflictException(
        canonicalPath: canonicalPath,
        legacyPath: legacyPath,
        details: 'Migration receipt at $receiptPath does not match paths.',
      );
    }
    if (decoded['acceptedByRuntime'] == true) {
      return;
    }

    decoded['acceptedByRuntime'] = true;
    decoded['acceptedAtUtc'] = DateTime.now().toUtc().toIso8601String();
    await _writeJsonAtomically(receiptFile, decoded);
  }

  static Future<SecurityTrustMigrationReport> _runMigration({
    required String canonicalPath,
    String? legacyPath,
    String? backupDirectoryPath,
    String? receiptPath,
    DatabaseFactory? databaseFactory,
    required int busyTimeoutMs,
  }) async {
    if (legacyPath == null ||
        legacyPath.trim().isEmpty ||
        normalize(absolute(canonicalPath)) == normalize(absolute(legacyPath))) {
      return SecurityTrustMigrationReport(
        status: SecurityTrustMigrationStatus.notNeeded,
        canonicalPath: canonicalPath,
        legacyPath: legacyPath,
      );
    }

    final legacyFile = File(legacyPath);
    final canonicalFile = File(canonicalPath);
    final effectiveReceiptPath = receiptPath ?? '$canonicalPath.migrated.json';
    final receiptFile = File(effectiveReceiptPath);

    final legacyExists = await legacyFile.exists();
    final canonicalExists = await canonicalFile.exists();

    if (!legacyExists) {
      return SecurityTrustMigrationReport(
        status: SecurityTrustMigrationStatus.notNeeded,
        canonicalPath: canonicalPath,
        legacyPath: legacyPath,
      );
    }

    final factory = databaseFactory ??
        SqliteRuntime.ensureInitialized() ??
        sqflite.databaseFactory;

    if (canonicalExists) {
      return _handleBothExist(
        canonicalFile: canonicalFile,
        legacyFile: legacyFile,
        receiptFile: receiptFile,
        factory: factory,
        busyTimeoutMs: busyTimeoutMs,
      );
    }

    final canonicalWal = File('$canonicalPath-wal');
    final canonicalShm = File('$canonicalPath-shm');
    if (await canonicalWal.exists() || await canonicalShm.exists()) {
      throw SecurityTrustMigrationConflictException(
        canonicalPath: canonicalPath,
        legacyPath: legacyPath,
        details:
            'Orphan WAL/SHM sidecar exists at $canonicalPath without a canonical database file; failing closed to avoid replaying stale sidecars onto migrated data.',
      );
    }

    // Legacy exists and canonical does not exist: perform consistent snapshot migration.
    await _assertValidSqliteFile(legacyFile, label: 'Legacy database');

    final canonicalDir = Directory(dirname(canonicalPath));
    if (!await canonicalDir.exists()) {
      await canonicalDir.create(recursive: true);
    }

    final effectiveBackupDir =
        backupDirectoryPath ?? join(dirname(canonicalPath), 'backups');
    final backupDir = Directory(effectiveBackupDir);
    if (!await backupDir.exists()) {
      await backupDir.create(recursive: true);
    }

    final timestamp = DateTime.now().toUtc().millisecondsSinceEpoch;
    final backupPath = join(
      effectiveBackupDir,
      'security_trust.legacy.$timestamp.db',
    );
    final backupFile = File(backupPath);

    final stagingPath = join(
      dirname(canonicalPath),
      '.security_trust.migrating.$pid.${DateTime.now().microsecondsSinceEpoch}.tmp',
    );
    final stagingFile = File(stagingPath);
    final stagingWal = File('$stagingPath-wal');
    final stagingShm = File('$stagingPath-shm');

    try {
      // 1. Capture a transactionally consistent standalone SQLite snapshot
      //    (including any committed WAL data) without touching raw -wal/-shm
      //    files or mutating the legacy source.
      final _LogicalSnapshot legacySnapshotAfterVacuum;
      try {
        final legacyDb = await factory.openDatabase(
          legacyPath,
          options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
        );
        try {
          if (busyTimeoutMs > 0) {
            await _executePragma(legacyDb, 'PRAGMA busy_timeout = $busyTimeoutMs');
          }
          await _assertIntegrityCheck(legacyDb, label: 'Legacy database ($legacyPath)');
          await _assertExpectedBaseSchema(
            legacyDb,
            label: 'Legacy database ($legacyPath)',
          );
          await legacyDb.execute('VACUUM INTO ?', [stagingPath]);
          legacySnapshotAfterVacuum = await _captureLogicalSnapshot(legacyDb);
        } finally {
          await legacyDb.close();
        }
      } on SecurityTrustMigrationException {
        rethrow;
      } catch (e) {
        throw SecurityTrustMigrationException(
          'Failed to capture consistent SQLite snapshot from $legacyPath: $e',
        );
      }

      // 2. Verify the staging snapshot file header, integrity, schema, and
      //    exact logical parity with the source (detecting any concurrent
      //    commit between VACUUM INTO and snapshot verification).
      await _assertValidSqliteFile(stagingFile, label: 'Staging snapshot');
      final _LogicalSnapshot stagingSnapshot;
      final stagingDb = await factory.openDatabase(
        stagingPath,
        options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
      );
      try {
        if (busyTimeoutMs > 0) {
          await _executePragma(stagingDb, 'PRAGMA busy_timeout = $busyTimeoutMs');
        }
        await _assertIntegrityCheck(
          stagingDb,
          label: 'Staging snapshot ($stagingPath)',
        );
        await _assertExpectedBaseSchema(
          stagingDb,
          label: 'Staging snapshot ($stagingPath)',
        );
        stagingSnapshot = await _captureLogicalSnapshot(stagingDb);
      } finally {
        await stagingDb.close();
      }

      if (stagingSnapshot.digestHex != legacySnapshotAfterVacuum.digestHex ||
          !_intMapsEqual(
            stagingSnapshot.tableRowCounts,
            legacySnapshotAfterVacuum.tableRowCounts,
          )) {
        throw SecurityTrustMigrationConflictException(
          canonicalPath: canonicalPath,
          legacyPath: legacyPath,
          details:
              'Legacy database at $legacyPath changed concurrently during snapshot capture; failing closed without writing $canonicalPath.',
        );
      }

      // 3. Create and verify a self-contained backup from the verified staging
      //    snapshot BEFORE moving staging into canonicalPath.
      final stagingFileFingerprint = await _fingerprintFile(stagingFile);
      await _copyAndVerifyExact(
        source: stagingFile,
        destination: backupFile,
        sourceFingerprint: stagingFileFingerprint,
        label: 'legacy security_trust.db backup',
      );
      await _verifyStandaloneSnapshotFile(
        dbPath: backupPath,
        expectedDigest: stagingSnapshot.digestHex,
        factory: factory,
        busyTimeoutMs: busyTimeoutMs,
        label: 'Backup snapshot ($backupPath)',
      );

      // Re-check canonical target right before atomic rename.
      if (await canonicalFile.exists()) {
        throw SecurityTrustMigrationConflictException(
          canonicalPath: canonicalPath,
          legacyPath: legacyPath,
          details:
              'Canonical database appeared concurrently at $canonicalPath during migration from $legacyPath; aborting without overwriting.',
        );
      }

      // 4. Atomic rename to canonical path.
      await stagingFile.rename(canonicalPath);
      final canonicalFileFingerprint = await _fingerprintFile(canonicalFile);

      // 5. Write v2 migration receipt atomically for strict re-validation.
      final receiptPayload = <String, dynamic>{
        'version': _receiptVersion,
        'legacyPath': legacyPath,
        'canonicalPath': canonicalPath,
        'backupPath': backupPath,
        'snapshotSha256': stagingSnapshot.digestHex,
        'snapshotSchemaVersion': stagingSnapshot.schemaVersion,
        'tableRowCounts': stagingSnapshot.tableRowCounts,
        'canonicalSnapshotSha256': stagingSnapshot.digestHex,
        'canonicalFileSha256': canonicalFileFingerprint.sha256Hex,
        'canonicalFileBytes': canonicalFileFingerprint.byteLength,
        'acceptedByRuntime': false,
        'migratedAtUtc': DateTime.now().toUtc().toIso8601String(),
      };
      await _writeJsonAtomically(receiptFile, receiptPayload);

      return SecurityTrustMigrationReport(
        status: SecurityTrustMigrationStatus.migrated,
        canonicalPath: canonicalPath,
        legacyPath: legacyPath,
        backupPath: backupPath,
        receiptPath: effectiveReceiptPath,
        tableRowCounts: stagingSnapshot.tableRowCounts,
        snapshotSha256: stagingSnapshot.digestHex,
      );
    } finally {
      if (await stagingFile.exists()) await stagingFile.delete();
      if (await stagingWal.exists()) await stagingWal.delete();
      if (await stagingShm.exists()) await stagingShm.delete();
    }
  }

  static Future<SecurityTrustMigrationReport> _handleBothExist({
    required File canonicalFile,
    required File legacyFile,
    required File receiptFile,
    required DatabaseFactory factory,
    required int busyTimeoutMs,
  }) async {
    final canonicalPath = canonicalFile.path;
    final legacyPath = legacyFile.path;

    if (!await receiptFile.exists()) {
      final diagnostics = await _buildConflictDiagnostics(
        legacyFile: legacyFile,
        canonicalFile: canonicalFile,
        factory: factory,
      );
      throw SecurityTrustMigrationConflictException(
        canonicalPath: canonicalPath,
        legacyPath: legacyPath,
        details:
            'Migration conflict: both legacy ($legacyPath) and canonical ($canonicalPath) security_trust.db exist without a migration receipt. Refusing to overwrite either database. $diagnostics',
      );
    }

    final Map<String, dynamic> receipt;
    try {
      final raw = await receiptFile.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Receipt root must be a JSON object.');
      }
      receipt = decoded;
    } catch (e) {
      throw SecurityTrustMigrationConflictException(
        canonicalPath: canonicalPath,
        legacyPath: legacyPath,
        details:
            'Migration receipt at ${receiptFile.path} is unreadable or malformed ($e). Failing closed to protect $legacyPath and $canonicalPath.',
      );
    }

    final version = receipt['version'] as int?;
    final recordedLegacyPath = receipt['legacyPath'] as String?;
    final recordedCanonicalPath = receipt['canonicalPath'] as String?;
    final recordedSnapshotSha = receipt['snapshotSha256'] as String?;
    final recordedCanonicalSnapshotSha =
        receipt['canonicalSnapshotSha256'] as String?;
    final recordedSchemaVersion = receipt['snapshotSchemaVersion'] as int?;
    final recordedCountsRaw = receipt['tableRowCounts'];
    final acceptedByRuntime = receipt['acceptedByRuntime'] as bool?;

    if (version != _receiptVersion ||
        recordedLegacyPath != legacyPath ||
        recordedCanonicalPath != canonicalPath ||
        recordedSnapshotSha == null ||
        recordedSnapshotSha.isEmpty ||
        recordedCanonicalSnapshotSha == null ||
        recordedCanonicalSnapshotSha.isEmpty ||
        recordedSchemaVersion == null ||
        recordedCountsRaw is! Map ||
        acceptedByRuntime == null) {
      throw SecurityTrustMigrationConflictException(
        canonicalPath: canonicalPath,
        legacyPath: legacyPath,
        details:
            'Migration receipt at ${receiptFile.path} is incomplete or does not match paths ($legacyPath -> $canonicalPath). Failing closed.',
      );
    }

    final recordedCounts = <String, int>{};
    for (final entry in recordedCountsRaw.entries) {
      final key = entry.key;
      final val = entry.value;
      if (key is! String || val is! num) {
        throw SecurityTrustMigrationConflictException(
          canonicalPath: canonicalPath,
          legacyPath: legacyPath,
          details:
              'Migration receipt at ${receiptFile.path} has invalid tableRowCounts. Failing closed.',
        );
      }
      recordedCounts[key] = val.toInt();
    }

    // 1. Validate legacy source content (including any committed WAL data).
    try {
      await _assertValidSqliteFile(legacyFile, label: 'Legacy database');
      final legacyDb = await factory.openDatabase(
        legacyPath,
        options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
      );
      final _LogicalSnapshot currentLegacySnapshot;
      try {
        if (busyTimeoutMs > 0) {
          await _executePragma(legacyDb, 'PRAGMA busy_timeout = $busyTimeoutMs');
        }
        await _assertIntegrityCheck(
          legacyDb,
          label: 'Legacy database ($legacyPath)',
        );
        await _assertExpectedBaseSchema(
          legacyDb,
          label: 'Legacy database ($legacyPath)',
        );
        currentLegacySnapshot = await _captureLogicalSnapshot(legacyDb);
      } finally {
        await legacyDb.close();
      }

      if (currentLegacySnapshot.digestHex != recordedSnapshotSha ||
          !_intMapsEqual(currentLegacySnapshot.tableRowCounts, recordedCounts)) {
        throw SecurityTrustMigrationConflictException(
          canonicalPath: canonicalPath,
          legacyPath: legacyPath,
          details:
              'Legacy database content at $legacyPath diverged after migration (including any committed WAL contents): expected snapshot sha256=$recordedSnapshotSha ($recordedCounts), found sha256=${currentLegacySnapshot.digestHex} (${currentLegacySnapshot.tableRowCounts}). Failing closed to avoid data divergence with $canonicalPath.',
        );
      }
    } on SecurityTrustMigrationConflictException {
      rethrow;
    } catch (e) {
      throw SecurityTrustMigrationConflictException(
        canonicalPath: canonicalPath,
        legacyPath: legacyPath,
        details:
            'Failed to verify legacy database at $legacyPath against migration receipt ($e). Failing closed.',
      );
    }

    // 2. Validate canonical target integrity, schema, and snapshot/baseline.
    try {
      await _assertValidSqliteFile(canonicalFile, label: 'Canonical database');
      final canonicalDb = await factory.openDatabase(
        canonicalPath,
        options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
      );
      final _LogicalSnapshot currentCanonicalSnapshot;
      try {
        if (busyTimeoutMs > 0) {
          await _executePragma(canonicalDb, 'PRAGMA busy_timeout = $busyTimeoutMs');
        }
        await _assertIntegrityCheck(
          canonicalDb,
          label: 'Canonical database ($canonicalPath)',
        );
        await _assertExpectedBaseSchema(
          canonicalDb,
          label: 'Canonical database ($canonicalPath)',
        );
        currentCanonicalSnapshot = await _captureLogicalSnapshot(canonicalDb);
      } finally {
        await canonicalDb.close();
      }

      if (!acceptedByRuntime) {
        if (currentCanonicalSnapshot.digestHex != recordedCanonicalSnapshotSha ||
            !_intMapsEqual(
              currentCanonicalSnapshot.tableRowCounts,
              recordedCounts,
            )) {
          throw SecurityTrustMigrationConflictException(
            canonicalPath: canonicalPath,
            legacyPath: legacyPath,
            details:
                'Canonical database content at $canonicalPath diverged from verified migration snapshot before runtime acceptance (expected sha256=$recordedCanonicalSnapshotSha, found sha256=${currentCanonicalSnapshot.digestHex}). Failing closed.',
          );
        }
      } else {
        if (currentCanonicalSnapshot.schemaVersion < recordedSchemaVersion) {
          throw SecurityTrustMigrationConflictException(
            canonicalPath: canonicalPath,
            legacyPath: legacyPath,
            details:
                'Canonical database at $canonicalPath has lower schema version (${currentCanonicalSnapshot.schemaVersion}) than migrated baseline ($recordedSchemaVersion). Failing closed.',
          );
        }
        for (final table in recordedCounts.keys) {
          if (!currentCanonicalSnapshot.tableRowCounts.containsKey(table)) {
            throw SecurityTrustMigrationConflictException(
              canonicalPath: canonicalPath,
              legacyPath: legacyPath,
              details:
                  'Canonical database at $canonicalPath is missing migrated table "$table". Failing closed.',
            );
          }
        }
        for (final baselineTable in _appendOnlyBaselineTables) {
          final expectedMin = recordedCounts[baselineTable] ?? 0;
          final actual = currentCanonicalSnapshot.tableRowCounts[baselineTable] ?? 0;
          if (actual < expectedMin) {
            throw SecurityTrustMigrationConflictException(
              canonicalPath: canonicalPath,
              legacyPath: legacyPath,
              details:
                  'Canonical database at $canonicalPath lost migrated baseline rows in "$baselineTable" (expected >= $expectedMin, found $actual). Failing closed.',
            );
          }
        }
      }
    } on SecurityTrustMigrationConflictException {
      rethrow;
    } catch (e) {
      throw SecurityTrustMigrationConflictException(
        canonicalPath: canonicalPath,
        legacyPath: legacyPath,
        details:
            'Failed to verify canonical database at $canonicalPath against migration receipt ($e). Failing closed.',
      );
    }

    return SecurityTrustMigrationReport(
      status: SecurityTrustMigrationStatus.alreadyMigrated,
      canonicalPath: canonicalPath,
      legacyPath: legacyPath,
      backupPath: receipt['backupPath'] as String?,
      receiptPath: receiptFile.path,
      tableRowCounts: recordedCounts,
      snapshotSha256: recordedSnapshotSha,
    );
  }

  static Future<void> _verifyStandaloneSnapshotFile({
    required String dbPath,
    required String expectedDigest,
    required DatabaseFactory factory,
    required int busyTimeoutMs,
    required String label,
  }) async {
    await _assertValidSqliteFile(File(dbPath), label: label);
    final db = await factory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
    );
    try {
      if (busyTimeoutMs > 0) {
        await _executePragma(db, 'PRAGMA busy_timeout = $busyTimeoutMs');
      }
      await _assertIntegrityCheck(db, label: label);
      await _assertExpectedBaseSchema(db, label: label);
      final snapshot = await _captureLogicalSnapshot(db);
      if (snapshot.digestHex != expectedDigest) {
        throw SecurityTrustMigrationException(
          '$label logical snapshot digest mismatch: expected $expectedDigest, got ${snapshot.digestHex}.',
        );
      }
    } finally {
      await db.close();
    }
  }

  static Future<void> _assertValidSqliteFile(
    File file, {
    required String label,
  }) async {
    final length = await file.length();
    if (length < _sqliteHeaderPrefix.length) {
      throw SecurityTrustMigrationException(
        '$label at ${file.path} is empty or truncated ($length bytes).',
      );
    }
    final raf = await file.open(mode: FileMode.read);
    try {
      final headerBytes = await raf.read(_sqliteHeaderPrefix.length);
      final header = ascii.decode(headerBytes, allowInvalid: true);
      if (header != _sqliteHeaderPrefix) {
        throw SecurityTrustMigrationException(
          '$label at ${file.path} does not have a valid SQLite header.',
        );
      }
    } finally {
      await raf.close();
    }
  }

  static Future<void> _assertIntegrityCheck(
    Database db, {
    required String label,
  }) async {
    final integrityRows = await db.rawQuery('PRAGMA integrity_check');
    final integrityValue = integrityRows.isNotEmpty
        ? integrityRows.first.values.first?.toString().toLowerCase()
        : null;
    if (integrityRows.length != 1 || integrityValue != 'ok') {
      throw SecurityTrustMigrationException(
        'SQLite integrity_check failed for $label: $integrityRows',
      );
    }
  }

  static Future<void> _assertExpectedBaseSchema(
    Database db, {
    required String label,
  }) async {
    final tableRows = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
    );
    final presentTables = tableRows
        .map((r) => r['name'] as String?)
        .whereType<String>()
        .toSet();

    for (final entry in _expectedBaseSchema.entries) {
      final tableName = entry.key;
      if (!presentTables.contains(tableName)) {
        throw SecurityTrustMigrationException(
          '$label is missing required table "$tableName".',
        );
      }
      final escaped = tableName.replaceAll('"', '""');
      final columnsInfo = await db.rawQuery('PRAGMA table_info("$escaped")');
      final columnNames = columnsInfo
          .map((c) => c['name'] as String?)
          .whereType<String>()
          .toSet();
      for (final requiredCol in entry.value) {
        if (!columnNames.contains(requiredCol)) {
          throw SecurityTrustMigrationException(
            '$label table "$tableName" is missing required column "$requiredCol".',
          );
        }
      }
    }
  }

  static Future<_LogicalSnapshot> _captureLogicalSnapshot(Database db) async {
    final digestCollector = _DigestAccumulator();
    await db.execute('BEGIN');
    try {
      final uvRows = await db.rawQuery('PRAGMA user_version');
      final schemaVersion =
          uvRows.isNotEmpty ? (uvRows.first.values.first as num).toInt() : 0;
      digestCollector.addTagValue('user_version', schemaVersion);

      final masterRows = await db.rawQuery(
        "SELECT type, name, tbl_name, sql FROM sqlite_master WHERE name NOT LIKE 'sqlite_%' ORDER BY type, name",
      );
      digestCollector.addTagValue('master_count', masterRows.length);
      for (final m in masterRows) {
        digestCollector.addRow([
          m['type'],
          m['name'],
          m['tbl_name'],
          m['sql'],
        ]);
      }

      final tableRows = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%' ORDER BY name",
      );
      final tableRowCounts = <String, int>{};

      for (final tRow in tableRows) {
        final tableName = tRow['name'] as String?;
        if (tableName == null) continue;
        final escaped = tableName.replaceAll('"', '""');
        final tableInfo = await db.rawQuery('PRAGMA table_info("$escaped")');
        digestCollector.addTagValue('table', tableName);
        digestCollector.addTagValue('col_count', tableInfo.length);

        final pkColumns = <Map<String, Object?>>[];
        for (final col in tableInfo) {
          digestCollector.addRow([
            col['cid'],
            col['name'],
            col['type'],
            col['notnull'],
            col['dflt_value'],
            col['pk'],
          ]);
          final pkPos = (col['pk'] as num?)?.toInt() ?? 0;
          if (pkPos > 0) {
            pkColumns.add({'name': col['name'], 'pk': pkPos});
          }
        }

        pkColumns.sort((a, b) => (a['pk'] as int).compareTo(b['pk'] as int));
        final orderClause = pkColumns.isNotEmpty
            ? pkColumns
                .map((c) => '"${(c['name'] as String).replaceAll('"', '""')}"')
                .join(', ')
            : 'rowid';

        final rows = await db.rawQuery(
          'SELECT * FROM "$escaped" ORDER BY $orderClause',
        );
        tableRowCounts[tableName] = rows.length;
        digestCollector.addTagValue('row_count', rows.length);
        for (final row in rows) {
          final orderedValues = tableInfo
              .map((col) => row[col['name'] as String])
              .toList(growable: false);
          digestCollector.addRow(orderedValues);
        }
      }

      final seqCheck = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'sqlite_sequence'",
      );
      if (seqCheck.isNotEmpty) {
        final seqRows = await db
            .rawQuery('SELECT name, seq FROM sqlite_sequence ORDER BY name');
        digestCollector.addTagValue('sqlite_sequence_count', seqRows.length);
        for (final row in seqRows) {
          digestCollector.addRow([row['name'], row['seq']]);
        }
      }

      return _LogicalSnapshot(
        digestHex: digestCollector.finalizeHex(),
        schemaVersion: schemaVersion,
        tableRowCounts: tableRowCounts,
      );
    } finally {
      try {
        await db.execute('ROLLBACK');
      } catch (_) {}
    }
  }

  static Future<_FileFingerprint> _fingerprintFile(File file) async {
    final bytes = await file.length();
    final digest = await sha256.bind(file.openRead()).first;
    return _FileFingerprint(byteLength: bytes, sha256Hex: digest.toString());
  }

  static Future<void> _copyAndVerifyExact({
    required File source,
    required File destination,
    required _FileFingerprint sourceFingerprint,
    required String label,
  }) async {
    await source.copy(destination.path);
    final destFingerprint = await _fingerprintFile(destination);
    if (destFingerprint.byteLength != sourceFingerprint.byteLength ||
        destFingerprint.sha256Hex != sourceFingerprint.sha256Hex) {
      throw SecurityTrustMigrationException(
        'Verification failed for $label at ${destination.path}: expected ${sourceFingerprint.byteLength} bytes (${sourceFingerprint.sha256Hex}), got ${destFingerprint.byteLength} bytes (${destFingerprint.sha256Hex}).',
      );
    }
  }

  static Future<void> _writeJsonAtomically(
    File targetFile,
    Map<String, dynamic> payload,
  ) async {
    final tmpFile = File('${targetFile.path}.tmp');
    await tmpFile.writeAsString(jsonEncode(payload), flush: true);
    await tmpFile.rename(targetFile.path);
  }

  static Future<void> _executePragma(Database db, String pragmaSql) async {
    try {
      await db.execute(pragmaSql);
    } catch (_) {
      await db.rawQuery(pragmaSql);
    }
  }

  static bool _intMapsEqual(Map<String, int> a, Map<String, int> b) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (b[entry.key] != entry.value) return false;
    }
    return true;
  }

  static Future<String> _buildConflictDiagnostics({
    required File legacyFile,
    required File canonicalFile,
    required DatabaseFactory factory,
  }) async {
    final legacyBytes = await legacyFile.length();
    final canonicalBytes = await canonicalFile.length();
    final legacyWalFile = File('${legacyFile.path}-wal');
    final canonicalWalFile = File('${canonicalFile.path}-wal');
    final legacyWalBytes =
        await legacyWalFile.exists() ? await legacyWalFile.length() : 0;
    final canonicalWalBytes =
        await canonicalWalFile.exists() ? await canonicalWalFile.length() : 0;
    final legacyCounts = await _tryReadCountsSafely(legacyFile.path, factory);
    final canonicalCounts =
        await _tryReadCountsSafely(canonicalFile.path, factory);
    return 'Diagnostics: legacy(bytes=$legacyBytes, walBytes=$legacyWalBytes, tables=$legacyCounts), canonical(bytes=$canonicalBytes, walBytes=$canonicalWalBytes, tables=$canonicalCounts).';
  }

  static Future<String> _tryReadCountsSafely(
    String dbPath,
    DatabaseFactory factory,
  ) async {
    try {
      final db = await factory.openDatabase(
        dbPath,
        options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
      );
      try {
        final tables = await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%' ORDER BY name",
        );
        final counts = <String, int>{};
        for (final row in tables) {
          final tableName = row['name'] as String?;
          if (tableName == null) continue;
          final escapedName = tableName.replaceAll('"', '""');
          final countResult =
              await db.rawQuery('SELECT COUNT(*) AS cnt FROM "$escapedName"');
          counts[tableName] = (countResult.first['cnt'] as num).toInt();
        }
        return counts.toString();
      } finally {
        await db.close();
      }
    } catch (e) {
      return 'unreadable($e)';
    }
  }
}

class _LogicalSnapshot {
  final String digestHex;
  final int schemaVersion;
  final Map<String, int> tableRowCounts;

  const _LogicalSnapshot({
    required this.digestHex,
    required this.schemaVersion,
    required this.tableRowCounts,
  });
}

class _DigestAccumulator {
  late final _DigestSink _sink = _DigestSink();
  late final ByteConversionSink _input = sha256.startChunkedConversion(_sink);

  void addTagValue(String tag, Object? value) {
    _addString(tag);
    _addTypedValue(value);
  }

  void addRow(List<Object?> values) {
    _addString('R:${values.length}');
    for (final v in values) {
      _addTypedValue(v);
    }
  }

  void _addTypedValue(Object? value) {
    if (value == null) {
      _input.add(const [0]);
    } else if (value is int) {
      _addString('I:$value');
    } else if (value is double) {
      _addString('D:${value.toString()}');
    } else if (value is Uint8List) {
      _addString('B:${value.length}:');
      _input.add(value);
      _input.add(const [0x0A]);
    } else {
      _addString('S:$value');
    }
  }

  void _addString(String s) {
    final encoded = utf8.encode(s);
    final lenPrefix = utf8.encode('${encoded.length}:');
    _input.add(lenPrefix);
    _input.add(encoded);
    _input.add(const [0x0A]);
  }

  String finalizeHex() {
    _input.close();
    return _sink.value.toString();
  }
}

class _DigestSink implements Sink<Digest> {
  Digest? _value;

  Digest get value => _value!;

  @override
  void add(Digest data) {
    _value = data;
  }

  @override
  void close() {}
}

class _FileFingerprint {
  final int byteLength;
  final String sha256Hex;

  const _FileFingerprint({
    required this.byteLength,
    required this.sha256Hex,
  });
}
