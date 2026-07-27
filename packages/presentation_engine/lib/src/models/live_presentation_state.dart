import 'package:songs_engine/song_engine.dart';

class LivePresentationState {
  final WorshipContent? content;
  final String? arrangementId;
  final int slideIndex;
  final DateTime? timestamp;
  final bool isBlack; // Added for blankToBlack support

  const LivePresentationState({
    this.content,
    this.arrangementId,
    this.slideIndex = 0,
    this.timestamp,
    this.isBlack = false,
  });

  LivePresentationState copyWith({
    WorshipContent? content,
    String? arrangementId,
    int? slideIndex,
    DateTime? timestamp,
    bool? isBlack,
  }) {
    return LivePresentationState(
      content: content ?? this.content,
      arrangementId: arrangementId ?? this.arrangementId,
      slideIndex: slideIndex ?? this.slideIndex,
      timestamp: timestamp ?? this.timestamp,
      isBlack: isBlack ?? this.isBlack,
    );
  }
}