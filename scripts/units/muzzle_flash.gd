class_name MuzzleFlash
extends Node3D
## Mündungsfeuer: kurzer Feuerstoß an der Mündung einer Schusswaffe, der für einen Augenblick auch die Umgebung erhellt.
## Wie groß er ist (Blöcke), steht als "flash" bei "ranged" in items.json und units.json; ohne Angabe oder bei 0 gibt es keinen.

const SECONDS: float = 0.05
const COLOR := Color(1.0, 0.72, 0.35)
const LIGHT: float = 0.4  ## so hell macht er die Umgebung: selbst im schwarzen Stollen noch kein Blitz (Helligkeitssprung unter 0,1)
const AFTERGLOW: float = 0.3  ## Sekunden, bis das Licht wieder aus ist: länger als jede Pause im Dauerfeuer
const FRONT: Texture2D = preload("res://assets/effects/flash_front.png")  ## Stern, von vorn und hinten gesehen
const SIDE: Texture2D = preload("res://assets/effects/flash_side.png")  ## Feuerzunge, von der Seite gesehen

static var _materials: Dictionary = {}  ## einmal angelegt und behalten: sonst baut Godot den Shader bei jedem Schuss neu

var _left: float = SECONDS
var _drawn: bool = false


## Das Licht auf Wänden und Boden, eins je Waffe. Bei Dauerfeuer brennt es durch, denn von mehr als drei Blitzen in der Sekunde werden manche
## Menschen krank (siehe Figure.FLASH_PAUSE).
class Shine extends OmniLight3D:
	var steady: float = 0.0  ## so lange brennt es noch gleich hell

	func _process(delta: float) -> void:
		steady -= delta
		if steady <= 0.0:
			light_energy -= LIGHT / AFTERGLOW * delta
		if light_energy <= 0.0:
			queue_free()


## at: Mündung in den Maßen der Waffe (siehe Models.muzzle_of). in_front: Waffe der Ich-Sicht (siehe Models.show_in_front).
static func fire(weapon: Node3D, at: Vector3, size: float, in_front: bool = false) -> void:
	if weapon == null or size <= 0.0 or not weapon.is_visible_in_tree():
		return
	var flash := MuzzleFlash.new()
	size *= randf_range(0.8, 1.2)  # Dauerfeuer flackert
	var turn: float = randf() * TAU
	flash._add_quad(_material(FRONT, in_front), Vector2.ONE * size, Transform3D(Basis(Vector3.BACK, turn), Vector3.ZERO))
	for side: float in [0.0, PI / 2.0]:  # zwei gekreuzte Zungen nach vorn (-Z): von jeder Seite ist eine zu sehen
		var along := Basis(Vector3.BACK, turn + side) * Basis(Vector3.RIGHT, -PI / 2.0)  # im Bild zeigt die Zunge nach oben
		flash._add_quad(_material(SIDE, in_front), Vector2.ONE * size * 1.4, Transform3D(along, Vector3.FORWARD * size * 0.6))
	_place(flash, weapon, at)
	var shine := weapon.get_node_or_null(^"Shine") as Shine
	if shine == null:
		shine = Shine.new()
		shine.name = &"Shine"
		shine.light_color = COLOR
		shine.omni_range = size * 8.0
		_place(shine, weapon, at)
	else:
		shine.steady = AFTERGLOW
	shine.light_energy = LIGHT


static func _place(node: Node3D, weapon: Node3D, at: Vector3) -> void:
	weapon.add_child(node)
	node.position = at
	node.scale = Vector3.ONE / weapon.global_basis.get_scale()  # die Größe gilt in Blöcken, egal wie groß die Waffe ist


static func _material(texture: Texture2D, in_front: bool) -> StandardMaterial3D:
	var key: Array = [texture, in_front]
	if _materials.has(key):
		return _materials[key]
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_texture = texture
	material.albedo_color = COLOR
	if in_front:
		material.use_z_clip_scale = true
		material.z_clip_scale = Models.Z_CLIP
	_materials[key] = material
	return material


func _add_quad(material: StandardMaterial3D, size: Vector2, place: Transform3D) -> void:
	var mesh := QuadMesh.new()
	mesh.size = size
	mesh.material = material
	var quad := MeshInstance3D.new()
	quad.mesh = mesh
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.transform = place
	add_child(quad)


## Mindestens ein Bild lang zu sehen, auch wenn das Spiel gerade ruckelt.
func _process(delta: float) -> void:
	if _drawn:
		_left -= delta
		if _left <= 0.0:
			queue_free()
	_drawn = true
