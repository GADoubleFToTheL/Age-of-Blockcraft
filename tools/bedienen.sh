#!/bin/bash
# bedienen.sh <name> <schritte.txt>: bedient die gebaute Linux-Fassung (bauen.sh) mit Maus und Tasten wie ein Spieler, Bilder in $T/bedient/<name>/.
# Schritte, je Zeile einer: start [SCHALTER WERT] | klick X Y | taste NAME | halten SEKUNDEN | warte SEKUNDEN | bild NAME | zu (Fenster schließen) | ende (warten, bis das Spiel aus ist)
#   | hart (abschießen wie bei einem Absturz) | steht TEXT (wartet, bis die Ausgabe ihn nach dem letzten „steht“ nennt) | fehlt TEXT | bericht TEXT (im Bericht des Laufs davor)
# Die Klick-Stellen gelten für 1280x720; nach Änderungen an den Menüs erst ein „bild“ ansehen, dann die Stellen anpassen.
. "$(dirname "$0")/umgebung.sh"; O=$T/bedient/$1; S=$(realpath "$2")
if [ -z "$AOB_XVFB" ]; then rm -rf "$O"; mkdir -p "$O/nutzer"; AOB_XVFB=1 exec xvfb-run -a -s "-screen 0 1280x720x24" "$0" "$1" "$S"; fi
export LANG=${LANG:-de_DE.UTF-8}  # Sprache des PCs, die zählt in der Verkaufsfassung; Englisch: LANG=en_US.UTF-8 davor oder „start --language en“
export XDG_DATA_HOME=$O/nutzer; lege() { mkdir -p "$O/nutzer/$2/saves"; cp "$1" "$O/nutzer/$2/saves/slot_1.sav"; }
[ -n "$STAND" ] && lege "$STAND" "$SPEICHER"  # STAND=<datei>: vorhandener Spielstand, ALTER_STAND=<datei>: einer von früher, als das Spiel noch anders hieß
[ -n "$ALTER_STAND" ] && lege "$ALTER_STAND" "${FRUEHER:?In project.godot steht kein former_name}"
cd "$T/bau/linux" || exit 1; PROG=(./*.x86_64)
[ -n "$WINDOWS" ] && PROG=("$P/tools/wine.sh" "$(ls "$T"/bau/*/"$DATEI.exe")")  # WINDOWS=1: die Windows-Datei aus demselben Bau
x() { python3 "$P/tools/xctl.py" "$@"; }; n=0; rot=0
while read -r wort a b; do case $wort in
	start) n=$((n+1)); m=0; "${PROG[@]}" --windowed --resolution 1280x720 $a $b > "$O/lauf$n.log" 2>&1 & G=$!; sleep 14; x click 60 60; sleep 1;;
	klick) x click "$a" "$b"; sleep 1;; taste) x key "$a"; sleep 1;; halten) x hold "$a";; warte) sleep "$a";; zu) x close;;
	bild) import -window root "$O/$a.png";; hart) kill -9 $G; wait $G 2>/dev/null; echo "Lauf $n: abgeschossen";;
	ende) for _ in $(seq 40); do kill -0 $G 2>/dev/null || break; sleep 0.5; done
		if kill -0 $G 2>/dev/null; then echo "Lauf $n: läuft noch, wird beendet"; kill $G; rot=1; else wait $G; e=$?; echo "Lauf $n: beendet mit $e"; [ $e = 0 ] || rot=1; fi
		f=$(grep -acE 'SCRIPT ERROR|Failed loading|Cannot open|Error compiling' "$O/lauf$n.log"); echo "Lauf $n: $f Fehler in Skripten und Shadern"; [ "$f" = 0 ] || rot=1;;
	steht) for _ in $(seq 300); do z=$(tail -n +$((m+1)) "$O/lauf$n.log" | grep -naF -m1 -- "$a${b:+ $b}" | cut -d: -f1); [ -n "$z" ] && { m=$((m+z)); continue 2; }; sleep 1; done
		echo "Lauf $n: fehlt: $a $b"; rot=1;;
	fehlt) grep -qaF -- "$a${b:+ $b}" "$O/lauf$n.log" && { echo "Lauf $n: unerwartet: $a $b"; rot=1; };;
	bericht) grep -qaF -- "$a${b:+ $b}" "$(ls "$O/nutzer/$SPEICHER"/berichte/bericht2*.log | tail -1)" || { echo "Lauf $n: im Bericht davor fehlt: $a $b"; rot=1; };;
	''|'#'*) ;; *) echo "unbekannter Schritt: $wort"; rot=1;;
esac; done < "$S"
kill $G 2>/dev/null; echo "Bilder: $O"; [ $rot = 0 ] && echo GRÜN || { echo ROT; exit 1; }
