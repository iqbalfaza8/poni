#!/bin/bash
# Memasang Poni untuk Mac versi terbaru:
#   curl -fsSL https://raw.githubusercontent.com/iqbalfaza8/poni/main/pasang-mac.sh | bash
set -euo pipefail
ASAL="${PONI_ASAL:-https://raw.githubusercontent.com/iqbalfaza8/poni/main/rilis}"
main() {
  if [ "$(sw_vers -productVersion | cut -d. -f1)" -lt 13 ]; then echo "Poni butuh macOS 13 (Ventura) atau lebih baru."; exit 1; fi
  T="$(mktemp -d)"
  trap 'rm -rf "$T"' EXIT
  echo "Mengunduh Poni..."
  MAC="$(curl -fsSL "$ASAL/daftar.json" | sed -n 's/.*"isi": "\([^"]*\)".*/\1/p' | base64 --decode | sed -n 's/.*"mac": {\([^}]*\)}.*/\1/p')"
  ambil() { printf '%s' "$MAC" | sed -n "s/.*\"$1\": \"\([^\"]*\)\".*/\1/p"; }
  curl -fsSL "$(ambil url)" -o "$T/Poni.zip"
  if [ "$(shasum -a 256 "$T/Poni.zip" | cut -d' ' -f1)" != "$(ambil sha256)" ]; then echo "Unduhan rusak. Coba lagi."; exit 1; fi
  ditto -x -k "$T/Poni.zip" "$T"
  pkill -x Poni 2>/dev/null && sleep 1 || true
  mkdir -p "$HOME/Applications"
  rm -rf "$HOME/Applications/Poni.app"
  mv "$T/Poni.app" "$HOME/Applications/Poni.app"
  open "$HOME/Applications/Poni.app"
  echo "Selesai. Poni $(ambil version) terpasang dan sudah dibuka. Update berikutnya otomatis."
}
main
