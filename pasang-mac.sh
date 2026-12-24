#!/bin/bash
# Memasang Poni untuk Mac dari rilis terbaru:
#   curl -fsSL https://github.com/iqbalfaza8/poni/releases/latest/download/pasang-mac.sh | bash
set -euo pipefail
main() {
  if [ "$(sw_vers -productVersion | cut -d. -f1)" -lt 13 ]; then echo "Poni butuh macOS 13 (Ventura) atau lebih baru."; exit 1; fi
  T="$(mktemp -d)"
  trap 'rm -rf "$T"' EXIT
  echo "Mengunduh Poni..."
  curl -fsSL https://github.com/iqbalfaza8/poni/releases/latest/download/Poni-Mac.zip -o "$T/Poni.zip"
  ditto -x -k "$T/Poni.zip" "$T"
  codesign --verify --deep --strict "$T/Poni.app" || { echo "Unduhan rusak. Coba lagi."; exit 1; }
  pkill -x Poni 2>/dev/null && sleep 1 || true
  mkdir -p "$HOME/Applications"
  rm -rf "$HOME/Applications/Poni.app"
  mv "$T/Poni.app" "$HOME/Applications/Poni.app"
  open "$HOME/Applications/Poni.app"
  echo "Selesai. Poni terpasang dan sudah dibuka. Update berikutnya otomatis."
}
main
