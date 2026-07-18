/// The foundational base class for all events driving the platform.
abstract class LumenEvent {
  final DateTime timestamp;

  LumenEvent() : timestamp = DateTime.now();
}

/// A standard system event indicating that an engine's state has changed.
class EngineStateChangedEvent extends LumenEvent {
  final String engineName;
  final String newState;

  EngineStateChangedEvent({
    required this.engineName,
    required this.newState,
  });
}