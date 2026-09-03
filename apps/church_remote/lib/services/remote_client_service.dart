import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:remote_protocol/remote_protocol.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class RemoteState {
  final bool isConnected;
  final bool isRevoked;
  final List<String> permissions;
  final String? activeSlideText;
  final String? nextSlideText;
  final int currentSlideIndex;
  final int totalSlides;
  final bool isBlack;
  final bool isClear;

  RemoteState({
    this.isConnected = false,
    this.isRevoked = false,
    this.permissions = const [],
    this.activeSlideText,
    this.nextSlideText,
    this.currentSlideIndex = 0,
    this.totalSlides = 0,
    this.isBlack = false,
    this.isClear = false,
  });

  RemoteState copyWith({
    bool? isConnected,
    bool? isRevoked,
    List<String>? permissions,
    String? activeSlideText,
    String? nextSlideText,
    int? currentSlideIndex,
    int? totalSlides,
    bool? isBlack,
    bool? isClear,
  }) {
    return RemoteState(
      isConnected: isConnected ?? this.isConnected,
      isRevoked: isRevoked ?? this.isRevoked,
      permissions: permissions ?? this.permissions,
      activeSlideText: activeSlideText ?? this.activeSlideText,
      nextSlideText: nextSlideText ?? this.nextSlideText,
      currentSlideIndex: currentSlideIndex ?? this.currentSlideIndex,
      totalSlides: totalSlides ?? this.totalSlides,
      isBlack: isBlack ?? this.isBlack,
      isClear: isClear ?? this.isClear,
    );
  }
}

class RemoteClientService extends StateNotifier<RemoteState> {
  WebSocketChannel? _channel;
  String? _persistentDeviceId;
  final Map<String, Completer<Map<String, dynamic>>> _pendingRequests = {};

  Timer? _statusTimer;

  RemoteClientService() : super(RemoteState());

  Future<String> _getOrCreateDeviceId() async {
    if (_persistentDeviceId != null) return _persistentDeviceId!;
    final prefs = await SharedPreferences.getInstance();
    String? storedId = prefs.getString('lefi_device_uuid');
    if (storedId == null) {
      storedId = 'dev_${DateTime.now().millisecondsSinceEpoch}';
      await prefs.setString('lefi_device_uuid', storedId);
    }
    _persistentDeviceId = storedId;
    return storedId;
  }

  Future<String> _getLocalIpAddress() async {
    try {
      for (var interface in await NetworkInterface.list()) {
        for (var addr in interface.addresses) {
          if (addr.type == InternetAddressType.IPv4 && !addr.isLoopback) {
            return addr.address;
          }
        }
      }
    } catch (_) {}
    return 'Unknown IP';
  }

  Future<Map<String, String>> _getDeviceMetadata() async {
    String name = 'Unknown Device';
    String type = 'Mobile Device';
    try {
      final deviceInfo = DeviceInfoPlugin();
      if (Platform.isIOS) {
        final iosInfo = await deviceInfo.iosInfo;
        name = iosInfo.name;
        type = iosInfo.model;
      } else if (Platform.isAndroid) {
        final androidInfo = await deviceInfo.androidInfo;
        name = '${androidInfo.brand} ${androidInfo.model}';
        type = 'Android Device';
      } else if (Platform.isMacOS) {
        final macInfo = await deviceInfo.macOsInfo;
        name = macInfo.computerName;
        type = 'MacBook / Mac';
      }
    } catch (e) {
      name = Platform.localHostname;
    }
    return {'name': name, 'type': type};
  }

  void _startStatusPing() {
    _statusTimer?.cancel();
    _statusTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      refreshPermissions(); // Self-healing background heartbeat
    });
  }

  // 🚨 NEW: Zombie socket killer. If the server doesn't respond in 3 seconds, it rips the socket down.
  Future<Map<String, dynamic>> _sendRawRequest(Map<String, dynamic> map) async {
    if (_channel == null || !state.isConnected) throw Exception("Not connected");
    final completer = Completer<Map<String, dynamic>>();
    final reqId = map['messageId'];
    _pendingRequests[reqId] = completer;

    _channel!.sink.add(jsonEncode(map));

    return completer.future.timeout(const Duration(seconds: 3), onTimeout: () {
      _pendingRequests.remove(reqId);
      throw Exception('Zombie socket timeout');
    });
  }

  // 🚨 UPDATED: Manual & Background Refresh. Detects dead sockets and forcibly recovers.
  Future<void> refreshPermissions() async {
    try {
      if (_channel == null || !state.isConnected) {
        await tryAutoReconnect();
        return;
      }

      await _sendRawRequest({
        'messageType': 'command',
        'command': 'auth.status',
        'protocolVersion': 1,
        'messageId': _generateId(),
        'timestamp': DateTime.now().toIso8601String(),
        'payload': {}
      });
    } catch (e) {
      print('Zombie socket detected: $e. Forcing hard reconnect...');
      _handleDisconnect();
      await tryAutoReconnect();
    }
  }

  Future<bool> tryAutoReconnect() async {
    final prefs = await SharedPreferences.getInstance();
    final ip = prefs.getString('last_ip');
    final port = prefs.getInt('last_port');
    if (ip == null || port == null) return false;

    try {
      final wsUrl = Uri.parse('ws://$ip:$port/ws');
      _channel = WebSocketChannel.connect(wsUrl);
      await _channel!.ready;

      final deviceId = await _getOrCreateDeviceId();
      final actualIp = await _getLocalIpAddress();
      final meta = await _getDeviceMetadata();

      final reqId = 'auto_conn_${DateTime.now().millisecondsSinceEpoch}';
      final pairCommand = {
        'messageType': 'command',
        'command': 'auth.pair',
        'protocolVersion': 1,
        'messageId': reqId,
        'timestamp': DateTime.now().toIso8601String(),
        'payload': {
          'pin': '',
          'deviceName': meta['name'],
          'deviceType': meta['type'],
          'deviceId': deviceId,
          'ipAddress': actualIp,
          'userId': 'unassigned'
        }
      };

      final completer = Completer<bool>();

      _channel!.stream.listen(
            (message) {
          final raw = message.toString();
          try {
            final map = jsonDecode(raw);
            if (map['messageType'] == 'response' && map['requestId'] == reqId) {
              if (map['success'] == true) {
                final perms = List<String>.from(map['payload']['permissions'] ?? []);
                state = state.copyWith(isConnected: true, isRevoked: false, permissions: perms);
                _startStatusPing();
                completer.complete(true);
              } else {
                completer.complete(false);
              }
            } else {
              _handleIncomingMessage(raw);
            }
          } catch (_) {}
        },
        onDone: () {
          if (!completer.isCompleted) completer.complete(false);
          _handleDisconnect();
        },
        onError: (e) {
          if (!completer.isCompleted) completer.complete(false);
          _handleDisconnect();
        },
      );

      _channel!.sink.add(jsonEncode(pairCommand));
      return await completer.future.timeout(const Duration(seconds: 4));
    } catch (e) {
      return false;
    }
  }

  Future<void> connect(String ip, int port, String pin) async {
    try {
      final wsUrl = Uri.parse('ws://$ip:$port/ws');
      _channel = WebSocketChannel.connect(wsUrl);
      await _channel!.ready;

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('last_ip', ip);
      await prefs.setInt('last_port', port);

      final deviceId = await _getOrCreateDeviceId();
      final actualIp = await _getLocalIpAddress();
      final meta = await _getDeviceMetadata();

      final pairCommand = {
        'messageType': 'command',
        'command': 'auth.pair',
        'protocolVersion': 1,
        'messageId': _generateId(),
        'timestamp': DateTime.now().toIso8601String(),
        'payload': {
          'pin': pin,
          'deviceName': meta['name'],
          'deviceType': meta['type'],
          'deviceId': deviceId,
          'ipAddress': actualIp,
          'userId': 'unassigned'
        }
      };

      _channel!.sink.add(jsonEncode(pairCommand));

      _channel!.stream.listen(
            (message) => _handleIncomingMessage(message.toString()),
        onDone: () => _handleDisconnect(),
        onError: (error) => _handleDisconnect(),
      );

      _startStatusPing();

    } catch (e) {
      print('Connection Error: $e');
      _handleDisconnect();
    }
  }

  void disconnect() {
    _channel?.sink.close();
    _handleDisconnect();
  }

  void _handleDisconnect() {
    _channel = null;
    _statusTimer?.cancel();
    state = state.copyWith(isConnected: false, isRevoked: state.isRevoked);
    for (var completer in _pendingRequests.values) {
      if (!completer.isCompleted) completer.completeError('Disconnected from Presenter');
    }
    _pendingRequests.clear();
  }

  void nextSlide() => _sendCommand(NextSlideCommand(protocolVersion: 1, messageId: _generateId(), timestamp: DateTime.now()));
  void previousSlide() => _sendCommand(PreviousSlideCommand(protocolVersion: 1, messageId: _generateId(), timestamp: DateTime.now()));
  void clearAudience() => _sendCommand(ClearOutputCommand(protocolVersion: 1, messageId: _generateId(), timestamp: DateTime.now(), target: 'audience'));
  void presentBibleVerse(String translationId, int book, int chapter, int verse) => _sendCommand(PresentBibleVerseCommand(protocolVersion: 1, messageId: _generateId(), timestamp: DateTime.now(), translationId: translationId, bookNum: book, chapterNum: chapter, verseNum: verse));
  void presentSong(String songId) => _sendCommand(PresentSongCommand(protocolVersion: 1, messageId: _generateId(), timestamp: DateTime.now(), songId: songId));
  void playMedia(String mediaPath) => _sendCommand(PlayMediaCommand(protocolVersion: 1, messageId: _generateId(), timestamp: DateTime.now(), mediaPath: mediaPath));
  void stopMedia() => _sendCommand(StopMediaCommand(protocolVersion: 1, messageId: _generateId(), timestamp: DateTime.now()));
  void toggleOutput(String displayType, bool isOn) => _sendCommand(ToggleOutputCommand(protocolVersion: 1, messageId: _generateId(), timestamp: DateTime.now(), displayType: displayType, isOn: isOn));
  void triggerObsAction(String action) => _sendCommand(ObsActionCommand(protocolVersion: 1, messageId: _generateId(), timestamp: DateTime.now(), action: action));
  void changeObsScene(String sceneName) => _sendCommand(ChangeObsSceneCommand(protocolVersion: 1, messageId: _generateId(), timestamp: DateTime.now(), sceneName: sceneName));

  Future<Map<String, dynamic>> sendRequest(RemoteCommand command) async {
    if (_channel == null || !state.isConnected) throw Exception("Not connected");
    final completer = Completer<Map<String, dynamic>>();
    _pendingRequests[command.messageId] = completer;
    _sendCommand(command);
    return completer.future.timeout(const Duration(seconds: 5), onTimeout: () {
      _pendingRequests.remove(command.messageId);
      throw Exception('Request timed out');
    });
  }

  void _sendCommand(RemoteCommand command) {
    if (_channel != null && state.isConnected && !state.isRevoked) {
      final map = command.toMap();
      map['messageType'] = 'command';
      _channel!.sink.add(jsonEncode(map));
    }
  }

  String _generateId() => 'cmd_${DateTime.now().millisecondsSinceEpoch}';

  void _handleIncomingMessage(String rawJson) {
    try {
      final map = jsonDecode(rawJson);

      if (map['messageType'] == 'event' && map['eventType'] == 'presentation.stateChanged') {
        final payload = map['payload'] as Map<String, dynamic>;
        state = state.copyWith(
          activeSlideText: payload['activeSlideText'],
          nextSlideText: payload['nextSlideText'],
          currentSlideIndex: payload['currentSlideIndex'] ?? 0,
          totalSlides: payload['totalSlides'] ?? 0,
          isBlack: payload['isBlack'] ?? false,
          isClear: payload['isClear'] ?? false,
        );
      } else if (map['messageType'] == 'response') {
        final requestId = map['requestId'];

        if (map['success'] == false && map['errorCode'] == 'ACCESS_REVOKED') {
          state = state.copyWith(isRevoked: true, isConnected: false);
          _channel?.sink.close();
          return;
        }

        if (map['success'] == true && map['payload'] != null && map['payload']['permissions'] != null) {
          final perms = List<String>.from(map['payload']['permissions']);

          if (!state.isConnected || state.permissions.join(',') != perms.join(',')) {
            state = state.copyWith(isConnected: true, isRevoked: false, permissions: perms);
          }
        }

        if (_pendingRequests.containsKey(requestId)) {
          if (map['success'] == true) {
            _pendingRequests[requestId]!.complete(map['payload'] ?? {});
          } else {
            _pendingRequests[requestId]!.completeError(map['errorMessage'] ?? 'Unknown Error');
          }
          _pendingRequests.remove(requestId);
        }
      }
    } catch (e) {
      print('Error parsing message: $e');
    }
  }
}

final remoteClientProvider = StateNotifierProvider<RemoteClientService, RemoteState>((ref) {
  return RemoteClientService();
});