class BibleTranslation {
  final String id;              // e.g., 'ENG_KJV'
  final String name;            // e.g., 'King James Version'
  final String language;        // e.g., 'English'
  final List<String> bookNames; // Map array of 66 book titles from the configuration table
  final String fontStack;       // Fallback font stack configuration

  const BibleTranslation({
    required this.id,
    required this.name,
    required this.language,
    required this.bookNames,
    this.fontStack = 'Baloo Chettan, Arial, Helvetica, sans-serif, Calibri',
  });
}