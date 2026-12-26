class LyricLine {
  final Duration timestamp;
  final String text;

  const LyricLine({required this.timestamp, required this.text});
}

class LyricsResult {
  final String trackName;
  final String artistName;
  final List<LyricLine> syncedLines;
  final String plainLyrics;
  final bool instrumental;

  const LyricsResult({
    required this.trackName,
    required this.artistName,
    this.syncedLines = const [],
    this.plainLyrics = '',
    this.instrumental = false,
  });

  bool get hasSynced => syncedLines.isNotEmpty;
  bool get hasPlain => plainLyrics.trim().isNotEmpty;
}
