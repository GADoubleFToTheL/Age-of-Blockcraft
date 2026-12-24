# Gemeinsame Pfade und Helfer, wird von den anderen Skripten eingelesen.
# Arbeitsdateien liegen außerhalb des Projekts (AOB_ARBEIT), damit nichts davon im Repository landet.
P=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
T=${AOB_ARBEIT:-${TMPDIR:-/tmp}/aob}; mkdir -p "$T"
export GODOT_PATH=${GODOT_PATH:-/opt/godot/godot}
SPIELDATEIEN="data scripts scenes assets tests project.godot"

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
