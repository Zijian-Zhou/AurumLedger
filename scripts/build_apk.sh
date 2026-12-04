#!/usr/bin/env bash
set -euo pipefail
mode="${1:-debug}"
flutter build apk "--${mode}"
sha256sum "build/app/outputs/flutter-apk/app-${mode}.apk"
