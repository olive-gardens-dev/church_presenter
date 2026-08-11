/// The foundational type for all messages in the Olive Presentation ecosystem.
abstract class RemoteMessage {
  final int protocolVersion;
  final String messageId;
  final String messageType; // 'command', 'response', 'event', 'state'
  final DateTime timestamp;

  const RemoteMessage({
    required this.protocolVersion,
    required this.messageId,
    required this.messageType,
    required this.timestamp,
  });

  Map<String, dynamic> toMap();
}