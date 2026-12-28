#!/usr/bin/env bash
# Builds the web app and serves it together with the API on port 8000.
set -euo pipefail
cd "$(dirname "$0")/.."

[[ -f web/sqlite3.wasm ]] || bash tool/prepare.sh web
flutter build web --release
cd backend
exec python -m uvicorn main:app --host 0.0.0.0 --port 8000
