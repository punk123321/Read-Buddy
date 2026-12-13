# ReadBuddy — Mobile App Handoff Specification (for Claude)

## 1. Project Overview
**ReadBuddy (ကလေးစာဖတ်ပြစက်)** is a child-friendly English reading assistant mobile app with a clean **Burmese (Myanmar)** UI. Parents or children photograph a textbook/worksheet page (or paste/upload text), and the app extracts the clean English reading passage, generates natural child-friendly voice audio **once**, and lets the child practice reading in 4 integrated modes:

1. **📖 ဖတ်ပြ (Read & Listen):** Continuous full-passage playback, per-paragraph replay, and tap-any-sentence instant replay.
2. **✂️ စကားစုကျင့် (Phrasing & Intonation Coach):** Phrase-by-phrase (2–5 words) reading coach displaying `/` (short pause), `//` (full stop), `●` (stressed content words), `↗`/`↘` (intonation arrows), and a 3-step loop: **Listen Phrase → Chime → Child Repeats → Sentence Build-Up (`🔗 ဝါကျပေါင်းဖတ်`)**.
3. **🗣️ ဝါကျကျင့် (Sentence Repeat-After-Me):** Large Focus Box showing one sentence at a time (`🔊 နားထောင်ပါ...` → gentle ding-dong chime → `🗣️ ကလေး လိုက်ဖတ်ပါ!`) with 5 wait modes (`Auto`, `3s`, `5s`, `7s`, `Manual Tap Next`).
4. **🔤 စကားလုံး (Word Lookup):** Tap any word for instant audio pronunciation (normal + slow `0.72x`), IPA, hyphenated Burmese phonetics, kid-friendly Burmese meaning, and pronunciation tip.

---

## 2. Recommended Mobile Architecture (Flutter + Android)

### Suggested Stack
- **Framework:** Flutter (Dart, Material 3, Android-first, cross-platform ready)
- **State Management:** Riverpod or Provider / ChangeNotifier (lightweight, reactive)
- **Typography:** `Pyidaungsu` or `Noto Sans Myanmar` for crisp Burmese rendering + `Nunito` / `Quicksand` for kid-friendly English reading text
- **Camera / File Picker:** `image_picker` (Gallery + Camera) + `file_picker` (`.txt`), with client-side image compression (`flutter_image_compress` max width 1600px, JPEG 82%) before OCR
- **Audio Engine (CRITICAL):** `just_audio` or `flutter_soloud` / native Android `AudioTrack` + `PlaybackParams` (supports pitch-preserved speed `0.6x`–`1.8x` and exact millisecond start/end clipping without WebView autoplay restrictions!)
- **Local Caching / Persistence:** `sqflite` or `hive` + local app cache directory (`path_provider`) storing WAV/PCM audio files, OCR passages, phrasing JSON, and word lookups keyed by `SHA256(normalizedText + voiceId)`.

### Folder Structure
```text
lib/
├── main.dart
├── core/
│   ├── theme/app_theme.dart          # Warm kid-friendly palette + Burmese font setup
│   ├── constants/prompts.dart        # Ported from prompts/gemini_prompts.json
│   └── utils/audio_slicer.dart       # PCM/WAV silence detection & timestamp alignment
├── data/
│   ├── models/
│   │   ├── story_model.dart
│   │   ├── phrase_model.dart
│   │   ├── word_info_model.dart
│   │   └── audio_timeline_model.dart
│   ├── services/
│   │   ├── gemini_api_service.dart   # OCR, Phrasing JSON, Word Lookup, Native TTS
│   │   ├── local_cache_service.dart  # Disk cache for WAV + JSON (zero redundant API calls)
│   │   └── master_audio_engine.dart  # Fetch Once, Reuse Everywhere audio player + chime
├── features/
│   ├── input/input_sheet.dart        # Camera, Gallery, Text file, Paste/Edit, Sample stories
│   ├── reader/read_tab.dart          # Full continuous playback, paragraph & sentence tap
│   ├── phrasing/phrasing_tab.dart    # Phrase-by-phrase coach + Build-Up mode
│   ├── repeat/repeat_tab.dart        # Sentence Repeat-After-Me focus card + countdown
│   └── lookup/word_lookup_sheet.dart # Word modal with 0ms normal/slow replay + Burmese info
└── widgets/
    ├── player_controls_bar.dart      # Speed presets (0.75x-1.5x), slider (0.6x-1.8x), Voice selector
    └── phrase_chip.dart              # Renders stress dots (●), pause (/ //), arrows (↗ ↘)
```

---

## 3. Core Technical Requirements (Must-Haves)

### A. Unified Master Audio Engine ("Fetch Once, Reuse Everywhere")
This is the most important engineering requirement. Earlier prototypes suffered from slow playback and interruptions when calling TTS per sentence.

1. **Single Fetch per Passage + Voice:**
   - When the user loads a passage and selects a voice (`👧 ကလေးမလေး`, `👦 ကလေးလေး`, `👩‍🏫 ဆရာမ`, `📖 ပုံပြင်`), synthesize the passage in 1 request (or paragraph chunks concatenated cleanly into a single 24kHz 16-bit mono PCM/WAV master file if the passage exceeds ~1,800 characters).
   - Cache the WAV file + computed timeline locally on disk by `hash(text + voiceId)`.
2. **Silence-Aligned Boundary Detection:**
   - Analyze the PCM amplitude (RMS energy in 20ms frames) to detect natural silence valleys (gaps >= 160ms below adaptive noise floor).
   - Map paragraph, sentence, and phrase character-length proportions onto the nearest silence valley within a ±0.45s window.
   - Store `[startMs, endMs]` for every paragraph, sentence, and phrase in `AudioTimeline`.
3. **Zero-Latency Slice Playback (`playRange(startMs, endMs, speed)`):**
   - Full Story: plays `0` to `totalDurationMs`, highlighting the active paragraph/sentence in real time via position stream (never stops between paragraphs!).
   - Paragraph Replay: plays `[para.startMs, para.endMs]`.
   - Sentence Tap / Repeat-After-Me: plays `[sent.startMs, sent.endMs]` instantly at 0ms.
   - Phrase Coach: plays `[phrase.startMs, phrase.endMs]` instantly; optional `0.72x` slow button replays the exact same slice slower with pitch preservation!
4. **Chime Sound Effect:**
   - Bundle or synthesize a gentle two-tone chime (`C6 -> E6`, ~220ms) that plays automatically right after the app finishes speaking a sentence or phrase in Practice modes to signal *"Now it's your turn!"*

### B. Speed & Pitch Control
- Presets: `🐢 0.75x`, `🐰 1.0x` (Default), `🦊 1.25x`, `🚀 1.5x`
- Continuous Slider: `0.60x` to `1.80x` (step `0.05x`)
- Live speed update while playing without restarting the sentence.
- Pitch preservation enabled (`preservesPitch = true`) so slow speech does not sound robotic or deep.

### C. Phrasing & Intonation Coach (`✂️ စကားစုကျင့်`)
- Uses `prompts/gemini_prompts.json -> phrasing_intonation_analyze` (cached per passage) with a fast offline regex/punctuation heuristic fallback if offline.
- Visual notation inside the Focus Box and passage view:
  - `/` (amber badge) = short breath pause
  - `//` (coral badge) = full sentence stop
  - `●` dot above stressed content words + bold tint
  - `↗` (sky blue) = rising intonation, `↘` (emerald) = falling intonation
- **3-Step Learning Loop:**
  1. Play phrase 1 → Chime → Wait for child to repeat (Auto / 3s / 5s / 7s / Manual)
  2. Repeat for each phrase in the sentence
  3. **Build-Up (`🔗 ဝါကျပေါင်းဖတ်`):** Automatically play the full connected sentence → Chime → Child reads the entire sentence smoothly!

### D. Repeat-After-Me (`🗣️ ဝါကျကျင့်`)
- Auto wait formula: `clamp((sentenceDurationMs / speed) * 1.35 + 1200ms, 2200ms, 9500ms)`.
- Visual state transitions:
  - Listening state: warm blue/amber border + `"🔊 နားထောင်ပါ..."`
  - Child turn state: green border + pulsing mic icon + `"🗣️ ကလေး လိုက်ဖတ်ပါ!"` + smooth progress bar countdown
- Direct controls: `🔁 ပြန်ဖတ်`, `🐢 ဖြည်းဖြည်း`, `⏭️ နောက်တစ်ကြောင်း`, plus tap any sentence below to jump there.

### E. Instant Word Lookup (`🔤 စကားလုံး`)
- Tapping a word plays pronunciation immediately:
  - First check if word audio is cached in `wordAudioCache`; if yes, play at 0ms.
  - Optional fallback: slice word or call fast single-word TTS + cache permanently, OR offer instant on-device `flutter_tts` fallback while Gemini TTS fetches so the child hears sound immediately with zero lag!
  - Display modal card with Word, IPA, Burmese phonetics, Burmese meaning, tip, and `🔊 ထပ်နားထောင်` / `🐢 ဖြည်းဖြည်း (0.72x)` buttons.

### F. API Key & Cost Optimization
- Include a simple Settings modal where the parent can enter their own Gemini API Key (stored securely with `flutter_secure_storage`).
- Support an optional **Offline Fallback Mode** (on-device Google ML Kit OCR + `flutter_tts` system voice) when offline or when no API key is set.
- Because of disk caching (`hash(text + voiceId)`), re-opening saved stories consumes **0 API calls**.

---


---

## 4. UI / UX Quality Mandate (CRITICAL)
**Read `UI_DESIGN_SYSTEM.md` thoroughly before writing any Flutter UI code.**
- Do NOT produce a bare-bones or generic Material default UI.
- Implement the complete **Warm Storybook Studio** visual system (`#FFFBF4` paper canvas, rounded `20–24dp` cards, soft warm shadows, tangerine/sky-blue/emerald/lavender semantic states, optional bedtime dark mode).
- Separate **Parent Input** (Camera/Gallery/Paste/Library inside a sleek Modal Bottom Sheet) from the **Child Reading Stage** so 75%+ of the screen is clean, spacious reading content.
- Guarantee **zero Burmese typography clipping** (`Noto Sans Myanmar` / `Pyidaungsu`, `height: 1.55–1.65`) and **zero RenderFlex overflows** on `360dp` wide Android phones.
- Implement smooth `AnimatedContainer` state transitions, pulsing Child's Turn indicator, auto-scrolling active sentence highlight, `PhraseNotationWidget` with floating stress dots (`●`), pause pills (`/` `//`), intonation arrows (`↗` `↘`), haptic feedback, and a completion celebration state.

## 5. Reference Files Included in This Package
- `UI_DESIGN_SYSTEM.md` — Complete visual design system, color tokens, Burmese/English typography rules, mobile wireframes, animations, and zero-overflow layout rules.
- `web_prototype/readbuddy.html` — Complete working HTML/CSS/JS prototype containing the exact UI layout, Burmese copy, silence-alignment algorithm, Web Audio PCM engine, and all 4 practice tabs.
- `prompts/gemini_prompts.json` — All Gemini prompts, voice presets, and JSON schemas.
- `data/sample_stories.json` — Ready-to-use test passages including pre-computed phrasing data.
