class_name HeldItem
extends RefCounted
## Was man in der Ich-Sicht in der Hand hält, wenn es dafür kein Modell gibt (Werkzeug und Waffen: Models.weapon):
## Was man setzen kann, ist ein kleiner Würfel mit den Bildern seines Blocks oder dessen Modell (Fackel), alles andere zeigt sein Bild aus dem Inventar.

const PLACE := Vector3(0.0, 0.025, 0.0)  ## etwas über dem Griff der Hand, damit nichts in der Schnellleiste steckt
const CUBE_SIZE: float = 0.135
const CUBE_TURN := Vector3(0.0, 15.0, 0.0)  ## so gedreht, dass man oben und zwei Seiten sieht (Grad)
const MODEL_SIZE: float = 0.33  ## Fackel: gegenüber der Welt
const MODEL_OUT: float = 0.8  ## so weit reicht es über die Faust hinaus, gemessen wie in der Welt: Der Fuß der Fackel steckt darin, die Laterne steht darauf
const MODEL_PLACE := Vector3(0.10, -0.09, -0.06)  ## Platz der Faust
const MODEL_TURN := Vector3(-8.0, 0.0, 10.0)  ## leicht geneigt, wie man sie trägt (Grad)
const PICTURE_SIZE: float = 0.2
const PICTURE_TURN := Vector3(0.0, -12.0, -6.0)
## Drehung der sechs Seiten, jeweils mit dem Platz ihres Bildes in BlockLibrary.faces_of: 0 oben, 1 Seite, 2 unten
const SIDES: Dictionary[Vector3, int] = {Vector3(-90, 0, 0): 0, Vector3(90, 0, 0): 2,
	Vector3.ZERO: 1, Vector3(0, 90, 0): 1, Vector3(0, 180, 0): 1, Vector3(0, 270, 0): 1}


static func create(item: Dictionary, blocks: Dictionary) -> Node3D:
	var block: Dictionary = blocks.get(item.get("places_block", ""), {})
	if block.has("model"):
		var model: Node3D = Models.open(BlockLibrary.TILE_DIR + block["model"] + ".glb")
		Models.show_in_front(model)
		model.transform = Transform3D(Basis.from_euler(MODEL_TURN * PI / 180.0), MODEL_PLACE).scaled_local(Vector3.ONE * MODEL_SIZE).translated_local(-Vector3(0.5, Models.bounds_of(model).end.y - MODEL_OUT, 0.5))
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return model
	var held := MeshInstance3D.new()
	held.position = PLACE
	held.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # er schwebt vor der Kamera, sein Schatten läge irgendwo am Boden
	if block.is_empty() or block.has("material"):  # der Shader des Glases passt nicht in die Hand
		held.mesh = _picture(item)
		held.rotation_degrees = PICTURE_TURN
	else:
		held.mesh = _cube(block)
		held.rotation_degrees = CUBE_TURN
	return held


## Immer die erste Fassung der Bilder: Der Shader der Welt wählt sie nach dem Ort, in der Hand flackerte sie beim Gehen.
static func _cube(block: Dictionary) -> ArrayMesh:
	var faces := BlockLibrary.faces_of(block)
	var textured := BlockLibrary.is_textured(block)
	var mesh := ArrayMesh.new()
	for turn: Vector3 in SIDES:
		var material := StandardMaterial3D.new()
		if textured:
			var sheet := load(BlockLibrary.TILE_DIR + faces[SIDES[turn]] + ".png") as Texture2D
			material.albedo_texture = sheet
			material.uv1_scale.y = float(sheet.get_width()) / sheet.get_height()
		else:
			material.albedo_color = Color(block.get("color", "#ff00ff"))
		_add_side(mesh, CUBE_SIZE, CUBE_SIZE / 2.0, turn, material)
	return mesh


static func _picture(item: Dictionary) -> ArrayMesh:
	var material := StandardMaterial3D.new()
	var path: String = "%s%s.png" % [ItemSlot.ICON_DIR, item.get("icon", "")]
	if ResourceLoader.exists(path):
		material.albedo_texture = load(path)
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	else:
		material.albedo_color = Color(item.get("color", "#ff00ff"))
	var mesh := ArrayMesh.new()
	_add_side(mesh, PICTURE_SIZE, 0.0, Vector3.ZERO, material)
	return mesh


static func _add_side(mesh: ArrayMesh, size: float, depth: float, turn: Vector3, material: StandardMaterial3D) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	quad.center_offset.z = depth
	var surface := SurfaceTool.new()
	surface.append_from(quad, 0, Transform3D(Basis.from_euler(turn * PI / 180.0), Vector3.ZERO))
	material.roughness = 0.9
	Models.shade(material)
	Models.draw_in_front(material)
	surface.set_material(material)
	surface.commit(mesh)
