#!/bin/bash
# Lädt, was fehlt: Godot 4.7.2 mit Voxel Tools 1.7 (die Cloud-Umgebung „age-of-blockcraft“ hat es schon).
# „einrichten.sh bau“ lädt zusätzlich, was bauen.sh braucht: die Vorlagen für die Verkaufsfassung und das Editor-Programm für die Testfassung (151 MB).
. "$(dirname "$0")/umgebung.sh"; set -e
Q=https://github.com/Zylann/godot_voxel/releases/download/v1.7
hol() { # <zielordner> <datei im release> <sha256>
	mkdir -p "$1"; [ -e "$1/$2" ] && return
	curl -sSfL --retry 3 -o "$1/$2.zip" "$Q/$2.zip"; echo "$3  $1/$2.zip" | sha256sum -c --quiet; unzip -oq "$1/$2.zip" -d "$1"; rm "$1/$2.zip"
}
if [ ! -x "$GODOT_PATH" ]; then
	D=$(dirname "$GODOT_PATH"); hol "$D" godot.linuxbsd.editor.x86_64 35c92e9f2209d1edbf6ebd57dfa52af060ec5d9ee2aade105a084e5911415dea
	ln -sf godot.linuxbsd.editor.x86_64 "$GODOT_PATH"
fi
if [ "$1" = bau ]; then
	hol "$T/vorlagen" godot.windows.template_release.x86_64.exe 86fe371ed80948ccb4b4ac78a0e62e2917bc257890bdaa62b4f6e7aa402f0775
	hol "$T/vorlagen" godot.linuxbsd.template_release.x86_64 d26c2ddfca6bb8323c1380bc0cc8322405db1f7ef359df23dd97664fad4366ec
	hol "$T/vorlagen" godot.windows.editor.x86_64.exe e2292adb0b671508ab220fce5bcd052b1c20674a3385d89c6b38601e6e1f956b
	ln -sf "$(realpath "$GODOT_PATH")" "$T/vorlagen/godot.linuxbsd.editor.x86_64"
fi
"$GODOT_PATH" --version
