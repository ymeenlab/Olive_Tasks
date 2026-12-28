#!/usr/bin/env bash
# Creates the platform folders, fetches packages and applies platform settings.
# Usage: bash tool/prepare.sh web | android | android,web
set -euo pipefail
cd "$(dirname "$0")/.."
platforms="${1:-web}"

flutter create --platforms="$platforms" --org pk.edu.mnsuam --project-name todo_app .
flutter pub get

if [[ "$platforms" == *web* ]]; then
  dart run sqflite_common_ffi_web:setup --force
fi
if [[ "$platforms" == *android* ]]; then
  python3 tool/patch_android.py
fi
