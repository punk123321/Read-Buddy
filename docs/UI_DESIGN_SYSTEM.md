# ReadBuddy — UI / UX Design System & Visual Spec (Flutter Android)

## 1. Visual Identity & Design Philosophy
**Theme Concept:** *"Warm Storybook Studio — Calm, Joyful & Zero Clutter"*
ReadBuddy is used by **parents and young children together** on Android phones. The UI must never look like a cramped developer tool or a generic default Material blue app.

### Core UI Principles
1. **Eye-Friendly Warm Canvas:** Use warm cream paper (`#FFFBF4`) and soft crisp white cards (`#FFFFFF`) with gentle warm borders (`#EFE7DB`) instead of harsh clinical gray/white.
2. **Parent Setup vs. Child Reading Stage Separation:**
   - Keep camera/upload/text editing and API settings tucked cleanly inside **Header Action Buttons & Modal Bottom Sheets** so the main reading canvas stays spacious, calm, and distraction-free.
   - Never pile 15 buttons onto the top of the screen before the story text even starts!
3. **Consolidated 4-Hub Navigation:** Use a clean Material 3 `NavigationBar` at the bottom with exactly 4 hubs (`📖 ဖတ်ပြ`, `✂️ စကားစု`, `🗣️ ဝါကျ`, `🔤 စကားလုံး`) so kids can switch modes effortlessly with one thumb.
4. **Kid-Safe Touch Targets & Burmese Typography Polish:**
   - Minimum touch target: **`48 x 48 dp`** for all buttons; primary Play/Practice buttons **`54–56 dp`** height.
   - **Zero Burmese Text Clipping or Awkward Wrapping:** Always use `Pyidaungsu` or `Noto Sans Myanmar` with `height: 1.55–1.65`, concise 1–2 word Burmese button labels, and `FittedBox(fit: BoxFit.scaleDown)` inside fixed-width chips/pills so Myanmar stacked characters (`ျ`, `ြ`, `ွ`, `ှ`, `်`) never clip or break mid-syllable.

---

## 2. Color System (`lib/core/theme/app_colors.dart`)

### Light Mode (Default — Warm Storybook)
| Token | Hex | Usage |
| :--- | :--- | :--- |
| `background` | `#FFFBF4` | Main scaffold warm paper background |
| `surface` | `#FFFFFF` | Reading cards, focus cards, bottom sheets |
| `surfaceWarm` | `#FFF6EB` | Active paragraph tint, subtle secondary surfaces |
| `border` | `#EFE7DB` | Soft 1.5dp card borders & dividers |
| `textPrimary` | `#1F2937` | High-contrast readable dark charcoal text |
| `textMuted` | `#6B7280` | Secondary Burmese hints & metadata |
| `primary` | `#FF7A2F` | Warm Tangerine — Primary Play CTA, active highlights |
| `primaryDark` | `#E66218` | Pressed state / gradient end (`#FF8E42 -> #FF6422`) |
| `primarySoft` | `#FFF1E6` | Active voice chip, sentence highlight backdrop |
| `listenBlue` | `#2F80ED` | Sky Blue — `"🔊 နားထောင်ပါ..."` listening state & rising arrow `↗` |
| `listenBlueSoft` | `#EAF3FF` | Listening Focus Card background |
| `speakGreen` | `#1FA968` | Meadow Emerald — `"🗣️ ကလေး လိုက်ဖတ်ပါ!"` turn state, Ready badge, falling arrow `↘` |
| `speakGreenSoft` | `#E8F8F0` | Child's Turn Focus Card background |
| `magicPurple` | `#7C4DFF` | Lavender — Sentence Build-Up (`🔗 ဝါကျပေါင်းဖတ်`) & Word Lookup highlight |
| `magicPurpleSoft` | `#F2ECFF` | Build-Up Focus Card & tapped word tint |
| `stressAmber` | `#D97706` | Stressed word dot (`●`) & short pause (`/`) text |
| `stressAmberSoft` | `#FEF3C7` | Short pause (`/`) badge fill |
| `stopCoral` | `#DC2626` | Full stop (`//`) badge text & Stop icon |
| `stopCoralSoft` | `#FEE2E2` | Full stop (`//`) badge fill |

### Optional Bedtime Mode (Soft Dark Theme)
- Background: `#181614`, Surface: `#24201D`, Border: `#38322C`, Primary Text: `#FAF5EC`, Accent: `#FF9452`.

---

## 3. Typography System (`lib/core/theme/app_typography.dart`)

Bundle fonts locally in `assets/fonts/` (or via `google_fonts` with offline fallback) so rendering is crisp and instant:
1. **Burmese UI Font:** `NotoSansMyanmar` (or `Pyidaungsu`) — Weights: `400 Regular`, `600 SemiBold`, `700 Bold`.
   - Default `height: 1.55` on all Burmese labels, titles, and helper text.
2. **English Reading Font:** `Nunito` (Rounded, friendly single-story `a` suitable for children learning to read) — Weights: `600`, `700`, `800`.
   - Reader body size: User-adjustable `18sp – 30sp` (Default **`22sp`**, `height: 1.80`, `letterSpacing: 0.2`).
   - Practice Focus Box text: **`26sp – 28sp` Bold** (`height: 1.70`) so children can read clearly from a comfortable distance.

---

## 4. Layout Architecture & Screen Wireframes

### A. App Shell (Clean, Uncluttered Frame)
```text
+--------------------------------------------------+
| [📖 ReadBuddy]  Story Title ▼   [📷 ထည့်]  [⚙️]  |  <- Slim 56dp App Bar
+--------------------------------------------------+
| [👧 ကလေးမလေး ▼] [⚡ 1.0x ▼] [● 0ms]  [A- A+]    |  <- Compact 44dp Quick Strip
+--------------------------------------------------+
|                                                  |
|              ACTIVE TAB CONTENT                  |  <- 75%+ viewport dedicated
|        (Generous padding: 16dp horizontal)       |     to reading & coaching!
|                                                  |
+--------------------------------------------------+
|  [ ▶️ တစ်ပုဒ်လုံးဖတ် ]              [ ⏹️ ]        |  <- Floating Dock (Tab 1 only)
+--------------------------------------------------+
|  📖 ဖတ်ပြ  |  ✂️ စကားစု  |  🗣️ ဝါကျ  | 🔤 စကားလုံး |  <- Material 3 NavigationBar
+--------------------------------------------------+
```

**Why this layout wins on mobile:**
- Putting **Camera / Gallery / Text / Samples** inside the **`📷 ထည့်` Modal Bottom Sheet** (plus a prominent friendly card only when no story is loaded) gives the child **2x more reading space** than stacking upload boxes permanently above the passage.
- Tapping `[👧 ကလေးမလေး ▼]` opens a visual 2x2 Voice Picker Bottom Sheet with friendly avatar badges.
- Tapping `[⚡ 1.0x ▼]` opens a compact Speed Control Bottom Sheet (`🐢 0.75x`, `🐰 1.0x`, `🦊 1.25x`, `🚀 1.5x` + smooth `0.6x–1.8x` slider) that updates live audio speed without interrupting playback.

---

### B. Tab 1: `📖 ဖတ်ပြ` (Read & Listen)
- **Paragraph Cards:** Each paragraph sits in a rounded `20dp` card (`padding: 16dp`, subtle warm shadow `BoxShadow(color: Color(0x0F1F2937), blurRadius: 16, offset: Offset(0, 6))`).
- **Card Header:** Left: subtle pill `အပိုဒ် ၁`. Right: tactile pill button `🔊 ဒီအပိုဒ်ဖတ်`.
- **Interactive Sentences:**
  - Active spoken sentence gets a smooth warm highlight (`#FFE2BE`, `borderRadius: 8dp`) and automatically scrolls into the vertical center (`Scrollable.ensureVisible` with `alignment: 0.4`, `Curves.easeOutCubic`).
  - Tapping any sentence replays that exact sentence at `0ms` latency with subtle haptic feedback (`HapticFeedback.lightImpact()`).
- **Sticky Bottom Mini-Player Dock:**
  - Shows either **`🎙️ အသံအရင်ပြင်မည်`** (if audio not cached yet) or **`▶️ တစ်ပုဒ်လုံးဖတ်` / `⏸️ ခဏရပ်`** + progress bar + `⏹️` button.

---

### C. Tab 2: `✂️ စကားစု` (Phrasing & Intonation Coach)
- **Top Compact Wait-Time Selector:** Horizontal scrollable chips (`✨ အလိုအလျောက်`, `3s`, `5s`, `7s`, `👆 ကိုယ်တိုင်`).
- **Hero Focus Stage (`AnimatedContainer`, 280ms transition):**
  - Border `2.5dp`, Radius `24dp`, Padding `20dp`.
  - **3 Distinct Visual States:**
    1. **Listen Phrase (`listenBlue`):** Badge `🔊 စကားစု နားထောင်ပါ` + gentle audio waveform bars animation.
    2. **Child's Turn (`speakGreen`):** Badge `🗣️ ကလေး လိုက်ဖတ်ပါ!` + pulsing green mic circle + smooth rounded countdown bar (`8dp` height).
    3. **Sentence Build-Up (`magicPurple`):** Badge `🔗 ဝါကျတစ်ကြောင်းလုံး ပေါင်းဖတ်!` + full connected sentence.
  - **Custom `PhraseNotationWidget`:**
    - Stressed words render as an inline `WidgetSpan` containing a mini `Column`: a `6dp` tangerine dot (`●`) centered cleanly above the bold word inside a soft `#FFE8D1` rounded pill (`padding: horizontal 6, vertical 2`).
    - Pause `/` renders as an amber pill (`#FEF3C7` / `#B45309`).
    - Pause `//` renders as a coral pill (`#FEE2E2` / `#B91C1C`).
    - Intonation `↗` (sky blue) or `↘` (meadow green) appears immediately after the pause badge.
    - Below the phrase: a soft rounded Burmese tip banner (`💡 evening ကို အိဗ်-နင်း (၂ သံ) ဖတ်ပါ`).
- **Tactile Coach Control Deck (1 clean row, never wraps):**
  - `[⏮️]` `[▶️ စကျင့် / ⏸️]` `[🔁]` `[🐢 0.72x]` `[⏭️]`
  - Plus a neat pill toggle underneath: `🔗 ဝါကျပေါင်းဖတ် (Build-Up)` switch.
- **Interactive Phrase Map Below:**
  - Wrap of tappable phrase chips grouped by sentence. Completed phrases display a tiny emerald checkmark (`✓`) so children feel proud seeing their progress!

---

### D. Tab 3: `🗣️ ဝါကျ` (Repeat-After-Me Coach)
- Shares the same polished Hero Focus Stage visual language as Tab 2, showing one large, crisp English sentence at a time (`24–26sp`).
- Clear step progress indicator (`ဝါကျ ၂ / ၈`) with a segmented or smooth linear progress bar.
- Below the Focus Card: clean numbered sentence list cards (`#1`, `#2`, ...) where tapping any card jumps directly to that sentence.
- **Completion Celebration:** When the child finishes the final sentence, show a joyful inline banner or lightweight confetti burst (`🌟 တော်လိုက်တာ! ဝါကျအားလုံး လိုက်ဖတ်ပြီးသွားပြီ!`) with a `🔁 ပြန်ကျင့်မည်` button.

---

### E. Tab 4: `🔤 စကားလုံး` (Instant Word Lookup)
- Displays the story cards with interactive words styled with a gentle dotted bottom border (`#D5C8B8`) so kids intuitively know every word is tappable.
- Tapping a word highlights it in `magicPurpleSoft`, immediately plays pronunciation (zero lag), and opens a smooth rounded **`WordLookupBottomSheet`** (`borderRadius: vertical top 28dp`):
  - Top drag handle (`40 x 4 dp` muted pill)
  - Large English word (`28sp ExtraBold`) + Part-of-Speech tag chip (`noun`, `verb`, `adj`)
  - Phonetic row: IPA (`/ˈvedʒ.tə.bəlz/`) + prominent Burmese phonetic pill (`ဗက်ဂျ်-တ-ဘဲလ်စ်`)
  - Kid-friendly Burmese meaning in a soft warm card (`17sp SemiBold`)
  - Pronunciation tip box (`💡 ...`) + short kid-friendly example sentence
  - Full-width dual action row (`52dp` height):
    - Primary Tangerine button: `🔊 ထပ်နားထောင်`
    - Sky Blue button: `🐢 ဖြည်းဖြည်း (0.72x)`

---

### F. Input Bottom Sheet (`📷 စာရွက်အသစ်ထည့်ရန်`)
- Opens cleanly via `showModalBottomSheet(isScrollControlled: true, useSafeArea: true)`.
- **2 Large Illustrated Hero Action Cards (2-column grid, `104dp` height):**
  1. `📸 ကင်မရာဖြင့် ရိုက်` (Warm Tangerine soft fill + dashed border)
  2. `🖼️ ဓာတ်ပုံ / .txt ရွေး` (Sky Blue soft fill + dashed border)
- **Saved Stories & Sample Library:** Horizontal cards showing title, difficulty badge (`Grade 1–2`, `Grade 4–5`), and whether audio is already cached offline (`✅ Offline`).
- **Quick Paste / Edit Section:** Clean `TextField` with `✅ စာသားအတည်ပြု` primary button.

---

## 5. Micro-Interactions, States & Polish Checklist for Claude

1. **Animations (`flutter_animate` or built-in implicit animations):**
   - `AnimatedContainer` (250–300ms `Curves.easeInOut`) on Focus Card state switches (Listen → Child Turn → Build-Up).
   - Gentle pulsing ring (`AnimationController` repeat reverse) around the microphone badge during Child's Turn.
   - Subtle press-scale (`0.96`) on primary buttons and phrase chips.
2. **Haptic Feedback:**
   - `HapticFeedback.selectionClick()` on tab switch, voice switch, speed preset.
   - `HapticFeedback.lightImpact()` on tapping a sentence, phrase, or word.
   - `HapticFeedback.mediumImpact()` when a practice session completes.
3. **Friendly Loading & Error States:**
   - During OCR or Master Audio generation: display an animated warm card with a bouncing book icon and clear Burmese step text (`📷 စာရွက်ဖတ်နေပါတယ်...` / `🎙️ ကလေးအသံ ပြင်ဆင်နေပါတယ်...`).
   - On network/API errors: show a clean, rounded Burmese snackbar/toast with a direct `🔄 ပြန်စမ်းမည်` action (never raw English stack traces!).
4. **Responsive Android Polish:**
   - Wrap screens properly with `SafeArea` and `EdgeToEdge` transparent status bar styling (`SystemUiOverlayStyle.dark` on light warm cream background).
   - Test layout density on small Android screens (`360 x 740 dp`) as well as tablets so no RenderFlex overflow (`yellow/black stripes`) ever occurs!
