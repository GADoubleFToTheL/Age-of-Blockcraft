extends GdUnitTestSuite
## Einstellungen: Sie überstehen den Neustart, gehen vor den Vorgaben und kommen bei Fenster, Figur und Welt an.

const TEST_PATH: String = "user://test_options.cfg"
const WORLD: PackedScene = preload("res://scenes/world.tscn")

var _real_path: String


func before_test() -> void:
	_real_path = Options.path
	Options.path = TEST_PATH


func after_test() -> void:
	Options._unsaved.clear()
	DirAccess.remove_absolute(TEST_PATH)
	DirAccess.remove_absolute(TEST_PATH + ".tmp")
	Options.path = _real_path
	var settings: Dictionary = GameData.load_game(GameData.SETTINGS_PATH)
	for section: String in ["language", "display", "volume", "graphics"]:
		Options._apply(section, settings)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Das Spiel beenden (dabei schreibt es) und neu starten. Ergebnis: die Einstellungen danach.
func _restart() -> Dictionary:
	for i: int in 2:
		Options.start(get_tree())
		await get_tree().process_frame
		if i == 0:
			Options._node.free()
	assert_dict(Options._unsaved).is_empty()
	return GameData.load_game(GameData.SETTINGS_PATH)


func _press(action: String) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		await get_tree().process_frame


func test_every_value_survives_a_restart() -> void:
	var settings: Dictionary = GameData.load_json(GameData.SETTINGS_PATH)
	var wanted: Dictionary = {}
	for section: String in Options.CHOICES:
		wanted[section] = {}
		for key: String in Options.CHOICES[section]:
			var choice: Variant = Options.CHOICES[section][key]
			var others: Array = choice if choice is Array else [choice["from"], choice["to"]]
			wanted[section][key] = others.filter(func(value: Variant) -> bool: return value != Options._values(settings, section)[key])[0]
			Options.set_value(section, key, wanted[section][key])
	for again: bool in [false, true]:
		if again:  # nur an der Lautstärke gedreht: Früher löschte das alles andere
			wanted["volume"]["music"] = 0.15
			Options.set_value("volume", "music", 0.15)
		settings = await _restart()
		for section: String in wanted:
			for key: String in wanted[section]:
				assert_that(Options._values(settings, section)[key]).override_failure_message("%s/%s ist nach dem Neustart weg" % [section, key]) \
					.is_equal(wanted[section][key])
	var window: Window = get_tree().root
	assert_float(window.content_scale_factor).is_equal_approx(wanted["display"]["ui_scale"], 0.001)
	assert_float(window.scaling_3d_scale).is_equal_approx(wanted["graphics"]["resolution"], 0.001)
	assert_int(window.screen_space_aa).is_equal(Viewport.SCREEN_SPACE_AA_DISABLED)
	assert_int(Engine.max_fps).is_equal(int(wanted["graphics"]["max_fps"]))


func test_an_old_file_with_only_the_volume_still_counts() -> void:
	var old := ConfigFile.new()  # so schrieben es frühere Fassungen
	old.set_value("volume", "effects", 0.4)
	old.set_value("volume", "music", 0.1)
	old.save(TEST_PATH)
	Options.set_value("display", "fov", 65.0)
	var settings: Dictionary = await _restart()
	assert_float(settings["sound"]["effects"]).is_equal(0.4)
	assert_float(settings["sound"]["music"]).is_equal(0.1)
	assert_float(settings["sound"]["master"]).is_equal(1.0)
	assert_float(settings["display"]["fov"]).is_equal(65.0)


func test_a_damaged_file_loses_only_what_is_damaged() -> void:
	FileAccess.open(TEST_PATH, FileAccess.WRITE).store_string("Müll\n[display]\nfov=\"weit\"\nui_scale=7\nfullscreen=\n[volume]\neffects=0.4\n" +
		"musi&%\nmaster=2.0\n[mouse]\nsensitivity=nan\ninvert=true\n[graphics]\npreset=5\nshadows=[\nview_distance=160\n[keys]\njump=\"Strg+x=y\"")
	for again: bool in [false, true]:
		var settings: Dictionary = await _restart()
		assert_float(settings["display"]["fov"]).is_equal(70.0 if not again else 65.0)
		assert_float(settings["display"]["ui_scale"]).is_equal(1.0)
		assert_bool(settings["display"]["fullscreen"]).is_true()
		assert_float(settings["sound"]["effects"]).is_equal(0.4)
		assert_float(settings["sound"]["master"]).is_equal(1.0)
		assert_float(settings["mouse"]["sensitivity"]).is_equal(1.0)
		assert_bool(settings["mouse"]["invert"]).is_true()
		assert_str(settings["graphics"]["shadows"]).is_equal("fine")
		assert_float(settings["graphics"]["view_distance"]).is_equal(160.0)
		Options.set_value("display", "fov", 65.0)
	assert_str(FileAccess.get_file_as_string(TEST_PATH)).contains("[keys]\njump=\"Strg+x=y\"")  # was diese Fassung nicht kennt, bleibt


func test_nothing_is_lost_when_writing_fails() -> void:
	Options.set_value("volume", "music", 0.1)
	assert_bool(Options.save()).is_true()
	DirAccess.rename_absolute(TEST_PATH, TEST_PATH + ".tmp")  # der Strom fiel aus, als Windows die alte Datei schon gelöscht hatte
	assert_float(GameData.load_game(GameData.SETTINGS_PATH)["sound"]["music"]).is_equal(0.1)
	# Die Datei ist da, lässt sich aber nicht lesen (hier: ein Verweis auf eine, die nur Schreiben erlaubt). Ersetzen hieße Werte verlieren.
	var folder: DirAccess = DirAccess.open("user://")
	folder.create_link("/proc/sys/net/ipv4/route/flush", TEST_PATH)
	Options.set_value("display", "fov", 65.0)
	assert_bool(Options.save()).is_false()
	assert_bool(folder.is_link(TEST_PATH)).is_true()
	folder.remove(TEST_PATH)
	Options.path = "user://gibt_es_nicht/options.cfg"  # hierhin lässt sich nichts schreiben
	Options.set_value("display", "fov", 65.0)
	assert_bool(Options.save()).is_false()
	assert_float(GameData.load_game(GameData.SETTINGS_PATH)["display"]["fov"]).is_equal(65.0)  # gilt trotzdem
	Options.path = TEST_PATH
	assert_bool(Options.save()).is_true()  # und kommt nach, sobald es geht
	var settings: Dictionary = await _restart()
	assert_float(settings["display"]["fov"]).is_equal(65.0)
	assert_float(settings["sound"]["music"]).is_equal(0.1)


func test_player_goes_before_preset_and_preset_before_data() -> void:
	var graphics := func() -> Dictionary: return GameData.load_game(GameData.SETTINGS_PATH)["graphics"]
	assert_str(graphics.call()["name"]).is_equal("Mittel")
	Options.set_value("graphics", "max_fps", 60.0)
	assert_str(graphics.call()["preset"]).is_equal("medium")  # die Bildrate gehört zu keiner Stufe
	Options.set_preset("low")
	assert_float(graphics.call()["view_distance"]).is_equal(96.0)
	assert_str(graphics.call()["shadows"]).is_equal("off")
	assert_float(graphics.call()["max_fps"]).is_equal(60.0)
	assert_str(graphics.call()["name"]).is_equal("Niedrig")
	Options.set_value("graphics", "view_distance", 160.0)
	assert_float(graphics.call()["view_distance"]).is_equal(160.0)
	assert_str(graphics.call()["shadows"]).is_equal("off")
	assert_str(graphics.call()["preset"] + graphics.call()["name"]).is_equal("Eigene Werte")
	Options.set_value("graphics", "view_distance", 96.0)  # so steht es in der Stufe: keine Abweichung mehr
	assert_str(graphics.call()["preset"]).is_equal("low")
	Options.set_value("graphics", "smooth", true)
	Options.set_preset("medium")
	assert_that(graphics.call()).is_equal(GameData.load_json(GameData.SETTINGS_PATH)["graphics"].merged({"preset": "medium", "name": "Mittel", "max_fps": 60.0}, true))
	Options.save()
	assert_str(FileAccess.get_file_as_string(TEST_PATH)).is_equal("[graphics]\nmax_fps=60.0")  # nur Abweichungen: Neue Vorgaben kommen so an
	Options.reset("graphics")
	assert_float(graphics.call()["max_fps"]).is_equal(-1.0)


func test_choices_and_presets_fit_the_data() -> void:
	var settings: Dictionary = GameData.load_json(GameData.SETTINGS_PATH)
	for section: String in Options.CHOICES:
		for key: String in Options.CHOICES[section]:
			assert_bool(Options._is_allowed(Options.CHOICES[section][key], Options._values(settings, section)[key])) \
				.override_failure_message("Die Vorgabe für %s/%s steht nicht zur Wahl" % [section, key]).is_true()
	assert_array(settings["graphics_presets"][Options.DEFAULT_PRESET].keys()).is_equal(["name"])
	for id: String in settings["graphics_presets"]:
		var preset: Dictionary = settings["graphics_presets"][id]
		for key: String in preset:
			assert_bool(key == "name" or settings["graphics"].has(key)).override_failure_message("Stufe '%s' nennt '%s', das gibt es nicht" % [id, key]).is_true()
		assert_bool(settings["shadow_levels"].has(preset.get("shadows", settings["graphics"]["shadows"]))).is_true()
		assert_bool(Options.CHOICES["graphics"]["view_distance"].has(preset.get("view_distance", settings["graphics"]["view_distance"]))).is_true()
	for level: String in Options.CHOICES["graphics"]["shadows"]:
		assert_bool(settings["shadow_levels"].has(level)).is_true()
	assert_float(Options.CHOICES["graphics"]["view_distance"].min()).is_greater_equal(settings["village_view_distance"])  # so weit bleiben Dörfer geladen


## Jeder Knopf und jeder Regler tut, was darauf steht: Danach gilt der Wert, und genau ein Knopf der Reihe ist grün.
func test_every_control_changes_its_value() -> void:
	var window: SettingsWindow = auto_free(SettingsWindow.new())
	add_child(window)
	var controls: int = 0
	for page: String in window._pages:
		if page == "controls":  # Tasten umlegen: tests/test_controls.gd
			continue
		window._show_page(page)
		for slider: HSlider in window.find_children("*", "HSlider", true, false):
			for value: float in [slider.min_value, slider.max_value]:
				slider.value = value
				var settings: Dictionary = GameData.load_game(GameData.SETTINGS_PATH)
				for section: String in ["display", "mouse", "sound"]:
					if settings[section].has(slider.name):
						assert_float(settings[section][slider.name] * (1.0 if slider.name == &"fov" else 100.0)).is_equal_approx(value, 0.001)
						controls += 1
		for row: HBoxContainer in window._page.find_children("*", "HBoxContainer", true, false):
			var buttons: Array = row.get_children().filter(func(child: Node) -> bool: return child is Button)
			for button: Button in buttons:
				var before: Dictionary = GameData.load_game(GameData.SETTINGS_PATH)
				var was_on: bool = button.button_pressed
				button.button_pressed = not was_on  # so meldet es ein Klick
				button.pressed.emit()
				assert_array(buttons.filter(func(other: Button) -> bool: return other.button_pressed)).is_equal([button])
				assert_bool(GameData.load_game(GameData.SETTINGS_PATH) == before).is_equal(was_on)
				controls += 1
	assert_int(controls).is_equal(6 * 2 + 2 + 2 + 4 + 2 + 2 + 3 + 4 + 3 + 2 + 3 + 5)


func test_f11_switches_the_button_too() -> void:
	var window: SettingsWindow = auto_free(SettingsWindow.new())
	add_child(window)
	await get_tree().process_frame
	var off: Button = window.find_children("*", "Button", true, false).filter(func(button: Button) -> bool: return button.text == "Aus")[0]
	for wanted: bool in [false, true]:
		await _press("fullscreen")
		assert_bool(GameData.load_game(GameData.SETTINGS_PATH)["display"]["fullscreen"]).is_equal(wanted)
		assert_bool(off.button_pressed).is_equal(not wanted)


## Die Leistungs-Probe sperrt alle Eingaben: Auch F11 stellt mittendrin nichts um.
func test_f11_does_nothing_while_input_is_off() -> void:
	Options.start(get_tree())
	await get_tree().process_frame
	get_viewport().gui_disable_input = true
	await _press("fullscreen")
	get_viewport().gui_disable_input = false
	assert_bool(GameData.load_game(GameData.SETTINGS_PATH)["display"]["fullscreen"]).is_true()
	assert_dict(Options._unsaved).is_empty()


## Einstellungen öffnen sich über dem Esc-Menü: Esc führt dorthin zurück, noch einmal Esc ins Spiel. Ein Wechsel zu einem anderen
## Programm hält das Spiel an, aber nicht beim Laden und nicht hinter „Gewonnen!“.
func test_esc_and_leaving_the_window() -> void:
	GameSession.load_save = false
	var world: Node = auto_free(WORLD.instantiate())
	add_child(world)
	world._terrain.set_process(false)  # hier braucht niemand Boden
	var player: Player = world._player
	var menu: PauseMenu = player._hud.pause_menu
	var leave := func() -> void: get_tree().notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	leave.call()
	assert_bool(get_tree().paused).is_false()  # die Welt lädt noch
	player._ground_loaded = true
	player._set_window(player._hud.end_window, "release_mouse")
	leave.call()
	assert_bool(player._hud.end_window.visible).is_true()
	assert_bool(get_tree().paused).is_false()
	player._set_window(player._hud.research_tree, "research")
	leave.call()
	assert_bool(get_tree().paused and menu.visible).is_true()
	assert_bool(player._hud.research_tree.visible).is_false()
	(menu.find_children("*", "Button", true, false).filter(func(button: Button) -> bool: return button.text == "Einstellungen")[0] as Button).pressed.emit()
	assert_int(menu.find_children("*", "SettingsWindow", true, false).size()).is_equal(1)
	leave.call()
	await _press("release_mouse")
	assert_int(menu.find_children("*", "SettingsWindow", true, false).size()).is_equal(0)
	assert_bool(get_tree().paused and menu.find_children("*", "PanelContainer", true, false)[0].is_visible_in_tree()).is_true()
	await _press("release_mouse")
	assert_bool(get_tree().paused or menu.visible).is_false()


func test_mouse_and_field_of_view_reach_the_player() -> void:
	var player: Player = auto_free((load("res://scenes/player.tscn") as PackedScene).instantiate())
	add_child(player)
	player._items = GameData.load_json(GameData.ITEMS_PATH)
	player.inventory = Inventory.new(player._items, 3, 3)
	player.inventory.add("stone_pickaxe", 1)
	player._update_held()
	var head: Node3D = player.get_node("Head")
	var camera: Camera3D = head.get_node("ShoulderArm/SpringArm3D/Camera3D")
	var motion := InputEventMouseMotion.new()
	motion.screen_relative = Vector2(100, 100)
	Options.set_value("mouse", "sensitivity", 0.5)
	player._look(motion)
	assert_float(rad_to_deg(player.rotation.y)).is_equal_approx(-12.5, 0.01)
	assert_float(rad_to_deg(head.rotation.x)).is_equal_approx(-12.5, 0.01)
	Options.set_value("mouse", "invert", true)
	player._look(motion)
	assert_float(rad_to_deg(player.rotation.y)).is_equal_approx(-25.0, 0.01)
	assert_float(rad_to_deg(head.rotation.x)).is_equal_approx(0.0, 0.01)
	var in_picture := func() -> Vector2:  # -1 bis 1 vom unteren zum oberen Bildrand
		var at: Vector3 = camera.to_local(player._held.global_position)
		return Vector2(at.x, at.y) / -at.z / tan(deg_to_rad(camera.fov / 2.0))
	var usual: Vector2 = in_picture.call()
	for fov: float in [60.0, 90.0]:
		Options.set_value("display", "fov", fov)
		assert_float(camera.fov).is_equal(fov)
		assert_vector(in_picture.call()).is_equal_approx(usual, Vector2.ONE * 0.001)  # das Werkzeug bleibt, wo es war


func test_graphics_reach_the_running_world() -> void:
	GameSession.load_save = false
	Options.set_preset("low")
	var world: Node = auto_free(WORLD.instantiate())
	add_child(world)
	world._terrain.set_process(false)  # hier braucht niemand Boden
	assert_int(world._viewer.view_distance).is_equal(96)
	assert_bool(world._sun.shadow_enabled).is_false()
	assert_bool(BlockLibrary._meshes.get_shader_parameter("bare")).is_true()  # Kronen ohne Blattballen
	var lamp: OmniLight3D = Lights.create(world._buildings_data["hut"]["light"])
	world.add_child(lamp)
	assert_float(lamp.distance_fade_begin + lamp.distance_fade_length).is_equal(80.0)
	Options.set_value("graphics", "shadows", "simple")
	assert_bool(world._sun.shadow_enabled).is_true()
	assert_int(world._sun.directional_shadow_mode).is_equal(DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS)
	assert_float(world._sun.directional_shadow_max_distance).is_equal(80.0)
	Options.set_preset("high")
	assert_int(world._viewer.view_distance).is_equal(160)
	assert_bool(BlockLibrary._meshes.get_shader_parameter("bare")).is_false()
	assert_float(lamp.distance_fade_begin + lamp.distance_fade_length).is_equal(160.0)  # auch, was schon steht
	assert_float(world._environment.fog_depth_end).is_between(160 * 0.9, 160.0)
	assert_bool(world._environment.fog_enabled).is_true()
	assert_int(world._sun.directional_shadow_mode).is_equal(DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS)
	assert_int(world._terrain.max_view_distance).is_equal(512)  # sonst fehlt der Karte Gelände
	var root: Window = get_tree().root
	assert_int(root.screen_space_aa).is_equal(Viewport.SCREEN_SPACE_AA_SMAA)
	assert_int(root.msaa_3d).is_equal(Viewport.MSAA_DISABLED)  # zeichnet helle Linien an jede Blockkante


## Der Regler „Helligkeit“ macht nur das Dunkle heller, und zwar sofort: Im Esc-Menü steht die Uhr still. Die Karte ist nachts ohnehin heller.
func test_brightness_reaches_the_night() -> void:
	GameSession.load_save = false
	var world: Node = auto_free(WORLD.instantiate())
	add_child(world)
	world._terrain.set_process(false)  # hier braucht niemand Boden
	var clock: Daylight = world._daylight
	clock.set_process(false)
	for case: Array in [[0.35, 1.0, 1.0], [0.86, 1.5, 1.5 * float(clock._data["map_night"])]]:  # Uhrzeit, Bild der Figur, Karte
		Options.reset("display")
		clock.hold(case[0])
		clock._process(1.0)  # so lange blendet es höchstens über
		assert_float(world._environment.tonemap_exposure).is_equal(1.0)
		Options.set_value("display", "night_brightness", 1.5)
		assert_float(world._environment.tonemap_exposure).is_equal_approx(case[1], 0.001)
		world._player._set_map_view(true)
		clock._apply()
		assert_float(get_viewport().get_camera_3d().environment.tonemap_exposure).is_equal_approx(case[2], 0.001)
		world._player._set_map_view(false)
