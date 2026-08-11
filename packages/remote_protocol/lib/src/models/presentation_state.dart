/// Represents the live state of the Presentation Engine.
class PresentationStateSnapshot {
  final String? currentContentId;
  final String? currentContentTitle;
  final String? currentContentType; // 'song', 'bible', etc.
  final int currentSlideIndex;
  final int totalSlides;
  final String? activeSlideText;
  final bool isBlack;
  final bool isClear;

  PresentationStateSnapshot({
    this.currentContentId,
    this.currentContentTitle,
    this.currentContentType,
    this.currentSlideIndex = 0,
    this.totalSlides = 0,
    this.activeSlideText,
    this.isBlack = false,
    this.isClear = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'currentContentId': currentContentId,
      'currentContentTitle': currentContentTitle,
      'currentContentType': currentContentType,
      'currentSlideIndex': currentSlideIndex,
      'totalSlides': totalSlides,
      'activeSlideText': activeSlideText,
      'isBlack': isBlack,
      'isClear': isClear,
    };
  }
}