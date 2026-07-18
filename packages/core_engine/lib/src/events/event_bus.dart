import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'lumen_event.dart';

/// The central event-driven nervous system for the platform.
class EventBus {
  final _streamController = StreamController<LumenEvent>.broadcast();

  /// Publishes a new event to the entire ecosystem.
  void publish(LumenEvent event) {
    _streamController.add(event);
  }

  /// Listens to events of a specific type [T].
  Stream<T> on<T extends LumenEvent>() {
    return _streamController.stream.where((event) => event is T).cast<T>();
  }

  /// Cleans up resources when the platform shuts down.
  void dispose() {
    _streamController.close();
  }
}

/// Global provider to access the EventBus anywhere via Riverpod dependency injection.
final eventBusProvider = Provider<EventBus>((ref) {
  final bus = EventBus();
  ref.onDispose(() => bus.dispose());
  return bus;
});