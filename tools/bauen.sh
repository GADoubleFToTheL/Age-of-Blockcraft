#!/bin/bash
# bauen.sh [commit]: Windows- und Linux-Fassung aus dem gespeicherten Stand (HEAD) bauen und die Windows-ZIP mit Anleitung und Lizenzen packen.
# Ergebnis: $T/bau/AgeOfBlockcraft_Windows.zip und $T/bau/linux/ (für bedienen.sh). Etwa eine Minute, letzte Zeile FERTIG oder FEHLER.
. "$(dirname "$0")/umgebung.sh"; "$P/tools/einrichten.sh" bau > /dev/null || { echo FEHLER: Vorlagen fehlen; exit 1; }
B=$T/bau; rm -rf "$B"; mkdir -p "$B/quelle" "$B/linux" "$B/AgeOfBlockcraft"; rot=0
git -C "$P" diff --quiet HEAD -- $SPIELDATEIEN || echo "Hinweis: ungespeicherte Änderungen sind nicht dabei"
git -C "$P" archive "${1:-HEAD}" | tar xf - -C "$B/quelle"; cd "$B/quelle" || exit 1
sed "s#@VORLAGEN@#$T/vorlagen#" "$P/tools/bau/export_vorlage.cfg" > export_presets.cfg
schritt() { # <name> <godot-schalter ...>
	local name=$1; shift; "$GODOT_PATH" --headless --path . "$@" > "$B/$name.log" 2>&1; local e=$? n; n=$(fehler_in "$B/$name.log")
	echo "$name: Rückgabe $e, $n Fehler"; [ $e = 0 ] && [ "$n" = 0 ] || { rot=1; grep -aE '^ERROR|SCRIPT ERROR|Segmentation' "$B/$name.log" | head; }; }
schritt einlesen --import
schritt linux --export-release Linux "$B/linux/AgeOfBlockcraft.x86_64"
schritt windows --export-release Windows "$B/AgeOfBlockcraft/AgeOfBlockcraft.exe"
win() { sed 's/\r*$/\r/' "$P/tools/bau/$1" > "$B/AgeOfBlockcraft/$2"; }  # Zeilenenden für Windows
win anleitung.txt LIESMICH.txt; win lizenzen.txt LIZENZEN.txt
cd "$B" && zip -qr AgeOfBlockcraft_Windows.zip AgeOfBlockcraft && unzip -tq AgeOfBlockcraft_Windows.zip || rot=1
ls -la "$B"/*.zip "$B"/linux | awk '{print $5, $9}'; [ $rot = 0 ] && echo FERTIG || { echo FEHLER; exit 1; }
