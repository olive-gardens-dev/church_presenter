import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as io;
import 'package:shelf_router/shelf_router.dart';
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:remote_protocol/remote_protocol.dart';

import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path/path.dart';

import 'lan_broadcaster.dart';
import 'client_session.dart';

typedef CommandHandler = Future<void> Function(RemoteCommand command, ClientSession session);

class RemoteControlServer {
  HttpServer? _httpServer;
  final Map<String, ClientSession> _activeSessions = {};

  final LanBroadcaster _broadcaster = LanBroadcaster();

  CommandHandler? onCommandReceived;

  Future<void> start({int port = 8080}) async {
    if (_httpServer != null) return;

    final router = Router();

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

    router.get('/ws', webSocketHandler(_handleNewWebSocketConnection));

    final handler = Pipeline()
        .addMiddleware(logRequests())
        .addHandler(router.call);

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

  Future<String> _getSecureDatabasePath() async {
    final homeDir = Platform.environment['HOME'];
    if (homeDir == null) throw Exception('Cannot determine HOME directory for secure storage.');

    final lefiAppSupportDir = join(homeDir, 'Library', 'Application Support', 'LEFI');
    await Directory(lefiAppSupportDir).create(recursive: true);

    return join(lefiAppSupportDir, 'security_trust.db');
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

  Future<void> _processIncomingMessage(String rawJson, ClientSession session) async {
    try {
      final map = jsonDecode(rawJson);

      if (map['messageType'] == 'command') {
        final command = RemoteCommand.fromMap(map);

        if (command.command == 'auth.pair') {
          final deviceName = command.payload['deviceName'] as String? ?? 'Mobile Device';
          final deviceType = command.payload['deviceType'] as String? ?? 'Mobile Device';
          final providedDeviceId = command.payload['deviceId'] as String? ?? 'dev_${DateTime.now().millisecondsSinceEpoch}';
          final providedPin = command.payload['pin'] as String?;

          sqfliteFfiInit();
          final databaseFactory = databaseFactoryFfi;
          final path = await _getSecureDatabasePath();
          final db = await databaseFactory.openDatabase(path);

          // Check if device is already paired and trusted
          final existingDevice = await db.query('devices', where: 'id = ?', whereArgs: [providedDeviceId]);

          if (existingDevice.isNotEmpty) {
            if ((existingDevice.first['isBlocked'] as int) == 1) {
              _sendError(session, command.messageId, 'ACCESS_REVOKED', 'This device has been blocked by the Administrator.');
              await Future.delayed(const Duration(milliseconds: 500));
              session.disconnect('Blocked by Admin');
              return;
            }
            // Device is trusted! Grab the current assigned user
            session.operatorId = existingDevice.first['linkedUserId'] as String;
          } else {
            if (providedPin == null || providedPin.isEmpty) {
              _sendError(session, command.messageId, 'MISSING_PIN', 'A pairing PIN is required.');
              return;
            }

            final pinCheck = await db.query('pairing_pins', where: 'pin = ?', whereArgs: [providedPin]);
            if (pinCheck.isEmpty) {
              _sendError(session, command.messageId, 'INVALID_PIN', 'The PIN is invalid or has already been used.');
              return;
            }

            final expiresAt = DateTime.parse(pinCheck.first['expiresAt'] as String);
            if (DateTime.now().isAfter(expiresAt)) {
              await db.delete('pairing_pins', where: 'pin = ?', whereArgs: [providedPin]);
              _sendError(session, command.messageId, 'EXPIRED_PIN', 'The PIN has expired.');
              return;
            }

            // Valid PIN: Destroy it immediately
            await db.delete('pairing_pins', where: 'pin = ?', whereArgs: [providedPin]);

            final userId = command.payload['userId'] as String? ?? 'usr_admin';

            await db.insert('devices', {
              'id': providedDeviceId,
              'name': deviceName,
              'deviceType': deviceType,
              'ipAddress': 'Local Network',
              'linkedUserId': userId,
              'isBlocked': 0,
              'pairedAt': DateTime.now().toIso8601String(),
            });
            session.operatorId = userId;
          }

          // 🚨 RBAC: Retrieve the permissions for this operator's assigned role
          List<String> userPermissions = [];
          final opResults = await db.query('operators', where: 'id = ?', whereArgs: [session.operatorId]);
          if (opResults.isNotEmpty) {
            final roleResults = await db.query('roles', where: 'id = ?', whereArgs: [opResults.first['roleId']]);
            if (roleResults.isNotEmpty) {
              userPermissions = (roleResults.first['permissions'] as String).split(',');
            }
          }

          session.isAuthenticated = true;
          session.deviceId = providedDeviceId;

          final successResponse = RemoteResponse(
            protocolVersion: 1,
            messageId: 'res_${DateTime.now().millisecondsSinceEpoch}',
            timestamp: DateTime.now(),
            requestId: command.messageId,
            success: true,
            // 🚨 RBAC: Send the permissions to the iPad so it can hide unauthorized tabs
            payload: {'status': 'paired', 'deviceId': providedDeviceId, 'permissions': userPermissions},
          );
          session.sendMessage(successResponse);
          return;
        }

        if (session.isAuthenticated && command.command != 'auth.pair') {
          sqfliteFfiInit();
          final databaseFactory = databaseFactoryFfi;

          final path = await _getSecureDatabasePath();
          final db = await databaseFactory.openDatabase(path);

          // LIVE KILL-SWITCH CHECK: Verify on every single command
          final results = await db.query('devices', where: 'id = ?', whereArgs: [session.deviceId]);
          if (results.isNotEmpty) {
            if ((results.first['isBlocked'] as int) == 1) {
              _sendError(session, command.messageId, 'ACCESS_REVOKED', 'Your access has been revoked by the System Administrator.');
              await Future.delayed(const Duration(milliseconds: 500));
              session.disconnect('Blocked by Admin');
              return;
            }
            // Dynamically update the operatorId in case the Admin reassigned it
            session.operatorId = results.first['linkedUserId'] as String;
          }

          // 🚨 RBAC SERVER ENFORCEMENT: Verify Operator has permission to run this specific command
          final opResults = await db.query('operators', where: 'id = ?', whereArgs: [session.operatorId]);
          if (opResults.isNotEmpty) {
            final roleResults = await db.query('roles', where: 'id = ?', whereArgs: [opResults.first['roleId']]);
            if (roleResults.isNotEmpty) {
              final perms = (roleResults.first['permissions'] as String).split(',');
              // If not Super Admin ('*') and does not have the explicit permission, BLOCK IT.
              if (!perms.contains('*') && !perms.contains(command.command)) {
                _sendError(session, command.messageId, 'UNAUTHORIZED_ACTION', 'Your assigned role does not have permission to perform this action.');
                return; // Physically block the command from executing
              }
            }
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
            print('Warning: Received command but no handler is attached.');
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