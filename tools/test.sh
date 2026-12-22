#!/bin/bash
# test.sh <reihe> ...: einzelne Testreihen gleichzeitig, z. B. „test.sh data research“ für tests/test_data.gd und tests/test_research.gd
. "$(dirname "$0")/umgebung.sh"; cd "$P" || exit 1; R=$(mktemp -d "$T/test_XXXX")
for t in "$@"; do (
	XDG_DATA_HOME=$R/nutzer_$t timeout 120 bash addons/gdUnit4/runtest.sh --godot_binary "$GODOT_PATH" --headless --ignoreHeadlessMode -c -rd "$R/bericht_$t" -a "res://tests/test_$t.gd" > "$R/$t.log" 2>&1
	echo $? > "$R/$t.ende"; sed -i 's/\x1b\[[0-9;]*m//g' "$R/$t.log") & done; wait
rot=0; for t in "$@"; do
	e=$(cat "$R/$t.ende"); echo "$t: $(grep -a 'Overall Summary' "$R/$t.log" || echo 'keine Zusammenfassung') (Rückgabe $e)"
	[ "$e" = 0 ] && grep -qaE 'Overall Summary: [1-9]' "$R/$t.log" || { rot=1; grep -aE 'FAILED|SCRIPT ERROR|Parse|Expecting|but was' -A2 "$R/$t.log" | head -40; }
done
rm -rf reports "$R"; exit $rot
