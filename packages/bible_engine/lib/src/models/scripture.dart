class Scripture {
  final String translationId;
  final String language;
  final int bookNum;
  final String bookName;
  final int chapterNum;
  final int verseNum;
  final String text;

  const Scripture({
    required this.translationId,
    required this.language,
    required this.bookNum,
    required this.bookName,
    required this.chapterNum,
    required this.verseNum,
    required this.text,
  });

  /// Maps the raw database entries from the 'words' table into the Scripture domain object.
  factory Scripture.fromMap(
      Map<String, dynamic> map, {
        required String translationId,
        required String language,
        required String bookName,
      }) {

    // Safely extract the text by checking all common VerseVIEW column variations.
    String rawText = (map['text'] ?? map['word'] ?? map['verseText'] ?? map['content'] ?? 'Text missing').toString();

    // 🚨 THE FIX: Brutal Sanitization.
    // Legacy SQLite Bible databases are riddled with hidden \r, \n, and formatting tags.
    // If these hit the renderer, it breaks the Auto-Scaler's paragraph math.
    // We strip all line breaks and compress multiple spaces into a single space.
    String sanitizedText = rawText
        .replaceAll(RegExp(r'<[^>]*>'), '') // Strip any stray HTML tags
        .replaceAll(RegExp(r'[\r\n]+'), ' ') // Convert all hidden line breaks to spaces
        .replaceAll(RegExp(r'\s{2,}'), ' ') // Compress double spaces
        .trim();

    return Scripture(
      translationId: translationId,
      language: language,
      // Provide safe defaults (0) in case the database returns null for integers
      bookNum: map['bookNum'] as int? ?? 0,
      bookName: bookName,
      chapterNum: map['chNum'] as int? ?? 0,
      verseNum: map['verseNum'] as int? ?? 0,
      text: sanitizedText,
    );
  }
}