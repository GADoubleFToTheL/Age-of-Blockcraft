class_name MuzzleFlash
extends Node3D
## Mündungsfeuer: kurzer Feuerstoß an der Mündung einer Schusswaffe, der für einen Augenblick auch die Umgebung erhellt.
## Wie groß er ist (Blöcke), steht als "flash" bei "ranged" in items.json und units.json; ohne Angabe gibt es keinen.

const SECONDS: float = 0.05
const COLOR := Color(1.0, 0.72, 0.35)
const FRONT: Texture2D = preload("res://assets/effects/flash_front.png")  ## Stern, von vorn und hinten gesehen
const SIDE: Texture2D = preload("res://assets/effects/flash_side.png")  ## Feuerzunge, von der Seite gesehen

var _left: float = SECONDS
var _drawn: bool = false


## at: Mündung in den Maßen der Waffe (siehe Models.muzzle_of). in_front: Waffe der Ich-Sicht (siehe Models.show_in_front).
static func fire(weapon: Node3D, at: Vector3, size: float, in_front: bool = false) -> void:
	if weapon == null or size <= 0.0 or not weapon.is_visible_in_tree():
		return
	var flash := MuzzleFlash.new()
	size *= randf_range(0.8, 1.2)  # Dauerfeuer flackert
	var turn: float = randf() * TAU
	flash._add_quad(FRONT, Vector2.ONE * size, Transform3D(Basis(Vector3.BACK, turn), Vector3.ZERO))
	for side: float in [0.0, PI / 2.0]:  # zwei gekreuzte Zungen nach vorn (-Z): von jeder Seite ist eine zu sehen
		var along := Basis(Vector3.BACK, turn + side) * Basis(Vector3.UP, PI / 2.0)
		flash._add_quad(SIDE, Vector2.ONE * size * 1.4, Transform3D(along, Vector3.FORWARD * size * 0.6))
	var light := OmniLight3D.new()
	light.light_color = COLOR
	light.light_energy = 0.8
	light.omni_range = size * 8.0
	flash.add_child(light)
	if in_front:
		Models.show_in_front(flash)
	weapon.add_child(flash)
	flash.position = at
	flash.scale = Vector3.ONE / weapon.global_basis.get_scale()  # die Größe gilt in Blöcken, egal wie groß die Waffe ist


func _add_quad(texture: Texture2D, size: Vector2, place: Transform3D) -> void:
	var mesh := QuadMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_texture = texture
	material.albedo_color = COLOR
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
