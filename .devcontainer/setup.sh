#!/usr/bin/env bash
set -euo pipefail

sudo apt-get update
sudo apt-get install -y unzip xz-utils

[[ -d "$HOME/flutter" ]] || git clone --depth 1 -b stable https://github.com/flutter/flutter.git "$HOME/flutter"
export PATH="$PATH:$HOME/flutter/bin"
grep -q 'flutter/bin' "$HOME/.bashrc" || echo 'export PATH="$PATH:$HOME/flutter/bin"' >> "$HOME/.bashrc"

pip install -r backend/requirements.txt
bash tool/prepare.sh web
