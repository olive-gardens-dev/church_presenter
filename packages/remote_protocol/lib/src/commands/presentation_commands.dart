import '../models/remote_command.dart';

/// Command to advance to the next slide in the active presentation
class NextSlideCommand extends RemoteCommand {
  NextSlideCommand({
    required super.protocolVersion,
    required super.messageId,
    required super.timestamp,
    super.sessionId,
  }) : super(command: 'presentation.next');
}

/// Command to return to the previous slide
class PreviousSlideCommand extends RemoteCommand {
  PreviousSlideCommand({
    required super.protocolVersion,
    required super.messageId,
    required super.timestamp,
    super.sessionId,
  }) : super(command: 'presentation.previous');
}

/// Command to clear a specific output (or all outputs)
class ClearOutputCommand extends RemoteCommand {
  ClearOutputCommand({
    required super.protocolVersion,
    required super.messageId,
    required super.timestamp,
    required String target, // e.g., 'audience', 'stage', 'all'
    super.sessionId,
  }) : super(
    command: 'presentation.clear',
    payload: {'target': target},
  );
}