import 'models.dart';

/// Evaluates a guess against the answer using Wordle-like rules.
/// Handles repeated letters by using a two-pass algorithm and counts.
GuessResult evaluateGuess(String answer, String guess) {
  final aRaw = answer.toUpperCase();
  final gRaw = guess.toUpperCase();
  final a = aRaw.split('');
  final g = gRaw.split('');
  if (a.length != g.length) {
    throw ArgumentError('Guess length ${g.length} != answer length ${a.length}');
  }

  final statuses = List<TileStatus>.filled(a.length, TileStatus.empty);

  // First pass: mark correct and build frequency map for the rest
  final remaining = <String, int>{};
  final af = a.map(_fold).toList();
  final gf = g.map(_fold).toList();
  for (int i = 0; i < a.length; i++) {
    if (af[i] == gf[i]) {
      statuses[i] = TileStatus.correct;
    } else {
      remaining[af[i]] = (remaining[af[i]] ?? 0) + 1;
    }
  }

  // Second pass: mark present/absent based on remaining frequencies
  for (int i = 0; i < a.length; i++) {
    if (statuses[i] == TileStatus.correct) continue;
    final ch = gf[i];
    final count = remaining[ch] ?? 0;
    if (count > 0) {
      statuses[i] = TileStatus.present;
      remaining[ch] = count - 1;
    } else {
      statuses[i] = TileStatus.absent;
    }
  }

  final isWin = statuses.every((s) => s == TileStatus.correct);
  return GuessResult(statuses: statuses, isWin: isWin);
}

String _fold(String ch) {
  // Fold common Latin-1 diacritics to ASCII base for comparison
  switch (ch) {
    case 'Á':
    case 'À':
    case 'Â':
    case 'Ã':
    case 'Ä':
      return 'A';
    case 'É':
    case 'È':
    case 'Ê':
    case 'Ë':
      return 'E';
    case 'Í':
    case 'Ì':
    case 'Î':
    case 'Ï':
      return 'I';
    case 'Ó':
    case 'Ò':
    case 'Ô':
    case 'Õ':
    case 'Ö':
      return 'O';
    case 'Ú':
    case 'Ù':
    case 'Û':
    case 'Ü':
      return 'U';
    case 'Ñ':
      return 'N';
    case 'Ç':
      return 'C';
    default:
      return ch;
  }
}
