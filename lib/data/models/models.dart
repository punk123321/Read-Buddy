class Sentence {
  const Sentence(this.index, this.paragraph, this.text);
  final int index;
  final int paragraph;
  final String text;
}

class Paragraph {
  const Paragraph(this.index, this.sentences);
  final int index;
  final List<Sentence> sentences;
}

class Passage {
  const Passage(this.text, this.paragraphs, this.sentences);
  final String text;
  final List<Paragraph> paragraphs;
  final List<Sentence> sentences;
}

class Phrase {
  const Phrase({
    required this.text,
    this.stressed = const [],
    this.pause = '/',
    this.intonation = 'flat',
    this.tipMm = '',
  });

  final String text;
  final List<String> stressed;
  final String pause;
  final String intonation;
  final String tipMm;

  factory Phrase.fromJson(Map<String, dynamic> j) => Phrase(
        text: '${j['text'] ?? ''}'.trim(),
        stressed: [
          for (final w in (j['stressed_words'] as List? ?? const [])) '$w'
        ],
        pause: j['pause'] == '//' ? '//' : '/',
        intonation: '${j['intonation'] ?? 'flat'}',
        tipMm: '${j['tip_mm'] ?? ''}',
      );
}

/// One step of the phrase coach: a phrase, or the whole-sentence build-up.
class CoachStep {
  const CoachStep({
    required this.sentence,
    required this.phraseIndex,
    required this.phrases,
  });

  final int sentence;

  /// -1 marks the build-up step.
  final int phraseIndex;

  /// All phrases of the sentence.
  final List<Phrase> phrases;

  bool get isBuildUp => phraseIndex < 0;
  Phrase get phrase => phrases[phraseIndex < 0 ? 0 : phraseIndex];
}

class WordInfo {
  const WordInfo({
    required this.word,
    this.ipa = '',
    this.phoneticMm = '',
    this.partOfSpeech = '',
    this.meaningMm = '',
    this.tipMm = '',
    this.exampleEn = '',
  });

  final String word, ipa, phoneticMm, partOfSpeech, meaningMm, tipMm, exampleEn;

  factory WordInfo.fromJson(Map<String, dynamic> j) => WordInfo(
        word: '${j['word'] ?? ''}',
        ipa: '${j['ipa'] ?? ''}',
        phoneticMm: '${j['phonetic_mm'] ?? ''}',
        partOfSpeech: '${j['part_of_speech'] ?? ''}',
        meaningMm: '${j['meaning_mm'] ?? ''}',
        tipMm: '${j['tip_mm'] ?? ''}',
        exampleEn: '${j['example_en'] ?? ''}',
      );

  Map<String, dynamic> toJson() => {
        'word': word,
        'ipa': ipa,
        'phonetic_mm': phoneticMm,
        'part_of_speech': partOfSpeech,
        'meaning_mm': meaningMm,
        'tip_mm': tipMm,
        'example_en': exampleEn,
      };
}

class Story {
  const Story({
    required this.id,
    required this.title,
    required this.level,
    required this.text,
  });

  final String id, title, level, text;

  factory Story.fromJson(Map<String, dynamic> j) => Story(
        id: '${j['id']}',
        title: '${j['title']}',
        level: '${j['level'] ?? ''}',
        text: j['text'] != null
            ? '${j['text']}'
            : (j['paragraphs'] as List).join('\n\n'),
      );

  Map<String, dynamic> toJson() =>
      {'id': id, 'title': title, 'level': level, 'text': text};
}

class TimeRange {
  const TimeRange(this.startMs, this.endMs);
  final int startMs;
  final int endMs;
  int get durationMs => endMs - startMs;
}

/// A detected pause in the master audio.
class Valley {
  const Valley(this.midMs, this.lengthMs);
  final int midMs;
  final int lengthMs;
}

class AudioTimeline {
  const AudioTimeline(this.durationMs, this.sentences, this.valleys);
  final int durationMs;
  final List<TimeRange> sentences;
  final List<Valley> valleys;

  /// Raise when alignment changes, so saved audio is re-sliced automatically.
  static const version = 3;

  Map<String, dynamic> toJson() => {
        'v': version,
        'durationMs': durationMs,
        'sentences': [
          for (final r in sentences) [r.startMs, r.endMs]
        ],
        'valleys': [
          for (final v in valleys) [v.midMs, v.lengthMs]
        ],
      };

  factory AudioTimeline.fromJson(Map<String, dynamic> j) => AudioTimeline(
        j['durationMs'] as int,
        [
          for (final r in j['sentences'] as List)
            TimeRange(r[0] as int, r[1] as int)
        ],
        [
          for (final v in j['valleys'] as List) Valley(v[0] as int, v[1] as int)
        ],
      );
}


class OcrResult {
  const OcrResult({
    required this.passage,
    this.title = '',
    this.uncertainWords = const [],
    this.usedAi = false,
  });

  final String passage;
  final String title;
  final List<String> uncertainWords;
  final bool usedAi;
}
