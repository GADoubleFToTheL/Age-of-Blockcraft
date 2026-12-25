class_name Portal
extends Node3D
## Das Große Portal ("portal" in buildings.json) hängt an seinem Gebäude. Einschalten kann man es einmal, danach muss das Gebäude "seconds"
## lang stehen bleiben (held). Die Uhr läuft nur, solange die Welt läuft, im Esc-Menü also nicht.
## Was darauf folgt (Meldungen, Sieg, Niederlage), steht in world.gd, die Zeile mit der Uhr in hud.gd.

signal started
signal held

const GROUP: StringName = &"portals"
const OFF: float = -1.0
const RING_DEPTH: float = 0.8  ## so dick ist der Ring samt Licht, für alles, was darauf zielt

var building: Building
var left: float = OFF  ## Sekunden, die es noch stehen muss; OFF = aus, 0 = geschafft, es leuchtet weiter


func _init(its_building: Building) -> void:
	building = its_building
	add_to_group(GROUP)


## Das Portal dieses Volkes, dessen Uhr gerade läuft; null = keins.
static func running(village: Village) -> Portal:
	for portal: Portal in (Engine.get_main_loop() as SceneTree).get_nodes_in_group(GROUP):
		if portal.left > 0.0 and portal.building.village == village:
			return portal
	return null


## 252 Sekunden -> „4:12“
static func clock(seconds: float) -> String:
	var whole: int = ceili(seconds)
	return "%d:%02d" % [floori(whole / 60.0), whole % 60]


func start() -> void:
	if left != OFF or not building.is_finished() or building.health <= 0.0:
		return
	left = float(building.data["portal"]["seconds"])
	refresh()
	started.emit()


func _process(delta: float) -> void:
	if left > 0.0 and building.health > 0.0:  # fällt es in diesem Bild, zählt das
		left = maxf(0.0, left - delta)
		if left == 0.0:
			held.emit()


## Das Leuchten am Modell. Nötig nach jedem Models.show_site: Das blendet am fertigen Haus alles ein.
func refresh() -> void:
	(building.find_child("light", true, false) as Node3D).visible = left != OFF
