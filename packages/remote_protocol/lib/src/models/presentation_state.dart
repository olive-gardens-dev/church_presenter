class PresentationStateSnapshot {
  final String? currentContentId;
  final String? currentContentTitle;
  final String? currentContentType;
  final int currentSlideIndex;
  final int totalSlides;
  final String? activeSlideText;
  final String? nextSlideText; // 🚨 NEW
  final bool isBlack;
  final bool isClear;

  PresentationStateSnapshot({
    this.currentContentId,
    this.currentContentTitle,
    this.currentContentType,
    this.currentSlideIndex = 0,
    this.totalSlides = 0,
    this.activeSlideText,
    this.nextSlideText, // 🚨 NEW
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
      'nextSlideText': nextSlideText, // 🚨 NEW
      'isBlack': isBlack,
      'isClear': isClear,
    };
  }

  factory PresentationStateSnapshot.fromMap(Map<String, dynamic> map) {
    return PresentationStateSnapshot(
      currentContentId: map['currentContentId'],
      currentContentTitle: map['currentContentTitle'],
      currentContentType: map['currentContentType'],
      currentSlideIndex: map['currentSlideIndex'] ?? 0,
      totalSlides: map['totalSlides'] ?? 0,
      activeSlideText: map['activeSlideText'],
      nextSlideText: map['nextSlideText'], // 🚨 NEW
      isBlack: map['isBlack'] ?? false,
      isClear: map['isClear'] ?? false,
    );
  }
}