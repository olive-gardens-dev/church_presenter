import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:remote_protocol/remote_protocol.dart';

/// Represents a single active remote device connected to the Presenter.
class ClientSession {
  final String sessionId;
  final WebSocketChannel _channel;

  // These will be populated in Phase 4 during the Pairing/Auth handshake
  String? deviceId;
  String? role;
  bool isAuthenticated = false;
  String? operatorId; // 🚨 Added so we can trace commands to specific users in the Audit Log

  ClientSession({
    required this.sessionId,
    required WebSocketChannel channel,
  }) : _channel = channel;

  /// Sends a strict RemoteMessage (Response, Event, or State) back to this specific iPad.
  void sendMessage(RemoteMessage message) {
    if (_channel.closeCode != null) return; // Don't send if disconnected
    final jsonString = jsonEncode(message.toMap());
    _channel.sink.add(jsonString);
  }

  /// Closes the connection gracefully.
  void disconnect([String reason = 'Normal Closure']) {
    _channel.sink.close(1000, reason);
  }
}