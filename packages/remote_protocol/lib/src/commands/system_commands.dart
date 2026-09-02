import '../models/remote_command.dart';

class FetchMediaCommand extends RemoteCommand {
  FetchMediaCommand({
    required super.protocolVersion,
    required super.messageId,
    required super.timestamp,
  }) : super(command: 'media.fetch', payload: {});
}

class PlayMediaCommand extends RemoteCommand {
  PlayMediaCommand({
    required super.protocolVersion,
    required super.messageId,
    required super.timestamp,
    required String mediaPath,
  }) : super(command: 'media.play', payload: {'mediaPath': mediaPath});
}

class StopMediaCommand extends RemoteCommand {
  StopMediaCommand({
    required super.protocolVersion,
    required super.messageId,
    required super.timestamp,
  }) : super(command: 'media.stop', payload: {});
}

class ToggleOutputCommand extends RemoteCommand {
  ToggleOutputCommand({
    required super.protocolVersion,
    required super.messageId,
    required super.timestamp,
    required String displayType, // 'audience', 'stage', 'musicians'
    required bool isOn,
  }) : super(command: 'output.toggle', payload: {'displayType': displayType, 'isOn': isOn});
}

class ObsActionCommand extends RemoteCommand {
  ObsActionCommand({
    required super.protocolVersion,
    required super.messageId,
    required super.timestamp,
    required String action, // 'startStream', 'stopStream', 'startRecord', 'stopRecord'
  }) : super(command: 'obs.action', payload: {'action': action});
}

// 🚨 NEW: Fetch and Change OBS Scenes
class FetchObsScenesCommand extends RemoteCommand {
  FetchObsScenesCommand({
    required super.protocolVersion,
    required super.messageId,
    required super.timestamp,
  }) : super(command: 'obs.fetchScenes', payload: {});
}

class ChangeObsSceneCommand extends RemoteCommand {
  ChangeObsSceneCommand({
    required super.protocolVersion,
    required super.messageId,
    required super.timestamp,
    required String sceneName,
  }) : super(command: 'obs.changeScene', payload: {'sceneName': sceneName});
}