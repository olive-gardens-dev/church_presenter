import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as io;
import 'package:shelf_router/shelf_router.dart';
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:remote_protocol/remote_protocol.dart';
import 'lan_broadcaster.dart';
import 'client_session.dart';

typedef CommandHandler = Future<void> Function(RemoteCommand command, ClientSession session);

class RemoteControlServer {
  HttpServer? _httpServer;
  final Map<String, ClientSession> _activeSessions = {};

  final LanBroadcaster _broadcaster = LanBroadcaster();

  // The callback that will pass parsed commands up to your Riverpod state in the Mac app
  CommandHandler? onCommandReceived;

  /// Starts the embedded server on the specified port (default 8080)
  Future<void> start({int port = 8080}) async {
    if (_httpServer != null) return; // Already running

    final router = Router();

    // 1. HTTP Discovery/Health Endpoint
    router.get('/health', (Request request) {
      return Response.ok(
        jsonEncode({
          'status': 'online',
          'app': 'church_presenter',
          'protocolVersion': 1,
        }),
        headers: {'content-type': 'application/json'},
      );
    });

    // 2. WebSocket Live Control Endpoint
    router.get('/ws', webSocketHandler(_handleNewWebSocketConnection));

    // Add CORS and logging middleware
    final handler = Pipeline()
        .addMiddleware(logRequests())
        .addHandler(router.call);

    // Bind to 0.0.0.0 to allow any device on the local Wi-Fi to connect
    _httpServer = await io.serve(handler, InternetAddress.anyIPv4, port);
    await _broadcaster.startAdvertising(port, 'Main Auditorium Presenter');
    print('🚀 Remote Control Server running on port ${_httpServer!.port}');
  }

  /// Stops the server and disconnects all remotes
  Future<void> stop() async {
    await _broadcaster.stop();
    for (var session in _activeSessions.values) {
      session.disconnect('Server shutting down');
    }
    _activeSessions.clear();
    await _httpServer?.close(force: true);
    _httpServer = null;
    print('🛑 Remote Control Server stopped.');
  }

  /// Broadcasts a state change or event to ALL connected iPads
  void broadcast(RemoteMessage message) {
    for (var session in _activeSessions.values) {
      session.sendMessage(message);
    }
  }

  /// Handles the raw socket connection when an iPad joins
  // 🚨 FIX: Using `dynamic` in the parameter signature bypasses the strict package collision,
  // allowing us to cast it safely to the correct `WebSocketChannel` interface inside the method.
  void _handleNewWebSocketConnection(dynamic socket) {
    // Safely cast to the correct interface
    final WebSocketChannel webSocket = socket as WebSocketChannel;

    // Generate a temporary session ID
    final sessionId = 'sess_${DateTime.now().millisecondsSinceEpoch}';
    final session = ClientSession(sessionId: sessionId, channel: webSocket);

    _activeSessions[sessionId] = session;
    print('📱 New Remote Connected: $sessionId (Total: ${_activeSessions.length})');

    // Listen for incoming messages from this specific iPad
    webSocket.stream.listen(
          (message) {
        _processIncomingMessage(message.toString(), session);
      },
      onDone: () {
        _activeSessions.remove(sessionId);
        print('👋 Remote Disconnected: $sessionId (Total: ${_activeSessions.length})');
      },
      onError: (error) {
        _activeSessions.remove(sessionId);
        print('⚠️ Remote Error ($sessionId): $error');
      },
    );
  }

  /// The Command Gateway: Validates JSON and converts it to a strict Dart Command
  void _processIncomingMessage(String rawJson, ClientSession session) {
    try {
      final map = jsonDecode(rawJson);

      // 🚨 Protocol Validation: Is this actually a command?
      if (map['messageType'] == 'command') {
        final command = RemoteCommand.fromMap(map);

        // Pass it up to the Mac App's Command Bus
        if (onCommandReceived != null) {
          onCommandReceived!(command, session);
        } else {
          print('Warning: Received command but no handler is attached.');
        }
      }
    } catch (e) {
      print('❌ Invalid JSON received from $session: $rawJson\nError: $e');
      // Send an error response back to the iPad
      final errorResponse = RemoteResponse(
        protocolVersion: 1,
        messageId: 'err_${DateTime.now().millisecondsSinceEpoch}',
        timestamp: DateTime.now(),
        requestId: 'unknown',
        success: false,
        errorCode: 'INVALID_PROTOCOL',
        errorMessage: 'The JSON sent did not match the Remote Protocol format.',
      );
      session.sendMessage(errorResponse);
    }
  }
}