#!/bin/bash
# bauen.sh [verkauf] [commit]: Windows- und Linux-Fassung aus dem gespeicherten Stand (HEAD) bauen und die Windows-ZIP mit Anleitung und Lizenzen packen.
# Ohne „verkauf“ entsteht eine Testfassung. Als Vorlage dient das Editor-Programm: Ein Skriptfehler beendet das Spiel nicht, der Bericht nennt Datei und Zeile.
# Ergebnis: $T/bau/AgeOfBlockcraft_Windows.zip und $T/bau/linux/ (für bedienen.sh). Etwa eine Minute, letzte Zeile FERTIG oder FEHLER.
. "$(dirname "$0")/umgebung.sh"; "$P/tools/einrichten.sh" bau > /dev/null || { echo FEHLER: Vorlagen fehlen; exit 1; }
ART=editor EINBETTEN=false; [ "$1" = verkauf ] && { ART=template_release EINBETTEN=true; shift; }
B=$T/bau; rm -rf "$B"; mkdir -p "$B/quelle" "$B/linux" "$B/AgeOfBlockcraft"; rot=0
git -C "$P" diff --quiet HEAD -- $SPIELDATEIEN || echo "Hinweis: ungespeicherte Änderungen sind nicht dabei"
git -C "$P" archive "${1:-HEAD}" | tar xf - -C "$B/quelle"; cd "$B/quelle" || exit 1
sed "s#@VORLAGEN@#$T/vorlagen#; s#@ART@#$ART#; s#@EINBETTEN@#$EINBETTEN#" "$P/tools/bau/export_vorlage.cfg" > export_presets.cfg
# Versionsnummer: die Zahl aus project.godot, dazu Datum und Kennung des Commits. „git show <kennung>“ zeigt dann genau diesen Stand.
V=$(git -C "$P" log -1 --date=format:%d.%m.%Y --format='vom %cd (%h)' "${1:-HEAD}")
sed -i -E "s|^(config/version=\"[^ \"]+).*|\1 $V\"|" project.godot
grep -oP '^config/version="\K[^"]+' project.godot | sed 's/^/Version /' | grep . || echo "Hinweis: ein Stand von vor der Versionsnummer"
grep '^config/version' project.godot | grep -qv " $V\"$" && { echo "FEHLER: Versionsnummer nicht eingetragen"; exit 1; }
schritt() { # <name> <godot-schalter ...>
	local name=$1; shift; "$GODOT_PATH" --headless --path . "$@" > "$B/$name.log" 2>&1; local e=$? n; n=$(fehler_in "$B/$name.log")
	echo "$name: Rückgabe $e, $n Fehler"; [ $e = 0 ] && [ "$n" = 0 ] || { rot=1; grep -aE '^ERROR|SCRIPT ERROR|Segmentation' "$B/$name.log" | head; }; }
schritt einlesen --import
schritt linux --export-release Linux "$B/linux/AgeOfBlockcraft.x86_64"
schritt windows --export-release Windows "$B/AgeOfBlockcraft/AgeOfBlockcraft.exe"
# Im Editor-Programm ist kein Platz für die Spieldaten vorgesehen. Godot sucht sie auch am Ende der Datei: Daten, Länge, „GDPC“.
# Ohne das läge eine .pck daneben, und wer die vergisst, bekommt statt des Spiels die Projektverwaltung von Godot.
anhaengen() { local pck=${1%.*}.pck; truncate -s %8 "$1" && cat "$pck" >> "$1" &&
	python3 -c 'import os, struct, sys; sys.stdout.buffer.write(struct.pack("<Q4s", os.path.getsize(sys.argv[1]), b"GDPC"))' "$pck" >> "$1" && rm "$pck" || rot=1; }
[ $EINBETTEN = false ] && { anhaengen "$B/linux/AgeOfBlockcraft.x86_64"; anhaengen "$B/AgeOfBlockcraft/AgeOfBlockcraft.exe"; }
win() { sed 's/\r*$/\r/' "$P/$1" > "$B/AgeOfBlockcraft/$2"; }  # Zeilenenden für Windows
win tools/bau/anleitung.txt LIESMICH.txt; win tools/bau/anleitung_en.txt README_EN.txt; win assets/lizenzen.txt LIZENZEN.txt; win tools/bau/leistung_testen.bat Leistung_testen.bat
cd "$B" && zip -qr AgeOfBlockcraft_Windows.zip AgeOfBlockcraft && unzip -tq AgeOfBlockcraft_Windows.zip || rot=1
ls -la "$B"/*.zip "$B"/linux | awk '{print $5, $9}'; [ $rot = 0 ] && echo FERTIG || { echo FEHLER; exit 1; }
