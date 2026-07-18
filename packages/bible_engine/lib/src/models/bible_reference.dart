class BibleReference {
  final int bookNum;
  final int chapterNum;
  final int? verseNum;

  const BibleReference({
    required this.bookNum,
    required this.chapterNum,
    this.verseNum,
  });
}