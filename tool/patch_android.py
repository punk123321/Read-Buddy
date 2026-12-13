from pathlib import Path

root = Path(__file__).resolve().parent.parent
manifest = root / "android/app/src/main/AndroidManifest.xml"
text = manifest.read_text(encoding="utf-8")

if "android.permission.INTERNET" not in text:
    text = text.replace(
        "<application",
        '<uses-permission android:name="android.permission.INTERNET"/>\n    <application',
        1,
    )
text = text.replace('android:label="readbuddy"', 'android:label="ReadBuddy"')
if "android:allowBackup" not in text:
    text = text.replace("<application", '<application\n        android:allowBackup="false"', 1)
if "android.intent.action.TTS_SERVICE" not in text:
    text = text.replace(
        "</manifest>",
        '    <queries>\n        <intent>\n            <action android:name="android.intent.action.TTS_SERVICE"/>\n'
        "        </intent>\n    </queries>\n</manifest>",
    )
manifest.write_text(text, encoding="utf-8")

# Only the Latin ML Kit recogniser is bundled; silence R8 about the others.
(root / "android/app/proguard-rules.pro").write_text(
    "".join(
        f"-dontwarn com.google.mlkit.vision.text.{s}.**\n"
        for s in ("chinese", "devanagari", "japanese", "korean")
    ),
    encoding="utf-8",
)
print("Android project patched.")
