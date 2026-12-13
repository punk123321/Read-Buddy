/// Gemini models, voice presets, and prompt templates for ReadBuddy.
class Models {
  static const text = 'gemini-2.5-flash';
  static const tts = 'gemini-2.5-flash-preview-tts';

  /// Automatically migrates invalid/retired model IDs saved by older builds.
  static String normalizeText(String? saved) {
    final s = (saved ?? '').trim();
    if (s.isEmpty || s.contains('3.8')) return text;
    return s;
  }

  static String normalizeTts(String? saved) {
    final s = (saved ?? '').trim();
    if (s.isEmpty || s.contains('3.8')) return tts;
    return s;
  }
}

class VoicePreset {
  const VoicePreset(
    this.id,
    this.emoji,
    this.labelMm,
    this.labelEn,
    this.geminiVoice,
    this.localSpeaker,
    this.style,
  );

  final String id;
  final String emoji;
  final String labelMm;
  final String labelEn;
  final String geminiVoice;

  /// Speaker index in the bundled KittenTTS nano model.
  final int localSpeaker;
  final String style;
}

const voicePresets = <VoicePreset>[
  VoicePreset(
    'girl',
    '👧',
    'ကလေးမလေး',
    'Little Girl',
    'Leda',
    7,
    "Read aloud in a cheerful, clear, natural young girl's voice suitable for a child learning English. Keep steady phrasing, natural pauses at commas and periods, and crisp pronunciation.",
  ),
  VoicePreset(
    'boy',
    '👦',
    'ကလေးလေး',
    'Little Boy',
    'Puck',
    6,
    "Read aloud in a friendly, bright, energetic young boy's voice suitable for a child learning English. Keep natural phrasing, clear pauses, and lively intonation.",
  ),
  VoicePreset(
    'teacher',
    '👩‍🏫',
    'ဆရာမ',
    'Kind Teacher',
    'Aoede',
    3,
    "Read aloud in a warm, patient English teacher's voice for young learners. Enunciate clearly with expressive phrasing and gentle pauses.",
  ),
  VoicePreset(
    'storyteller',
    '📖',
    'ပုံပြင်',
    'Storyteller',
    'Sulafat',
    4,
    'Read aloud like a gentle bedtime storyteller with expressive intonation, clear pacing, and natural breathing pauses.',
  ),
];

VoicePreset voiceById(String id) =>
    voicePresets.firstWhere((v) => v.id == id, orElse: () => voicePresets.first);

const ocrPrompt =
    "Extract ONLY the main printed English reading passage from this textbook/worksheet photo. Rules:\n"
    "1. Ignore handwritten notes, Burmese translations, pencil marks, page numbers, unit headers, and exercise instructions like 'Read and listen'.\n"
    "2. Preserve paragraph breaks with blank lines (\\n\\n).\n"
    "3. Fix broken line-wrap hyphens so sentences flow naturally.\n"
    "4. Keep clean standard English text.\n"
    "5. Return ONLY the cleaned English passage text, no markdown fences or commentary.";

const _phrasingTemplate = r'''
You are an English reading fluency coach for children. Break each numbered sentence into natural 2 to 5 word thought groups (meaning phrases) so a child can practice proper phrasing, word stress, and intonation.
Return strict JSON matching this schema:
{
  "sentences": [
    {
      "text": "Full sentence text",
      "phrases": [
        {
          "text": "phrase text",
          "stressed_words": ["key", "content", "words"],
          "pause": "/" | "//",
          "intonation": "up" | "down" | "flat",
          "tip_mm": "Short Burmese pronunciation/phrasing tip (optional, max 12 words)"
        }
      ]
    }
  ]
}
Rules:
- Return one entry per numbered sentence in the exact same order.
- Use pause='/' between phrases inside a sentence, and pause='//' at the end of a sentence.
- Use intonation='up' for non-final phrases or yes/no questions, 'down' for statements and wh-questions.
- Keep exact original wording across phrases so concatenating phrases matches the sentence.

Sentences:
{{SENTENCES_TEXT}}''';

String phrasingPrompt(List<String> sentences) {
  final numbered = [
    for (var i = 0; i < sentences.length; i++) '${i + 1}. ${sentences[i]}'
  ].join('\n');
  return _phrasingTemplate.replaceFirst('{{SENTENCES_TEXT}}', numbered);
}

const _wordTemplate = r'''
Explain the English word "{{WORD}}" as used in this sentence: "{{CONTEXT_SENTENCE}}" for a Burmese-speaking child.
Return strict JSON:
{
  "word": "{{WORD}}",
  "ipa": "/ipa/",
  "phonetic_mm": "မြန်မာလို အနီးစပ်ဆုံး အသံထွက် (syllables hyphenated)",
  "part_of_speech": "noun/verb/adj/...",
  "meaning_mm": "ကလေးနားလည်လွယ်တဲ့ မြန်မာအဓိပ္ပာယ်",
  "tip_mm": "အသံထွက် သတိပြုရန် တိုတိုလေး",
  "example_en": "Short kid-friendly example sentence"
}''';

String wordPrompt(String word, String sentence) => _wordTemplate
    .replaceAll('{{WORD}}', word)
    .replaceFirst('{{CONTEXT_SENTENCE}}', sentence);
