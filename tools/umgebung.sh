# Gemeinsame Pfade und Helfer, wird von den anderen Skripten eingelesen.
# Arbeitsdateien liegen außerhalb des Projekts (AOB_ARBEIT), damit nichts davon im Repository landet.
P=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
T=${AOB_ARBEIT:-${TMPDIR:-/tmp}/aob}; mkdir -p "$T"
export GODOT_PATH=${GODOT_PATH:-/opt/godot/godot}
SPIELDATEIEN="data scripts scenes assets tests project.godot"

# Der Name des Spiels steht nur in project.godot. DATEI: derselbe ohne Leer- und Sonderzeichen, so heißen Programm und ZIP.
# SPEICHER: Ordner mit Spielständen und Berichten, hier in XDG_DATA_HOME, unter Windows in %APPDATA%. FRUEHER: der nach dem früheren Namen
# (former_name), sonst leer. Steht in project.godot kein fester Ordner, benennt ihn Godot nach dem Spiel (Program.folder_of).
# EINSETZEN: für sed, setzt Name, Datei und Speicherordner in Anleitung, Vorlage und Batch-Datei ein.
name_aus() { # <projektordner>
	wert() { sed -n 's/^config\/'"$1"'="\(.*\)"$/\1/p' "$2/project.godot"; }
	ordner() { sed -E 's#[:*?"<>|/\\]#-#g; s#\.+$##; s#^.#godot/app_userdata/&#'; }
	NAME=$(wert name "$1"); DATEI=$(LC_ALL=C sed -E 's/(^| )(.)/\U\2/g; s/[^A-Za-z0-9]//g' <<< "$NAME")
	FRUEHER=$(wert former_name "$1" | ordner); SPEICHER=$(ordner <<< "$NAME")
	grep -q '^config/use_custom_user_dir=true$' "$1/project.godot" && SPEICHER=$(wert custom_user_dir_name "$1")
	local n=${NAME//&/\\&} s; s=$(sed 's#^godot/#Godot/#; s#/#\\#g; s/[\\&#]/\\&/g' <<< "$SPEICHER")  # Windows schreibt „Godot“ groß und \ statt /
	EINSETZEN="s#@NAME@#$n#g; s#@NAME_GROSS@#\U$n\E#g; s#@DATEI@#$DATEI#g; s#@SPEICHER@#$s#g"; }
name_aus "$P"

# Zahl der Fehlerzeilen in einer Godot-Ausgabe. „still in use at exit“ zählt nicht: Das ist die Musik, die beim Beenden gerade lief.
fehler_in() { grep -aE '^ERROR|SCRIPT ERROR|Parse Error|Segmentation fault' "$1" | grep -acv 'resources still in use at exit'; }

# Kennzahl über den Inhalt aller Spieldateien (für sperre.sh und pruefen.sh)
stand() { (cd "$P" && git ls-files -co --exclude-standard -z -- $SPIELDATEIEN | sort -zu | xargs -0 sha1sum 2>/dev/null | sha1sum | cut -c1-40); }

# Ohne Grafikkarte: Vulkan in Software, damit die Bilder dem „Forward+“ auf dem PC des Spielers entsprechen.
# Fehlt der Treiber, weicht Godot auf OpenGL aus und zeigt andere Farben (dann: apt-get install mesa-vulkan-drivers).
if [ -e /opt/lavapipe/lvp_icd.json ]; then export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-/opt/lavapipe/lvp_icd.json}; fi
# Der Zwischenspeicher der Software-Grafik enthält Programmcode für genau diesen Prozessor. Nach einem Umzug auf einen anderen
# stürzt das Spiel sonst mit „Illegal instruction“ (Ende 132) ab, darum je Prozessor ein eigener Ordner.
export MESA_SHADER_CACHE_DIR=${MESA_SHADER_CACHE_DIR:-$HOME/.cache/mesa_$(grep -m1 ^flags /proc/cpuinfo | sha1sum | cut -c1-8)}; mkdir -p "$MESA_SHADER_CACHE_DIR"
