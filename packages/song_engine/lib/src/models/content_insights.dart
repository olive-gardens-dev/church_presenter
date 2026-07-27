import 'package:meta/meta.dart';

@immutable
class ContentInsights {
  final DateTime? lastUsed;
  final int usageCountLastYear;
  final List<String> frequentContexts; // e.g., ['Communion', 'Sunday Morning']
  final List<String> commonlyPairedContentIds; // IDs of songs usually sung on the same day

  const ContentInsights({
    this.lastUsed,
    this.usageCountLastYear = 0,
    this.frequentContexts = const [],
    this.commonlyPairedContentIds = const [],
  });

  /// A helper to quickly determine if the song is "overused" (e.g., sung in the last 14 days)
  bool get isRecentlyUsed {
    if (lastUsed == null) return false;
    final difference = DateTime.now().difference(lastUsed!);
    return difference.inDays <= 14;
  }
}