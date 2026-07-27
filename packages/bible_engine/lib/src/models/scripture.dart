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
    final rawText = map['text'] ?? map['word'] ?? map['verseText'] ?? map['content'] ?? 'Text missing';

    return Scripture(
      translationId: translationId,
      language: language,
      // Provide safe defaults (0) in case the database returns null for integers
      bookNum: map['bookNum'] as int? ?? 0,
      bookName: bookName,
      chapterNum: map['chNum'] as int? ?? 0,
      verseNum: map['verseNum'] as int? ?? 0,
      // Force the final output to a String to guarantee UI safety
      text: rawText.toString(),
    );
  }
}