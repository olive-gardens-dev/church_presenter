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
    return Scripture(
      translationId: translationId,
      language: language,
      bookNum: map['bookNum'] as int,
      bookName: bookName,
      chapterNum: map['chNum'] as int,
      verseNum: map['verseNum'] as int,
      text: map['text'] as String,
    );
  }
}