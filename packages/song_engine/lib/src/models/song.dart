class Song {
  final int id;
  final String title;
  final String author;
  final String lyrics;
  final String category;

  const Song({
    required this.id,
    required this.title,
    required this.author,
    required this.lyrics,
    required this.category,
  });

  factory Song.fromMap(Map<String, dynamic> map) {
    return Song(
      id: map['id'] as int,
      title: map['title'] as String? ?? 'Untitled',
      author: map['author'] as String? ?? 'Unknown',
      lyrics: map['lyrics'] as String? ?? '',
      category: map['category'] as String? ?? 'General',
    );
  }
}