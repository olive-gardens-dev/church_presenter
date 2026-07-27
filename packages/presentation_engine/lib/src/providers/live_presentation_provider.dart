import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:songs_engine/song_engine.dart';
import '../models/live_presentation_state.dart';
import '../models/presentation_history_item.dart';

class LivePresentationController extends Notifier<LivePresentationState> {
  @override
  LivePresentationState build() => const LivePresentationState();

  void goLive(WorshipContent content, int index, String? arrangementId) {
    if (state.content?.id != content.id) {
      ref.read(presentationHistoryProvider.notifier).recordHistory(content);
    }

    state = LivePresentationState(
      content: content,
      arrangementId: arrangementId,
      slideIndex: index,
      timestamp: DateTime.now(),
    );
  }

  void nextSlide(int maxSlides) {
    if (state.content != null && state.slideIndex < maxSlides - 1) {
      state = state.copyWith(
        slideIndex: state.slideIndex + 1,
        timestamp: DateTime.now(),
      );
    }
  }

  void previousSlide() {
    if (state.content != null && state.slideIndex > 0) {
      state = state.copyWith(
        slideIndex: state.slideIndex - 1,
        timestamp: DateTime.now(),
      );
    }
  }

  void clearAudience() {
    state = const LivePresentationState();
  }

  void blankToBlack() {
    state = state.copyWith(
      isBlack: !state.isBlack,
      timestamp: DateTime.now(),
    );
  }
}

final livePresentationProvider = NotifierProvider<LivePresentationController, LivePresentationState>(() => LivePresentationController());

class PresentationHistoryController extends Notifier<List<PresentationHistoryItem>> {
  @override
  List<PresentationHistoryItem> build() => [];

  void recordHistory(WorshipContent content) {
    state = [
      PresentationHistoryItem(content: content, timestamp: DateTime.now()),
      ...state,
    ];
  }

}

final presentationHistoryProvider = NotifierProvider<PresentationHistoryController, List<PresentationHistoryItem>>(() => PresentationHistoryController());