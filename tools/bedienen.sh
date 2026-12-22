#!/bin/bash
# bedienen.sh <name> <schritte.txt>: bedient die gebaute Linux-Fassung (bauen.sh) mit Maus und Tasten wie ein Spieler, Bilder in $T/bedient/<name>/.
# Schritte, je Zeile einer: start | klick X Y | taste NAME | halten SEKUNDEN | warte SEKUNDEN | bild NAME | zu (Fenster schließen) | ende (warten, bis das Spiel aus ist)
# Die Klick-Stellen gelten für 1152x648; nach Änderungen an den Menüs erst ein „bild“ ansehen, dann die Stellen anpassen.
. "$(dirname "$0")/umgebung.sh"; O=$T/bedient/$1; S=$(realpath "$2")
if [ -z "$AOB_XVFB" ]; then rm -rf "$O"; mkdir -p "$O/nutzer"; AOB_XVFB=1 exec xvfb-run -a -s "-screen 0 1152x648x24" "$0" "$1" "$S"; fi
export XDG_DATA_HOME=$O/nutzer; [ -n "$STAND" ] && { d="$O/nutzer/godot/app_userdata/Age of Blockcraft/saves"; mkdir -p "$d"; cp "$STAND" "$d/slot_1.sav"; }  # STAND=<datei>: vorhandener Spielstand
cd "$T/bau/linux" || exit 1; x() { python3 "$P/tools/xctl.py" "$@"; }; n=0; rot=0
while read -r wort a b; do case $wort in
	start) n=$((n+1)); ./AgeOfBlockcraft.x86_64 --resolution 1152x648 > "$O/lauf$n.log" 2>&1 & G=$!; sleep 14; x click 60 60; sleep 1;;
	klick) x click "$a" "$b"; sleep 1;; taste) x key "$a"; sleep 1;; halten) x hold "$a";; warte) sleep "$a";; zu) x close;;
	bild) import -window root "$O/$a.png";;
	ende) for _ in $(seq 40); do kill -0 $G 2>/dev/null || break; sleep 0.5; done
		if kill -0 $G 2>/dev/null; then echo "Lauf $n: läuft noch, wird beendet"; kill $G; rot=1; else wait $G; e=$?; echo "Lauf $n: beendet mit $e"; [ $e = 0 ] || rot=1; fi
		f=$(grep -acE 'SCRIPT ERROR|Failed loading|Cannot open' "$O/lauf$n.log"); echo "Lauf $n: $f Skriptfehler"; [ "$f" = 0 ] || rot=1;;
	''|'#'*) ;; *) echo "unbekannter Schritt: $wort"; rot=1;;
esac; done < "$S"
kill $G 2>/dev/null; echo "Bilder: $O"; [ $rot = 0 ] && echo GRÜN || { echo ROT; exit 1; }
