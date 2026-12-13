#!/usr/bin/env bash
# Creates the android/ folder with the installed Flutter version, then applies
# ReadBuddy's settings. Safe to run more than once.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ ! -d android ]; then
  flutter create --platforms=android --org com.readbuddy --project-name readbuddy .
fi
python3 tool/patch_android.py
