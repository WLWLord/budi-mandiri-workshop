#!/usr/bin/env bash
set -euo pipefail
# Vercel build environment: install the official Flutter SDK if it is missing.
# Override FLUTTER_VERSION in the project settings only after tests pass.
if ! command -v flutter >/dev/null 2>&1; then
  sdk_dir="${TMPDIR:-/tmp}/bm-flutter-sdk"
  if [ ! -x "$sdk_dir/bin/flutter" ]; then
    git clone --depth 1 --branch "${FLUTTER_VERSION:-3.35.7}" https://github.com/flutter/flutter.git "$sdk_dir"
  fi
  export PATH="$sdk_dir/bin:$PATH"
fi
flutter config --no-analytics
cd frontend
flutter pub get
flutter build web --release
