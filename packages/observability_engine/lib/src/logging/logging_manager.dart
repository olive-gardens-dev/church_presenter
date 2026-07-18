import 'dart:async';
import 'dart:developer' as developer;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:core_engine/core_engine.dart';
import 'log_entry.dart';

/// The central logging authority for the platform.
class LoggingManager {
  final EventBus _eventBus;
  StreamSubscription? _eventSubscription;

  LoggingManager(this._eventBus) {
    // Automatically intercept all system events and log them
    _eventSubscription = _eventBus.on<LumenEvent>().listen(_handleSystemEvent);

    log(LogLevel.info, 'LoggingManager initialized', sourceEngine: 'ObservabilityEngine');
  }

  /// Writes a structured log to the console (and future storage).
  void log(
      LogLevel level,
      String message, {
        required String sourceEngine,
        Object? error,
        StackTrace? stackTrace,
      }) {
    final entry = LogEntry(
      level: level,
      message: message,
      sourceEngine: sourceEngine,
      error: error,
      stackTrace: stackTrace,
    );

    // In a production environment, we would also route this to SQLite or a file.
    // For now, we use Dart's advanced developer.log for clean IDE output.
    developer.log(
      entry.message,
      time: entry.timestamp,
      level: level.index, // Maps strictly to severity
      name: entry.sourceEngine,
      error: error,
      stackTrace: stackTrace,
    );

    // Fallback print for standard terminal visibility
    print(entry.toString());
  }

  /// Automatically translates LumenEvents into Info logs.
  void _handleSystemEvent(LumenEvent event) {
    if (event is EngineStateChangedEvent) {
      log(
        LogLevel.info,
        'State Transition: ${event.newState}',
        sourceEngine: event.engineName,
      );
    } else {
      log(
        LogLevel.debug,
        'Event Fired: ${event.runtimeType}',
        sourceEngine: 'SystemBus',
      );
    }
  }

  void dispose() {
    _eventSubscription?.cancel();
  }
}

/// Global provider to access the LoggingManager via dependency injection.
final loggingManagerProvider = Provider<LoggingManager>((ref) {
  // We grab the EventBus from the core_engine package
  final eventBus = ref.watch(eventBusProvider);
  final manager = LoggingManager(eventBus);

  ref.onDispose(() => manager.dispose());
  return manager;
});