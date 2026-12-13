/// Gemini models, voice presets, and prompt templates for ReadBuddy.
class Models {
  static const text = 'gemini-3.8-flash';
  static const tts = 'gemini-3.8-flash-tts';

  /// One-tap choices. Any other id can be typed, or picked from the list the
  /// user's own key returns.
  static const textChoices = [text, 'gemini-2.5-flash'];
  static const ttsChoices = [
    tts,
    'gemini-3.8-flash-lite-tts',
    'gemini-3.1-flash-tts-preview',
    'gemini-2.5-flash-preview-tts',
  ];

  static String _clean(String? saved, String fallback) {
    final s = (saved ?? '').trim().replaceFirst(RegExp(r'^models/'), '');
    return s.isEmpty ? fallback : s;
  }

  static String normalizeText(String? saved) => _clean(saved, text);
  static String normalizeTts(String? saved) => _clean(saved, tts);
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
    'Read in a cheerful, clear young girl voice for a child learning English, with natural pauses.',
  ),
  VoicePreset(
    'boy',
    '👦',
    'ကလေးလေး',
    'Little Boy',
    'Puck',
    6,
    'Read in a friendly, bright young boy voice for a child learning English, with clear pauses.',
  ),
  VoicePreset(
    'teacher',
    '👩‍🏫',
    'ဆရာမ',
    'Kind Teacher',
    'Aoede',
    3,
    'Read in a warm, patient English teacher voice with clear phrasing and intonation.',
  ),
  VoicePreset(
    'storyteller',
    '📖',
    'ပုံပြင်',
    'Storyteller',
    'Sulafat',
    4,
    'Read in a gentle expressive storyteller voice with natural breathing pauses.',
  ),
];

VoicePreset voiceById(String id) =>
    voicePresets.firstWhere((v) => v.id == id, orElse: () => voicePresets.first);

const ocrPrompt = r'''
You are a high-precision OCR transcriber for children's English textbooks and worksheets.
Extract ONLY the main printed English reading passage from this image with 100% verbatim accuracy.

STRICT RULES:
1. VERBATIM ONLY: Transcribe every printed English word, number, and punctuation mark exactly as printed. NEVER paraphrase, summarize, omit words, or alter British/American spelling (e.g. keep "theatres", "colour", "practised" as printed).
2. IGNORE HANDWRITING & NOISE: Completely ignore ALL handwritten pencil/pen annotations, Burmese/Myanmar script translations written above/below/between lines, tick marks, underlines, page numbers, footer labels (e.g. "36 Unit 9 The Aztecs"), audio icons/track numbers, and exercise instructions (e.g. "Reading", "1 Read and listen.").
3. READ HIGHLIGHTED WORDS CAREFULLY: Many textbooks have colored highlighter marker strokes (yellow, blue, green, pink) drawn over printed English words. NEVER skip highlighted words—read them accurately.
4. IGNORE PICTURE VOCABULARY LABELS: Ignore standalone single-word captions under top illustrations (like "plant", "tools", "hunt") UNLESS the image contains only a vocabulary list and no reading paragraphs.
5. PRESERVE READING ORDER & PARAGRAPHS: Follow natural reading order even when paragraphs wrap around left/right illustrations. Join line wraps inside the same paragraph into flowing sentences, fix broken end-of-line hyphens (e.g. "vege-\ntables" -> "vegetables"), and separate distinct paragraphs with a single blank line (\n\n).
6. FLAG UNCERTAIN WORDS: If any printed word is heavily smudged, cut off, blurry, or obscured by handwriting so you are less than 95% sure, still put your best reading in "passage" AND list that exact word in "uncertain_words". Otherwise return an empty list [].

Return strict JSON matching this exact schema:
{
  "title": "Short English title from the passage heading, or empty string if none",
  "passage": "Clean verbatim English reading passage with \\n\\n between paragraphs",
  "uncertain_words": []
}''';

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
