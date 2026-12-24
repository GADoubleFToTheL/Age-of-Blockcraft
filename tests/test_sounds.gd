extends GdUnitTestSuite
## Töne: Dateien und Namen passen zusammen, Hörweite, Mindestabstand, Lautstärke-Regler, Klick der Knöpfe.

const TEST_OPTIONS: String = "user://test_options.cfg"

var _data: Dictionary
var _real_options: String
var _node: Sounds


func before_test() -> void:
	_data = GameData.load_json(GameData.SOUNDS_PATH)
	_real_options = Options.path
	Options.path = TEST_OPTIONS
	_node = Sounds._get_node()
	await get_tree().process_frame  # er hängt erst nach diesem Bild im Baum
	for child: Node in _players():
		child.free()
	_node._last.clear()


func after_test() -> void:
	Options._unsaved.clear()
	DirAccess.remove_absolute(TEST_OPTIONS)
	Options.path = _real_options
	Sounds.load_volumes(GameData.load_json(GameData.SETTINGS_PATH)["sound"])


func _players() -> Array:
	return _node.get_children().filter(func(n: Node) -> bool: return n != _node._music and n != _node._pause)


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
	for id: String in names:
		assert_bool(_data.has(id)).override_failure_message("Ton '%s' fehlt in sounds.json" % id).is_true()


func test_block_names_its_material() -> void:
	assert_str(Sounds.of_block("hit", {"sound": "wood"})).is_equal("hit_wood")
	assert_str(Sounds.of_block("step", {"hardness": 1.0})).is_equal("step_stone")  # ohne Angabe wie Stein
	assert_str(Sounds.of_block("step", {})).is_empty()  # Luft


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
	Sounds.at("hit_stone", Vector3(float(_data["hit_stone"]["range"]) + 1.0, 0, 0))
	assert_array(_players()).is_empty()
	Sounds.at("hit_stone", Vector3(3, 0, 0))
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
	Sounds.at("hit_stone", Vector3(3, 0, 0))
	assert_array(_players()).has_size(1)  # zu früh nach dem letzten
	Sounds.at("", Vector3.ZERO)
	assert_array(_players()).has_size(1)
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
	assert_array(_players()).has_size(busy + 1)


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
	Explosion.blast(root, Vector3.ZERO, 1.0, {}, null, null, null)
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


func test_every_track_comes_before_one_repeats() -> void:
	_node._tracks = []
	var heard: Dictionary = {}
	for i: int in _node._all_tracks.size():
		_node._next_track()
		heard[_node._music.stream] = true
	assert_int(heard.size()).is_equal(_node._all_tracks.size())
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
