import 'package:flutter_test/flutter_test.dart';
import 'package:mots/game/evaluator.dart';
import 'package:mots/game/models.dart';

void main() {
  test('marks all correct for perfect guess', () {
    final res = evaluateGuess('APPLE', 'APPLE');
    expect(res.isWin, true);
    expect(res.statuses.every((s) => s == TileStatus.correct), true);
  });

  test('handles present and absent letters with repeats', () {
    final res = evaluateGuess('LEVEL', 'ELANS');
    expect(res.isWin, false);
    // E and L present in some positions
    expect(res.statuses[0] != TileStatus.absent, true);
  });
}

