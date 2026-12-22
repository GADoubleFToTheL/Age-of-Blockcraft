extends GdUnitTestSuite
## Töne: Dateien und Namen passen zusammen, Hörweite, Mindestabstand, Lautstärke-Regler, Klick der Knöpfe.

const TEST_OPTIONS: String = "user://test_options.cfg"

var _data: Dictionary
var _real_options: String
var _node: Sounds


func before_test() -> void:
	_data = GameData.load_json(GameData.SOUNDS_PATH)
	_real_options = Sounds.options_path
	_node = Sounds._get_node()
	await get_tree().process_frame  # er hängt erst nach diesem Bild im Baum
	for child: Node in _players():
		child.free()
	_node._last.clear()


func after_test() -> void:
	Sounds.options_path = _real_options
	DirAccess.remove_absolute(TEST_OPTIONS)
	Sounds.load_volumes({"effects": 0.8, "music": 0.4})


func _players() -> Array:
	return _node.get_children().filter(func(n: Node) -> bool: return n != _node._music and n != _node._pause)


func test_every_file_exists() -> void:
	for id: String in _data:
		assert_array(_data[id].get("files", [])).override_failure_message("'%s' hat keine Dateien" % id).is_not_empty()
		for file: String in _data[id].get("files", []):
			assert_bool(ResourceLoader.exists(Sounds.SOUND_DIR + file + ".ogg")).override_failure_message("'%s.ogg' fehlt" % file).is_true()
	for track: String in GameData.load_json(GameData.SETTINGS_PATH)["sound"]["music_tracks"]:
		assert_bool(ResourceLoader.exists(Sounds.MUSIC_DIR + track + ".ogg")).override_failure_message("'%s.ogg' fehlt" % track).is_true()


## Alle Namen, die Code und Daten nennen, stehen in sounds.json.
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
		for kind: String in ["hit", "break", "step"]:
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
	Sounds.at("hit_stone", Vector3(3, 0, 0))
	assert_array(_players()).has_size(1)  # zu früh nach dem letzten
	Sounds.at("", Vector3.ZERO)
	assert_array(_players()).has_size(1)


func test_never_more_than_the_allowed_number() -> void:
	var camera: Camera3D = auto_free(Camera3D.new())
	add_child(camera)
	camera.make_current()
	for i: int in _node._voices * 2:
		_node._last.clear()
		Sounds.at("hurt", Vector3.ZERO)
	assert_int(_node.get_child_count()).is_equal(_node._voices)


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
	Sounds.options_path = TEST_OPTIONS
	Sounds.load_volumes({"effects": 0.7, "music": 0.2})  # noch nichts gemerkt: Vorgabe
	assert_float(Sounds.volume("effects")).is_equal_approx(0.7, 0.01)
	Sounds.set_volume("music", 0.0)
	Sounds.save_volumes()
	Sounds.load_volumes({"effects": 1.0, "music": 1.0})
	assert_float(Sounds.volume("effects")).is_equal_approx(0.7, 0.01)
	assert_float(Sounds.volume("music")).is_equal_approx(0.0, 0.001)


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


func test_pause_menu_sliders_change_the_volume() -> void:
	Sounds.options_path = TEST_OPTIONS
	var menu: PauseMenu = auto_free(PauseMenu.new())
	add_child(menu)
	var slider: HSlider = menu.find_child("music", true, false)
	slider.value = 0.25
	assert_float(Sounds.volume("music")).is_equal_approx(0.25, 0.01)
	menu.close()
	assert_bool(FileAccess.file_exists(TEST_OPTIONS)).is_true()
