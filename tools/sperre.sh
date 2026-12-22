#!/bin/bash
# Sperre für Claude Code (.claude/settings.json). „start“ merkt sich den Stand der Spieldateien. „ende“ hält das Beenden einmal auf,
# wenn sich Spieldateien geändert haben, ohne dass pruefen.sh danach GRÜN war.
. "$(dirname "$0")/umgebung.sh"
if [ "$1" = start ]; then stand > "$T/gruen"; exit 0; fi
[ -s "$T/gruen" ] || exit 0
grep -q '"stop_hook_active": *true' && exit 0  # wurde gerade schon aufgehalten
[ "$(stand)" = "$(cat "$T/gruen")" ] && exit 0
echo "Spieldateien sind geändert, aber tools/pruefen.sh war danach nicht GRÜN. Prüfung laufen lassen und Fehler beheben, oder dem Nutzer ausdrücklich sagen, was ungeprüft oder rot ist." >&2; exit 2
