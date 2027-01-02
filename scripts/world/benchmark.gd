class_name Benchmark
extends CanvasLayer
## Leistungs-Probe: spielt zwei bis fünf Minuten lang drei feste Szenen und schreibt in eine Textdatei neben dem Spiel, wie viele Bilder
## je Sekunde dieser PC schafft. „Leistung_testen.bat“ in der ZIP startet das Spiel dafür mit dem Schalter SWITCH.
## Die Welt ist bei jedem Start dieselbe, darum lassen sich PCs und Versionen vergleichen. Spielstände rührt die Probe nicht an.

const SWITCH: String = "--leistung"
const SECONDS: float = 20.0  ## so lange wird jede Szene gemessen
const PEOPLE: int = 40  ## so viele Sammler hat das Dorf, so viele Soldaten, und so viele Gegner greifen an
const SMOOTH: float = 60.0  ## ab so vielen Bildern je Sekunde wirkt ein Spiel flüssig
const CHOPPY: float = 30.0  ## darunter ruckelt es
const FIELD_DISTANCE: float = 44.0  ## so weit vor dem Dorf liegt das Schlachtfeld

var _world: Node3D
var _player: Player
var _label := Label.new()
var _scenes: Array[Dictionary] = []  ## je Szene {"title", "mean", "low": Bilder je Sekunde, "gpu": Millisekunden je Bild}
var _fighters: Array = []  ## beide Heere


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)  # sonst misst man den Bildschirm statt den PC
	Engine.max_fps = 0  # auch wenn der Spieler die Bilder begrenzt hat; sonst gelten seine Einstellungen
	get_viewport().gui_disable_input = true  # ein Stoß an die Maus soll die Szene nicht verändern
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var panel := PanelContainer.new()
	panel.theme = WindowFrame.look()
	panel.theme_type_variation = &"TooltipPanel"
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 12)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(panel)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.text = "Leistungs-Probe, dauert zwei bis fünf Minuten: Die Welt wird geladen …"
	panel.add_child(_label)
	_run()


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("release_mouse"):
		Program.quit(get_tree())


func _run() -> void:
	GameSession.slot = 0  # nichts speichern
	GameSession.world_seed = 1
	get_tree().change_scene_to_file(MainMenu.WORLD_SCENE)
	while get_tree().current_scene == null or get_tree().current_scene.get("_world_access") == null:
		await get_tree().process_frame
	_world = get_tree().current_scene
	_player = _world.get_node("Player")
	_player.untargetable = true
	(_world.get_node("Daylight") as Daylight).hold(0.35)  # jede Szene bei demselben Licht: mittags
	while is_instance_valid(_world) and not _player.is_on_floor():
		await get_tree().process_frame
	if not is_instance_valid(_world):
		return  # abgebrochen
	_player.set_physics_process(false)  # sie bleibt stehen, auch wenn jemand an die Tasten kommt
	await _play(GameData.say("Am Anfang der Partie"), func(part: float) -> void: _player.rotation.y = TAU * part)
	if not is_instance_valid(_world):
		return
	_build_village()
	_player._set_map_view(true)
	var map: MapView = _player.get_node("MapView")
	await _play(GameData.say("Dorf mit %d Leuten, von oben") % (PEOPLE * 2), func(part: float) -> void: map.rotation.y = TAU * part)
	if not is_instance_valid(_world):
		return
	_player._set_map_view(false)
	var view: float = _start_battle()
	(_player.get_node("Head") as Node3D).rotation.x = -0.3
	await _play(GameData.say("Schlacht, %d gegen %d") % [PEOPLE, PEOPLE], func(part: float) -> void: _player.rotation.y = view + sin(TAU * part) * 0.5)
	if not is_instance_valid(_world):
		return
	Program.note("Nach der Messung kämpfen noch %d von %d" % [_fighters.filter(func(unit: Variant) -> bool: return is_instance_valid(unit)).size(), PEOPLE * 2])
	var text: String = report(_scenes, _computer())
	Program.note("Leistungs-Probe\n" + text)
	OS.shell_open(_write(text))
	Program.quit(get_tree())


## Spielt eine Szene ab und misst jedes Bild. move bewegt die Kamera, part läuft dabei von 0 bis 1.
func _play(title: String, move: Callable) -> void:
	_label.text = GameData.say("Leistungs-Probe, Szene %d von 3: %s\nBitte nichts anfassen. Esc bricht ab.") % [_scenes.size() + 1, title]
	Program.note("Leistungs-Probe: " + title)
	move.call(0.0)
	# Erst das Gelände fertig aufbauen lassen (höchstens eine Minute lang), dann drei Sekunden zum Einschwingen: Neues zu zeigen
	# dauert beim ersten Mal länger.
	var limit: int = Time.get_ticks_msec() + 60_000
	var calm_since: int = Time.get_ticks_msec()
	while is_instance_valid(_world) and Time.get_ticks_msec() < limit and Time.get_ticks_msec() - calm_since < 3000:
		await get_tree().process_frame
		if VoxelEngine.get_stats()["tasks"].values().max() > 0:
			calm_since = Time.get_ticks_msec()
	var viewport: RID = get_viewport().get_viewport_rid()
	var frames := PackedInt64Array()
	var gpu: float = 0.0
	var start: int = Time.get_ticks_usec()
	var last: int = start
	while is_instance_valid(_world) and last - start < SECONDS * 1e6:
		move.call((last - start) / (SECONDS * 1e6))
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		frames.append(now - last)
		last = now
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(viewport)
	if not frames.is_empty():
		var rate: Vector2 = rates(frames)
		_scenes.append({"title": title, "mean": rate.x, "low": rate.y, "gpu": gpu / frames.size()})


## Ein Dorf rund um die Figur: jedes Gebäude einmal, dann Hütten, bis alle Leute Platz haben. Kosten gibt es hier nicht.
func _build_village() -> void:
	var village: Village = _world._village
	var kinds: Array = _world._buildings_data.keys()
	var most: String = kinds[0]
	for id: String in kinds:
		if float(_world._buildings_data[id].get("population", 0)) > float(_world._buildings_data[most].get("population", 0)):
			most = id
	var middle := Vector2i(floori(_player.global_position.x), floori(_player.global_position.z))
	var workers: Array = []
	for wish: Vector2i in AiVillage.site_wishes(middle, 45, AiVillage.SITE_STEP):
		if kinds.is_empty() and village.unit_capacity() >= PEOPLE * 2:
			break
		var id: String = most if kinds.is_empty() else kinds[0]
		var data: Dictionary = _world._buildings_data[id].duplicate()
		var size: Vector3i = Building.size_of(data)
		var origin: Vector3i = AiVillage.flattest_origin(_world._world_access.generator.get_height, wish, size, 1)
		if not BuildMode.site_problem(origin - Vector3i(1, 0, 1), size + Vector3i(2, 0, 2), village, _world._world_access).is_empty():
			continue
		workers.append_array(data.get("spawns", []))
		data.erase("cost")
		data.erase("spawns")
		_world._on_building_placed(BuildMode.place(id, data, origin, village, null, _world._world_access, _world.get_node("Buildings"), false))
		kinds.erase(id)
	for i: int in PEOPLE:
		var worker: Dictionary = workers[i % workers.size()]
		_world._spawn_unit(village.buildings[i % village.buildings.size()], worker["unit"], worker["job"])
	for i: int in PEOPLE:
		_world._spawn_unit(village.buildings[-1 - i % village.buildings.size()], _soldier(i), "")


## Beide Seiten stellen sich vor dem Dorf auf und gehen aufeinander los. Die Figur schaut von der Seite zu, etwas erhöht, damit
## kein Hügel die Sicht verdeckt. Ergebnis: ihre Blickrichtung.
func _start_battle() -> float:
	var home := Vector2(_player.global_position.x, _player.global_position.z)
	var field: Vector2 = _open_field(home)
	var out: Vector2 = (field - home).normalized()
	var side: Vector2 = out.orthogonal()
	var own: Array = (_world._village as Village).units.filter(func(unit: Villager) -> bool: return unit.job.is_empty())
	for i: int in PEOPLE:
		var place: Vector2 = side * ((i % 10) * 2 - 9) + out * (12 + i / 10 * 2)
		var foe: Villager = _world._add_unit(_world._villages[1], _soldier(i), "", _on_ground(field + place))
		var friend: Villager = own[i]
		friend.global_position = _on_ground(field - place)
		friend.reset_physics_interpolation()
		for fighter: Villager in [foe, friend]:
			fighter.max_health *= 100.0  # sonst ist die Schlacht vorbei, bevor das Gelände geladen ist und die Messung beginnt
			fighter.health = fighter.max_health
			_fighters.append(fighter)
		foe.order_attack(friend)
		friend.order_attack(foe)
	_player._put_at(_on_ground(field + side * 18.0) + Vector3.UP * 6.0)
	return atan2(side.x, side.y)


## Von acht Stellen rund ums Dorf die mit den wenigsten Bäumen.
func _open_field(home: Vector2) -> Vector2:
	var generator: WorldGenerator = _world._world_access.generator
	var trees := func(place: Vector2) -> int:
		var cell := Vector2i((place / WorldGenerator.TREE_CELL).floor())
		var count: int = 0
		for x: int in range(-2, 3):
			for z: int in range(-2, 3):
				count += int(not generator.tree_in_cell(cell.x + x, cell.y + z).is_empty())
		return count
	var places: Array = range(8).map(func(i: int) -> Vector2: return home + Vector2.from_angle(TAU * i / 8.0) * FIELD_DISTANCE)
	places.sort_custom(func(a: Vector2, b: Vector2) -> bool: return trees.call(a) < trees.call(b))
	return places[0]


func _on_ground(place: Vector2) -> Vector3:
	return Vector3(place.x, _world._world_access.generator.get_height(floori(place.x), floori(place.y)) + 1.1, place.y)


## Der Reihe nach jede Art von Soldat, damit alle Waffen vorkommen.
func _soldier(number: int) -> String:
	var units: Dictionary = _world._units_data
	var kinds: Array = units.keys().filter(func(id: String) -> bool:
		return float(units[id].get("damage", 0.0)) > 0.0 and not bool(units[id].get("leader", false)))
	return kinds[number % kinds.size()]


## Bilder je Sekunde im Mittel (x) und im langsamsten Hundertstel aller Bilder (y). frames: Dauer jedes Bildes in Mikrosekunden.
static func rates(frames: PackedInt64Array) -> Vector2:
	var sorted: PackedInt64Array = frames.duplicate()
	sorted.sort()
	return Vector2(_rate(sorted), _rate(sorted.slice(-ceili(sorted.size() / 100.0))))


static func _rate(frames: PackedInt64Array) -> float:
	var total: int = 0
	for frame: int in frames:
		total += frame
	return frames.size() * 1e6 / maxi(1, total)


## Der Text für die Datei. computer: Zeilen über den PC, z. B. {"Grafikkarte": "…"}.
static func report(scenes: Array[Dictionary], computer: Dictionary) -> String:
	var lines: Array[String] = [GameData.say("%s – LEISTUNGS-PROBE") % Program.title().to_upper(), "", GameData.say("ERGEBNIS: %s") % verdict(scenes), "",
		"%-34s%12s%22s" % [GameData.say("Bilder je Sekunde"), GameData.say("im Mittel"), GameData.say("langsamste Momente")]]
	for scene: Dictionary in scenes:
		lines.append("%-34s%12d%22d" % [scene["title"], roundi(scene["mean"]), roundi(scene["low"])])
	lines.append_array(["", GameData.say("Ab %d Bildern je Sekunde wirkt ein Spiel flüssig, unter %d ruckelt es.") % [SMOOTH, CHOPPY],
		GameData.say("„Langsamste Momente“ ist das langsamste Hundertstel aller Bilder."), "", GameData.say("DIESER PC")])
	for key: String in computer:
		lines.append("%-18s%s" % [GameData.say(key), computer[key]])
	lines.append_array(["", GameData.say("FÜR DIE ENTWICKLUNG"), JSON.stringify(GameData.load_game(GameData.SETTINGS_PATH)["graphics"]),
		GameData.say("Millisekunden je Bild, davon Arbeit der Grafikkarte:")])
	for scene: Dictionary in scenes:
		lines.append("%-34s%12.1f%12.1f" % [scene["title"], 1000.0 / scene["mean"], scene["gpu"]])
	return "\n".join(lines) + "\n"


static func verdict(scenes: Array[Dictionary]) -> String:
	var titles := func(slow: Callable) -> String:
		return ", ".join(scenes.filter(slow).map(func(scene: Dictionary) -> String: return GameData.say("„%s“") % scene["title"]))
	var choppy: String = titles.call(func(scene: Dictionary) -> bool: return roundi(scene["mean"]) < CHOPPY)
	if not choppy.is_empty():
		return GameData.say("Das Spiel ruckelt auf diesem PC bei %s.") % choppy
	var uneven: String = titles.call(func(scene: Dictionary) -> bool: return roundi(scene["mean"]) < SMOOTH or roundi(scene["low"]) < CHOPPY)  # gerundet wie in der Tabelle
	if not uneven.is_empty():
		return GameData.say("Das Spiel läuft auf diesem PC, ist aber nicht ganz flüssig bei %s.") % uneven
	return GameData.say("Das Spiel läuft auf diesem PC flüssig.")


func _computer() -> Dictionary:
	var size: Vector2i = DisplayServer.window_get_size()
	var screen: float = DisplayServer.screen_get_refresh_rate()  # manche Bildschirme verraten es nicht
	return {
		"Grafikkarte": "%s (%s)" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version()],
		"Prozessor": GameData.say("%s, %d Kerne") % [OS.get_processor_name().strip_edges(), OS.get_processor_count()],
		"Arbeitsspeicher": GameData.say("%d GB") % roundi(OS.get_memory_info()["physical"] / 1073741824.0),
		"System": "%s %s" % [OS.get_name(), OS.get_version_alias()],
		"Auflösung": "%d x %d" % [size.x, size.y] + (GameData.say(", der Bildschirm zeigt höchstens %d Bilder je Sekunde") % roundi(screen)
			if is_finite(screen) and screen > 0.0 else ""),
		"Grafik": GameData.say(GameData.load_game(GameData.SETTINGS_PATH)["graphics"]["name"]),
		"Version": Program.shown_version(),
	}


## Schreibt neben das Spiel, damit man die Datei sofort findet; darf es dort nicht schreiben, in den Benutzerordner. Ergebnis: der Pfad.
func _write(text: String) -> String:
	var file_name: String = "Leistung %s.txt" % Time.get_datetime_string_from_system(false, true).left(16).replace(":", ".")
	for folder: String in [OS.get_executable_path().get_base_dir(), OS.get_user_data_dir()]:
		var file := FileAccess.open(folder.path_join(file_name), FileAccess.WRITE)
		if file != null:
			# So zeigt auch ein älterer Windows-Editor Umlaute und Zeilen richtig. Als Text in Anführungszeichen ginge das Zeichen beim Bauen verloren.
			file.store_string(char(0xFEFF) + text.replace("\n", "\r\n"))
			file.close()
			Program.note("Gespeichert: " + file_name)
			return folder.path_join(file_name)
	return ""
