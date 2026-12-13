#!/usr/bin/env bash
# Downloads the offline English voice (KittenTTS nano, Apache-2.0) and packs it
# as a single asset.
set -euo pipefail
cd "$(dirname "$0")/.."
name=kitten-nano-en-v0_2-fp16
work="$(mktemp -d)"
curl -fL --retry 3 -o "$work/voice.tar.bz2" \
  "https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/$name.tar.bz2"
tar -xjf "$work/voice.tar.bz2" -C "$work"
mkdir -p assets/tts
rm -f assets/tts/model.zip
out="$PWD/assets/tts/model.zip"
(cd "$work/$name" && zip -qr "$out" model.fp16.onnx voices.bin tokens.txt espeak-ng-data)
rm -rf "$work"
ls -l "$out"
