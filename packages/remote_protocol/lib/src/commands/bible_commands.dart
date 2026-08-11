import '../models/remote_command.dart';

/// Command to instantly present a specific Bible verse on the active displays
class PresentBibleVerseCommand extends RemoteCommand {
  PresentBibleVerseCommand({
    required super.protocolVersion,
    required super.messageId,
    required super.timestamp,
    required String translationId, // e.g., 'ENG_KJV'
    required int bookNum,
    required int chapterNum,
    required int verseNum,
    super.sessionId,
  }) : super(
    command: 'bible.presentVerse',
    payload: {
      'translationId': translationId,
      'bookNum': bookNum,
      'chapterNum': chapterNum,
      'verseNum': verseNum,
    },
  );
}

/// Command to trigger a quick jump or search from the remote
class SearchBibleCommand extends RemoteCommand {
  SearchBibleCommand({
    required super.protocolVersion,
    required super.messageId,
    required super.timestamp,
    required String query, // e.g., "John 3:16" or "Jesus wept"
    super.sessionId,
  }) : super(
    command: 'bible.search',
    payload: {'query': query},
  );
}