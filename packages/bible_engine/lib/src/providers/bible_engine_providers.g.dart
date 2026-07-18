// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'bible_engine_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$databaseHash() => r'df29960fe23f5362ec1ecf4510cfc28db3cadab1';

/// Provides the singleton instance of the DatabaseProvider.
/// Kept alive globally so database connections are cached and reused.
///
/// Copied from [database].
@ProviderFor(database)
final databaseProvider = Provider<DatabaseProvider>.internal(
  database,
  name: r'databaseProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$databaseHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef DatabaseRef = ProviderRef<DatabaseProvider>;
String _$bibleRepositoryHash() => r'eb85dcac0f2babb8fa1388fb149682deb54fe9a7';

/// Provides the concrete implementation of the BibleRepository.
/// Other packages in the JWS workspace will watch this provider to execute queries.
///
/// Copied from [bibleRepository].
@ProviderFor(bibleRepository)
final bibleRepositoryProvider = Provider<BibleRepository>.internal(
  bibleRepository,
  name: r'bibleRepositoryProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$bibleRepositoryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef BibleRepositoryRef = ProviderRef<BibleRepository>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
