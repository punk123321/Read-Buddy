import '../../data/models/models.dart';

/// A small built-in English to Burmese word list for young readers.
class Glossary {
  Glossary(this._entries);
  final Map<String, List<String>> _entries;

  /// Lines of: word, forms separated by commas, part of speech, pronunciation,
  /// meaning; separated by |.
  factory Glossary.parse(String source) {
    final entries = <String, List<String>>{};
    for (final line in source.split('\n')) {
      final f = line.split('|');
      if (f.length < 5) continue;
      final value = [f[2], f[3], f[4].trim()];
      for (final form in [f[0], ...f[1].split(',')]) {
        if (form.isNotEmpty) entries.putIfAbsent(form.trim(), () => value);
      }
    }
    return Glossary(entries);
  }

  WordInfo? lookup(String word) {
    final w = word.toLowerCase();
    String? cut(int n) => w.length > n + 1 ? w.substring(0, w.length - n) : null;
    final candidates = <String?>[
      w,
      if (w.endsWith("'s")) cut(2),
      if (w.endsWith('s')) cut(1),
      if (w.endsWith('es')) cut(2),
      if (w.endsWith('ies')) '${cut(3)}y',
      if (w.endsWith('ed')) ...[cut(2), cut(1), cut(3)],
      if (w.endsWith('ing')) ...[cut(3), '${cut(3)}e', cut(4)],
      if (w.endsWith('ly')) cut(2),
    ];
    for (final c in candidates) {
      final hit = _entries[c];
      if (hit != null) {
        return WordInfo(
          word: word,
          partOfSpeech: hit[0],
          phoneticMm: hit[1],
          meaningMm: hit[2],
        );
      }
    }
    return null;
  }
}
