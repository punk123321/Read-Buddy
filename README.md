# ReadBuddy v2.3 — Web-Parity Audio + Precision OCR Edition

Web version ထဲက အသံထွက်နဲ့ အဖြတ်အတောက်အတိုင်း **100% တူညီချောမွေ့အောင်** ပြန်လည်တည်ဆောက်ထားတဲ့ Flutter Android App ဖြစ်ပါတယ်။

## v2.3 အသံပိုင်း အဓိက အဆင့်မြှင့်တင်မှုများ
1. **Web-Audio-Grade Sample-Accurate Slicing (`audio_slicer.dart`, `master_audio_engine.dart`):** ExoPlayer Timer poll ကြောင့် ဝါကျ/စကားစုအဆုံးမှာ နောက်တစ်လုံးထဲ ကျော်ဝင်တာ၊ အဆုံးသတ်အသံ (`/t/`, `/d/`, `/s/`) ပြတ်တာနဲ့ pop/click သံတွေ လုံးဝမဖြစ်အောင် in-memory PCM မှ တိကျစွာဖြတ်ပြီး 10ms fade-in / 18ms fade-out + 80ms clean tail silence နဲ့ ဖွင့်ပေးပါတယ်။
2. **Word-Boundary Energy-Dip Phrase Snapping:** စကားစု (`✂️ စကားစု`) ဖြတ်တိုင်း စကားလုံးအလယ်ကနေ မပြတ်အောင် 10ms RMS energy အနိမ့်ဆုံး (စကားလုံးကြား) နေရာကို အတိအကျ ညှိဖြတ်ပေးပါတယ်။
3. **Word Lookup မှာလည်း ကလေးအသံအစစ် (`app_controller.dart`):** စကားလုံးနှိပ်နားထောင်တဲ့အခါ စက်သံဆန်တဲ့ Android system TTS မသုံးတော့ဘဲ Gemini AI ကလေးအသံ (သို့မဟုတ် Offline Neural Voice) နဲ့ တိုက်ရိုက်ဖတ်ပြပေးပါတယ်။
4. **Web Version နဲ့ တစ်ထပ်တည်း Gemini 2.5 Voice Prompts + Engine Indicator:** `⚙️ API Key` ထည့်ထားရင် Web version နဲ့ အတူတူ ရွေးထားတဲ့ TTS model (မူလ `gemini-3.8-flash-tts`) (`Leda`, `Puck`, `Aoede`, `Sulafat`) ကို တိုက်ရိုက်သုံးပြီး အသံကတ်ပေါ်မှာ `✨ Gemini AI အသံ` / `📱 Offline အသံ` ကို ရှင်းရှင်းလင်းလင်း ပြပေးပါတယ်။
5. **Precision OCR (v2.2 မှ ပါပြီးသား):** ဘောင်ဆွဲဖြတ်/၉၀° လှည့် + `temperature: 0.0` Gemini Vision OCR + ဓာတ်ပုံနှင့်စာသား ယှဉ်စစ်ကတ် အပြည့်အစုံ ပါဝင်ပါတယ်။
