#!/bin/bash
# schauen.sh <name> <treiber.gd> [sekunden]: spielt das Spiel in einer Wegwerf-Kopie nach Drehbuch und macht Bildschirmfotos.
# Das Drehbuch ist eine Datei mit „class Driver extends "res://_schau/helfer.gd":“ und „func run()“, Beispiel: tools/schau/beispiel.gd.
# Bilder und Ausgabe: $T/schau/<name>/. Umgebung: RES=1920x1080 (Größe), PATCH=<ordner> (andere Dateien nur für diesen Lauf), EXTRA=<Godot-Schalter>.
. "$(dirname "$0")/umgebung.sh"; W=$T/schau/$1; rm -rf "$W" "$W"_nutzer; mkdir -p "$W" "$W"_nutzer; cd "$P" || exit 1
git ls-files -co --exclude-standard -z | grep -zEv '^(reports|tools/vorrat)/' | tar cf - --null -T - | tar xf - -C "$W"; cp -r .godot "$W/" 2>/dev/null
[ -f "$W/project.godot" ] || { echo "Nichts kopiert: $P ist kein Git-Ordner (dort einmal „git init“)"; exit 1; }  # sonst liefe ein leeres Spiel bis zum Zeitlimit
mkdir "$W/_schau"; cp tools/schau/helfer.gd tools/schau/schau.tscn "$W/_schau/"
[ -n "$PATCH" ] && cp -r "$PATCH"/. "$W/"
# neue Bilder, Modelle oder Töne im PATCH muss Godot erst einlesen, sonst zeigt es die alten
[ -n "$PATCH" ] && [ -n "$(find "$PATCH" \( -name '*.png' -o -name '*.glb' -o -name '*.ogg' -o -name '*.wav' \) -print -quit)" ] && timeout 90 "$GODOT_PATH" --headless --path "$W" --import > "$W/einlesen.log" 2>&1
cd - > /dev/null; : > "$W/lauf.log"; { echo "extends Node"; cat "$2"; cat "$P/tools/schau/start.gd"; } > "$W/_schau/schau.gd"; cd "$W" || exit 1
# Ein Lauf mit Bild braucht zwei Gigabyte: höchstens drei zugleich auf dem ganzen Rechner, der nächste wartet hier (sonst bricht das System einen ab)
if [[ $EXTRA != *headless* && $EXTRA != *dummy* ]]; then
	until for i in 1 2 3; do exec 9> "/tmp/aob_bild_$i"; flock -n 9 && break; done; do sleep 1; done
fi
XDG_DATA_HOME=${W}_nutzer setsid timeout -k 3 "${3:-100}" xvfb-run -a -s "-screen 0 ${RES:-1280x720}x24" "$GODOT_PATH" --path . $EXTRA --windowed --resolution "${RES:-1280x720}" res://_schau/schau.tscn > lauf.log 2>&1 9>&- &
L=$!
while kill -0 $L 2>/dev/null; do  # beim ersten Skriptfehler abbrechen statt bis zum Zeitlimit zu warten
	if grep -qaE 'SCRIPT ERROR|Parse Error' lauf.log; then sleep 1; kill -TERM -- -$L 2>/dev/null; break; fi; sleep 0.5
done
wait $L; e=$?; grep -aE 'SCRIPT ERROR|Parse Error|KEIN KNOPF|Error compiling' -A4 lauf.log | head -30; grep -aE '^[*=>~] ' lauf.log | head -200
[[ $EXTRA == *headless* || $EXTRA == *dummy* ]] || grep -qa 'Forward+' lauf.log || echo "ACHTUNG: nicht mit Forward+ gezeichnet, Farben und Licht nicht beurteilen (siehe umgebung.sh)"
rm -rf "$W"/{.godot,addons,assets,data,scenes,scripts,tests,tools}  # die Kopie wieder weg (40 MB), Bilder, Ausgabe und Drehbuch bleiben
[ $e = 124 ] && echo "Zeitlimit erreicht"; echo "Ende $e, Bilder: $(ls "$W"/*.png 2>/dev/null | tr '\n' ' ')"; exit $e
