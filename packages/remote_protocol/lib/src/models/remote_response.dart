import 'base_message.dart';

/// Represents the Presenter's answer to a RemoteCommand (Success/Fail).
class RemoteResponse extends RemoteMessage {
  final String requestId; // The messageId of the command that triggered this
  final bool success;
  final String? errorCode;
  final String? errorMessage;
  final Map<String, dynamic> payload;

  const RemoteResponse({
    required super.protocolVersion,
    required super.messageId,
    required super.timestamp,
    required this.requestId,
    required this.success,
    this.errorCode,
    this.errorMessage,
    this.payload = const {},
  }) : super(messageType: 'response');

  @override
  Map<String, dynamic> toMap() {
    return {
      'protocolVersion': protocolVersion,
      'messageId': messageId,
      'messageType': messageType,
      'timestamp': timestamp.toIso8601String(),
      'requestId': requestId,
      'success': success,
      'errorCode': errorCode,
      'errorMessage': errorMessage,
      'payload': payload,
    };
  }

  factory RemoteResponse.fromMap(Map<String, dynamic> map) {
    return RemoteResponse(
      protocolVersion: map['protocolVersion'] ?? 1,
      messageId: map['messageId'] ?? '',
      timestamp: DateTime.parse(map['timestamp']),
      requestId: map['requestId'] ?? '',
      success: map['success'] ?? false,
      errorCode: map['errorCode'],
      errorMessage: map['errorMessage'],
      payload: Map<String, dynamic>.from(map['payload'] ?? {}),
    );
  }
}