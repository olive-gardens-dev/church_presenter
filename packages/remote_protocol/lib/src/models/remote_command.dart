import 'base_message.dart';

/// Represents an action requested by a Remote Client to be executed by the Presenter.
class RemoteCommand extends RemoteMessage {
  final String command; // e.g., 'presentation.next', 'bible.presentVerse'
  final String? sessionId;
  final Map<String, dynamic> payload;

  const RemoteCommand({
    required super.protocolVersion,
    required super.messageId,
    required super.timestamp,
    required this.command,
    this.sessionId,
    this.payload = const {},
  }) : super(messageType: 'command');

  @override
  Map<String, dynamic> toMap() {
    return {
      'protocolVersion': protocolVersion,
      'messageId': messageId,
      'messageType': messageType,
      'timestamp': timestamp.toIso8601String(),
      'command': command,
      'sessionId': sessionId,
      'payload': payload,
    };
  }

  factory RemoteCommand.fromMap(Map<String, dynamic> map) {
    return RemoteCommand(
      protocolVersion: map['protocolVersion'] ?? 1,
      messageId: map['messageId'] ?? '',
      timestamp: DateTime.parse(map['timestamp']),
      command: map['command'] ?? '',
      sessionId: map['sessionId'],
      payload: Map<String, dynamic>.from(map['payload'] ?? {}),
    );
  }
}