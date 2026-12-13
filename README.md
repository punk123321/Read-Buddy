# ReadBuddy (ကလေးစာဖတ်ပြစက်)

Flutter Android app built from `docs/` and the handoff package.

## APK ထုတ်နည်း (GitHub)

1. ဒီ folder ထဲက ဖိုင်အားလုံးကို GitHub repo ရဲ့ `main` branch ကို push လုပ်ပါ
   (`.github` folder ပါရပါမယ်)။
2. repo ရဲ့ **Actions** tab → **Build APK** ပြီးတဲ့အထိ စောင့်ပါ (၁၀ မိနစ်ခန့်)။
3. **Artifacts → readbuddy-apk** ကို download လုပ်၊ zip ဖြည်ပြီး ဖုန်းမှာ install လုပ်ပါ။

## ကွန်ပျူတာမှာ build လုပ်နည်း

```bash
bash tool/setup_android.sh   # android/ folder ဖန်တီးပေးသည်
flutter pub get
flutter run
```

## သုံးနည်း

⚙️ → Gemini API Key ထည့်ပါ။ Key မရှိရင် ဖုန်းရဲ့ အသံနဲ့ on-device OCR ကို သုံးပါမယ်။

## Notes

- Release APK is signed with Flutter's debug key: fine for personal
  installation, not for Play Store.
- Fonts: Nunito and Noto Sans Myanmar (SIL OFL, licences in `assets/fonts/`).
- Default models are `gemini-3.8-flash` and `gemini-3.8-flash-tts`
  (Settings → အဆင့်မြင့်).
