import '../models/remote_command.dart';

/// Command to search the Song database from the remote
class SearchSongCommand extends RemoteCommand {
  SearchSongCommand({
    required super.protocolVersion,
    required super.messageId,
    required super.timestamp,
    required String query,
    super.sessionId,
  }) : super(
    command: 'song.search',
    payload: {'query': query},
  );
}

/// Command to instantly present a specific Song
class PresentSongCommand extends RemoteCommand {
  PresentSongCommand({
    required super.protocolVersion,
    required super.messageId,
    required super.timestamp,
    required String songId,
    super.sessionId,
  }) : super(
    command: 'song.present',
    payload: {'songId': songId},
  );
}