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

  String _latestPayload = '{}';

  // 🚨 FIX: Using a Dart RAW STRING (r''') so Dart compiler completely ignores the JS and CSS inside.
  final String obsClientHtml = r'''
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Church Presenter - OBS Client</title>
    <style>
        body, html {
            margin: 0; padding: 0;
            width: 100vw; height: 100vh;
            background-color: transparent !important;
            overflow: hidden;
            font-family: 'Arial', sans-serif; 
        }
        #canvas {
            position: absolute;
            left: 5%; top: 70%;
            width: 90%; height: 25%;
            display: flex;
            align-items: center; 
            justify-content: center;
            text-align: center;
        }
        #text-layer {
            font-weight: 800;
            line-height: 1.3;
            color: #FFFFFF;
            opacity: 0;
            transform: translateY(10px);
            transition: opacity 0.4s ease-in-out, transform 0.4s ease-out;
            max-width: 100%; max-height: 100%;
        }
        #text-layer.visible {
            opacity: 1;
            transform: translateY(0);
        }
        #connection-lost {
            position: absolute; top: 20px; left: 20px;
            color: red; font-weight: bold; font-family: monospace;
            background: rgba(0,0,0,0.8); padding: 5px 10px; border-radius: 5px;
            display: none;
        }
    </style>
</head>
<body>
    <div id="connection-lost">🔴 SERVER OFFLINE - RECONNECTING...</div>
    <div id="canvas">
        <div id="text-layer"></div>
    </div>

    <script>
        const textLayer = document.getElementById('text-layer');
        const warning = document.getElementById('connection-lost');
        let ws;

        function connectWebSocket() {
            const host = window.location.host;
            ws = new WebSocket('ws://' + host + '/ws');

            ws.onopen = () => { warning.style.display = 'none'; };
            ws.onmessage = (event) => {
                try {
                    const payload = JSON.parse(event.data);
                    renderPayload(payload);
                } catch (e) { console.error('Failed to parse payload', e); }
            };
            ws.onclose = () => {
                warning.style.display = 'block';
                textLayer.classList.remove('visible');
                setTimeout(connectWebSocket, 2000);
            };
            ws.onerror = (err) => { ws.close(); };
        }

        // Safe URL formatter for Google Fonts
        function loadGoogleFont(fontFamily) {
            if (!fontFamily) return;
            const formattedName = fontFamily.split(' ').join('+');
            const fontId = 'font-' + formattedName.toLowerCase();
            
            if (!document.getElementById(fontId)) {
                const link = document.createElement('link');
                link.id = fontId;
                link.rel = 'stylesheet';
                link.href = 'https://fonts.googleapis.com/css2?family=' + formattedName + '&display=swap';
                document.head.appendChild(link);
            }
        }

        function renderPayload(payload) {
            if (payload.isBlack || !payload.contentText || payload.contentText.trim() === '') {
                textLayer.classList.remove('visible');
                return;
            }

            const theme = payload.theme || {};
            const layers = theme.layers || [];
            let tLayer = layers.find(l => l.type === 'text');

            if (!tLayer) {
                tLayer = {
                    bounds: { x: 0.05, y: 0.70, width: 0.90, height: 0.25 },
                    typography: {
                        fontFamily: payload.fontName || 'Roboto',
                        fontWeight: 'w700',
                        fontColor: payload.fontColorValue || 0xFFFFFFFF,
                        maxSize: payload.fontSize || 80,
                        minSize: 24,
                        hasShadow: true,
                        shadowOffset: 4,
                        shadowBlur: 15,
                        hasStroke: true,
                        strokeWidth: 2
                    }
                };
            }

            const typo = tLayer.typography || {};
            const activeFontFamily = typo.fontFamily || payload.fontName || 'Roboto';
            
            // 1. Request the font
            loadGoogleFont(activeFontFamily);

            const canvas = document.getElementById('canvas');
            const bounds = tLayer.bounds || { x: 0.05, y: 0.70, width: 0.90, height: 0.25 };
            canvas.style.left = (bounds.x * 100) + '%';
            canvas.style.top = (bounds.y * 100) + '%';
            canvas.style.width = (bounds.width * 100) + '%';
            canvas.style.height = (bounds.height * 100) + '%';

            textLayer.classList.remove('visible');

            // 2. 🚨 FIX: Force OBS to WAIT until the font is physically loaded before rendering
            document.fonts.ready.then(function() {
                textLayer.innerHTML = payload.contentText.replace(/\n/g, '<br>');
                
                let hex = ((typo.fontColor || 0xFFFFFFFF) & 0x00FFFFFF).toString(16).padStart(6, '0');
                textLayer.style.color = '#' + hex;
                
                textLayer.style.fontFamily = '"' + activeFontFamily + '", sans-serif';
                textLayer.style.fontWeight = (typo.fontWeight || 'w700').replace('w', '');
                
                let shadowCSS = '';
                if (typo.hasShadow !== false) {
                    const offset = typo.shadowOffset || 4;
                    const blur = typo.shadowBlur || 15;
                    shadowCSS += offset + 'px ' + offset + 'px ' + blur + 'px rgba(0,0,0,0.8)';
                }
                if (typo.hasStroke) {
                    if (shadowCSS.length > 0) shadowCSS += ', ';
                    const sw = typo.strokeWidth || 2;
                    shadowCSS += '-' + sw + 'px -' + sw + 'px 0 #000, ' + sw + 'px -' + sw + 'px 0 #000, -' + sw + 'px ' + sw + 'px 0 #000, ' + sw + 'px ' + sw + 'px 0 #000';
                }
                textLayer.style.textShadow = shadowCSS;

                autoScaleFont(typo.maxSize || 80, typo.minSize || 24);
                textLayer.classList.add('visible');
            });
        }

        function autoScaleFont(maxSize, minSize) {
            const canvas = document.getElementById('canvas');
            let currentSize = maxSize;
            textLayer.style.fontSize = currentSize + 'px';

            while ((textLayer.scrollHeight > canvas.clientHeight || textLayer.scrollWidth > canvas.clientWidth) && currentSize > minSize) {
                currentSize -= 2;
                textLayer.style.fontSize = currentSize + 'px';
            }
        }

        connectWebSocket();
    </script>
</body>
</html>
  ''';

  BroadcastServer({this.port = 8080});

  bool get isRunning => _server != null;

  Future<void> start() async {
    if (_server != null) return;

    final router = Router();

    router.get('/obs', (Request request) {
      return Response.ok(
        obsClientHtml,
        headers: {'content-type': 'text/html; charset=utf-8'},
      );
    });

    router.get('/ws', webSocketHandler((WebSocketChannel webSocket) {
      _clients.add(webSocket);
      print('🔌 [BroadcastServer] OBS Client connected. Total active pipes: ${_clients.length}');

      webSocket.sink.add(_latestPayload);

      webSocket.stream.listen(
            (message) {
          print('📥 [BroadcastServer] Message from OBS: $message');
        },
        onDone: () {
          _clients.remove(webSocket);
          print('🔌 [BroadcastServer] OBS Client disconnected. Total active pipes: ${_clients.length}');
        },
      );
    }));

    final handler = const Pipeline()
        .addMiddleware(logRequests())
        .addMiddleware(_corsMiddleware())
        .addHandler(router.call);

    _server = await io.serve(handler, InternetAddress.anyIPv4, port, shared: true);
    print('🚀 [BroadcastServer] Live Presentation Server running! URL: http://${_server!.address.host}:${_server!.port}/obs');
  }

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