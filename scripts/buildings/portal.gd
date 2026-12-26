class_name Portal
extends Node3D
## Das Große Portal ("portal" in buildings.json) hängt an seinem Gebäude. Einschalten kann man es einmal, danach muss das Gebäude "seconds"
## lang stehen bleiben (held). Die Uhr läuft nur, solange die Welt läuft, im Esc-Menü also nicht. Hier steht auch, was man davon sieht: der
## Wirbel im Ring, die Lichtsäule darüber und das Licht am Boden.
## Was darauf folgt (Meldungen, Töne, Sieg, Niederlage), steht in world.gd, die Zeile mit der Uhr in hud.gd.

signal started
signal held

const GROUP: StringName = &"portals"
const OFF: float = -1.0
const RING_DEPTH: float = 0.8  ## so dick ist der Ring samt Licht, für alles, was darauf zielt
const OPENING: float = 1.0  ## so viele Sekunden geht der Wirbel im Ring auf, wie der Hornstoß in portal_start …
const RISING: float = 0.6  ## … dann schießt die Säule hinauf
const LAST: float = 30.0  ## in den letzten Sekunden pulsiert sie
const SWELL: float = 7.0
const FLARING: float = 3.5  ## am Ende leuchtet sie so lange nach
const BREAKING: float = 0.9  ## fällt das Portal, reißt sie von unten her ab
const GLOW_SHADER: Shader = preload("res://assets/buildings/portal.gdshader")
const BEAM_SHADER: Shader = preload("res://assets/effects/beam.gdshader")

var building: Building
var left: float = OFF  ## Sekunden, die es noch stehen muss; OFF = aus, 0 = geschafft, es leuchtet weiter
var _open: float = 0.0  ## 0 = kein Licht im Ring, 1 = er ist voll
var _risen: float = 0.0  ## 0 = keine Säule, 1 = sie steht
var _flare: float = 0.0  ## 1 = gerade geschafft, dann wieder ruhig
var _ring: MeshInstance3D
var _glow := ShaderMaterial.new()
var _beam := MeshInstance3D.new()
var _lamp: OmniLight3D


func _init(its_building: Building) -> void:
	building = its_building
	add_to_group(GROUP)
	var light: Dictionary = building.data["portal"]["light"]
	_lamp = Lights.create(light)
	_lamp.position = building._spot(light["at"])
	add_child(_lamp)
	var tube := CylinderMesh.new()
	tube.top_radius = 1.0
	tube.bottom_radius = 1.0
	tube.height = 1.0
	tube.radial_segments = 24
	tube.rings = 1
	tube.cap_top = false
	tube.cap_bottom = false
	_beam.mesh = tube
	_beam.material_override = ShaderMaterial.new()
	_beam.material_override.shader = BEAM_SHADER
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.custom_aabb = AABB(Vector3(-20, -3, -20), Vector3(40, 243, 40))  # wie im Shader, dort wird das Rohr erst groß
	_beam.position = _lamp.position * Vector3.UP  # aus der Mitte des Rings
	add_child(_beam)
	_ring = building.find_child("light", true, false)
	var own := _ring.mesh.surface_get_material(0) as BaseMaterial3D
	_glow.shader = GLOW_SHADER
	_glow.set_shader_parameter("painting", own.albedo_texture)
	_glow.set_meta("own", own)  # daran erkennt Models.show_site, woraus es entstand
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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


## So weit sind die letzten Sekunden schon: 0 = davor, 1 = gleich geschafft. Die Zahl oben links wächst danach.
static func close(seconds: float) -> float:
	return clampf(1.0 - seconds / LAST, 0.0, 1.0)


## 0 … 1: Am Ende schlägt das Licht einmal je Sekunde, immer kräftiger, nie schneller (über drei Blitze je Sekunde sind gefährlich).
static func pulse(seconds: float) -> float:
	return 0.0 if seconds <= 0.0 else close(seconds) * pow(0.5 + 0.5 * cos(TAU * seconds), 2.0)


## Um so viele Dezibel lauter summt es als am Anfang: Bis zum Ende schwillt es an, dann ist es wieder ruhig.
func swell() -> float:
	return 0.0 if left <= 0.0 else SWELL * (1.0 - left / float(building.data["portal"]["seconds"]))


func start() -> void:
	if left != OFF or not building.is_finished() or building.health <= 0.0:
		return
	left = float(building.data["portal"]["seconds"])
	started.emit()


## Aus, als wäre es nie gelaufen.
func stop() -> void:
	left = OFF
	_open = 0.0
	_risen = 0.0
	refresh()


## Nach dem Laden steht alles schon da.
func load_state(saved: float) -> void:
	left = saved
	if left != OFF:
		_open = 1.0
		_risen = 1.0


## Das Haus fällt, und das Portal geht im selben Bild mit ihm. Die Säule reißt von unten her ab, darum hängt sie ab jetzt am Dorf.
func break_off() -> void:
	if left == OFF:
		return
	_beam.reparent(building.get_parent())
	var beam: ShaderMaterial = _beam.material_override
	beam.set_shader_parameter("cut", 0.0)
	var out: Tween = _beam.create_tween()
	out.tween_property(beam, "shader_parameter/cut", 1.0, BREAKING).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	out.parallel().tween_property(_glow, "shader_parameter/open", 0.0, BREAKING / 3.0)
	out.tween_callback(_beam.queue_free)


func _process(delta: float) -> void:
	if left > 0.0 and building.health > 0.0:  # fällt es in diesem Bild, zählt das
		left = maxf(0.0, left - delta)
		if left == 0.0:
			_burst(1.0, 48.0)
			held.emit()
	if left != OFF:
		_open = move_toward(_open, 1.0, delta / OPENING)
		if _open == 1.0 and _risen == 0.0:  # jetzt schießt die Säule hinauf
			_burst(0.7, 24.0)
		_risen = move_toward(_risen, float(_open == 1.0), delta / RISING)
		_flare = move_toward(_flare, 0.0, delta / FLARING)
	refresh()


## Nötig auch nach jedem Models.show_site: Das blendet am fertigen Haus alles ein.
func refresh() -> void:
	var beat: float = pulse(left)
	_ring.visible = building.is_finished()
	_ring.material_override = _glow
	_glow.set_shader_parameter("open", ease(_open, 0.4))
	_glow.set_shader_parameter("power", _open * (1.0 + 0.35 * beat + 0.8 * _flare))
	_beam.visible = _risen > 0.0
	_beam.material_override.set_shader_parameter("rise", ease(_risen, 0.5))
	_beam.material_override.set_shader_parameter("power", 1.0 + 0.45 * beat + 1.6 * ease(_flare, 2.0))
	_lamp.visible = _open > 0.0
	_lamp.light_energy = float(building.data["portal"]["light"]["energy"]) * _open * (1.0 + 0.5 * beat + 1.5 * _flare)


## Alles leuchtet auf (strength: 0 … 1), und eine Welle aus Licht läuft über den Boden.
func _burst(strength: float, far: float) -> void:
	_flare = strength
	AbilityRing.spread(building.get_parent(), building.global_position + Vector3.DOWN * building.size.y / 2.0, far, _lamp.light_color)
