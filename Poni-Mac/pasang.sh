#!/bin/bash
# Merakit Poni dari kode sumber di folder ini, lalu memasangnya di ~/Applications.
# Jalankan di Terminal:  bash pasang.sh
set -u
cd "$(dirname "$0")" || exit 1
LOG="$HOME/Desktop/poni-log.txt"
APP="$HOME/Applications/Poni.app"

if [ "$(sw_vers -productVersion | cut -d. -f1)" -lt 13 ]; then
  echo "Poni butuh macOS 13 (Ventura) atau lebih baru. Versi ini: $(sw_vers -productVersion)"
  exit 1
fi
if ! xcode-select -p >/dev/null 2>&1 || ! xcrun --find swiftc >/dev/null 2>&1; then
  echo "Alat pengembang Apple belum terpasang. Jendela pemasangan akan muncul."
  echo "Klik Install, tunggu sampai selesai, lalu jalankan lagi: bash pasang.sh"
  xcode-select --install
  exit 1
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
B="$TMP/Poni.app/Contents"
mkdir -p "$B/MacOS" "$B/Resources"

echo "Merakit Poni. Ini bisa memakan beberapa menit..."
# PONI_KELUAR dipakai mesin perakit di GitHub: hasilnya dibungkus zip untuk dua jenis chip, tidak dipasang.
rakit() { xcrun swiftc -O -swift-version 5 -parse-as-library -module-name Poni -target "$1-apple-macos13.0" Sources/*.swift -o "$2"; }
susun() {
  if [ -z "${PONI_KELUAR:-}" ]; then rakit "$(uname -m)" "$B/MacOS/Poni"; return; fi
  rakit arm64 "$TMP/arm" && rakit x86_64 "$TMP/intel" && lipo -create "$TMP/arm" "$TMP/intel" -output "$B/MacOS/Poni"
}
if ! susun >"$TMP/log" 2>&1; then
  { sw_vers; xcrun swiftc --version; echo; cat "$TMP/log"; } >"$LOG" 2>&1
  echo
  grep "error:" "$TMP/log" | head -20
  echo
  echo "Perakitan gagal. Rinciannya ada di Desktop: poni-log.txt"
  echo "Kirim isi berkas itu ke Claude supaya bisa diperbaiki."
  exit 1
fi

cp Resources/*.ttf Resources/OFL.txt "$B/Resources/"
ICONS="$TMP/Poni.iconset"
mkdir "$ICONS"
for s in 16 32 128 256 512; do
  sips -z $s $s Resources/ikon.png --out "$ICONS/icon_${s}x${s}.png" >/dev/null
  sips -z $((s * 2)) $((s * 2)) Resources/ikon.png --out "$ICONS/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONS" -o "$B/Resources/Poni.icns"

cat >"$B/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Poni</string>
  <key>CFBundleDisplayName</key><string>Poni</string>
  <key>CFBundleIdentifier</key><string>id.poni.notch</string>
  <key>CFBundleExecutable</key><string>Poni</string>
  <key>CFBundleIconFile</key><string>Poni</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.8</string>
  <key>CFBundleVersion</key><string>9</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
  <key>CFBundleURLTypes</key><array><dict><key>CFBundleURLName</key><string>id.poni.notch</string><key>CFBundleURLSchemes</key><array><string>id.poni.notch</string></array></dict></array>
  <key>NSAppleEventsUsageDescription</key><string>Poni menampilkan dan mengendalikan lagu yang sedang diputar di Music dan Spotify.</string>
</dict></plist>
PLIST

codesign --force --sign - "$TMP/Poni.app" || exit 1

if [ -n "${PONI_KELUAR:-}" ]; then
  mkdir -p "$PONI_KELUAR" && ditto -c -k --keepParent "$TMP/Poni.app" "$PONI_KELUAR/Poni-Mac.zip"
  exit $?
fi

pkill -x Poni 2>/dev/null && sleep 1
mkdir -p "$HOME/Applications"
rm -rf "$APP"
mv "$TMP/Poni.app" "$APP" || exit 1
open "$APP"
echo "Selesai. Poni terpasang di $APP dan sudah dibuka."
