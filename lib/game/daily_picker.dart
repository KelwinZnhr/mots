import 'dart:math';

/// Deterministically picks an index for the given date and language.
int dailyIndex({required DateTime date, required int listLength, required String lang}) {
  // Use days since epoch and a simple hash of the lang to seed.
  final days = date.toUtc().difference(DateTime.utc(2021, 6, 19)).inDays; // classic Wordle epoch
  final langHash = _fnv1a(lang);
  final seed = days ^ langHash;
  // LCG parameters
  final a = 1103515245;
  final c = 12345;
  final m = 1 << 31;
  final next = (a * (seed & 0x7fffffff) + c) % m;
  return next % max(1, listLength);
}

int _fnv1a(String s) {
  const fnvPrime = 0x01000193;
  int hash = 0x811c9dc5;
  for (final codeUnit in s.codeUnits) {
    hash ^= codeUnit;
    hash = (hash * fnvPrime) & 0xffffffff;
  }
  return hash & 0x7fffffff;
}

