// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'bible_orchestrator.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$bibleInitializationHash() =>
    r'0d06cd13c125c36146ecb637df7acaf532b89920';

/// Handles the asynchronous lifecycle of copying and mounting the target databases.
///
/// Copied from [BibleInitialization].
@ProviderFor(BibleInitialization)
final bibleInitializationProvider =
    AutoDisposeAsyncNotifierProvider<BibleInitialization, void>.internal(
  BibleInitialization.new,
  name: r'bibleInitializationProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$bibleInitializationHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$BibleInitialization = AutoDisposeAsyncNotifier<void>;
String _$activeChapterHash() => r'7eadd8de603414f2f446b305a80a11325d4b4e75';

/// Copied from Dart SDK
class _SystemHash {
  _SystemHash._();

  static int combine(int hash, int value) {
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + value);
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + ((0x0007ffff & hash) << 10));
    return hash ^ (hash >> 6);
  }

  static int finish(int hash) {
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + ((0x03ffffff & hash) << 3));
    // ignore: parameter_assignments
    hash = hash ^ (hash >> 11);
    return 0x1fffffff & (hash + ((0x00003fff & hash) << 15));
  }
}

abstract class _$ActiveChapter
    extends BuildlessAutoDisposeAsyncNotifier<List<Scripture>> {
  late final String translationId;
  late final int bookNum;
  late final int chapterNum;

  FutureOr<List<Scripture>> build({
    required String translationId,
    required int bookNum,
    required int chapterNum,
  });
}

/// Watches the current workspace coordinates and automatically fetches the
/// full chapter list of Scripture objects once initialization is complete.
///
/// Copied from [ActiveChapter].
@ProviderFor(ActiveChapter)
const activeChapterProvider = ActiveChapterFamily();

/// Watches the current workspace coordinates and automatically fetches the
/// full chapter list of Scripture objects once initialization is complete.
///
/// Copied from [ActiveChapter].
class ActiveChapterFamily extends Family<AsyncValue<List<Scripture>>> {
  /// Watches the current workspace coordinates and automatically fetches the
  /// full chapter list of Scripture objects once initialization is complete.
  ///
  /// Copied from [ActiveChapter].
  const ActiveChapterFamily();

  /// Watches the current workspace coordinates and automatically fetches the
  /// full chapter list of Scripture objects once initialization is complete.
  ///
  /// Copied from [ActiveChapter].
  ActiveChapterProvider call({
    required String translationId,
    required int bookNum,
    required int chapterNum,
  }) {
    return ActiveChapterProvider(
      translationId: translationId,
      bookNum: bookNum,
      chapterNum: chapterNum,
    );
  }

  @override
  ActiveChapterProvider getProviderOverride(
    covariant ActiveChapterProvider provider,
  ) {
    return call(
      translationId: provider.translationId,
      bookNum: provider.bookNum,
      chapterNum: provider.chapterNum,
    );
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'activeChapterProvider';
}

/// Watches the current workspace coordinates and automatically fetches the
/// full chapter list of Scripture objects once initialization is complete.
///
/// Copied from [ActiveChapter].
class ActiveChapterProvider extends AutoDisposeAsyncNotifierProviderImpl<
    ActiveChapter, List<Scripture>> {
  /// Watches the current workspace coordinates and automatically fetches the
  /// full chapter list of Scripture objects once initialization is complete.
  ///
  /// Copied from [ActiveChapter].
  ActiveChapterProvider({
    required String translationId,
    required int bookNum,
    required int chapterNum,
  }) : this._internal(
          () => ActiveChapter()
            ..translationId = translationId
            ..bookNum = bookNum
            ..chapterNum = chapterNum,
          from: activeChapterProvider,
          name: r'activeChapterProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$activeChapterHash,
          dependencies: ActiveChapterFamily._dependencies,
          allTransitiveDependencies:
              ActiveChapterFamily._allTransitiveDependencies,
          translationId: translationId,
          bookNum: bookNum,
          chapterNum: chapterNum,
        );

  ActiveChapterProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.translationId,
    required this.bookNum,
    required this.chapterNum,
  }) : super.internal();

  final String translationId;
  final int bookNum;
  final int chapterNum;

  @override
  FutureOr<List<Scripture>> runNotifierBuild(
    covariant ActiveChapter notifier,
  ) {
    return notifier.build(
      translationId: translationId,
      bookNum: bookNum,
      chapterNum: chapterNum,
    );
  }

  @override
  Override overrideWith(ActiveChapter Function() create) {
    return ProviderOverride(
      origin: this,
      override: ActiveChapterProvider._internal(
        () => create()
          ..translationId = translationId
          ..bookNum = bookNum
          ..chapterNum = chapterNum,
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        translationId: translationId,
        bookNum: bookNum,
        chapterNum: chapterNum,
      ),
    );
  }

  @override
  AutoDisposeAsyncNotifierProviderElement<ActiveChapter, List<Scripture>>
      createElement() {
    return _ActiveChapterProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is ActiveChapterProvider &&
        other.translationId == translationId &&
        other.bookNum == bookNum &&
        other.chapterNum == chapterNum;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, translationId.hashCode);
    hash = _SystemHash.combine(hash, bookNum.hashCode);
    hash = _SystemHash.combine(hash, chapterNum.hashCode);

    return _SystemHash.finish(hash);
  }
}

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
mixin ActiveChapterRef on AutoDisposeAsyncNotifierProviderRef<List<Scripture>> {
  /// The parameter `translationId` of this provider.
  String get translationId;

  /// The parameter `bookNum` of this provider.
  int get bookNum;

  /// The parameter `chapterNum` of this provider.
  int get chapterNum;
}

class _ActiveChapterProviderElement
    extends AutoDisposeAsyncNotifierProviderElement<ActiveChapter,
        List<Scripture>> with ActiveChapterRef {
  _ActiveChapterProviderElement(super.provider);

  @override
  String get translationId => (origin as ActiveChapterProvider).translationId;
  @override
  int get bookNum => (origin as ActiveChapterProvider).bookNum;
  @override
  int get chapterNum => (origin as ActiveChapterProvider).chapterNum;
}
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
