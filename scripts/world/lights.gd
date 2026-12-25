class_name Lights
extends Node3D
## Lichter in der Welt: Laternen und Feuer der Häuser (create) und die Fackeln. Keines wirft Schatten: Dafür zeichnete jedes seine Umgebung
## bis zu sechsmal neu.
## Eine Fackel ist ein Block wie jeder andere, gezeichnet wird sie aber hier als eigenes Modell: Das Netz des Geländes wirft die gemalten Farben der
## Ecken weg. Sie leuchtet immer und fällt um, sobald der Boden unter ihr fehlt.

static var _distance: float = 160.0  ## Blöcke bis zur Kamera: Weiter weg ist jedes Licht aus ("light_distance" in data/settings.json)

var torches: Dictionary = {}  ## Zelle (Vector3i) -> Block, für den Spielstand
var _models: Dictionary[Vector3i, Node3D] = {}
var _world: WorldAccess
var _sky: SkyMap
var _night: float = 1.0  ## 0 = Tag, 1 = Nacht


## light: "color", "energy" und "range" aus den Daten.
static func create(light: Dictionary) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.light_color = Color.html(light["color"])
	lamp.light_energy = light["energy"]
	lamp.omni_range = light["range"]
	lamp.omni_attenuation = 0.7
	lamp.distance_fade_enabled = true
	_fade(lamp)
	lamp.add_to_group("lights")
	return lamp


static func set_distance(tree: SceneTree, distance: float) -> void:
	_distance = distance
	tree.get_nodes_in_group("lights").map(_fade)


static func _fade(lamp: OmniLight3D) -> void:
	lamp.distance_fade_begin = _distance * 0.75
	lamp.distance_fade_length = _distance * 0.25


## saved: torches aus dem Spielstand, in Ständen von früher leer.
func setup(world: WorldAccess, saved: Dictionary, sky: SkyMap) -> void:
	_world = world
	_sky = sky
	for pos: Vector3i in saved:
		_add(pos, saved[pos])
	world.changed.connect(_on_changed)
	sky.redrawn.connect(func() -> void: _models.keys().map(_dim))


func shine(night: float) -> void:
	if night != _night:
		_night = night
		_models.keys().map(_dim)


## Am Tag leuchtet eine Fackel unter freiem Himmel nur schwach ("day" = so viel bleibt), sonst wird das Gras um sie grell gelbgrün.
func _dim(pos: Vector3i) -> void:
	var light: Dictionary = _world.blocks[torches[pos]]["light"]
	var dark: float = maxf(_night, 1.0 - _sky.openness(Vector3(pos) + Vector3.ONE * 0.5))
	(_models[pos].get_child(-1) as OmniLight3D).light_energy = light["energy"] * lerpf(light["day"], 1.0, dark)


func _on_changed(pos: Vector3i) -> void:
	var block_name: String = _world.block_at(pos)
	if torches.has(pos) and torches[pos] != block_name:
		torches.erase(pos)
		_models[pos].free()
		_models.erase(pos)
	if not torches.has(pos):
		_add(pos, block_name)
	if torches.has(pos + Vector3i.UP) and not _world.is_solid(pos):
		_world.remove(pos + Vector3i.UP)


func _add(pos: Vector3i, block_name: String) -> void:
	var block: Dictionary = _world.blocks.get(block_name, {})
	if not block.has("model"):
		return
	var model: Node3D = Models.open(BlockLibrary.TILE_DIR + block["model"] + ".glb")
	Models.show_site(model, Vector3.ZERO, true)  # Farben, Nacht und Dunkel im Stollen wie bei einem fertigen Haus
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # nur ein blasser Strich im Gras, aber jede Fackel würde noch einmal je Schattenbild gezeichnet
	model.position = pos
	var lamp: OmniLight3D = create(block["light"])
	var at: Array = block["light"]["at"]
	lamp.position = Vector3(at[0], at[1], at[2])
	model.add_child(lamp)
	add_child(model)
	torches[pos] = block_name
	_models[pos] = model
	_dim(pos)
