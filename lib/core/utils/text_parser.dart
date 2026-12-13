import '../../data/models/models.dart';

const _abbreviations = {'mr.', 'mrs.', 'ms.', 'dr.', 'st.', 'prof.', 'e.g.', 'i.e.'};

const _stopWords = {
  'a', 'an', 'the', 'in', 'on', 'at', 'to', 'of', 'and', 'or', 'but', 'for',
  'with', 'by', 'as', 'is', 'was', 'were', 'are', 'be', 'his', 'her', 'their',
  'its', 'he', 'she', 'they', 'it', 'we', 'i', 'that', 'this', 'from', 'them',
};

List<String> splitSentences(String paragraph) {
  final flat = paragraph.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (flat.isEmpty) return const [];
  final parts = flat.split(RegExp('(?<=[.!?]["\'”’)]?) +(?=["\'“‘(]?[A-Z0-9])'));
  final out = <String>[];
  var pending = '';
  for (final part in parts) {
    final joined = pending.isEmpty ? part : '$pending $part';
    if (_abbreviations.contains(joined.split(' ').last.toLowerCase())) {
      pending = joined;
    } else {
      out.add(joined);
      pending = '';
    }
  }
  if (pending.isNotEmpty) out.add(pending);
  return out;
}

Passage parsePassage(String raw) {
  final text = raw.replaceAll('\r\n', '\n').trim();
  final paragraphs = <Paragraph>[];
  final sentences = <Sentence>[];
  for (final block in text.split(RegExp(r'\n\s*\n'))) {
    final own = <Sentence>[];
    for (final s in splitSentences(block)) {
      final sentence = Sentence(sentences.length, paragraphs.length, s);
      sentences.add(sentence);
      own.add(sentence);
    }
    if (own.isNotEmpty) paragraphs.add(Paragraph(paragraphs.length, own));
  }
  return Passage(text, paragraphs, sentences);
}

/// Letters, apostrophes and hyphens only, without surrounding punctuation.
String cleanWord(String token) => token
    .replaceAll('’', "'")
    .replaceAll(RegExp(r"[^A-Za-z0-9'\-]"), '')
    .replaceAll(RegExp(r"^['\-]+|['\-]+$"), '');

/// Comparison key that ignores case, spacing and punctuation.
String alnumKey(String s) =>
    s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

/// Offline phrasing: break at commas, then roughly every four words.
List<Phrase> heuristicPhrases(String sentence) {
  final chunks = <List<String>>[];
  for (final part in sentence.split(RegExp(r'(?<=[,;:]) +'))) {
    final words = part.trim().split(RegExp(r'\s+'));
    var i = 0;
    while (i < words.length) {
      final left = words.length - i;
      // Never leave a single word on its own at the end.
      final take = left <= 5 ? left : 4;
      chunks.add(words.sublist(i, i + take));
      i += take;
    }
  }
  final question = sentence.contains('?');
  return [
    for (var i = 0; i < chunks.length; i++)
      Phrase(
        text: chunks[i].join(' '),
        stressed: chunks[i]
            .map(cleanWord)
            .where((w) => w.length > 3 && !_stopWords.contains(w.toLowerCase()))
            .take(2)
            .toList(),
        pause: i == chunks.length - 1 ? '//' : '/',
        intonation: i < chunks.length - 1 || question ? 'up' : 'down',
      )
  ];
}
