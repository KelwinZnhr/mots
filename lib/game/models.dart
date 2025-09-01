enum TileStatus { correct, present, absent, empty }

class GuessResult {
  final List<TileStatus> statuses;
  final bool isWin;
  const GuessResult({required this.statuses, required this.isWin});
}

class GameConfig {
  final String languageCode; // e.g., 'en', 'es'
  final int wordLength;
  final int maxAttempts;
  const GameConfig({required this.languageCode, this.wordLength = 5, this.maxAttempts = 6});
}

