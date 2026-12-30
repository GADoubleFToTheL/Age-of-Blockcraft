class_name MenuStage
extends TextureRect
## Das Dorf hinter dem Startbildschirm, zusammengestellt in data/menu.json: Gelände aus dem WorldGenerator als ein einziges Netz, darauf Häuser
## und Leute aus den Modellen des Spiels, umkreist von einer Kamera. Eine eigene kleine Welt ohne VoxelTerrain, Physik und KI; die Mitte des
## Dorfs ist ihr Nullpunkt. Aufgebaut wird sie je Bild in einem Schritt, solange zeigt der Startbildschirm seinen dunklen Grund.

const FPS: float = 60.0  ## mehr Bilder je Sekunde zeichnet die Bühne nie
const EARLY: float = 0.004  ## Sekunden, um die ein Bild früher kommen darf: Sonst ließe sie an einem 60er-Bildschirm ab und zu eines aus
const HEIGHT: float = 1080.0  ## feiner auch nicht, größer zieht sie das Fenster auf
const FADE: float = 0.6  ## Sekunden, in denen sie erscheint
const PACE: float = 1.5  ## Blöcke je Sekunde: So schnell geht, wer "to" hat …
const REST: float = 2.0  ## … und so viele Sekunden bleibt er am Ende stehen
const TURN: float = 4.0  ## Bogenmaß je Sekunde beim Umdrehen
const SHADOWS: float = 80.0  ## so weit reichen Schatten
const WATCH: int = 60  ## über so viele Bilder wird gemessen, ob der PC mitkommt …
const WATCH_FROM: float = 2.0  ## … ab dieser Sekunde …
const TOO_SLOW: float = 0.04  ## … und länger darf eines im Mittel nicht dauern …
const HITCH: float = 0.25  ## … wobei ein einzelnes höchstens so viel zählt: Windows hält das Spiel an, solange man am Fenster zieht

static var on: bool = DisplayServer.get_name() != "headless"  ## Ohne Bildschirm (Tests) gibt es keine. Auch tools/schau lässt sie meist weg
static var _shown: MenuStage  ## diese Bühne ist gerade zu sehen
static var _halted: bool = false  ## für diesen PC ist sie zu viel: Bis zum Beenden steht ihr Bild still

var running: bool = true:  ## false: Das Bild steht still
	set(value):
		running = value
		_stage.process_mode = Node.PROCESS_MODE_INHERIT if _moves() else Node.PROCESS_MODE_DISABLED

var _data: Dictionary = GameData.load_json(GameData.MENU_PATH)
var _buildings: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)
var _units: Dictionary = GameData.load_json(GameData.UNITS_PATH)
var _cloth: Color = Color.html(GameData.load_json(GameData.PLAYER_PATH)["cloth"])  ## Volksfarbe des Spielers
var _started: int = Time.get_ticks_msec()
var _steps: Array[Callable] = []  ## was noch aufzubauen ist; jeder Schritt sagt, ob er fertig ist
var _library: VoxelBlockyLibrary
var _ground: Ground
var _land := VoxelBuffer.new()
var _task: int = -1  ## füllt _land
var _stage := SubViewport.new()
var _sun := DirectionalLight3D.new()
var _camera := Camera3D.new()
var _people: Dictionary[Figure, Dictionary] = {}  ## Figur -> ihr Eintrag in den Daten
var _still: bool = false  ## Grafikstufe „Niedrig“: ein einziges Bild
var _time: float = 0.0  ## Sekunden, die sie gelaufen ist
var _wait: float = 0.0  ## Sekunden bis zum nächsten Bild
var _frames: int = 0  ## Bilder in dieser Messung …
var _seconds: float = 0.0  ## … und wie lange sie dauerten


## Das Gelände des Spiels, um die Mitte des Dorfs geebnet. Nah am Dorf stehen nur die Bäume aus "trees", sonst wüchse einer vor die Kamera.
class Ground extends WorldGenerator:
	var center: Vector2i
	var _data: Dictionary
	var _trees: Array
	var _crowns: Dictionary[int, Array] = {}  ## Stammhöhe -> Kronen der Wiese in neuen Welten

	func _init(data: Dictionary) -> void:
		super()
		_data = data
		center = Vector2i(data["center"][0], data["center"][1])
		_trees = (data["trees"] as Array).map(func(cell: Array) -> Vector2i: return Vector2i(cell[0], cell[1]))
		tree_chance = 1.0  # rundum Wald: Er verdeckt den Rand
		var kinds: Dictionary = GameData.load_json(GameData.WORLD_PATH)["land"]["tree_kinds"]
		for height: int in range(TREE_MIN_HEIGHT, TREE_MAX_HEIGHT + 1):
			_crowns[height] = LandGenerator.crowns_of(kinds["round"], height) + LandGenerator.crowns_of(kinds["broad"], height)

	func get_height(x: int, z: int) -> int:
		return roundi(lerpf(_data["level"], super(x, z), smoothstep(_data["flat"], _data["blend"], Vector2(center).distance_to(Vector2(x, z)))))

	func tree_in_cell(cell_x: int, cell_z: int) -> Dictionary:
		var tree: Dictionary = super(cell_x, cell_z)
		var near: bool = Vector2(center).distance_to(Vector2(tree["base"].x, tree["base"].z)) <= float(_data["blend"])
		if near and not _trees.has(Vector2i(cell_x, cell_z)):
			return {}
		var crowns: Array = _crowns[tree["height"]]
		tree.merge(crowns[hash(tree["base"]) % crowns.size()], true)
		return tree

	func crown_of(tree: Dictionary) -> Array[Vector3i]:
		return tree["cells"]

	func _add_flint(_buffer: VoxelBuffer, _origin: Vector3i, _x: int, _z: int, _stone_top: int) -> void:
		pass  # sieht man hier nie


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	modulate.a = 0.0
	_stage.own_world_3d = true
	_stage.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_stage.add_child(_sun)
	_stage.add_child(_camera)
	add_child(_stage)
	texture = _stage.get_texture()
	_steps = [_pause, _build_blocks, _build_ground]
	_steps.append_array((_data["buildings"] as Array).map(func(entry: Dictionary) -> Callable: return _add_house.bind(entry)))
	_steps.append_array((_data["people"] as Array).map(func(entry: Dictionary) -> Callable: return _add_person.bind(entry)))
	_steps.append_array([_wear_ground, _light, _appear, _report])


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)


func _process(delta: float) -> void:
	if not _steps.is_empty():
		if _steps[0].call():
			_steps.pop_front()
	elif _moves():
		_move(delta)
		_watch(delta)
		_wait -= delta
		if _wait < EARLY:
			_wait = maxf(_wait + 1.0 / FPS, 0.0)
			_stage.render_target_update_mode = SubViewport.UPDATE_ONCE


## Das Bild, das gerade zu sehen ist, als Kopie; null = keins. Fürs Ladebild: Die Bühne selbst verschwindet mit dem Startbildschirm.
static func picture() -> Texture2D:
	return ImageTexture.create_from_image(_shown._stage.get_texture().get_image()) if is_instance_valid(_shown) else null


func _moves() -> bool:
	return running and not _still and not _halted


## Erst zeigt sich der Startbildschirm, dann geht es los.
func _pause() -> bool:
	return true


## Nur die Blöcke, die man hier sieht: Alle zusammen dauern mehrmals so lange. Das Gelände rechnet nebenher ein eigener Faden aus.
func _build_blocks() -> bool:
	var blocks: Dictionary = GameData.load_json(GameData.BLOCKS_PATH)
	for id: String in blocks.keys():
		if not WorldGenerator.BLOCKS.has(id):
			blocks.erase(id)
	_library = BlockLibrary.build(blocks)
	_ground = Ground.new(_data)
	_ground.use_blocks({}, _library)
	var side: int = int(_data["side"]) + 2  # rundum einen Block mehr, den das Netz nicht zeigt: So weiß es, dass dort Boden ist
	_land.create(side, 2 * int(WorldGenerator.HEIGHT_AMPLITUDE) + WorldGenerator.TREE_MAX_HEIGHT + 4, side)
	_task = WorkerThreadPool.add_task(_ground._generate_block.bind(_land, _corner(), 0), true)
	return true


## Der erste Block von _land in den Maßen des Generators.
func _corner() -> Vector3i:
	var half: int = int(_data["side"]) / 2 + 1
	return Vector3i(_ground.center.x - half, -int(WorldGenerator.HEIGHT_AMPLITUDE) - 2, _ground.center.y - half)


func _build_ground() -> bool:
	if not WorkerThreadPool.is_task_completed(_task):
		return false
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	var mesher := VoxelMesherBlocky.new()
	mesher.library = _library
	var ground := MeshInstance3D.new()
	ground.layers |= Figure.GROUND_LAYER
	ground.name = "Ground"
	ground.mesh = mesher.build_mesh(_land, [])
	ground.position = Vector3(_corner() + Vector3i.ONE) - Vector3(_ground.center.x, int(_data["level"]) + 1, _ground.center.y)
	_stage.add_child(ground)
	return true


## Fehlt sein Modell, fehlt das Haus. Geladen wird hier und nicht nebenher (load_threaded_request): Beim ersten Haus übersetzt Godot Shader auf
## denselben Fäden. Dahinter steckten die Ladeaufträge fest, und ein Klick auf „Weiterspielen“ müsste sie abwarten.
func _add_house(entry: Dictionary) -> bool:
	var data: Dictionary = _buildings[entry["id"]]
	var house: Node3D = Building.build_model(data["model"])
	if house != null:
		Models.dye(house, _cloth)
		Models.show_site(house, Vector3.ONE * 99.0, true)
		_place(house, entry)
		if data.has("smoke") and not data.has("recipe"):  # wie im Spiel: Die Schmelze raucht nur, wenn jemand etwas hineinlegt
			var smoke: Node3D = Building.SMOKE.instantiate()
			smoke.position = Vector3(data["smoke"][0], data["smoke"][1], data["smoke"][2])
			house.add_child(smoke)
		if data.has("light"):  # Laternen, Feuer und Kristalle leuchten abends wie im Spiel
			var lamp: OmniLight3D = Lights.create(data["light"])
			lamp.position = Vector3(data["light"]["at"][0], data["light"]["at"][1], data["light"]["at"][2])
			house.add_child(lamp)
	return true


## Um jedes Haus ist der Boden ausgetreten wie im Spiel.
func _wear_ground() -> bool:
	var corner: Vector2i = Vector2i.ONE * -32
	var image := Image.create_empty(64, 64, false, Image.FORMAT_R8)
	for entry: Dictionary in _data["buildings"]:
		var ring: Dictionary = WornGround.ring(_spot(entry["at"]), Building.size_of(_buildings[entry["id"]]), deg_to_rad(entry["turn"]))
		for column: Vector2i in ring:
			var at: Vector2i = column - corner
			image.set_pixelv(at, Color(maxf(image.get_pixelv(at).r, ring[column]), 0.0, 0.0))
	BlockLibrary.show_worn(ImageTexture.create_from_image(image), corner)
	return true


func _add_person(entry: Dictionary) -> bool:
	var unit: Dictionary = _units[entry["unit"]]
	var figure: Figure = Figure.create(unit["model"], unit.get("height", Villager.BODY_HEIGHT), _cloth)
	if figure != null:
		figure.hold(unit.get("weapon", ""), unit.has("ranged"))
		_place(figure, entry)
		_people[figure] = entry
	return true


func _place(node: Node3D, entry: Dictionary) -> void:
	node.position = _spot(entry["at"])
	node.rotation_degrees.y = entry.get("turn", 0.0)
	_stage.add_child(node)


static func _spot(at: Array) -> Vector3:
	return Vector3(at[0], 0.0, at[1])


## Sonne, Himmel und Dunst zu der Tageszeit aus den Daten, dazu die Kamera.
func _light() -> bool:
	var sky := WorldEnvironment.new()
	sky.environment = load("res://assets/sky/environment.tres").duplicate(true)
	sky.environment.fog_enabled = true
	sky.environment.fog_depth_begin = _data["haze"][0]
	sky.environment.fog_depth_end = _data["haze"][1]
	_stage.add_child(sky)
	_sun.shadow_blur = 1.5
	_sun.directional_shadow_max_distance = SHADOWS
	_camera.fov = _data["camera"]["fov"]
	_camera.h_offset = _data["camera"]["shift"]
	_move(0.0)
	var daylight := Daylight.new()
	_stage.add_child(daylight)
	daylight.setup(GameData.load_json(GameData.DAYLIGHT_PATH), _sun, sky.environment, _data["time"])
	daylight.set_process(false)  # die Uhr steht
	RenderingServer.global_shader_parameter_set("cave_light", 1.0)  # die Karte der Stollen ist noch die aus dem letzten Spiel
	return true


## Das erste Bild zeichnen und einblenden.
func _appear() -> bool:
	get_window().size_changed.connect(_fit)
	Options.start(get_tree()).changed.connect(_apply_options)
	_apply_options(GameData.load_game(GameData.SETTINGS_PATH))
	_shown = self
	create_tween().tween_property(self, "modulate:a", 1.0, FADE)
	return true


## Ein Bild später ist es gezeichnet. Beim allerersten Start übersetzt die Grafikkarte dafür Shader, so lange steht das Menü.
func _report() -> bool:
	Program.note("Das Dorf ist nach %.1f s zu sehen" % ((Time.get_ticks_msec() - _started) / 1000.0))
	return true


func _apply_options(settings: Dictionary) -> void:
	var graphics: Dictionary = settings["graphics"]
	_still = graphics["preset"] == "low"
	running = running  # hält an oder läuft wieder
	_stage.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if graphics["smooth"] else Viewport.SCREEN_SPACE_AA_DISABLED
	var shadows: Dictionary = settings["shadow_levels"][graphics["shadows"]]
	_sun.shadow_enabled = not shadows.is_empty()
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if shadows.get("splits") == 4.0 \
		else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_fit()


## So fein wie das Fenster, bis HEIGHT und auf schwachen PCs gröber.
func _fit() -> void:
	var window := Vector2(get_window().size)
	var fine: float = GameData.load_game(GameData.SETTINGS_PATH)["graphics"]["resolution"]
	_stage.size = (window * minf(HEIGHT / window.y, 1.0) * fine).ceil()
	_stage.render_target_update_mode = SubViewport.UPDATE_ONCE  # auch wenn das Bild gerade steht


func _move(delta: float) -> void:
	_time += delta
	var camera: Dictionary = _data["camera"]
	var angle: float = deg_to_rad(camera["start"]) + TAU * _time / float(camera["seconds"])
	_camera.look_at_from_position(Vector3(sin(angle) * camera["radius"], camera["height"], cos(angle) * camera["radius"]), Vector3.UP * camera["look_up"])
	for figure: Figure in _people:
		if _people[figure].has("to"):
			_walk(figure, _spot(_people[figure]["at"]), _spot(_people[figure]["to"]), delta)
		else:
			figure.play(_people[figure]["show"])


## Hin und her. In der zweiten Hälfte jeder Pause dreht er sich um.
func _walk(figure: Figure, from: Vector3, to: Vector3, delta: float) -> void:
	var way: float = from.distance_to(to)
	var lap: float = way / PACE + REST
	var now: float = fmod(_time, lap)
	var ahead: Vector3 = (to - from) * (1.0 if fmod(_time, 2.0 * lap) < lap else -1.0)
	var start: Vector3 = from if ahead.dot(to - from) > 0.0 else to
	figure.position = start.move_toward(start + ahead, now * PACE)
	figure.play("walk" if now * PACE < way else "idle")
	if now > lap - REST / 2.0:
		ahead = -ahead
	var turn: float = atan2(-ahead.x, -ahead.z)  # Figuren schauen nach -z
	figure.rotation.y = turn if delta == 0.0 else rotate_toward(figure.rotation.y, turn, TURN * delta)


## Kommt der PC nicht mit, bleibt das Bild stehen: Hier will man klicken und nicht warten.
func _watch(delta: float) -> void:
	if _time < WATCH_FROM:
		return
	_frames += 1
	_seconds += minf(delta, HITCH)
	if _seconds > WATCH * TOO_SLOW:
		_halted = true
		running = running
		Program.note("Das Dorf im Startbildschirm steht still: Der PC kommt nicht mit")
	elif _frames == WATCH:
		_frames = 0
		_seconds = 0.0
