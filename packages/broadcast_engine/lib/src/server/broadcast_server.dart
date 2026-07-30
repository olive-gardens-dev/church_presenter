import 'dart:async';
import 'dart:io';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as io;
import 'package:shelf_router/shelf_router.dart';
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class BroadcastServer {
  HttpServer? _server;
  final List<WebSocketChannel> _clients = [];
  final int port;

  // Caches the last sent payload so reconnecting clients sync instantly
  String _latestPayload = '{}';

  // We will inject the actual HTML/JS file into this variable in Phase 2
  String obsClientHtml = '<html><body style="color:white; background:black;"><h1>OBS Client Pending Phase 2...</h1></body></html>';

  BroadcastServer({this.port = 8080});

  bool get isRunning => _server != null;

  Future<void> start() async {
    if (_server != null) return;

    final router = Router();

    // 🌐 ROUTE 1: The HTTP endpoint serving the OBS HTML client
    router.get('/obs', (Request request) {
      return Response.ok(
        obsClientHtml,
        headers: {'content-type': 'text/html; charset=utf-8'},
      );
    });

    // ⚡️ ROUTE 2: The WebSocket endpoint for real-time JSON payloads
    router.get('/ws', webSocketHandler((WebSocketChannel webSocket) {
      _clients.add(webSocket);
      print('🔌 [BroadcastServer] OBS Client connected. Total active pipes: ${_clients.length}');

      // Immediately sync the newly connected client with the live screen state
      webSocket.sink.add(_latestPayload);

      webSocket.stream.listen(
            (message) {
          // Listen for incoming messages if we ever want OBS to trigger events in Church Presenter
          print('📥 [BroadcastServer] Message from OBS: $message');
        },
        onDone: () {
          _clients.remove(webSocket);
          print('🔌 [BroadcastServer] OBS Client disconnected. Total active pipes: ${_clients.length}');
        },
      );
    }));

    // Pipeline with CORS middleware ensures OBS Browser Sources don't get blocked
    final handler = const Pipeline()
        .addMiddleware(logRequests())
        .addMiddleware(_corsMiddleware())
        .addHandler(router.call);

    _server = await io.serve(handler, InternetAddress.anyIPv4, port, shared: true);
    print('🚀 [BroadcastServer] Live Presentation Server running! URL: http://${_server!.address.host}:${_server!.port}/obs');
  }

  /// Blasts the JSON RenderPayload to every connected OBS instance
  void broadcastPayload(String jsonPayload) {
    _latestPayload = jsonPayload;
    for (final client in _clients) {
      client.sink.add(jsonPayload);
    }
  }

  Future<void> stop() async {
    for (final client in _clients) {
      client.sink.close();
    }
    _clients.clear();
    await _server?.close(force: true);
    _server = null;
    print('🛑 [BroadcastServer] Server halted.');
  }

  Middleware _corsMiddleware() {
    return createMiddleware(
      requestHandler: (Request request) {
        if (request.method == 'OPTIONS') {
          return Response.ok('', headers: _corsHeaders);
        }
        return null;
      },
      responseHandler: (Response response) {
        return response.change(headers: _corsHeaders);
      },
    );
  }

  static const _corsHeaders = {
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
    'Access-Control-Allow-Headers': 'Origin, Content-Type',
  };
}