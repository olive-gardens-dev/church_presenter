import 'base_message.dart';
import 'presentation_state.dart';

/// Represents a state change broadcasted from the Presenter to all Remote Clients.
class RemoteStateEvent extends RemoteMessage {
  final String eventType; // e.g., 'presentation.stateChanged'
  final Map<String, dynamic> payload;

  const RemoteStateEvent({
    required super.protocolVersion,
    required super.messageId,
    required super.timestamp,
    required this.eventType,
    required this.payload,
  }) : super(messageType: 'event');

  // 🚨 FIX: Added the required toMap() implementation
  @override
  Map<String, dynamic> toMap() {
    return {
      'protocolVersion': protocolVersion,
      'messageId': messageId,
      'messageType': messageType,
      'timestamp': timestamp.toIso8601String(),
      'eventType': eventType,
      'payload': payload,
    };
  }

  factory RemoteStateEvent.presentationStateChanged(PresentationStateSnapshot state) {
    return RemoteStateEvent(
      protocolVersion: 1,
      messageId: 'evt_${DateTime.now().millisecondsSinceEpoch}',
      timestamp: DateTime.now(),
      eventType: 'presentation.stateChanged',
      payload: state.toMap(),
    );
  }
}