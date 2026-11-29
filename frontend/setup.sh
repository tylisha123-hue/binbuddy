#!/usr/bin/env bash
# Flutter project setup for BinBuddy (run from the frontend/ folder).
# Safe to run again after updating the project: it only adds what is missing.
# Existing files in lib/, test/ and android/app/src/debug are NOT overwritten.
set -euo pipefail
cd "$(dirname "$0")"

echo "==> Generating/repairing Flutter project files (Android + web)..."
flutter create --project-name binbuddy --org com.binbuddy --platforms android,web .

echo "==> Setting the app name shown on the phone..."
sed -i 's/android:label="binbuddy"/android:label="BinBuddy"/' android/app/src/main/AndroidManifest.xml

echo "==> Adding Android permissions for voice (microphone + speech services)..."
python3 - <<'PY'
import re
path = "android/app/src/main/AndroidManifest.xml"
s = open(path, encoding="utf-8").read()
if "android.permission.RECORD_AUDIO" not in s:
    s = re.sub(
        r"(<manifest[^>]*>)",
        r'\1\n    <uses-permission android:name="android.permission.INTERNET"/>'
        r'\n    <uses-permission android:name="android.permission.RECORD_AUDIO"/>',
        s, count=1)
intents = (
    '        <intent>\n'
    '            <action android:name="android.speech.RecognitionService" />\n'
    '        </intent>\n'
    '        <intent>\n'
    '            <action android:name="android.intent.action.TTS_SERVICE" />\n'
    '        </intent>\n'
)
if "android.speech.RecognitionService" not in s:
    if "<queries>" in s:
        s = s.replace("<queries>", "<queries>\n" + intents, 1)
    else:
        s = s.replace("</manifest>", "    <queries>\n" + intents + "    </queries>\n</manifest>")
open(path, "w", encoding="utf-8").write(s)
print("   AndroidManifest.xml OK")
PY

echo "==> Adding packages..."
flutter pub add flutter_riverpod go_router dio shared_preferences flutter_secure_storage intl \
  speech_to_text flutter_tts image_picker
flutter pub add flutter_localizations --sdk=flutter

echo "==> Enabling localization code generation..."
if ! grep -q "^  generate: true" pubspec.yaml; then
  sed -i 's/^  uses-material-design: true/  generate: true\n  uses-material-design: true/' pubspec.yaml
fi

flutter pub get
flutter gen-l10n
flutter analyze || true
echo "==> Done. Run: flutter test   and   flutter run -d chrome  (or flutter run with a phone)"
