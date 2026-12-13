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

/// Words that usually open a new meaning group.
const _openers = {
  'and', 'but', 'or', 'because', 'when', 'while', 'where', 'as', 'so', 'if',
  'who', 'which', 'that', 'with', 'without', 'in', 'on', 'at', 'to', 'from',
  'into', 'by', 'for', 'before', 'after', 'until', 'through', 'under', 'over',
};

List<List<String>> _chunks(List<String> words) {
  final out = <List<String>>[];
  var current = <String>[];
  for (var i = 0; i < words.length; i++) {
    final left = words.length - i;
    final word = cleanWord(words[i]).toLowerCase();
    // Break before an opener, never leaving a single word on either side.
    final natural = current.length >= 2 && left >= 2 && _openers.contains(word);
    final tooLong = current.length >= 5 && left >= 2;
    if (natural || tooLong) {
      out.add(current);
      current = <String>[];
    }
    current.add(words[i]);
  }
  if (current.isNotEmpty) out.add(current);
  return out;
}

String _tip(List<String> words, {required bool last, required bool question}) {
  final clean = [for (final w in words) cleanWord(w).toLowerCase()];
  String? find(bool Function(String) test) {
    for (final w in clean) {
      if (test(w)) return w;
    }
    return null;
  }

  if (last && question) return 'မေးခွန်းမို့ အဆုံးမှာ အသံမြှင့်ပါ';
  final past = find((w) => w.length > 4 && w.endsWith('ed'));
  if (past != null) return '$past ရဲ့ အဆုံးသံကို ပီပီသသ ပိတ်ပါ';
  final th = find((w) => w.length > 3 && w.contains('th'));
  if (th != null) return '$th မှာ th သံ: လျှာဖျားကို သွားကြားထားပါ';
  final ing = find((w) => w.length > 4 && w.endsWith('ing'));
  if (ing != null) return '$ing ရဲ့ -ing ကို နှာသံနဲ့ ဖတ်ပါ';
  return last ? 'ဝါကျအဆုံးမှာ အသံချပြီး ရပ်ပါ' : 'ခဏနားပြီး ဆက်ဖတ်ပါ';
}

/// Offline phrasing: commas first, then 2 to 5 word meaning groups.
List<Phrase> heuristicPhrases(String sentence) {
  final chunks = <List<String>>[
    for (final part in sentence.split(RegExp(r'(?<=[,;:]) +')))
      ..._chunks(part.trim().split(RegExp(r'\s+'))),
  ];
  final question = sentence.contains('?');
  return [
    for (var i = 0; i < chunks.length; i++)
      Phrase(
        text: chunks[i].join(' '),
        stressed: chunks[i]
            .map(cleanWord)
            .where((w) => w.length > 2 && !_stopWords.contains(w.toLowerCase()))
            .take(3)
            .toList(),
        pause: i == chunks.length - 1 ? '//' : '/',
        intonation: i < chunks.length - 1 || question ? 'up' : 'down',
        tipMm: _tip(chunks[i],
            last: i == chunks.length - 1, question: question),
      )
  ];
}
