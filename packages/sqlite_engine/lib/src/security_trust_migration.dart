import 'dart:convert';
import 'dart:io';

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

  const SecurityTrustMigrationReport({
    required this.status,
    required this.canonicalPath,
    this.legacyPath,
    this.backupPath,
    this.receiptPath,
    this.tableRowCounts = const {},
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
/// canonical `path_provider` location with verified backups and fail-closed
/// conflict detection.
class SecurityTrustMigrator {
  SecurityTrustMigrator._();

  static const String _sqliteHeaderPrefix = 'SQLite format 3\u0000';
  static final Map<String, Future<SecurityTrustMigrationReport>> _inFlight = {};

  /// Migrates [legacyPath] to [canonicalPath] when safe, preserving all rows.
  ///
  /// - Fresh install (`!legacy.exists`): returns [SecurityTrustMigrationStatus.notNeeded].
  /// - First legacy upgrade (`legacy.exists && !canonical.exists`): verifies
  ///   SQLite header, creates a checksum-verified backup, copies via staging +
  ///   SQLite integrity check, atomically renames to [canonicalPath], and records
  ///   an idempotency receipt. The legacy file is never deleted or truncated.
  /// - Repeated runs after migration: verifies the receipt and confirms legacy
  ///   digest has not diverged, returning [SecurityTrustMigrationStatus.alreadyMigrated].
  /// - Conflicts (both files exist without a matching receipt, or legacy changed
  ///   after migration): fails closed with [SecurityTrustMigrationConflictException].
  static Future<SecurityTrustMigrationReport> migrateIfNeeded({
    required String canonicalPath,
    String? legacyPath,
    String? backupDirectoryPath,
    String? receiptPath,
    DatabaseFactory? databaseFactory,
  }) {
    final existing = _inFlight[canonicalPath];
    if (existing != null) {
      return existing;
    }

    final future = _runMigration(
      canonicalPath: canonicalPath,
      legacyPath: legacyPath,
      backupDirectoryPath: backupDirectoryPath,
      receiptPath: receiptPath,
      databaseFactory: databaseFactory,
    );
    _inFlight[canonicalPath] = future;
    return future.whenComplete(() => _inFlight.remove(canonicalPath));
  }

  static Future<SecurityTrustMigrationReport> _runMigration({
    required String canonicalPath,
    String? legacyPath,
    String? backupDirectoryPath,
    String? receiptPath,
    DatabaseFactory? databaseFactory,
  }) async {
    if (legacyPath == null ||
        legacyPath.trim().isEmpty ||
        canonicalPath == legacyPath) {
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
      );
    }

    // Legacy exists and canonical does not exist: perform verified migration.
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

    final legacyFingerprint = await _fingerprintFile(legacyFile);
    final timestamp = DateTime.now().toUtc().millisecondsSinceEpoch;
    final backupPath = join(
      effectiveBackupDir,
      'security_trust.legacy.$timestamp.db',
    );
    final backupFile = File(backupPath);

    // 1. Create and verify backup BEFORE staging/writing canonical target.
    await _copyAndVerifyExact(
      source: legacyFile,
      destination: backupFile,
      sourceFingerprint: legacyFingerprint,
      label: 'legacy security_trust.db backup',
    );
    await _copySidecarIfPresent(
      sourceDbPath: legacyPath,
      destDbPath: backupPath,
      suffix: '-wal',
    );
    await _copySidecarIfPresent(
      sourceDbPath: legacyPath,
      destDbPath: backupPath,
      suffix: '-shm',
    );

    final stagingPath = join(
      dirname(canonicalPath),
      '.security_trust.migrating.$pid.${DateTime.now().microsecondsSinceEpoch}.tmp',
    );
    final stagingFile = File(stagingPath);
    final stagingWal = File('$stagingPath-wal');
    final stagingShm = File('$stagingPath-shm');

    try {
      // 2. Copy to staging path and checkpoint WAL if legacy had sidecars.
      await _copyAndVerifyExact(
        source: legacyFile,
        destination: stagingFile,
        sourceFingerprint: legacyFingerprint,
        label: 'staging security_trust.db copy',
      );
      final copiedWal = await _copySidecarIfPresent(
        sourceDbPath: legacyPath,
        destDbPath: stagingPath,
        suffix: '-wal',
      );
      await _copySidecarIfPresent(
        sourceDbPath: legacyPath,
        destDbPath: stagingPath,
        suffix: '-shm',
      );

      if (copiedWal) {
        final checkpointDb = await factory.openDatabase(
          stagingPath,
          options: OpenDatabaseOptions(singleInstance: false),
        );
        try {
          await checkpointDb.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');
        } finally {
          await checkpointDb.close();
        }
        if (await stagingWal.exists()) await stagingWal.delete();
        if (await stagingShm.exists()) await stagingShm.delete();
      }

      // 3. Verify SQLite integrity and inspect row counts on staging copy.
      final rowCounts = await _inspectAndVerifyIntegrity(
        dbPath: stagingPath,
        factory: factory,
      );

      // Re-check target right before atomic commit.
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
      final canonicalFingerprint = await _fingerprintFile(canonicalFile);

      // 5. Write migration receipt atomically for idempotent subsequent runs.
      final receiptPayload = <String, dynamic>{
        'version': 1,
        'legacyPath': legacyPath,
        'canonicalPath': canonicalPath,
        'backupPath': backupPath,
        'legacySha256': legacyFingerprint.sha256Hex,
        'legacyBytes': legacyFingerprint.byteLength,
        'canonicalSha256': canonicalFingerprint.sha256Hex,
        'canonicalBytes': canonicalFingerprint.byteLength,
        'tableRowCounts': rowCounts,
        'migratedAtUtc': DateTime.now().toUtc().toIso8601String(),
      };
      final tmpReceipt = File('$effectiveReceiptPath.tmp');
      await tmpReceipt.writeAsString(jsonEncode(receiptPayload), flush: true);
      await tmpReceipt.rename(effectiveReceiptPath);

      return SecurityTrustMigrationReport(
        status: SecurityTrustMigrationStatus.migrated,
        canonicalPath: canonicalPath,
        legacyPath: legacyPath,
        backupPath: backupPath,
        receiptPath: effectiveReceiptPath,
        tableRowCounts: rowCounts,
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

    Map<String, dynamic> receipt;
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

    final recordedLegacyPath = receipt['legacyPath'] as String?;
    final recordedCanonicalPath = receipt['canonicalPath'] as String?;
    final recordedLegacySha = receipt['legacySha256'] as String?;
    final recordedLegacyBytes = receipt['legacyBytes'] as int?;

    if (recordedLegacyPath != legacyPath ||
        recordedCanonicalPath != canonicalPath ||
        recordedLegacySha == null ||
        recordedLegacyBytes == null) {
      throw SecurityTrustMigrationConflictException(
        canonicalPath: canonicalPath,
        legacyPath: legacyPath,
        details:
            'Migration receipt at ${receiptFile.path} does not match paths ($legacyPath -> $canonicalPath). Failing closed.',
      );
    }

    final currentLegacyFingerprint = await _fingerprintFile(legacyFile);
    if (currentLegacyFingerprint.sha256Hex != recordedLegacySha ||
        currentLegacyFingerprint.byteLength != recordedLegacyBytes) {
      throw SecurityTrustMigrationConflictException(
        canonicalPath: canonicalPath,
        legacyPath: legacyPath,
        details:
            'Legacy database at $legacyPath was modified after migration (expected sha256=$recordedLegacySha, bytes=$recordedLegacyBytes; found sha256=${currentLegacyFingerprint.sha256Hex}, bytes=${currentLegacyFingerprint.byteLength}). Failing closed to avoid data divergence with $canonicalPath.',
      );
    }

    final canonicalLength = await canonicalFile.length();
    if (canonicalLength == 0) {
      throw SecurityTrustMigrationConflictException(
        canonicalPath: canonicalPath,
        legacyPath: legacyPath,
        details:
            'Canonical database at $canonicalPath is 0 bytes despite migration receipt ${receiptFile.path}. Failing closed.',
      );
    }

    return SecurityTrustMigrationReport(
      status: SecurityTrustMigrationStatus.alreadyMigrated,
      canonicalPath: canonicalPath,
      legacyPath: legacyPath,
      backupPath: receipt['backupPath'] as String?,
      receiptPath: receiptFile.path,
    );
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

  static Future<bool> _copySidecarIfPresent({
    required String sourceDbPath,
    required String destDbPath,
    required String suffix,
  }) async {
    final sourceSidecar = File('$sourceDbPath$suffix');
    if (!await sourceSidecar.exists()) return false;

    final destSidecar = File('$destDbPath$suffix');
    final fingerprint = await _fingerprintFile(sourceSidecar);
    await _copyAndVerifyExact(
      source: sourceSidecar,
      destination: destSidecar,
      sourceFingerprint: fingerprint,
      label: 'sidecar $suffix',
    );
    return true;
  }

  static Future<Map<String, int>> _inspectAndVerifyIntegrity({
    required String dbPath,
    required DatabaseFactory factory,
  }) async {
    final db = await factory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
    );
    try {
      final integrityRows = await db.rawQuery('PRAGMA integrity_check');
      final integrityValue = integrityRows.isNotEmpty
          ? integrityRows.first.values.first?.toString().toLowerCase()
          : null;
      if (integrityValue != 'ok') {
        throw SecurityTrustMigrationException(
          'SQLite integrity_check failed for $dbPath: $integrityRows',
        );
      }
      return await _readTableRowCounts(db);
    } finally {
      await db.close();
    }
  }

  static Future<Map<String, int>> _readTableRowCounts(Database db) async {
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
      final countVal = countResult.first['cnt'];
      counts[tableName] = (countVal as num).toInt();
    }
    return counts;
  }

  static Future<String> _buildConflictDiagnostics({
    required File legacyFile,
    required File canonicalFile,
    required DatabaseFactory factory,
  }) async {
    final legacyBytes = await legacyFile.length();
    final canonicalBytes = await canonicalFile.length();
    final legacyCounts = await _tryReadCountsSafely(legacyFile.path, factory);
    final canonicalCounts =
        await _tryReadCountsSafely(canonicalFile.path, factory);
    return 'Diagnostics: legacy(bytes=$legacyBytes, tables=$legacyCounts), canonical(bytes=$canonicalBytes, tables=$canonicalCounts).';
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
        final counts = await _readTableRowCounts(db);
        return counts.toString();
      } finally {
        await db.close();
      }
    } catch (e) {
      return 'unreadable($e)';
    }
  }
}

class _FileFingerprint {
  final int byteLength;
  final String sha256Hex;

  const _FileFingerprint({
    required this.byteLength,
    required this.sha256Hex,
  });
}
