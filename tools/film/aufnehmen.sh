#!/bin/bash
# aufnehmen.sh <szene> [klein|ohne]: filmt tools/film/dreh/<szene>.gd im echten Spiel, Full HD, 30 Bilder je Sekunde, mit Ton.
# klein = Vorschau in 640x360 mit Bildtafel, ohne = ganz ohne Bild, nur um Fehler im Drehbuch zu finden.
# Jedes Bild wird einzeln gerechnet (ohne Grafikkarte rund eine Sekunde), der Film läuft trotzdem in normalem Tempo.
# Was zwischen an("name") und aus() liegt, landet ohne Verlust in $T/film/roh/<name>.avi. Danach: tools/film/schneiden.py <ziel.mp4>
. "$(dirname "$0")/../umgebung.sh"; cd "$P" || exit 1; V=$T/film; n=$1; export RES=1920x1080
case $2 in klein) n=v_$1; RES=640x360;; ohne) n=p_$1; RES=640x360;; esac
film="--write-movie $V/$n.avi"; [ "$2" = ohne ] && film="--rendering-method dummy --disable-render-loop"
A=$V/patch_$n; rm -rf "$A"; mkdir -p "$V/roh" "$A/_schau" "$A/scripts/world"; cp tools/film/{film,ph}.gd "$A/_schau/"
# Nur für die Aufnahme: das Fenster so groß wie der Film, voller Ton, und der Mindestabstand gleicher Töne zählt nach Bildern statt nach der Uhr
{ sed "s|^\[display\]\$|&\n\nwindow/size/window_width_override=${RES%x*}\nwindow/size/window_height_override=${RES#*x}|" project.godot
	printf '\n[editor]\n\nmovie_writer/video_quality=0.92\nmovie_writer/speaker_mode=0\nmovie_writer/mix_rate=48000\n'; } > "$A/project.godot"
sed '/_is_due(id, source/s|Time.get_ticks_msec()|Engine.get_process_frames() * 1000 / 30|' scripts/world/sounds.gd > "$A/scripts/world/sounds.gd"
cmp -s scripts/world/sounds.gd "$A/scripts/world/sounds.gd" && { echo "sounds.gd hat sich geändert, bitte die Ersetzung hier anpassen"; exit 1; }
ZAHL=${ZAHL:-21} PATCH=$A EXTRA="$film --fixed-fps 30" tools/schauen.sh "$n" "tools/film/dreh/$1.gd" 1800 || exit $?
[ "$2" = ohne ] && exit
L=$T/schau/$n/lauf.log; gut=1
for m in $(grep -a '^\* ANFANG' "$L" | awk '{print $3}'); do
	a=$(grep -a "ANFANG $m " "$L" | awk '{print $4}'); b=$(grep -a "SCHNITT $m " "$L" | awk '{print $4}')
	z() { python3 -c "print('%.6f' % ($1 / 30))"; }; [ "$2" = klein ] && ziel=$V/roh/v_$m.avi || ziel=$V/roh/$m.avi
	ffmpeg -v error -y -ss "$(z "$a")" -i "$V/$n.avi" -frames:v $((b - a)) -t "$(z $((b - a)))" -c copy "$ziel"
	da=$(ffprobe -v error -count_packets -select_streams v -show_entries stream=nb_read_packets -of csv=p=0 "$ziel"); da=${da%,}
	echo "$m: $da von $((b - a)) Bildern, $ziel"; [ "$da" -ge $((b - a - 1)) ] || gut=0
	[ "$2" = klein ] && ffmpeg -v error -y -i "$ziel" -vf "select='not(mod(n,20))',tile=3x6" -frames:v 1 -q:v 3 -fps_mode passthrough "$V/tafel_$m.jpg" && echo "Tafel: $V/tafel_$m.jpg"
done
[ $gut = 1 ] && rm -f "$V/$n.avi" || { echo "Es fehlen Bilder, die lange Aufnahme bleibt liegen: $V/$n.avi"; exit 1; }
