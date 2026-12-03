import 'dart:io';

import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';

/// Function signature for obtaining the application support directory.
typedef SupportDirectoryProvider = Future<Directory> Function();

/// Centralizes application-support database path resolution using `path_provider`.
class AppDatabasePaths {
  AppDatabasePaths._();

  /// Canonical application folder under `getApplicationSupportDirectory()`.
  static const String defaultAppFolder = 'ChurchPresenter';

  /// Existing folder name used by `lumen_themes.db` to preserve user themes.
  static const String legacyThemeAppFolder = 'LEFI';

  /// Subfolder storing SQLite database files.
  static const String databasesFolder = 'databases';

  /// Canonical filename for the security trust database.
  static const String securityTrustDbFileName = 'security_trust.db';

  /// Resolves `<applicationSupportDirectory>/<appFolder>/databases`.
  static Future<Directory> resolveDatabaseDirectory({
    String appFolder = defaultAppFolder,
    SupportDirectoryProvider? supportDirectoryProvider,
    bool createIfMissing = true,
  }) async {
    final supportDir =
        await (supportDirectoryProvider ?? getApplicationSupportDirectory)();
    final dbDir = Directory(join(supportDir.path, appFolder, databasesFolder));
    if (createIfMissing && !await dbDir.exists()) {
      await dbDir.create(recursive: true);
    }
    return dbDir;
  }

  /// Resolves `<applicationSupportDirectory>/<appFolder>/databases/<fileName>`.
  static Future<String> resolveDatabaseFile(
    String fileName, {
    String appFolder = defaultAppFolder,
    SupportDirectoryProvider? supportDirectoryProvider,
    bool createDirectoryIfMissing = true,
  }) async {
    final dbDir = await resolveDatabaseDirectory(
      appFolder: appFolder,
      supportDirectoryProvider: supportDirectoryProvider,
      createIfMissing: createDirectoryIfMissing,
    );
    return join(dbDir.path, fileName);
  }

  /// Resolves the canonical path for `security_trust.db` via `path_provider`.
  static Future<String> resolveSecurityTrustDbPath({
    SupportDirectoryProvider? supportDirectoryProvider,
    bool createDirectoryIfMissing = true,
  }) {
    return resolveDatabaseFile(
      securityTrustDbFileName,
      supportDirectoryProvider: supportDirectoryProvider,
      createDirectoryIfMissing: createDirectoryIfMissing,
    );
  }

  /// Resolves the legacy hardcoded macOS `~/Library/Application Support/LEFI/security_trust.db`
  /// path strictly for one-time safe migration detection.
  static String? resolveLegacyMacOsSecurityTrustPath({
    bool? isMacOsOverride,
    String? homeDirectoryOverride,
  }) {
    final isMacOs = isMacOsOverride ?? Platform.isMacOS;
    if (!isMacOs) return null;

    final homeDir = homeDirectoryOverride ?? Platform.environment['HOME'];
    if (homeDir == null || homeDir.trim().isEmpty) return null;

    return join(
      homeDir,
      'Library',
      'Application Support',
      'LEFI',
      securityTrustDbFileName,
    );
  }
}
