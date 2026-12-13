# ReadBuddy v2.1 — Web-Style Mobile Edition (ကလေးစာဖတ်ပြစက်)

Web version မှာ သုံးရသလို **တစ်မျက်နှာတည်း အပေါ်အောက် ရှင်းရှင်းလင်းလင်း 1-Tap သုံးနိုင်တဲ့ UI ပုံစံ** နဲ့ **Native Android Flutter Audio Engine** ကို ပေါင်းစပ်ထားပါတယ်။

## v2.1 အဓိကအချက်များ
- **Web-Style Single-Page UI:** ဓာတ်ပုံ/ကင်မရာ/စာဖိုင်တင်ကတ်၊ ကလေးအသံ ၄ မျိုး Grid၊ Speed Presets + Slider + `A−`/`A+`၊ `🎙️ အသံအရင်ယူ` / `▶️ တစ်ပုဒ်လုံးဖတ်` / `⏹️` ခလုတ်များနဲ့ Inline Tab ၄ ခု (`📖 ဖတ်ပြ`၊ `✂️ စကားစု`၊ `🗣️ ဝါကျ`၊ `🔤 စကားလုံး`) အားလုံးကို Bottom Sheet တွေ ဖွင့်ရှာစရာမလိုဘဲ တစ်မျက်နှာတည်းမှာ တန်းသုံးနိုင်ပါတယ်။
- **Gemini 2.5 AI + 100% Offline Neural Voice:** `⚙️ API Key` ထည့်ထားရင် Web version အတိုင်း Gemini 2.5 Native TTS (`Leda`, `Puck`, `Aoede`, `Sulafat`) နဲ့ AI စကားစုခွဲစနစ် (`phrasing_intonation_analyze`) ကို သုံးပေးပြီး၊ API Key မထည့်ထားရင်လည်း ဖုန်းထဲက Offline Neural Voice (KittenTTS nano) + ML Kit OCR + မြန်မာအဘိဓာန် (၁၈၄ လုံး) နဲ့ အင်တာနက်မလိုဘဲ သုံးနိုင်ပါတယ်။
- **Zero-Reload Instant Seek Audio Engine:** Master WAV ဖိုင်တစ်ခုတည်းကို load ထားပြီး ဝါကျ/အပိုဒ်/စကားစုကူးတိုင်း 0ms ချက်ချင်း seek ဖွင့်ပေးပါတယ်။

## GitHub Actions ဖြင့် APK ထုတ်နည်း
1. ZIP ဖိုင်ကိုဖြည်ပြီး အထဲကဖိုင်အားလုံး (`.github/` အပါအဝင်) ကို GitHub repo (`main` branch) သို့ push တင်ပါ။
2. **Actions → Build APK** ပြီးဆုံးသည်အထိ စောင့်ပါ (~၈-၁၀ မိနစ်)။
3. **Releases** (သို့မဟုတ် **Artifacts → readbuddy-apk**) မှ `ReadBuddy.apk` ကို ဒေါင်းလုဒ်ဆွဲပြီး ဖုန်းတွင် Install လုပ်ပါ။
