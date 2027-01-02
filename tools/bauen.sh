#!/bin/bash
# bauen.sh [verkauf] [probe] [commit]: Windows- und Linux-Fassung aus dem gespeicherten Stand (HEAD) bauen und die Windows-ZIP mit Anleitung und Lizenzen packen.
# Ohne „verkauf“ entsteht eine Testfassung. Als Vorlage dient das Editor-Programm: Ein Skriptfehler beendet das Spiel nicht, der Bericht nennt Datei und Zeile.
# „probe“ macht daraus die kostenlose Probefassung (Program.demo). Ordner und ZIP heißen dann <Name des Spiels>_Demo, das Programm darin wie immer.
# Ergebnis: $T/bau/<Name des Spiels>_Windows.zip und $T/bau/linux/ (für bedienen.sh). Etwa eine Minute, letzte Zeile FERTIG oder FEHLER.
. "$(dirname "$0")/umgebung.sh"; "$P/tools/einrichten.sh" bau > /dev/null || { echo FEHLER: Vorlagen fehlen; exit 1; }
ART=editor EINBETTEN=false PROBE='' COMMIT=HEAD PROBEZEILEN='/^@PROBE@/d'  # so fangen in den Anleitungen die Zeilen an, die nur in der Probefassung stehen
for wort in "$@"; do case $wort in verkauf) ART=template_release EINBETTEN=true;; probe) PROBE=probe PROBEZEILEN='s/^@PROBE@//';; *) COMMIT=$wort;; esac; done
B=$T/bau; rm -rf "$B"; mkdir -p "$B/quelle" "$B/linux"; rot=0
git -C "$P" diff --quiet HEAD -- $SPIELDATEIEN || echo "Hinweis: ungespeicherte Änderungen sind nicht dabei"
git -C "$P" archive "$COMMIT" | tar xf - -C "$B/quelle"; cd "$B/quelle" || exit 1
name_aus .; ORDNER=$DATEI${PROBE:+_Demo} W=$B/$ORDNER; mkdir "$W"
sed "$EINSETZEN; s#@VORLAGEN@#$T/vorlagen#; s#@ART@#$ART#; s#@EINBETTEN@#$EINBETTEN#; s#@PROBE@#$PROBE#" "$P/tools/bau/export_vorlage.cfg" > export_presets.cfg
# Versionsnummer: die Zahl aus project.godot, dazu Datum und Kennung des Commits. „git show <kennung>“ zeigt dann genau diesen Stand.
V=$(git -C "$P" log -1 --date=format:%d.%m.%Y --format='vom %cd (%h)' "$COMMIT")
sed -i -E "s|^(config/version=\"[^ \"]+).*|\1 $V\"|" project.godot
grep -oP '^config/version="\K[^"]+' project.godot | sed 's/^/Version /' | grep . || echo "Hinweis: ein Stand von vor der Versionsnummer"
grep '^config/version' project.godot | grep -qv " $V\"$" && { echo "FEHLER: Versionsnummer nicht eingetragen"; exit 1; }
schritt() { # <name> <godot-schalter ...>
	local name=$1; shift; "$GODOT_PATH" --headless --path . "$@" > "$B/$name.log" 2>&1; local e=$? n; n=$(fehler_in "$B/$name.log")
	echo "$name: Rückgabe $e, $n Fehler"; [ $e = 0 ] && [ "$n" = 0 ] || { rot=1; grep -aE '^ERROR|SCRIPT ERROR|Segmentation' "$B/$name.log" | head; }; }
schritt einlesen --import
schritt linux --export-release Linux "$B/linux/$DATEI.x86_64"
schritt windows --export-release Windows "$W/$DATEI.exe"
# Im Editor-Programm ist kein Platz für die Spieldaten vorgesehen. Godot sucht sie auch am Ende der Datei: Daten, Länge, „GDPC“.
# Ohne das läge eine .pck daneben, und wer die vergisst, bekommt statt des Spiels die Projektverwaltung von Godot.
anhaengen() { local pck=${1%.*}.pck; truncate -s %8 "$1" && cat "$pck" >> "$1" &&
	python3 -c 'import os, struct, sys; sys.stdout.buffer.write(struct.pack("<Q4s", os.path.getsize(sys.argv[1]), b"GDPC"))' "$pck" >> "$1" && rm "$pck" || rot=1; }
[ $EINBETTEN = false ] && { anhaengen "$B/linux/$DATEI.x86_64"; anhaengen "$W/$DATEI.exe"; }
# Name, Version und Symbol in die Windows-Datei schreiben und zur Probe wieder herauslesen. Erst jetzt: Danach ändert sich die Datei nicht mehr.
if grep -q '^config/windows_native_icon' project.godot; then python3 "$P/tools/bau/exe_angaben.py" "$W/$DATEI.exe" . && python3 "$P/tools/bau/pruefe_exe.py" "$W/$DATEI.exe" . || rot=1
else echo "Hinweis: ein Stand von vor dem eigenen Symbol"; fi
# Zeilenenden für Windows, Texte mit der Kennung für UTF-8 (BOM): Ein älterer Editor zeigt sonst kaputte Umlaute
win() { { [[ $2 == *.txt ]] && printf '\xEF\xBB\xBF'; sed "$PROBEZEILEN; $EINSETZEN; s/\r*\$/\r/" "$P/$1"; } > "$W/$2"; }
win tools/bau/anleitung.txt LIESMICH.txt; win tools/bau/anleitung_en.txt README_EN.txt; win assets/lizenzen.txt LIZENZEN.txt; win tools/bau/leistung_testen.bat Leistung_testen.bat
cd "$B" && zip -qr "${ORDNER}_Windows.zip" "$ORDNER" && unzip -tq "${ORDNER}_Windows.zip" || rot=1
ls -la "$B"/*.zip "$B"/linux | awk '{print $5, $9}'; [ $rot = 0 ] && echo FERTIG || { echo FEHLER; exit 1; }
