class_name SwingArc
extends MeshInstance3D
## Heller Bogen hinter der Klinge, die gerade trifft. Er hängt an der Waffe, geht mit ihr mit und ist nach SECONDS wieder weg.

const SECONDS: float = 0.12
const FROM: float = 0.3  ## dieser Teil der Waffe über der Faust ist Griff und zieht nichts nach
const EDGE: float = 0.06  ## halbe Breite der Schneide, als Teil der Länge: Von vorn und hinten sieht man nur sie
const PICTURE: Texture2D = preload("res://assets/effects/swing.png")  ## links die Klinge, oben ihre Spitze; malt tools/malen/hieb.py

static var _materials: Dictionary[bool, StandardMaterial3D] = {}  ## in der Ich-Sicht? -> Oberfläche, einmal angelegt und behalten

var _age: float = 0.0


## way: wo die Klinge eben noch war, in den Maßen der Waffe, das Jüngste zuerst. in_front: Waffe der Ich-Sicht (siehe Models.show_in_front).
static func trail(weapon: Node3D, way: Array[Transform3D], in_front: bool = false) -> void:
	if weapon == null or not weapon.is_visible_in_tree() or weapon.has_node(^"SwingArc"):
		return
	var arc := SwingArc.new()
	arc.name = &"SwingArc"
	arc.mesh = _sweep(way, Models.bounds_of(weapon).end.y)
	arc.material_override = _material(in_front)
	arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arc.transparency = 1.0
	weapon.add_child(arc)


## Zwei Bänder entlang des Wegs: die Fläche, die die Klinge überstreicht, und quer dazu ihre Spitze.
static func _sweep(way: Array[Transform3D], top: float) -> ArrayMesh:
	var drawing := SurfaceTool.new()
	drawing.begin(Mesh.PRIMITIVE_TRIANGLES)
	for band: Array in [[Vector3(0.0, top * FROM, 0.0), Vector3(0.0, top, 0.0), 1.0, 0.0],
			[Vector3(-top * EDGE, top * 0.96, 0.0), Vector3(top * EDGE, top * 0.96, 0.0), 0.14, 0.01]]:
		for i: int in way.size():
			for side: int in 2:
				drawing.set_uv(Vector2(float(i) / (way.size() - 1), band[2 + side]))
				drawing.add_vertex(way[i] * (band[side] as Vector3))
	for i: int in way.size() * 4 - 2:
		if i % (way.size() * 2) < way.size() * 2 - 2:
			for corner: int in [i, i + 1, i + 2]:
				drawing.add_index(corner)
	return drawing.commit()


static func _material(in_front: bool) -> StandardMaterial3D:
	if not _materials.has(in_front):
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.albedo_texture = PICTURE
		if in_front:
			material.use_z_clip_scale = true
			material.z_clip_scale = Models.Z_CLIP
		else:  # zöge ein Fremder seine Waffe dicht an den Augen vorbei, stünde ein greller Streifen über dem halben Bild
			material.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
			material.distance_fade_min_distance = 1.0
			material.distance_fade_max_distance = 3.0
		_materials[in_front] = material
	return _materials[in_front]


## Danach bleibt er noch unsichtbar hängen: An derselben Waffe leuchtet frühestens nach FLASH_PAUSE wieder einer, egal wie schnell jemand klickt.
func _process(delta: float) -> void:
	_age += delta
	var part: float = _age / SECONDS
	transparency = 1.0 - clampf(minf(part * 5.0, (1.0 - part) * 2.0), 0.0, 1.0)
	visible = part < 1.0
	if _age >= Figure.FLASH_PAUSE:
		queue_free()
