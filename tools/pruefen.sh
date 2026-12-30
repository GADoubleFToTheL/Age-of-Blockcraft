#!/bin/bash
# Vollprüfung, etwa eine Minute: einlesen, alle Testreihen (drei Gruppen gleichzeitig), Startbildschirm über Godot-MCP, Spielwelt.
# Letzte Zeile GRÜN (Rückgabe 0) oder ROT (Rückgabe 1). Bei GRÜN gibt sperre.sh diesen Stand frei.
. "$(dirname "$0")/umgebung.sh"; cd "$P" || exit 1
R=$(mktemp -d "$T/pruefen_XXXX"); rot=0; davor=$(stand)
timeout 120 "$GODOT_PATH" --headless --path . --import > "$R/einlesen.log" 2>&1 || rot=1
n=$(fehler_in "$R/einlesen.log"); echo "Einlesen: $n Fehler"; [ "$n" = 0 ] || { rot=1; grep -aE '^ERROR|SCRIPT ERROR|Parse Error' -A2 "$R/einlesen.log" | head -20; }
i=0; for f in $(ls -S tests/test_*.gd); do echo "-a res://$f" >> "$R/gruppe$((i++ % 3))"; done; echo "Testreihen: $i"
for g in 0 1 2; do  # das Zeitlimit fängt nur ab, was hängt: Eine Gruppe braucht auf ruhigem Rechner eine Minute, auf vollem mehr als vier
	(XDG_DATA_HOME=$R/nutzer$g timeout 480 bash addons/gdUnit4/runtest.sh --godot_binary "$GODOT_PATH" --headless --ignoreHeadlessMode -c -rd "$R/bericht$g" $(cat "$R/gruppe$g") > "$R/test$g.log" 2>&1
	echo $? > "$R/ende$g"; sed -i 's/\x1b\[[0-9;]*m//g' "$R/test$g.log") &
done
(timeout 100 xvfb-run -a node "$P/tools/mcp_start.mjs" "$P" > "$R/start.log" 2>&1) &
(XDG_DATA_HOME=$R/nutzer3 timeout 100 "$GODOT_PATH" --headless --path . --fixed-fps 60 --quit-after 1200 res://scenes/world.tscn > "$R/welt.log" 2>&1; echo $? > "$R/ende_welt") &
wait
for g in 0 1 2; do
	e=$(cat "$R/ende$g"); echo "Gruppe $g: $(grep -a 'Overall Summary' "$R/test$g.log" || echo 'keine Zusammenfassung') (Rückgabe $e)"
	[ "$e" = 0 ] && grep -qaE 'Overall Summary: [1-9]' "$R/test$g.log" || { rot=1; grep -aE 'FAILED|SCRIPT ERROR|Expecting|but was' -A2 "$R/test$g.log" | head -40; }
done
n=$(grep -acE 'SCRIPT ERROR|Parse Error|Invalid|Nonexistent|null instance' "$R/start.log")
if [ "$n" = 0 ] && grep -q 'Godot Engine v4' "$R/start.log"; then echo "Startbildschirm: 0 Fehler"; else rot=1; echo "Startbildschirm: $n Fehler oder nicht gestartet"; tail -30 "$R/start.log"; fi
sed -zi 's/ERROR: [^\n]*\n *at: [^\n]*rendering\/dummy[^\n]*//g' "$R/welt.log"  # Meldungen des Zeichners ohne Bildschirm
n=$(fehler_in "$R/welt.log"); e=$(cat "$R/ende_welt"); echo "Spielwelt, 20 Sekunden: $n Fehler (Rückgabe $e)"
[ "$n" = 0 ] && [ "$e" = 0 ] || { rot=1; grep -aE '^ERROR|SCRIPT ERROR|Parse Error' -A3 "$R/welt.log" | head -20; }
rm -rf reports
[ "$davor" = "$(stand)" ] || { rot=1; echo "Spieldateien haben sich während der Prüfung geändert (neue .import- oder .uid-Dateien?): noch einmal prüfen"; }
if [ $rot = 0 ]; then echo "$davor" > "$T/gruen"; rm -rf "$R"; echo GRÜN; else echo "Protokolle: $R"; echo ROT; exit 1; fi
