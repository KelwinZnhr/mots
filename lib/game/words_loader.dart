import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;

class WordBank {
  final String lang;
  final List<String> words;
  const WordBank(this.lang, this.words);
}

/// Loads a list of allowed words for a given language from assets.
class WordsLoader {
  static final _cache = <String, WordBank>{};

  static Future<WordBank> load(String languageCode) async {
    if (_cache.containsKey(languageCode)) return _cache[languageCode]!;
    final path = 'assets/words/$languageCode.json';
    final raw = await rootBundle.loadString(path);
    final list = (jsonDecode(raw) as List).cast<String>();
    final normalized = list
        .map((w) => w.trim().toUpperCase())
        .where((w) => w.isNotEmpty)
        .where((w) => RegExp(r'^[A-ZÀ-ÖØ-Þ]{5}$').hasMatch(w))
        .toList(growable: false);
    final bank = WordBank(languageCode, normalized);
    _cache[languageCode] = bank;
    return bank;
  }
}
