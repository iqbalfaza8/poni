#!/bin/bash
# buka.sh <Poni.app> <folder hasil>: memasang Poni seperti di Mac pengguna, membuka panelnya lewat alamat login, memotret, lalu melaporkan
H="$2"; A="$HOME/Applications/Poni.app"; mkdir -p "$H" "$HOME/Applications"; rm -rf "$A"; cp -R "$1" "$A"
open "$A"; sleep 7
P=$(pgrep -x Poni) || { echo "MATI saat baru dibuka"; exit 1; }
hidup() { kill -0 $P 2>/dev/null || { echo "MATI saat $1"; exit 1; }; }
screencapture -x "$H/layar.png"
sleep 18; for i in 1 2 3 4 5 6; do screencapture -x "$H/mata$i.png"; sleep 2; done; hidup "mata tampil"
open "id.poni.notch://login?error=access_denied&error_description=Uji+alamat+login" || { echo "GAGAL alamat login tidak dikenali"; exit 1; }
for i in 1 2 3; do sleep 0.5; screencapture -x "$H/panel$i.png"; done
sleep 3; hidup "panel terbuka"; screencapture -x "$H/panel4.png"; sleep 15; hidup "panel terbuka 20 detik"
[ "$(pgrep -x Poni | wc -l | tr -d ' ')" = 1 ] || { echo "GAGAL ada dua Poni"; exit 1; }
ps -o %cpu,rss,comm -p $P; echo "JALAN TERUS"; kill $P; exit 0
