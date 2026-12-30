extends SceneTree
## Nimmt jedes Gebäude, jede Einheit und jede Klasse aus dem eigenen Modell auf, groß und durchsichtig. Aufgerufen von aufnahme.py, das daraus die Bilder macht.
## godot --path . -s tools/malen/aufnahme.gd -- <ordner> [buildings/hut units/leader …]

const SIZE: int = 1024
const KEY := Vector3(-0.55, 0.75, 0.62)  ## wie bei den Gegenständen (formen.py): links oben vorn, warm
const BACK := Vector3(0.8, 0.25, -0.55)  ## rechts hinten, kühl
const HOUSE_VIEW := Vector3(0.62, 0.60, 0.95)
const STEEP: Dictionary = {"bloomery": 1.3}  ## so hoch statt 0.60: Ein schlanker Turm wird von oben kürzer und füllt das Bild besser
const TOOLS: Dictionary = {"units/gatherer": "stone_axe"}  ## für Leute ohne Waffe
const TURN: float = -28.0  ## Grad, um die Personen sich nach links drehen: So sieht man Gesicht, Brust und die Waffe daneben
const SLIDE: Dictionary = {"spear": -0.4, "sling": 0.14}  ## so weit rutscht die Waffe in der Faust nach oben: Die Spitze des Speers macht sonst alles andere klein, die Schleuder hängt aus dem Bild
const ROLL: Dictionary = {"crossbow": 55.0}  ## Grad um die Schussrichtung: Flach gehalten ist ihr Bogen nur ein breiter Strich
const MARCH: Dictionary = {"clubman": Vector3(-140.0, -8.0, 0.0), "slinger": Vector3(-150.0, -50.0, 0.0), "spearman": Vector3(-78.0, -62.0, 0.0), "swordsman": Vector3(-112.0, -48.0, 0.0),
	"archer": Vector3(-88.0, -8.0, 0.0), "leader": Vector3(-78.0, -62.0, 0.0)}  ## wer auf den Bildern der Schwierigkeitsgrade marschiert (karten.py) und wohin er den rechten Arm hebt, in Grad: Das Gesicht bleibt frei
const MARCH_SIZE: float = 4.4  ## so viele Blöcke breit sind diese Fotos, auch die Keule passt hinein

var _stage := SubViewport.new()
var _camera := Camera3D.new()
var _sun := DirectionalLight3D.new()
var _rim := DirectionalLight3D.new()
var _folder: String
var _wanted: PackedStringArray
var _cloth := Color.html(String(GameData.load_json(GameData.PLAYER_PATH)["cloth"]))


func _initialize() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	_wanted = OS.get_cmdline_user_args().slice(1)
	_studio()
	await process_frame  # vorher gehört noch nichts zum Baum: set_process(false) gilt nicht, die erste Figur bewegte sich weiter
	var buildings: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)
	for id: String in buildings:
		if _wants("buildings/" + id):
			await _house(id, buildings[id]["model"])
	var units: Dictionary = GameData.load_json(GameData.UNITS_PATH)
	for id: String in units:
		if _wants("units/" + id):
			await _person("units/" + id, units[id])
		if MARCH.has(id) and _wants("march/" + id):
			await _marcher(id, units[id])
	var classes: Dictionary = GameData.load_json(GameData.CLASSES_PATH)["classes"]
	for id: String in classes:
		if _wants("classes/" + id):
			_rim.light_color = Color.html(String(classes[id]["stage"]["light"]))  # von hinten dasselbe Licht wie auf ihrer Bühne in der Klassenwahl
			_rim.light_energy = 1.8
			await _person("classes/" + id, {"model": classes[id]["model"]})  # ohne Waffe: In dieser Größe zählt nur der Kopf
	quit()


func _wants(name: String) -> bool:
	return _wanted.is_empty() or name in _wanted


func _studio() -> void:
	_stage.size = Vector2i(SIZE, SIZE)
	_stage.own_world_3d = true
	_stage.transparent_bg = true
	_stage.msaa_3d = Viewport.MSAA_4X
	_stage.mesh_lod_threshold = 0.0
	_stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(_stage)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.far = 40.0
	_camera.environment = Environment.new()
	_camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_camera.environment.ambient_light_color = Color("#cfd8ea")
	_camera.environment.ambient_light_energy = 0.7
	_sun.light_color = Color("#ffeccc")
	_sun.light_energy = 1.35
	_sun.shadow_enabled = true
	_sun.shadow_blur = 1.5
	_sun.directional_shadow_max_distance = 40.0
	_rim.light_color = Color("#9fc0ff")
	_rim.light_energy = 0.6
	for node: Node3D in [_camera, _sun, _rim]:
		_stage.add_child(node)


func _house(id: String, parts: Array) -> void:
	var house: Node3D = Building.build_model(parts)
	Models.dye(house, _cloth)
	Models.show_site(house, Vector3.ONE * 99.0, true)
	_stage.add_child(house)
	var box: AABB = Models.bounds_of(house)
	_look(box.get_center(), Vector3(HOUSE_VIEW.x, STEEP.get(id, HOUSE_VIEW.y), HOUSE_VIEW.z), box.size.length() * 1.02)
	await _shoot("buildings/" + id)
	house.free()


## Oberkörper bis über den Kopf. Unten schneidet der Bildrand ihn ab.
func _person(name: String, data: Dictionary) -> void:
	var weapon: String = data.get("weapon", TOOLS.get(name, ""))
	var gun: bool = data.has("ranged") and weapon != "spear" or weapon == "bow"
	var figure: Figure = Figure.create(data["model"], 1.8, _cloth)
	figure.hold(weapon, gun)
	if figure._weapon != null:
		figure._weapon.translate_object_local(Vector3.UP * float(SLIDE.get(weapon, 0.0)))
		figure._weapon.rotate_object_local(Vector3.BACK, deg_to_rad(ROLL.get(weapon, 0.0)))
	_stage.add_child(figure)
	figure.set_process(false)
	figure._animations.play("holding-right" if gun else "attack-melee-right" if weapon else "idle")
	figure._animations.advance(0.0)
	figure._animations.seek(0.1 if weapon and not gun else 0.0, true)
	figure.rotation_degrees.y = TURN
	var low: float = 0.57 if name.begins_with("units/") else 0.9  # Klassen sind im Spiel kleiner, da zählt der Kopf
	_look(Vector3(0.0, low + 1.4, 0.0), Vector3(0.0, 0.18, -1.0), 2.8)
	await _shoot(name)
	figure.free()


## Ein ganzer Mensch im Schritt nach rechts, von schräg oben wie die Häuser. In der Mitte des Fotos ist sein Gürtel.
func _marcher(id: String, data: Dictionary) -> void:
	var figure: Figure = Figure.create(data["model"], 1.8, _cloth)
	figure.hold(data["weapon"], data["weapon"] == "bow")
	_stage.add_child(figure)
	figure.set_process(false)
	figure.rotation_degrees.y = 180.0 + rad_to_deg(atan2(HOUSE_VIEW.x, HOUSE_VIEW.z)) + 42.0
	for turn: Array in [["arm-right", MARCH[id]], ["arm-left", Vector3(-88.0, -14.0, 0.0) if id == "archer" else Vector3(34.0, 0.0, 12.0)],
			["leg-left", Vector3(-34.0, 0.0, 0.0)], ["leg-right", Vector3(32.0, 0.0, 0.0)]]:
		(figure.find_child(turn[0], true, false) as Node3D).rotation_degrees = turn[1]
	_look(Vector3(0.0, 0.9, 0.0), HOUSE_VIEW, MARCH_SIZE)
	await _shoot("march/" + id)
	figure.free()


func _look(at: Vector3, from: Vector3, size: float) -> void:
	_camera.size = size
	_camera.look_at_from_position(at + from.normalized() * 15.0, at)
	_sun.look_at_from_position(Vector3.ZERO, _camera.global_basis * -KEY)
	_rim.look_at_from_position(Vector3.ZERO, _camera.global_basis * -BACK)


func _shoot(name: String) -> void:
	await process_frame  # Haltung und Plätze gelten erst im nächsten Bild
	_stage.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	_stage.get_texture().get_image().save_png(_folder.path_join(name.replace("/", "_") + ".png"))
