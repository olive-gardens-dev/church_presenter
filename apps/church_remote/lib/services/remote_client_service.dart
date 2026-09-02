import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:remote_protocol/remote_protocol.dart';
import 'package:device_info_plus/device_info_plus.dart';

class RemoteState {
  final bool isConnected;
  final bool isRevoked;
  final List<String> permissions; // 🚨 RBAC: The UI uses this array to hide tabs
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
  final String _deviceId = 'dev_${DateTime.now().millisecondsSinceEpoch}';

  final Map<String, Completer<Map<String, dynamic>>> _pendingRequests = {};

  RemoteClientService() : super(RemoteState());

  Future<void> connect(String ip, int port, String pin) async {
    try {
      final wsUrl = Uri.parse('ws://$ip:$port/ws');
      _channel = WebSocketChannel.connect(wsUrl);

      await _channel!.ready;

      state = state.copyWith(isConnected: true, isRevoked: false);
      print('✅ Connected to Presenter at $ip:$port');

      String actualDeviceName = 'Unknown Device';
      String actualDeviceType = 'Mobile Device';

      try {
        final deviceInfo = DeviceInfoPlugin();
        if (Platform.isIOS) {
          final iosInfo = await deviceInfo.iosInfo;
          actualDeviceName = iosInfo.name;
          actualDeviceType = iosInfo.model;
        } else if (Platform.isAndroid) {
          final androidInfo = await deviceInfo.androidInfo;
          actualDeviceName = '${androidInfo.brand} ${androidInfo.model}';
          actualDeviceType = 'Android Device';
        } else if (Platform.isMacOS) {
          final macInfo = await deviceInfo.macOsInfo;
          actualDeviceName = macInfo.computerName;
          actualDeviceType = 'MacBook / Mac';
        } else if (Platform.isWindows) {
          final winInfo = await deviceInfo.windowsInfo;
          actualDeviceName = winInfo.computerName;
          actualDeviceType = 'Windows PC';
        }
      } catch (e) {
        actualDeviceName = Platform.localHostname;
      }

      final pairCommand = {
        'messageType': 'command',
        'command': 'auth.pair',
        'protocolVersion': 1,
        'messageId': _generateId(),
        'timestamp': DateTime.now().toIso8601String(),
        'payload': {
          'pin': pin,
          'deviceName': actualDeviceName,
          'deviceType': actualDeviceType,
          'deviceId': _deviceId,
          'userId': 'usr_admin'
        }
      };

      _channel!.sink.add(jsonEncode(pairCommand));

      _channel!.stream.listen(
            (message) => _handleIncomingMessage(message.toString()),
        onDone: () => _handleDisconnect(),
        onError: (error) => _handleDisconnect(),
      );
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

        // 🚨 RBAC PARSER: Extract granted permissions when the pair payload arrives
        if (map['success'] == true && map['payload'] != null && map['payload']['permissions'] != null) {
          final perms = List<String>.from(map['payload']['permissions']);
          state = state.copyWith(permissions: perms);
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