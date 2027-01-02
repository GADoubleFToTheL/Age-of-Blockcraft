#!/bin/bash
# wine.sh [<programm.exe>] [schalter …]: ein Windows-Programm unter Linux starten. Einmal nötig: apt-get install --no-install-recommends wine64
# Steht vorn keine .exe, läuft die Windows-Fassung der Engine. So prüfen die Testreihen unter „Windows“:
#   GODOT_PATH=$PWD/tools/wine.sh tools/test.sh save options
# Sprache des PCs: LANG=de_AT.UTF-8 davor. Dafür, und für Umlaute in Ordnernamen, einmal nötig: localedef -i de_AT -f UTF-8 de_AT.UTF-8
# Jeder XDG_DATA_HOME ist ein eigener PC, %APPDATA% liegt genau dort. Die 700 MB Windows-Dateien in $T/wine teilen sich alle.
# Wine 9 stürzt mit unserer vollen Umgebung ab, und mit dinput8 (Gamepads), sobald Godot es lädt: darum „env -i“ und „dinput8=“.
. "$(dirname "$0")/umgebung.sh"; G=$T/wine; N=${XDG_DATA_HOME:=$T/wine_nutzer}; PC=$N/wine; ICH=drive_c/users/$(id -un)
UMGEBUNG=(PATH=/usr/bin:/bin HOME="$T" LANG="${LANG:-de_DE.UTF-8}" WINEDEBUG=-all WINEDLLOVERRIDES=dinput8= DISPLAY="$DISPLAY" XAUTHORITY="$XAUTHORITY"
	VK_ICD_FILENAMES="$VK_ICD_FILENAMES" MESA_SHADER_CACHE_DIR="$MESA_SHADER_CACHE_DIR")
[ -e "$G/.update-timestamp" ] || env -i "${UMGEBUNG[@]}" WINEPREFIX="$G" /usr/lib/wine/wine64 wineboot -i
if [ ! -d "$PC" ]; then
	mkdir -p "$PC/$ICH/AppData" "$N/godot"; cp -a "$G"/*.reg "$G/.update-timestamp" "$G/dosdevices" "$PC"; ln -s "$N" "$PC/$ICH/AppData/Roaming"
	for d in "$G"/drive_c/*; do [ "${d##*/}" = users ] || ln -s "$d" "$PC/drive_c/"; done
fi
[[ $1 == *.exe ]] || set -- "$T/vorlagen/godot.windows.editor.x86_64.exe" "$@"
exec env -i "${UMGEBUNG[@]}" WINEPREFIX="$PC" /usr/lib/wine/wine64 "$@"
