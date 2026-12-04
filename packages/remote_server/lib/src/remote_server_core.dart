import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:meta/meta.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as io;
import 'package:shelf_router/shelf_router.dart';
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:remote_protocol/remote_protocol.dart';

import 'package:sqflite/sqflite.dart';
import 'package:sqlite_engine/sqlite_engine.dart';

import 'lan_broadcaster.dart';
import 'client_session.dart';

typedef CommandHandler = Future<void> Function(RemoteCommand command, ClientSession session);

class RemoteControlServer {
  HttpServer? _httpServer;
  final Map<String, ClientSession> _activeSessions = {};
  final LanBroadcaster _broadcaster = LanBroadcaster();
  CommandHandler? onCommandReceived;

  final SupportDirectoryProvider? _supportDirectoryProvider;
  final String? _canonicalPathOverride;
  final String? _legacyPathOverride;
  final bool? _isMacOsOverride;
  final String? _homeDirectoryOverride;
  final DatabaseFactory? _databaseFactoryOverride;

  Database? _db;
  Future<Database>? _dbOpenFuture;

  RemoteControlServer({
    SupportDirectoryProvider? supportDirectoryProvider,
    String? canonicalPathOverride,
    String? legacyPathOverride,
    bool? isMacOsOverride,
    String? homeDirectoryOverride,
    DatabaseFactory? databaseFactoryOverride,
  })  : _supportDirectoryProvider = supportDirectoryProvider,
        _canonicalPathOverride = canonicalPathOverride,
        _legacyPathOverride = legacyPathOverride,
        _isMacOsOverride = isMacOsOverride,
        _homeDirectoryOverride = homeDirectoryOverride,
        _databaseFactoryOverride = databaseFactoryOverride;

  // 🚨 OPTIMIZATION: Singleton Database Connection to prevent SQLite file locks
  Future<Database> _getDatabase() async {
    if (_db != null && _db!.isOpen) return _db!;
    if (_dbOpenFuture != null) return await _dbOpenFuture!;

    final future = () async {
      final db = await SecurityTrustDatabase.open(
        supportDirectoryProvider: _supportDirectoryProvider,
        canonicalPathOverride: _canonicalPathOverride,
        legacyPathOverride: _legacyPathOverride,
        isMacOsOverride: _isMacOsOverride,
        homeDirectoryOverride: _homeDirectoryOverride,
        databaseFactoryOverride: _databaseFactoryOverride,
      );
      _db = db;
      return db;
    }();
    _dbOpenFuture = future;
    try {
      return await future;
    } finally {
      _dbOpenFuture = null;
    }
  }

  @visibleForTesting
  Future<Database> getDatabaseForTesting() => _getDatabase();

  Future<void> start({int port = 8080}) async {
    if (_httpServer != null) return;

    final router = Router();
    router.get('/health', (Request request) {
      return Response.ok(
        jsonEncode({'status': 'online', 'app': 'church_presenter', 'protocolVersion': 1}),
        headers: {'content-type': 'application/json'},
      );
    });

    router.get('/ws', webSocketHandler(_handleNewWebSocketConnection));

    final handler = Pipeline().addMiddleware(logRequests()).addHandler(router.call);
    _httpServer = await io.serve(handler, InternetAddress.anyIPv4, port);
    await _broadcaster.startAdvertising(port, 'Main Auditorium Presenter');
    print('🚀 Remote Control Server running on port ${_httpServer!.port}');
  }

  Future<void> stop() async {
    await _broadcaster.stop();
    for (var session in _activeSessions.values) {
      session.disconnect('Server shutting down');
    }
    _activeSessions.clear();
    await _httpServer?.close(force: true);
    _httpServer = null;
    if (_dbOpenFuture != null) {
      try {
        await _dbOpenFuture;
      } catch (_) {}
    }
    if (_db != null && _db!.isOpen) {
      await _db!.close();
    }
    _db = null;
    _dbOpenFuture = null;
    print('🛑 Remote Control Server stopped.');
  }

  void broadcast(RemoteMessage message) {
    for (var session in _activeSessions.values) {
      session.sendMessage(message);
    }
  }

  void _handleNewWebSocketConnection(dynamic socket) {
    final WebSocketChannel webSocket = socket as WebSocketChannel;
    final sessionId = 'sess_${DateTime.now().millisecondsSinceEpoch}';
    final session = ClientSession(sessionId: sessionId, channel: webSocket);

    _activeSessions[sessionId] = session;
    print('📱 New Remote Connected: $sessionId (Total: ${_activeSessions.length})');

    webSocket.stream.listen(
          (message) => _processIncomingMessage(message.toString(), session),
      onDone: () {
        _activeSessions.remove(sessionId);
        print('👋 Remote Disconnected: $sessionId');
      },
      onError: (error) {
        _activeSessions.remove(sessionId);
        print('⚠️ Remote Error ($sessionId): $error');
      },
    );
  }

  void _sendError(ClientSession session, String requestId, String code, String message) {
    session.sendMessage(RemoteResponse(
      protocolVersion: 1,
      messageId: 'err_${DateTime.now().millisecondsSinceEpoch}',
      timestamp: DateTime.now(),
      requestId: requestId,
      success: false,
      errorCode: code,
      errorMessage: message,
    ));
  }

  // 🚨 THE FIX: Force default Presenter permissions if unassigned or DB missing
  Future<List<String>> _getLivePermissions(String operatorId) async {
    if (operatorId == 'unassigned') {
      return ['presentation.next', 'presentation.previous', 'presentation.clear'];
    }

    final db = await _getDatabase();
    final roleResults = await db.query('roles', where: 'id = ?', whereArgs: [operatorId]);
    if (roleResults.isNotEmpty) {
      return (roleResults.first['permissions'] as String).split(',');
    }

    // Absolute fallback safety net so the iPad never bricks
    return ['presentation.next', 'presentation.previous', 'presentation.clear'];
  }

  Future<void> _processIncomingMessage(String rawJson, ClientSession session) async {
    try {
      final map = jsonDecode(rawJson);

      if (map['messageType'] == 'command') {
        final command = RemoteCommand.fromMap(map);
        final db = await _getDatabase();

        if (command.command == 'auth.pair') {
          final deviceName = command.payload['deviceName'] as String? ?? 'Mobile Device';
          final deviceType = command.payload['deviceType'] as String? ?? 'Mobile Device';
          final providedDeviceId = command.payload['deviceId'] as String? ?? 'dev_${DateTime.now().millisecondsSinceEpoch}';
          final providedPin = command.payload['pin'] as String?;

          final existingDevice = await db.query('devices', where: 'id = ?', whereArgs: [providedDeviceId]);

          if (existingDevice.isNotEmpty) {
            if ((existingDevice.first['isBlocked'] as int) == 1) {
              _sendError(session, command.messageId, 'ACCESS_REVOKED', 'This device has been blocked.');
              await Future.delayed(const Duration(milliseconds: 500));
              session.disconnect('Blocked by Admin');
              return;
            }
            session.operatorId = existingDevice.first['linkedUserId'] as String;
          } else {
            if (providedPin == null || providedPin.isEmpty) {
              _sendError(session, command.messageId, 'MISSING_PIN', 'A pairing PIN is required.');
              return;
            }

            final pinCheck = await db.query('pairing_pins', where: 'pin = ?', whereArgs: [providedPin]);
            if (pinCheck.isEmpty) {
              _sendError(session, command.messageId, 'INVALID_PIN', 'The PIN is invalid.');
              return;
            }

            final expiresAt = DateTime.parse(pinCheck.first['expiresAt'] as String);
            if (DateTime.now().isAfter(expiresAt)) {
              await db.delete('pairing_pins', where: 'pin = ?', whereArgs: [providedPin]);
              _sendError(session, command.messageId, 'EXPIRED_PIN', 'The PIN has expired.');
              return;
            }

            await db.delete('pairing_pins', where: 'pin = ?', whereArgs: [providedPin]);
            final userId = command.payload['userId'] as String? ?? 'unassigned';

            await db.insert('devices', {
              'id': providedDeviceId,
              'name': deviceName,
              'deviceType': deviceType,
              'ipAddress': command.payload['ipAddress'] as String? ?? 'Unknown IP',
              'linkedUserId': userId,
              'isBlocked': 0,
              'pairedAt': DateTime.now().toIso8601String(),
            });
            session.operatorId = userId;
          }

          // Instantly grab the live or fallback permissions
          final userPermissions = await _getLivePermissions(session.operatorId!);

          session.isAuthenticated = true;
          session.deviceId = providedDeviceId;

          final successResponse = RemoteResponse(
            protocolVersion: 1,
            messageId: 'res_${DateTime.now().millisecondsSinceEpoch}',
            timestamp: DateTime.now(),
            requestId: command.messageId,
            success: true,
            payload: {'status': 'paired', 'deviceId': providedDeviceId, 'permissions': userPermissions},
          );
          session.sendMessage(successResponse);
          return;
        }

        if (session.isAuthenticated && command.command != 'auth.pair') {
          final results = await db.query('devices', where: 'id = ?', whereArgs: [session.deviceId]);
          if (results.isNotEmpty) {
            if ((results.first['isBlocked'] as int) == 1) {
              _sendError(session, command.messageId, 'ACCESS_REVOKED', 'Access revoked by Admin.');
              await Future.delayed(const Duration(milliseconds: 500));
              session.disconnect('Blocked by Admin');
              return;
            }
            session.operatorId = results.first['linkedUserId'] as String;
          }

          final perms = await _getLivePermissions(session.operatorId!);

          if (command.command == 'auth.status') {
            session.sendMessage(RemoteResponse(
              protocolVersion: 1,
              messageId: 'res_${DateTime.now().millisecondsSinceEpoch}',
              timestamp: DateTime.now(),
              requestId: command.messageId,
              success: true,
              payload: {'permissions': perms},
            ));
            return;
          }

          if (!perms.contains('*') && !perms.contains(command.command)) {
            _sendError(session, command.messageId, 'UNAUTHORIZED_ACTION', 'Your assigned role does not have permission.');
            return;
          }

          await db.insert('audit_logs', {
            'command': command.command,
            'deviceId': session.deviceId ?? 'Unknown Device',
            'operatorId': session.operatorId ?? 'Unknown Operator',
            'timestamp': DateTime.now().toIso8601String(),
          });

          if (onCommandReceived != null) {
            await onCommandReceived!(command, session);
          } else {
            print('Warning: Received command but no handler attached.');
          }
        } else if (!session.isAuthenticated) {
          final errorResponse = RemoteResponse(
            protocolVersion: 1,
            messageId: 'err_${DateTime.now().millisecondsSinceEpoch}',
            timestamp: DateTime.now(),
            requestId: command.messageId,
            success: false,
            errorCode: 'UNAUTHORIZED',
            errorMessage: 'Device is not paired.',
          );
          session.sendMessage(errorResponse);
        }
      }
    } catch (e) {
      print('❌ Invalid JSON received or Server Error: $e');
    }
  }
}