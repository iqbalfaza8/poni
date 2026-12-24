#!/bin/bash
# buka.sh <Poni.app> <folder hasil>: membuka Poni dan panelnya, memotret layar, lalu melaporkan apakah tetap jalan
A="$1"; H="$2"; mkdir -p "$H"
"$A/Contents/MacOS/Poni" > /tmp/keluar.txt 2>&1 & P=$!
hidup() { kill -0 $P 2>/dev/null && return; wait $P; echo "MATI kode $? saat $1"; head -c 600 /tmp/keluar.txt; exit 1; }
sleep 8; hidup "baru dibuka"; screencapture -x "$H/layar.png"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$A"
open "id.poni.notch://login"; for i in 1 2 3; do sleep 0.6; screencapture -x "$H/panel$i.png"; done
sleep 3; hidup "panel terbuka"; screencapture -x "$H/panel4.png"; sleep 20; hidup "panel terbuka 25 detik"
ps -o %cpu,rss,comm -p $P; echo "JALAN TERUS"; kill $P; exit 0
