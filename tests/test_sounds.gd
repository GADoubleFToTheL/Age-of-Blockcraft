extends GdUnitTestSuite
## Töne: Dateien und Namen passen zusammen, Hörweite, Mindestabstand, Lautstärke-Regler, und jede Handlung klingt.

const TEST_OPTIONS: String = "user://test_options.cfg"
const WORLD: PackedScene = preload("res://scenes/world.tscn")

var _data: Dictionary
var _real_options: String
var _node: Sounds
var _begun: Array = []  ## Namen aller Töne in der Reihenfolge, in der sie begannen (_heard)


func before_test() -> void:
	_data = GameData.load_json(GameData.SOUNDS_PATH)
	_real_options = Options.path
	Options.path = TEST_OPTIONS
	_node = Sounds._get_node()
	await get_tree().process_frame  # er hängt erst nach diesem Bild im Baum
	_node.child_entered_tree.connect(_note)
	_heard()


func after_test() -> void:
	_node.child_entered_tree.disconnect(_note)
	Options._unsaved.clear()
	DirAccess.remove_absolute(TEST_OPTIONS)
	Options.path = _real_options
	Sounds.load_volumes(GameData.load_json(GameData.SETTINGS_PATH)["sound"])


func _players() -> Array:
	return _node.get_children().filter(func(n: Node) -> bool: return n != _node._music and n != _node._pause)


func _note(player: Node) -> void:
	_begun.append(str(_node._streams.find_key(player.get("stream"))))


## Was seit dem letzten Aufruf erklungen ist (Namen aus sounds.json), auch wenn es schon verklungen ist. Danach darf alles sofort wieder klingen.
func _heard() -> Array:
	var names: Array = _begun.duplicate()
	_begun.clear()
	for child: Node in _players():
		child.free()
	_node._last.clear()
	return names


func _press(action: String) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		await get_tree().process_frame


func test_every_file_exists() -> void:
	for id: String in _data:
		assert_array(_data[id].get("files", [])).override_failure_message("'%s' hat keine Dateien" % id).is_not_empty()
		for file: String in _data[id].get("files", []):
			assert_bool(ResourceLoader.exists(Sounds.path_of(file))).override_failure_message("'%s' fehlt" % file).is_true()
			if ResourceLoader.exists(Sounds.path_of(file)) and (load(Sounds.path_of(file)) as AudioStream).get_length() < 5.0:
				assert_str(Sounds.path_of(file)).ends_with(".wav")  # OGG startet zu langsam für alles, was oft zu hören ist
	for track: String in GameData.load_json(GameData.SETTINGS_PATH)["sound"]["music_tracks"]:
		assert_bool(ResourceLoader.exists(Sounds.MUSIC_DIR + track + ".ogg")).override_failure_message("'%s.ogg' fehlt" % track).is_true()


## Alle Namen, die Code und Daten nennen, stehen in sounds.json.
func test_every_file_names_its_source() -> void:
	var list: String = FileAccess.get_file_as_string("res://assets/sounds/quellen.txt")
	for folder: String in ["res://assets/sounds/", "res://assets/music/"]:
		for file: String in DirAccess.get_files_at(folder):
			if file.get_extension() in ["ogg", "wav"]:
				assert_bool(("\n%s " % file.get_basename()) in list).override_failure_message(file + " fehlt in assets/sounds/quellen.txt").is_true()


func test_every_named_sound_exists() -> void:
	var names: Array[String] = ["click", "won", "lost"]
	var quoted := RegEx.create_from_string("\"([a-z_]+)\"")
	for folder: String in DirAccess.get_directories_at("res://scripts"):
		for file: String in DirAccess.get_files_at("res://scripts/" + folder):
			if file.ends_with(".gd"):
				for line: String in FileAccess.get_file_as_string("res://scripts/%s/%s" % [folder, file]).split("\n"):
					if (line.contains("Sounds.at(") or line.contains("Sounds.ui(")) and not line.contains("of_block") and not line.contains("\"sound\""):
						for found: RegExMatch in quoted.search_all(line):
							names.append(found.get_string(1))
	assert_int(names.size()).is_greater(15)  # sonst sucht der Test ins Leere
	var blocks: Dictionary = GameData.load_json(GameData.BLOCKS_PATH)
	for block_id: String in blocks:
		if block_id == "water":
			continue  # baut niemand ab, waten und nachlaufen steht im Code
		assert_bool(blocks[block_id].has("sound")).override_failure_message("Block '%s' hat keinen Ton" % block_id).is_true()
		for kind: String in ["hit", "break", "place", "step"]:
			names.append(Sounds.of_block(kind, blocks[block_id]))
	for building: Dictionary in GameData.load_json(GameData.BUILDINGS_PATH).values():
		if building.has("recipe"):
			names.append(String(building.get("sound", "fehlt")))
	for item: Dictionary in GameData.load_json(GameData.ITEMS_PATH).values():
		if item.get("equipment", {}).has("ranged"):
			names.append(String(item["equipment"]["ranged"].get("sound", "fehlt")))
	for unit: Dictionary in GameData.load_json(GameData.UNITS_PATH).values():
		if unit.has("ranged"):
			names.append(String(unit["ranged"].get("sound", "fehlt")))
	var named := RegEx.create_from_string("\"(?:sound|lands|draw|strike)\": \"([a-z_]+)\"")
	for path: String in [GameData.ITEMS_PATH, GameData.UNITS_PATH, GameData.CLASSES_PATH]:
		for found: RegExMatch in named.search_all(FileAccess.get_file_as_string(path)):
			names.append(found.get_string(1))
	for id: String in names:
		assert_bool(_data.has(id)).override_failure_message("Ton '%s' fehlt in sounds.json" % id).is_true()


func test_block_names_its_material() -> void:
	assert_str(Sounds.of_block("hit", {"sound": "wood"})).is_equal("hit_wood")
	assert_str(Sounds.of_block("step", {"hardness": 1.0})).is_equal("step_stone")  # ohne Angabe wie Stein
	assert_str(Sounds.of_block("step", {})).is_empty()  # Luft


## Was oft kommt oder zählt, klingt nicht jedes Mal gleich, und die eigene Figur hat eine eigene Stimme.
func test_often_heard_sounds_vary() -> void:
	var least: Dictionary = {"bow": 3, "furnace": 3, "mill": 3, "craft": 3, "break_leaves": 3, "rocket": 3, "strike": 4,
		"crossbow": 3, "cannon": 3, "gate": 3, "trade": 3, "pain": 4, "unit_died": 4, "player_pain": 4, "player_died": 4}
	for id: String in least:
		assert_int((_data[id]["files"] as Array).size()).override_failure_message("%s: zu wenig Fassungen" % id).is_greater_equal(least[id])
	for own: String in ["player_pain", "player_died"]:
		for other: String in ["pain", "unit_died"]:
			assert_array(_data[own]["files"]).not_contains(_data[other]["files"])


## Fenster, Esc-Menü und Karte gehen hörbar auf und zu, der Bogen spannt sich nach dem Schuss von selbst.
func test_windows_map_and_bow_answer() -> void:
	GameSession.load_save = false
	var world: Node = auto_free(WORLD.instantiate())
	add_child(world)
	world._terrain.set_process(false)  # hier braucht niemand Boden
	await get_tree().process_frame
	for step: Array in [["inventory", "bag_open"], ["inventory", "bag_close"], ["research", "book_open"], ["release_mouse", "book_close"],
			["release_mouse", "book_open"], ["release_mouse", "book_close"], ["map_view", "map_open"], ["map_view", "map_close"]]:
		_heard()
		await _press(step[0])
		assert_array(_heard()).override_failure_message("%s: nicht %s" % step).contains([step[1]])
	Controls.rebind("inventory", MOUSE_BUTTON_XBUTTON1)  # auf der Maus geht das Fenster einen anderen Weg zu (Player._input)
	for sound: String in ["bag_open", "bag_close"]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_XBUTTON1
		click.pressed = true
		Input.parse_input_event(click)
		await get_tree().process_frame
		assert_array(_heard()).override_failure_message("Inventar auf der Maustaste: nicht " + sound).contains([sound])
	Controls.apply({})
	var player: Player = world._player
	player._build_mode.set_active(true)
	var ability := InputEventAction.new()
	ability.action = "ability_1"
	ability.pressed = true
	player._handle_ability_input(ability)
	assert_array(_heard()).contains(["denied"])  # beim Bauen gehen Fähigkeiten nicht, und das hört man
	player._interaction._place_selected()
	assert_array(_heard()).contains(["denied"])
	player._build_mode.set_active(false)
	player.inventory.select(range(9).filter(func(i: int) -> bool: return player.inventory.get_slot(i).is_empty())[0])
	player._interaction._place_selected()
	assert_array(_heard()).contains(["denied"])  # mit leerer Hand auch
	player.inventory.add("bow", 1)
	player.inventory.select(range(9).filter(func(i: int) -> bool: return player.inventory.get_slot(i).get("item") == "bow")[0])
	_heard()
	player._interaction._charge = 0.0
	player._interaction._process(0.3)
	assert_array(_heard()).not_contains(["bow_draw"])
	player._interaction._process(0.1)
	assert_array(_heard()).contains(["bow_draw"])


## Springen und Aufkommen; ein tiefer Fall klingt schwerer, eine Stufe hinunter nur wie ein Schritt.
func test_jumping_and_landing_answer() -> void:
	var player: Player = auto_free(load("res://scenes/player.tscn").instantiate())
	add_child(player)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE  # die Figur fängt die Maus ein; andere Tests brauchen sie frei
	player.village = Village.new(5)
	player.hero = Hero.new(GameData.load_json(GameData.CLASSES_PATH), "", {})
	player.abilities.setup(player)
	player._ground_loaded = true
	var floor_body: StaticBody3D = auto_free(StaticBody3D.new())
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(20, 1, 20)
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	add_child(floor_body)
	for i: int in 5:
		await get_tree().physics_frame
	_heard()
	Input.action_press("jump")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release("jump")
	assert_array(_heard()).is_equal(["jump"])
	for case: Array in [[INF, ["step_wood", "land"]], [6.0, ["step_wood", "land_hard"]], [0.9, []]]:
		if case[0] != INF:
			player.global_position.y = case[0]
		var heard: Array = []
		for i: int in 100:
			await get_tree().physics_frame
			heard += _heard()  # gleich mitschreiben: Ein Schritt ist schon verklungen, bevor die 100 Bilder um sind
		assert_array(heard).is_equal(case[1])


func test_inventory_answers() -> void:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var inventory := Inventory.new(items, 2, 2)
	inventory.add("log", 1)
	inventory.add("iron_armor", 1)
	var window: InventoryWindow = auto_free(InventoryWindow.new())
	window.setup(inventory, items)
	window.setup_crafting({"planks": {"pattern": ["L"], "key": {"L": "log"}, "result": {"item": "planks", "count": 4}}}, {}, null)
	window.open()
	_heard()
	for step: Array in [[3, []], [0, ["item_take"]], [Inventory.ARMOR, ["denied"]], [Inventory.GRID, ["item_put"]], [InventoryWindow.RESULT, ["craft"]],
			[InventoryWindow.RESULT, ["denied"]], [3, ["item_put"]], [1, ["item_take"]], [Inventory.ARMOR, ["armor"]]]:
		window.click_slot(step[0])
		assert_array(_heard()).override_failure_message("Feld %d: nicht %s" % step).is_equal(step[1])


## Ein Treffer klingt nach Aufprall und Stimme, ein Tod nur nach Tod; der Pfeil im Boden steckt hörbar. „Geht nicht“ kommt beim Halten nur einmal.
func test_fighting_answers() -> void:
	var camera: Camera3D = auto_free(Camera3D.new())
	add_child(camera)
	camera.make_current()
	var unit: Villager = auto_free(load("res://scenes/units/villager.tscn").instantiate())
	add_child(unit)
	unit.setup({"health": 10.0, "jobs": {}}, "", null, Village.new(5))
	unit.take_damage(1.0)
	assert_array(_heard()).is_equal(["hurt", "pain"])
	unit.take_damage(100.0)
	assert_array(_heard()).is_equal(["unit_died"])
	Arrow.create(self, Vector3.ZERO, Vector3.FORWARD, 1.0, {"lands": "arrow_hit"}, null, null)._land(null)
	assert_array(_heard()).is_equal(["arrow_hit"])
	var player: Player = auto_free(load("res://scenes/player.tscn").instantiate())
	add_child(player)
	player.set_physics_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.village = Village.new(5)
	player.inventory = Inventory.new({}, 3, 3)
	player.health = 10.0
	_heard()
	player.take_damage(1.0)
	assert_array(_heard()).is_equal(["player_hurt", "player_pain"])
	player.take_damage(100.0)
	assert_array(_heard()).is_equal(["player_died"])
	Input.action_press("mine")
	player._interaction._refuse("Inventar voll")
	assert_array(_heard()).is_equal(["denied"])
	player._interaction._refuse("Inventar voll")
	assert_array(_heard()).is_empty()
	Input.action_release("mine")


## Jede Eingabe steht hier mit ihrem Ton oder als stumm. Kommt eine neue dazu, fällt dieser Test: Dann braucht auch sie eine Antwort.
func test_every_input_has_an_answer() -> void:
	const SILENT: Array[String] = ["toggle_view", "fullscreen", "map_zoom_in", "map_zoom_out", "map_rotate_left", "map_rotate_right"]  # alles nur Ansicht
	var answers: Dictionary = {"jump": "jump", "mine": "swing", "place": "place_stone", "release_mouse": "book_open", "inventory": "bag_open",
		"inventory_select": "item_take", "inventory_one": "item_take", "build": "book_open", "map_view": "map_open", "map_select": "selected",
		"map_command": "order", "follow": "order", "research": "book_open", "interact": "book_open", "magic": "book_open", "class_tree": "book_open",
		"attack_target": "order_attack", "release_units": "order", "store_group": "order", "rotate_building": "click",
		"hotbar_next": "hotbar", "hotbar_prev": "hotbar"}
	for i: int in range(1, 10):
		answers["hotbar_%d" % i] = "hotbar"
	for side: String in ["forward", "back", "left", "right"]:
		answers["move_" + side] = "step_earth"
	for i: int in range(1, 4):
		answers["ability_%d" % i] = "not_ready"  # sonst der Ton der Fähigkeit aus classes.json
	for action: StringName in InputMap.get_actions():
		if not action.begins_with("ui_") and not action in SILENT:
			assert_bool(_data.has(answers.get(String(action), ""))).override_failure_message("%s bleibt stumm" % action).is_true()


## Setzen klingt nach Aufsetzen, nicht nach Zerbrechen: eigene Dateien, und nicht jedes Mal dieselbe.
func test_placing_has_its_own_files() -> void:
	for id: String in _data:
		if id.begins_with("break_"):
			var files: Array = _data[id.replace("break_", "place_")]["files"]
			assert_int(files.size()).override_failure_message("%s: nur eine Fassung" % id).is_greater(1)
			for file: String in files:
				assert_array(_data[id]["files"]).not_contains([file])


## Die Reihenfolge der Lautheit misst tools/messen/ton.gd, hier nur, dass der Mischton nie bis zum Anschlag geht.
func test_mix_stays_below_the_limit() -> void:
	var limiter := AudioServer.get_bus_effect(0, 0) as AudioEffectHardLimiter
	assert_float(limiter.ceiling_db).is_less(-1.0)


func test_only_near_sounds_play() -> void:
	var camera: Camera3D = auto_free(Camera3D.new())
	add_child(camera)
	camera.make_current()
	assert_bool(Sounds.at("hit_stone", Vector3(float(_data["hit_stone"]["range"]) + 1.0, 0, 0))).is_false()  # Splitter fliegen nur zu einem Ton
	assert_array(_players()).is_empty()
	assert_bool(Sounds.at("hit_stone", Vector3(3, 0, 0))).is_true()
	assert_array(_players()).has_size(1)
	var player: AudioStreamPlayer3D = _players()[0]
	assert_that(player.global_position).is_equal(Vector3(3, 0, 0))
	assert_float(player.max_distance).is_equal(float(_data["hit_stone"]["range"]))
	assert_bool(player.playing).is_true()
	assert_str(player.bus).is_equal("Effects")
	assert_float(player.volume_db).is_equal_approx(float(_data["hit_stone"]["volume"]), 0.001)
	assert_float(player.max_db).is_equal_approx(float(_data["hit_stone"]["volume"]), 0.001)
	assert_float(player.attenuation_filter_cutoff_hz).is_equal(20500.0)  # sonst klingt alles in der Welt dumpf
	assert_int(player.process_mode).is_equal(Node.PROCESS_MODE_PAUSABLE)
	assert_bool(Sounds.at("hit_stone", Vector3(3, 0, 0))).is_false()
	assert_array(_players()).has_size(1)  # zu früh nach dem letzten
	assert_bool(Sounds.at("", Vector3.ZERO)).is_false()
	assert_array(_players()).has_size(1)
	assert_bool(Sounds.ui("hit_stone")).is_true()  # der eigene Schlag kommt trotzdem
	assert_bool(Sounds.ui("hit_stone")).is_false()
	player.finished.emit()
	assert_bool(player.is_queued_for_deletion()).is_true()  # sonst wäre die Welt nach 32 Tönen stumm


## Die Entfernung zählt ab dem Kopf der Figur, nicht ab der Kamera, die in der Außensicht dahinter steht.
func test_distance_counts_from_the_ears() -> void:
	var camera: Camera3D = auto_free(Camera3D.new())
	add_child(camera)
	camera.make_current()
	var ears: AudioListener3D = auto_free(AudioListener3D.new())
	add_child(ears)
	ears.make_current()
	ears.global_position = Vector3(100, 0, 0)
	Sounds.at("hit_stone", Vector3.ZERO)
	assert_array(_players()).is_empty()
	Sounds.at("hit_stone", Vector3(97, 0, 0))
	assert_array(_players()).has_size(1)


## Aus der Karte reicht jeder Ton weiter, dafür hämmern weniger zugleich.
func test_from_the_map_you_hear_farther_but_less_hammering() -> void:
	var ears: AudioListener3D = auto_free(AudioListener3D.new())
	ears.add_to_group(Sounds.MAP_EARS)
	add_child(ears)
	ears.make_current()
	var reach: float = float(_data["hit_stone"]["range"]) * _node._map_range
	Sounds.at("hit_stone", Vector3(reach + 1.0, 0, 0))
	assert_array(_players()).is_empty()
	for i: int in 40:
		Sounds.at("hit_stone", Vector3(reach - 1.0, 0, 0), RefCounted.new())
	assert_array(_players()).has_size(4)
	assert_float((_players()[0] as AudioStreamPlayer3D).max_distance).is_equal(reach)
	Sounds.at("explosion", Vector3.ZERO)  # Wichtiges kommt trotzdem durch
	assert_array(_players()).has_size(5)


func test_never_more_than_the_allowed_number() -> void:
	var camera: Camera3D = auto_free(Camera3D.new())
	add_child(camera)
	camera.make_current()
	for i: int in _node._voices * 2:
		_node._last.clear()
		Sounds.at("hurt", Vector3.ZERO)
	assert_int(_node.get_child_count()).is_equal(_node._voices)


## Viel Hämmern belegt nicht alle Plätze: für Wichtiges bleibt etwas frei.
func test_work_leaves_room_for_other_sounds() -> void:
	var camera: Camera3D = auto_free(Camera3D.new())
	add_child(camera)
	camera.make_current()
	for i: int in _node._voices * 2:
		_node._last.clear()
		Sounds.at("hit_wood", Vector3.ZERO)
	var busy: int = _players().size()
	assert_int(_node.get_child_count()).is_equal(int(_data["hit_wood"]["voices"]))
	Sounds.at("explosion", Vector3.ZERO)
	Sounds.ui("hit_wood")  # der eigene Schlag, auch neben zwanzig Leuten bei der Arbeit
	assert_array(_players()).has_size(busy + 2)


## Schuss einer Einheit und eigener Schuss kurz nacheinander: beide sind zu hören, dazu die Explosion.
func test_shots_and_explosions_are_heard() -> void:
	var camera: Camera3D = auto_free(Camera3D.new())
	add_child(camera)
	camera.make_current()
	var root: Node3D = auto_free(Node3D.new())
	add_child(root)
	var target: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	root.add_child(target)
	Arrow.shoot(root, Vector3.ONE, target, 1.0, {"sound": "bow"}, null)
	Arrow.fire(root, Vector3.ZERO, Vector3.FORWARD, 1.0, {"sound": "bow"}, null, null, null)
	Explosion.blast(Vector3.ZERO, 1.0, {}, null, null, null)
	var heard: Array = _players().map(func(p: Node) -> AudioStream: return p.get("stream"))
	assert_array(heard).has_size(3)
	assert_that(heard[0]).is_same(_node._streams["bow"])
	assert_that(heard[1]).is_same(_node._streams["bow"])
	assert_bool(_players()[1] is AudioStreamPlayer).is_true()
	assert_that(heard[2]).is_same(_node._streams["explosion"])


func test_gap_counts_for_each_source() -> void:
	assert_bool(_node._is_due("hit_stone", self, 0.3, 1000)).is_true()
	assert_bool(_node._is_due("hit_stone", self, 0.3, 1200)).is_false()
	assert_bool(_node._is_due("hit_stone", _node, 0.3, 1200)).is_true()  # ein anderer hämmert auch
	assert_bool(_node._is_due("hit_wood", self, 0.3, 1200)).is_true()
	assert_bool(_node._is_due("hit_stone", self, 0.3, 1300)).is_true()


func test_every_button_clicks_once() -> void:
	var button: Button = auto_free(Button.new())
	add_child(button)
	remove_child(button)
	add_child(button)  # umgehängt: darf nicht doppelt klicken
	assert_int(button.pressed.get_connections().size()).is_equal(1)
	button.pressed.emit()
	assert_array(_players()).has_size(1)
	assert_that((_players()[0] as AudioStreamPlayer).stream).is_same(_node._streams["click"])


func test_volume_is_remembered() -> void:
	var usual: Dictionary = GameData.load_json(GameData.SETTINGS_PATH)["sound"]
	Options.set_value("volume", "music", 0.0)
	assert_float(Sounds.volume("music")).is_equal_approx(0.0, 0.001)
	assert_bool(Options.save()).is_true()
	for kind: String in Sounds.BUSES:
		Sounds.set_volume(kind, 0.5)
	Sounds.load_volumes(GameData.load_game(GameData.SETTINGS_PATH)["sound"])  # wie beim nächsten Start
	assert_float(Sounds.volume("music")).is_equal_approx(0.0, 0.001)
	assert_float(Sounds.volume("effects")).is_equal_approx(usual["effects"], 0.01)  # nichts gemerkt: Vorgabe
	assert_float(Sounds.volume("master")).is_equal_approx(usual["master"], 0.01)


## „Gesamt“ ist der Hauptkanal, und über den läuft alles.
func test_master_volume_silences_everything() -> void:
	Options.set_value("volume", "master", 0.0)
	assert_float(AudioServer.get_bus_volume_linear(0)).is_equal(0.0)
	assert_int(AudioServer.bus_count).is_equal(Sounds.BUSES.size())
	for bus: int in range(1, AudioServer.bus_count):
		assert_bool(String(AudioServer.get_bus_send(bus)) in ["", "Master"]).is_true()  # leer = Hauptkanal


## Mindestens 27 Minuten ruhige Musik, und jedes Stück lässt sich laden.
func test_calm_music_lasts() -> void:
	var seconds: float = 0.0
	for track: String in _node._tracks[_node._music]:
		seconds += (load(Sounds.MUSIC_DIR + track + ".ogg") as AudioStream).get_length()
	assert_float(seconds).is_greater_equal(27.0 * 60.0)


func test_every_track_comes_before_one_repeats() -> void:
	for player: AudioStreamPlayer in [_node._battle, _node._music]:
		var count: int = _node._tracks[player].size()
		assert_int(count).is_greater(2)
		_node._waiting.clear()
		var last: String = player.get_meta("track", "")
		for bag: int in 40:
			var heard: Dictionary = {}
			for i: int in count:
				_node._next_track(player)
				var track: String = player.get_meta("track")
				assert_str(track).override_failure_message("%s lief zweimal hintereinander" % track).is_not_equal(last)
				heard[track] = true
				last = track
			assert_int(heard.size()).is_equal(count)
	_node._battle.stop()
	Sounds.ui("won")
	assert_bool(_node._music.playing).is_false()  # Siegesmelodie: die Musik schweigt
	assert_bool(_node._pause.is_stopped()).is_false()
	_node._pause.stop()


func test_music_goes_on_after_the_pause() -> void:
	_node._music.stop()
	_node._pause.stop()
	Sounds.start_music()
	await get_tree().process_frame
	assert_bool(_node._music.playing).is_true()
	assert_str(_node._music.bus).is_equal("Music")
	Sounds.ui("won")  # auch im allerersten Stück: die volle Pause, sonst liefe Musik über die Siegesmelodie
	assert_float(_node._pause.time_left).is_greater(30.0)
	_node._pause.stop()
	_node._pause.timeout.emit()
	assert_bool(_node._music.playing).is_true()
	_node._music.stop()
	_node._music.finished.emit()
	assert_bool(_node._pause.is_stopped()).is_false()
	_node._pause.stop()


## Kampfmusik: ein naher Treffer beginnt sie, auch etwas weiter weg hält er sie am Laufen, 30 Sekunden nach dem letzten ist es wieder ruhig.
## Beim Überblenden (2 Sekunden) bleibt beides zusammen gleich laut.
func test_battle_music_after_a_hit() -> void:
	var camera: Camera3D = auto_free(Camera3D.new())
	add_child(camera)
	camera.make_current()
	_node.set_process(false)  # die Zeit läuft hier von Hand
	_node._music.stop()
	Sounds.start_music()
	await get_tree().process_frame
	_node._process(2.0)
	Sounds.battle(Vector3(50, 0, 0))  # ein Scharmützel weit weg
	_node._process(1.0)
	assert_bool(_node._battle.playing).is_false()
	Sounds.battle(Vector3(10, 0, 0))
	for i: int in 19:
		_node._process(0.1)
		var together: float = 0.0
		for player: AudioStreamPlayer in [_node._music, _node._battle]:
			assert_bool(player.playing).is_true()
			together += (player.volume_linear / db_to_linear(player.get_meta("volume"))) ** 2.0
		assert_float(together).is_equal_approx(1.0, 0.01)
	_node._process(0.2)
	assert_bool(_node._music.playing).is_false()
	assert_float(_node._battle.volume_db).is_equal_approx(_node._battle.get_meta("volume"), 0.01)
	_node._process(20.0)
	Sounds.battle(Vector3(50, 0, 0))
	_node._process(29.0)
	assert_bool(_node._battle.playing).is_true()
	get_tree().paused = true
	_node._process(60.0)  # im Esc-Menü steht der Kampf still
	get_tree().paused = false
	assert_bool(_node._battle.playing).is_true()
	assert_bool(_node._music.playing).is_false()
	_node._process(1.1)
	assert_bool(_node._music.playing).is_true()
	_node._process(1.5)
	assert_bool(_node._battle.playing).is_false()
	Sounds.battle(Vector3(50, 0, 0))
	_node._process(0.1)
	assert_bool(_node._battle.playing).is_false()  # jetzt gilt wieder die engere Schwelle
	Sounds.battle(Vector3(10, 0, 0))
	_node._process(0.1)
	Sounds.ui("won")
	Sounds.battle(Vector3(10, 0, 0))  # der Kampf geht weiter, die Siegesmelodie hat Vorrang
	_node._process(0.1)
	assert_bool(_node._battle.playing or _node._music.playing).is_false()
	_node._pause.stop()
	_node.set_process(true)


## Es zählt, wer getroffen wird: die Figur, eigene Leute und Gebäude, oder ein Gegner durch die Figur. Kämpfen nur die eigenen Leute, noch nicht.
func test_which_hits_start_the_battle_music() -> void:
	var player: Player = auto_free(load("res://scenes/player.tscn").instantiate())
	add_child(player)
	player.set_physics_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.inventory = Inventory.new({}, 3, 3)
	player.village = Village.new(5)
	player.health = 100.0
	var foes := Village.new(5)
	foes.is_foe = true
	var unit := func(village: Village) -> Villager:
		var one: Villager = auto_free(load("res://scenes/units/villager.tscn").instantiate())
		add_child(one)
		one.setup({"health": 100.0, "jobs": {}}, "", null, village)
		return one
	var own: Villager = unit.call(player.village)
	var foe: Villager = unit.call(foes)
	var house := func(village: Village) -> Building:
		var one: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
		add_child(one)
		one.setup("hut", GameData.load_json(GameData.BUILDINGS_PATH)["hut"], Vector3i.ZERO, false, village)
		return one
	for case: Array in [[player, foe, true], [own, foe, true], [house.call(player.village), foe, true], [foe, player, true],
			[house.call(foes), player, true], [foe, own, false], [house.call(foes), own, false]]:
		_node._battle_left = 0.0
		case[0].take_damage(1.0, case[1])
		assert_bool(_node._battle_left > 0.0).override_failure_message("%s getroffen von %s" % [case[0], case[1]]).is_equal(case[2])
	Sounds.start_music()  # zurück zum Startbildschirm: Der Kampf ist vorbei
	assert_float(_node._battle_left).is_equal(0.0)


## Die Schleifen der Umgebung laufen ohne Ende über den Regler „Geräusche“, wechseln weich und zählen nicht als Töne.
func test_surroundings_fade_into_each_other() -> void:
	assert_array(_node._loops.keys()).contains(["outside", "underground", "village", "night"])
	_node.set_process(false)  # die Zeit läuft hier von Hand
	for player: AudioStreamPlayer in _node._loops.values():
		assert_bool((player.stream as AudioStreamOggVorbis).loop).is_true()
		assert_str(player.bus).is_equal("Effects")
		assert_int(player.process_mode).is_equal(Node.PROCESS_MODE_PAUSABLE)  # die Welt schweigt im Esc-Menü
	Sounds.surround("outside")
	_node._process(5.0)
	Sounds.surround("village")
	for i: int in 10:
		_node._process(0.2)
		var together: float = 0.0
		for id: String in ["outside", "village"]:
			assert_bool(_node._loops[id].playing).is_true()
			together += (_node._loops[id].volume_linear / db_to_linear(_data[id]["volume"])) ** 2.0
		assert_float(together).is_equal_approx(1.0, 0.01)
	_node._process(2.0)
	assert_array(_node._loops.keys().filter(func(id: String) -> bool: return _node._loops[id].playing)).is_equal(["village"])
	assert_array(_players()).is_empty()
	Sounds.surround("")  # auf dem Startbildschirm
	_node._process(5.0)
	assert_bool(_node._loops["village"].playing).is_false()
	_node.set_process(true)


## Unter Tage, nahe am Dorf oder draußen, nachts mit Grillen: Es zählt, wo man hört. Am Rand bleibt es, wie es war.
func test_where_you_listen_decides_the_surroundings() -> void:
	GameSession.load_save = false
	var world: Node = auto_free(WORLD.instantiate())
	add_child(world)
	world._terrain.set_process(false)  # hier braucht niemand Boden
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var player: Player = world._player
	player.set_physics_process(false)
	var height: int = world._world_access.generator.get_height(0, 0)
	var house: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	world.add_child(house)
	house.setup("hut", GameData.load_json(GameData.BUILDINGS_PATH)["hut"], Vector3i(300, height, 0), false, world._village)
	world._village.buildings.append(house)
	# Tiefe des Ohrs unter der Oberfläche, Abstand zum Haus, was vorher war, was es jetzt ist
	for case: Array in [[-1.6, 200, "", "outside"], [0.4, 200, "outside", "outside"], [1.4, 200, "outside", "outside"], [2.4, 200, "outside", "underground"],
			[1.4, 200, "underground", "underground"], [0.4, 200, "underground", "outside"], [-1.6, 10, "outside", "village"], [-1.6, 20, "outside", "outside"],
			[-1.6, 20, "village", "village"], [-1.6, 30, "village", "outside"], [4.0, 10, "village", "underground"]]:
		house.origin.x = case[1]
		world._around = case[2]
		player._place_head(Vector3(0.5, height + 1.0 - case[0] - player._eye_height, 0.5))
		assert_str(world._surroundings()).override_failure_message("%s: nicht %s, sondern %s" % [case, case[3], world._surroundings()]).is_equal(case[3])
	world._daylight.hold(0.86)
	for case: Array in [[-1.6, 200, "night"], [-1.6, 10, "village"], [4.0, 200, "underground"]]:  # die Grillen zirpen nur draußen
		house.origin.x = case[1]
		player._place_head(Vector3(0.5, height + 1.0 - case[0] - player._eye_height, 0.5))
		assert_str(world._surroundings()).is_equal(case[2])
	world._around = "underground"
	player._set_map_view(true)  # die Figur steht im Stollen, gehört wird über der Bildmitte, auch wenn deren Ohr noch im Schacht hängt
	assert_str(world._surroundings()).is_not_equal("underground")
	world._player._map_view.global_position.y = height - 5.0
	assert_str(world._surroundings()).is_not_equal("underground")


func test_settings_sliders_change_the_volume() -> void:
	var window: SettingsWindow = auto_free(SettingsWindow.new())
	add_child(window)
	for kind: String in Sounds.BUSES:
		var slider: HSlider = window.find_child(kind, true, false)
		assert_float(slider.value).is_equal_approx(Sounds.volume(kind) * 100.0, 0.1)
		slider.value = 25.0
		assert_float(Sounds.volume(kind)).is_equal_approx(0.25, 0.01)
		_node._last.clear()
		slider.drag_ended.emit(true)  # losgelassen: So laut ist es jetzt. Die Musik hört man auch so
		assert_int(_players().size()).is_equal(1 if kind == "master" else 2)
	assert_bool(Options.save()).is_true()
	assert_bool(FileAccess.file_exists(TEST_OPTIONS)).is_true()
