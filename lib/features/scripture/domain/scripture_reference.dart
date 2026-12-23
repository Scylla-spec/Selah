class ScriptureReference {
  final String bookName;
  final int chapterNumber;
  final int? verseNumber;

  const ScriptureReference({
    required this.bookName,
    required this.chapterNumber,
    this.verseNumber,
  });

  static ScriptureReference? tryParse(String input) {
    final match = RegExp(r'^\s*(.+?)\s+(\d+)(?::(\d+))?\s*$').firstMatch(input);
    if (match == null) return null;

    final chapterNumber = int.tryParse(match.group(2)!);
    final verseNumber = match.group(3) == null
        ? null
        : int.tryParse(match.group(3)!);
    if (chapterNumber == null ||
        chapterNumber < 1 ||
        (match.group(3) != null && (verseNumber == null || verseNumber < 1))) {
      return null;
    }

    return ScriptureReference(
      bookName: match.group(1)!.trim(),
      chapterNumber: chapterNumber,
      verseNumber: verseNumber,
    );
  }
}
