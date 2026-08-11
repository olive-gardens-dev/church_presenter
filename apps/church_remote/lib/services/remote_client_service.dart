import 'dart:async';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:remote_protocol/remote_protocol.dart';

class RemoteState {
  final bool isConnected;
  final String? activeSlideText;
  final int currentSlideIndex;
  final int totalSlides;
  final bool isBlack;
  final bool isClear;

  RemoteState({
    this.isConnected = false,
    this.activeSlideText,
    this.currentSlideIndex = 0,
    this.totalSlides = 0,
    this.isBlack = false,
    this.isClear = false,
  });

  RemoteState copyWith({
    bool? isConnected,
    String? activeSlideText,
    int? currentSlideIndex,
    int? totalSlides,
    bool? isBlack,
    bool? isClear,
  }) {
    return RemoteState(
      isConnected: isConnected ?? this.isConnected,
      activeSlideText: activeSlideText ?? this.activeSlideText,
      currentSlideIndex: currentSlideIndex ?? this.currentSlideIndex,
      totalSlides: totalSlides ?? this.totalSlides,
      isBlack: isBlack ?? this.isBlack,
      isClear: isClear ?? this.isClear,
    );
  }
}

class RemoteClientService extends StateNotifier<RemoteState> {
  WebSocketChannel? _channel;
  final String _deviceId = 'ipad_${DateTime.now().millisecondsSinceEpoch}';

  final Map<String, Completer<Map<String, dynamic>>> _pendingRequests = {};

  RemoteClientService() : super(RemoteState());

  void connect(String ip, int port, String pin) {
    try {
      final wsUrl = Uri.parse('ws://$ip:$port/ws');
      _channel = WebSocketChannel.connect(wsUrl);

      state = state.copyWith(isConnected: true);
      print('✅ Connected to Presenter at $ip:$port');

      final pairCmd = RemoteCommand(
        protocolVersion: 1,
        messageId: 'cmd_${DateTime.now().millisecondsSinceEpoch}',
        timestamp: DateTime.now(),
        command: 'auth.pair',
        payload: {'pin': pin, 'deviceName': 'Operator iPad', 'deviceId': _deviceId},
      );
      _sendCommand(pairCmd);

      _channel!.stream.listen(
            (message) => _handleIncomingMessage(message.toString()),
        onDone: () => _handleDisconnect(),
        onError: (error) => _handleDisconnect(),
      );
    } catch (e) {
      _handleDisconnect();
    }
  }

  void disconnect() {
    _channel?.sink.close();
    _handleDisconnect();
  }

  void _handleDisconnect() {
    _channel = null;
    state = state.copyWith(isConnected: false);
    for (var completer in _pendingRequests.values) {
      if (!completer.isCompleted) completer.completeError('Disconnected from Presenter');
    }
    _pendingRequests.clear();
  }

  void nextSlide() => _sendCommand(NextSlideCommand(protocolVersion: 1, messageId: _generateId(), timestamp: DateTime.now()));
  void previousSlide() => _sendCommand(PreviousSlideCommand(protocolVersion: 1, messageId: _generateId(), timestamp: DateTime.now()));
  void clearAudience() => _sendCommand(ClearOutputCommand(protocolVersion: 1, messageId: _generateId(), timestamp: DateTime.now(), target: 'audience'));

  void presentBibleVerse(String translationId, int book, int chapter, int verse) {
    _sendCommand(PresentBibleVerseCommand(
      protocolVersion: 1, messageId: _generateId(), timestamp: DateTime.now(),
      translationId: translationId, bookNum: book, chapterNum: chapter, verseNum: verse,
    ));
  }

  // 🚨 PHASE 5: Added Song Command
  void presentSong(String songId) {
    _sendCommand(PresentSongCommand(
      protocolVersion: 1, messageId: _generateId(), timestamp: DateTime.now(),
      songId: songId,
    ));
  }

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
    if (_channel != null && state.isConnected) {
      _channel!.sink.add(jsonEncode(command.toMap()));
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
          currentSlideIndex: payload['currentSlideIndex'] ?? 0,
          totalSlides: payload['totalSlides'] ?? 0,
          isBlack: payload['isBlack'] ?? false,
          isClear: payload['isClear'] ?? false,
        );
      } else if (map['messageType'] == 'response') {
        final requestId = map['requestId'];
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