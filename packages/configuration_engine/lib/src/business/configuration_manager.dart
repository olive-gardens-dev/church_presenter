import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:core_engine/core_engine.dart';
import '../persistence/config_repository.dart';

class ConfigurationState {
  final String activeProfile;
  final Map<String, String> cache;

  ConfigurationState({
    required this.activeProfile,
    required this.cache,
  });

  ConfigurationState copyWith({
    String? activeProfile,
    Map<String, String>? cache,
  }) {
    return ConfigurationState(
      activeProfile: activeProfile ?? this.activeProfile,
      cache: cache ?? this.cache,
    );
  }
}

/// Upgraded to Riverpod 2.0 Notifier standard
class ConfigurationManager extends Notifier<ConfigurationState> {
  @override
  ConfigurationState build() {
    // Prime the memory layer asynchronously on boot
    Future.microtask(() => _preloadCache());
    return ConfigurationState(activeProfile: 'global', cache: {});
  }

  Future<void> _preloadCache() async {
    // In Notifier, we can access other providers safely using 'ref'
    final repo = ref.read(configRepositoryProvider);

    final transition = await repo.resolveValue(
      key: 'presentation.default_transition',
      activeProfile: state.activeProfile,
    );
    final accent = await repo.resolveValue(
      key: 'theme.accent_color',
      activeProfile: state.activeProfile,
    );
    final lockUi = await repo.resolveValue(
      key: 'ui.lock_editing_panels',
      activeProfile: state.activeProfile,
    );

    state = state.copyWith(
      cache: {
        if (transition != null) 'presentation.default_transition': transition,
        if (accent != null) 'theme.accent_color': accent,
        if (lockUi != null) 'ui.lock_editing_panels': lockUi,
      },
    );
  }

  Future<void> switchProfile(String profileScope) async {
    state = state.copyWith(activeProfile: profileScope);
    await _preloadCache();

    ref.read(eventBusProvider).publish(
      EngineStateChangedEvent(
        engineName: 'ConfigurationEngine',
        newState: 'ActiveProfile:$profileScope',
      ),
    );
  }

  String getString(String key, {String defaultValue = ''}) {
    return state.cache[key] ?? defaultValue;
  }

  bool getBool(String key, {bool defaultValue = false}) {
    final val = state.cache[key];
    if (val == null) return defaultValue;
    return val == 'true';
  }
}

// Upgraded to NotifierProvider
final configurationManagerProvider =
NotifierProvider<ConfigurationManager, ConfigurationState>(() {
  return ConfigurationManager();
});