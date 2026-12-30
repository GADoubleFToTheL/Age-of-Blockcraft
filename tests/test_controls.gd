extends GdUnitTestSuite
## Seite „Steuerung“: Jede Eingabe steht darauf, mit der Taste, auf der sie wirklich liegt. Umlegen wirkt sofort, überall und nach dem
## Neustart, und nichts bleibt dabei ohne Taste.

const Pseudo := preload("res://tests/pseudo_translation.gd")
const TEST_PATH: String = "user://test_controls.cfg"
const SCOPES: Array = ["everywhere", "figure", "map", "inventory"]
## So sähe eine Taste in einem Text aus, die der Spieler umlegen kann. Esc und F11 sind fest und dürfen dastehen.
const NAMED_KEY: String = "\\b(Tab|Leertaste|Umschalt|Strg|Mausrad|W A S D)\\b|(?i:linke|rechte|mittlere) Maustaste|\\bTaste [A-Z]\\b|\\([A-Z]\\)" \
	+ "|(?<![\\w{])[A-Z](?=: |/[A-Z]|/Esc| oder Esc| drücken)"

var _window: SettingsWindow
var _real_path: String


func before_test() -> void:
	_real_path = Options.path
	Options.path = TEST_PATH
	Options.start(get_tree())
	await get_tree().process_frame
	_window = auto_free(SettingsWindow.new())
	_window.theme = WindowFrame.look()
	add_child(_window)
	_window._show_page("controls")
	await get_tree().process_frame


func after_test() -> void:
	Options._unsaved.clear()
	DirAccess.remove_absolute(TEST_PATH)
	Options.path = _real_path
	Controls.apply({})
	Pseudo.speak("de")


## Die Eingaben des Spiels, ohne die von Godot mitgebrachten.
func _inputs() -> PackedStringArray:
	var project := ConfigFile.new()
	project.load("res://project.godot")
	return project.get_section_keys("input")


func _key(action: String) -> Control:
	return _window._page.find_child(action, true, false)


## Eine Taste oder Maustaste drücken und loslassen, wie vom Betriebssystem. at: wo die Maus dabei steht.
func _press(code: int, at: Control = null, double: bool = false) -> void:
	for pressed: bool in [true, false]:
		var event: InputEvent = InputEventMouseButton.new() if code < KEY_SPACE else InputEventKey.new()
		event.set("button_index" if code < KEY_SPACE else "physical_keycode", code)
		event.set("pressed", pressed)
		if at != null:
			event.set("position", get_viewport().get_final_transform() * at.get_global_rect().get_center())
			event.set("double_click", double and pressed)
		Input.parse_input_event(event)
		await get_tree().process_frame


## Legt eine Eingabe um, wie der Spieler: Klick auf ihre Taste, dann die neue. Ergebnis: der Satz unten im Fenster.
func _move(action: String, code: int) -> String:
	await _press(MOUSE_BUTTON_LEFT, _key(action))
	assert_str(_window._waiting).is_equal(action)
	await _press(code)
	return _window._frame.foot.text


## Löst diese Taste die Eingabe aus?
func _reaches(code: int, action: String) -> bool:
	var event: InputEvent = InputEventMouseButton.new() if code < KEY_SPACE else InputEventKey.new()
	event.set("button_index" if code < KEY_SPACE else "physical_keycode", code)
	return InputMap.event_is_action(event, action)


func test_every_input_is_on_the_page() -> void:
	assert_int(_inputs().size()).is_greater(40)
	var expected: Dictionary = {"inventory": "I", "jump": "Leertaste", "map_view": "Tab", "mine": "Linke Maustaste", "map_zoom_in": "Mausrad hoch",
		"hotbar_9": "9", "release_mouse": "Esc", "fullscreen": "F11"}
	for action: String in _inputs():
		assert_int(_window._page.find_children(action, "Control", true, false).size()).override_failure_message(
			"'%s' steht nicht genau einmal auf der Seite „Steuerung“" % action).is_equal(1)
		assert_str(_key(action).text).is_equal(expected.get(action, Controls.text_of(action)))
		assert_bool(_key(action) is Button).is_equal(not Controls.is_fixed(action))


func test_the_data_fits_the_inputs(language: String, _test_parameters := [["de"], ["en"]]) -> void:
	Pseudo.speak(language)
	var look: Theme = WindowFrame.look()
	var width := func(text: String) -> float: return look.get_font("font", "Button").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, look.default_font_size).x
	var names: Array = []
	for action: String in Controls.actions():
		var entry: Dictionary = Controls.actions()[action]
		assert_bool(entry.has("text") or _inputs().has(action)).override_failure_message("'%s' gibt es in project.godot nicht" % action).is_true()
		assert_bool(SCOPES.has(entry.get("scope")) or not _inputs().has(action)).override_failure_message("'%s' gilt nirgends" % action).is_true()
		assert_float(width.call(entry["name"])).override_failure_message("'%s' ist zu lang für die Seite" % entry["name"]).is_less_equal(SettingsWindow.ACTION_WIDTH)
		assert_array(names).not_contains([entry["name"]])
		names.append(entry["name"])
	for action: String in _inputs():
		assert_bool(Controls._is_key(Controls.default_of(action))).is_true()
		assert_bool(Controls.is_double(action)).override_failure_message("'%s' teilt sich die Taste mit einer anderen Eingabe" % action).is_false()
	names.clear()
	for key: String in Controls._read("keys"):
		var entry: Dictionary = Controls._read("keys")[key]
		assert_array(names).not_contains([entry.get("short", entry["name"])])
		names.append(entry.get("short", entry["name"]))
		assert_float(width.call(entry["name"])).is_less_equal(SettingsWindow.KEY_SIZE.x - 8.0)
		assert_float(width.call(entry.get("short", entry["name"]))).override_failure_message("'%s' passt nicht ins Kästchen einer Fähigkeit" % key) \
			.is_less_equal(ItemSlot.SLOT_SIZE.x - 8.0)


func test_a_new_key_survives_the_restart() -> void:
	await _press(MOUSE_BUTTON_LEFT, _key("inventory"))
	assert_str(_key("inventory").text).is_equal("Taste drücken …")
	assert_bool(_key("inventory").button_pressed).is_true()
	assert_float(_key("research").modulate.a).is_less(1.0)
	await _press(KEY_J)
	assert_str(_window._frame.foot.text).is_equal("Inventar liegt jetzt auf J.")
	assert_str(_key("inventory").text).is_equal("J")
	assert_bool(_key("inventory").button_pressed).is_false()
	assert_float(_key("research").modulate.a).is_equal(1.0)
	Options._node.free()  # das Spiel beenden, dabei schreibt es
	assert_str(FileAccess.get_file_as_string(TEST_PATH)).is_equal("[keys]\ninventory=74")
	InputMap.load_from_project_settings()
	assert_bool(_reaches(KEY_I, "inventory")).is_true()
	Options.start(get_tree())
	await get_tree().process_frame
	assert_bool(_reaches(KEY_J, "inventory")).is_true()
	assert_bool(_reaches(KEY_I, "inventory")).is_false()


func test_a_taken_key_is_swapped() -> void:
	assert_str(await _move("inventory", KEY_R)).is_equal("Inventar liegt jetzt auf R, Forschung dafür auf I.")
	assert_str(_key("inventory").text + _key("research").text).is_equal("RI")
	assert_bool(_reaches(KEY_R, "inventory") and _reaches(KEY_I, "research")).is_true()
	assert_bool(_reaches(KEY_I, "inventory") or _reaches(KEY_R, "research")).is_false()
	# Q dreht die Karte und löst eine Fähigkeit aus. Was überall gilt, tauscht mit beiden.
	assert_str(await _move("magic", KEY_Q)).is_equal("Magie liegt jetzt auf Q, Fähigkeit 1 und Links drehen dafür auf M.")
	# In Figur und Karte darf dieselbe Taste Verschiedenes tun: hier tauscht niemand.
	assert_str(await _move("map_rotate_right", KEY_F)).is_equal("Rechts drehen liegt jetzt auf F.")
	assert_str(await _move("follow", MOUSE_BUTTON_MIDDLE)).is_equal("Folgen an/aus liegt jetzt auf der mittleren Maustaste.")
	assert_str(await _move("jump", KEY_SHIFT)).is_equal("Springen liegt jetzt auf Umschalt.")
	for action: String in _inputs():
		assert_bool(Controls.is_double(action)).is_false()
	Options.save()
	assert_str(FileAccess.get_file_as_string(TEST_PATH)).contains("research=73")


func test_what_does_not_work_changes_nothing() -> void:
	for attempt: Array in [["inventory", KEY_F11, "Vollbild liegt fest auf F11. Nimm eine andere Taste."],
			["research", MOUSE_BUTTON_RIGHT, "Ein Stück nehmen liegt fest auf der rechten Maustaste. Nimm eine andere Taste."],
			["jump", MOUSE_BUTTON_WHEEL_UP, "Das Mausrad geht hier nicht: Diese Taste muss man halten können."],
			["build", KEY_META, "Diese Taste gehört Windows. Nimm eine andere."],
			["build", KEY_UNKNOWN, "Diese Taste kennt das Spiel nicht. Nimm eine andere."],
			["build", KEY_VOLUMEUP, "Diese Taste kennt das Spiel nicht. Nimm eine andere."],
			["map_rotate_left", KEY_R, "Auf R liegt schon Forschung. Lege zuerst Forschung um."],  # Forschung auf Q träfe Fähigkeit 1
			["hotbar_next", KEY_SPACE, "Auf der Leertaste liegt schon Springen. Lege zuerst Springen um."]]:  # das Mausrad kann man nicht halten
		assert_str(await _move(attempt[0], attempt[1])).is_equal(attempt[2])
		assert_str(_window._waiting).is_equal(attempt[0])  # die nächste Taste zählt wieder
		assert_dict(Options._unsaved).is_empty()
		await _press(KEY_ESCAPE)
		assert_str(_window._waiting).is_empty()
	assert_bool(GameData.load_game(GameData.SETTINGS_PATH)["display"]["fullscreen"]).is_true()  # F11 schaltete dabei nicht um
	assert_bool(_window.is_queued_for_deletion()).is_false()  # Esc schloss nur das Warten
	await _press(KEY_ESCAPE)
	assert_bool(is_instance_valid(_window)).is_false()


func test_clicks_while_a_key_waits() -> void:
	await _press(MOUSE_BUTTON_LEFT, _key("inventory"))
	await _press(MOUSE_BUTTON_LEFT, _key("inventory"), true)  # ein Doppelklick: Die linke Maustaste war nicht gemeint
	assert_str(_window._waiting).is_equal("inventory")
	await _press(MOUSE_BUTTON_LEFT, _key("research"))  # daneben: Ab jetzt wartet diese
	assert_str(_window._waiting).is_equal("research")
	await _press(MOUSE_BUTTON_LEFT, _window._frame.tabs["graphics"])
	assert_str(_window._waiting + _window._shown).is_equal("graphics")
	_window._show_page("controls")
	assert_dict(Options._unsaved).is_empty()
	await get_tree().process_frame
	await _press(MOUSE_BUTTON_LEFT, _key("follow"))
	await _press(MOUSE_BUTTON_LEFT, _key("follow"))
	assert_str(_window._frame.foot.text).is_equal("Folgen an/aus liegt jetzt auf der linken Maustaste, Abbauen und schlagen dafür auf F.")


## Alt+Tab, während eine Taste wartet: Alt war nicht gemeint. Allein gedrückt und losgelassen zählt es.
func test_leaving_the_game_while_a_key_waits() -> void:
	await _press(MOUSE_BUTTON_LEFT, _key("inventory"))
	var alt := InputEventKey.new()
	alt.physical_keycode = KEY_ALT
	alt.pressed = true
	Input.parse_input_event(alt)
	await get_tree().process_frame
	assert_str(_window._waiting).is_equal("inventory")
	_window.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_str(_window._waiting).is_empty()
	await _press(KEY_ALT)
	assert_dict(Options._unsaved).is_empty()
	assert_str(await _move("inventory", KEY_ALT)).is_equal("Inventar liegt jetzt auf Alt.")


## Zurückgetauscht: Nichts Eigenes bleibt gespeichert. Und die Leertaste ist gedrückt, während sie die Eingabe wechselt: Käme ihr Loslassen bei
## „Vorwärts“ nicht mehr an, liefe die Figur danach von selbst.
func test_swapping_back_leaves_nothing_behind() -> void:
	assert_str(await _move("jump", KEY_W)).is_equal("Springen liegt jetzt auf W, Vorwärts dafür auf der Leertaste.")
	assert_str(await _move("jump", KEY_SPACE)).is_equal("Springen liegt jetzt auf der Leertaste, Vorwärts dafür auf W.")
	for action: String in _inputs():
		assert_bool(Input.is_action_pressed(action)).override_failure_message("'%s' bleibt gedrückt" % action).is_false()
	Options.save()
	assert_str(FileAccess.get_file_as_string(TEST_PATH)).is_equal("[keys]")


func test_reset_brings_all_keys_back() -> void:
	await _move("inventory", KEY_R)
	await _move("jump", KEY_CTRL)
	Options.set_value("mouse", "invert", true)
	var reset: Button = _window.find_children("*", "Button", true, false).filter(func(button: Button) -> bool: return button.text == "Vorgabe wiederherstellen")[0]
	await _press(MOUSE_BUTTON_LEFT, reset)
	assert_str(_window._frame.foot.text).is_equal("Alle Tasten sind wieder wie am Anfang.")
	for action: String in _inputs():
		assert_int(Controls.code_of(action)).is_equal(Controls.default_of(action))
	assert_str(_key("inventory").text + _key("jump").text).is_equal("ILeertaste")
	Options.save()
	assert_str(FileAccess.get_file_as_string(TEST_PATH)).is_equal("[keys]\n[mouse]\ninvert=true")


## Eine Datei von Hand oder aus einer anderen Fassung: Unsinn, Unbekanntes und Festes zählt nicht, der Rest gilt.
func test_a_damaged_file_loses_only_what_is_damaged() -> void:
	FileAccess.open(TEST_PATH, FileAccess.WRITE).store_string("[keys]\ninventory=\"Strg+7\"\nresearch=\nmagic=5000\nbuild=-4\nfollow=33554506\n" +
		"jump=4\nfullscreen=74\nclass_tree=4194305\nmap_move=74\nstore_group=74\ninteract=74\nability_2=81")
	Options._apply("keys", {})
	for action: String in _inputs():
		var expected: int = {"interact": KEY_J, "ability_2": KEY_Q}.get(action, Controls.default_of(action))
		assert_int(Controls.code_of(action)).override_failure_message("'%s' liegt falsch" % action).is_equal(expected)
	_window._refresh({})
	assert_str(_key("ability_1").text + _key("ability_2").text + _key("map_rotate_left").text).is_equal("Q (doppelt)Q (doppelt)Q")
	assert_str(await _move("ability_1", KEY_C)).is_equal("Fähigkeit 1 liegt jetzt auf C.")
	assert_str(_key("ability_1").text + _key("ability_2").text).is_equal("CQ")


func test_fill_puts_the_keys_in() -> void:
	assert_str(Controls.fill("{interact}: {places} Leute, {map_zoom_in}/{map_zoom_out}: zoomen")).is_equal("E: {places} Leute, Mausrad: zoomen")
	Controls.rebind("map_zoom_in", MOUSE_BUTTON_WHEEL_DOWN)
	Controls.rebind("interact", KEY_KP_7)
	assert_str(Controls.fill("{interact}: öffnen, {map_zoom_in}/{map_zoom_out}: zoomen, {map_move}")).is_equal("Num 7: öffnen, Mausrad: zoomen, wie Laufen")
	assert_str(Controls.text_of("interact", "short") + Controls.text_of("jump", "short")).is_equal("N7Leer")
	Options.set_keys({"move_forward": KEY_UP, "move_left": KEY_LEFT, "move_back": KEY_DOWN, "move_right": KEY_RIGHT})
	assert_str(Controls.fill("{move_forward}/{move_left}/{move_back}/{move_right}: verschieben")).is_equal("Pfeiltasten: verschieben")


## Auf dem Bild sind Tasten gezeichnet. Was sie sonst hervorhebt, fällt dabei weg: Klammern, der Doppelpunkt und der Strich dazwischen.
func test_drawn_keys_are_cut_out_of_the_text() -> void:
	for case: Array in [["{interact}: öffnen", [["", "E"], " öffnen"]], ["Klassenpunkt ({class_tree})", ["Klassenpunkt ", ["", "K"]]],
			["Baue etwas [{build}].", ["Baue etwas ", ["", "B"], "."]], ["{move_forward}/{move_left}: gehen", [["", "W"], ["", "A"], " gehen"]],
			["Lauf mit [{move_forward}] [{move_left}].", ["Lauf mit ", ["", "W"], ["", "A"], "."]],
			["{map_zoom_in}/{map_zoom_out}: zoomen", [["mouse_wheel", "Mausrad"], " zoomen"]], ["{mine}: schlagen", [["mouse_left", "Linke Maustaste"], " schlagen"]],
			["Nichts (gar nichts): hier", ["Nichts (gar nichts): hier"]]]:
		var pieces: Array = KeyText.pieces(Controls.fill(case[0], true)).map(func(piece: Variant) -> Variant: return piece if piece is String else Array(piece))
		assert_array(pieces).is_equal(case[1])
	var words: KeyText = auto_free(KeyText.new())
	add_child(words)
	words.say("Gebaut mit [{build}]\nund weiter")  # Meldungen der Welt brechen manchmal selbst um
	assert_int(words._lines.get_line_count()).is_equal(2)
	words.centered = true
	words.max_width = 400.0
	words.say("Ein Hinweis, der nur um ein einziges kurzes Wort zu lang ist für eine Zeile")
	assert_int(words._lines.get_line_count()).is_equal(2)
	assert_float(words._lines.get_line_width(1)).is_greater(words._lines.get_line_width(0) * 0.6)  # die Zeilen sind etwa gleich lang
	words.say("Donaudampfschifffahrtsgesellschaft".repeat(3))  # ein Wort, das nirgends umbricht: Es steht auf einer Zeile, und es geht weiter
	assert_int(words._lines.get_line_count()).is_equal(1)
	assert_float(words._lines.width).is_greater(0.0)


## Mitten im Spiel umgelegt: Die neue Taste wirkt, die alte nicht, und alles, was gerade dasteht oder danach aufgeht, nennt die neue.
func test_the_running_game_follows() -> void:
	_window.hide()  # hinter einem Fenster wartete die Meldung
	GameSession.load_save = false
	GameSession.class_id = "mage"
	var world: Node = auto_free((load("res://scenes/world.tscn") as PackedScene).instantiate())
	add_child(world)
	GameSession.class_id = ""
	world._terrain.set_process(false)  # hier braucht niemand Boden
	var player: Player = world._player
	var hud: Hud = player._hud
	player.hero.gain("milestone", 1000.0)
	await await_idle_frame()  # die Zeile zur neuen Stufe kommt am Ende des Bildes
	hud.show_interact_hint("{interact}: Werkbank benutzen")
	hud.show_hint(player._map_view.release(), 99.0)
	for change: Array in [["interact", KEY_J], ["class_tree", KEY_U], ["map_view", KEY_O], ["ability_2", MOUSE_BUTTON_MIDDLE], ["inventory", KEY_N],
			["research", KEY_H], ["magic", KEY_L], ["mine", KEY_CTRL], ["build", KEY_P]]:
		assert_str(Controls.rebind(change[0], change[1])).contains(" liegt jetzt auf ")
	assert_str(hud._interact_hint.text).is_equal("J: Werkbank benutzen")
	assert_str(hud._hint.text).is_equal("Niemand ausgewählt – in der Kartenansicht (O) auswählen")
	assert_str(hud._level_cloth.text).ends_with("Klassenpunkt (U)")
	assert_str(hud._hero_bar._free_key.text).is_equal("U")
	assert_array(hud._hero_bar.skills.find_children("*", "AbilitySlot", true, false).map(func(slot: AbilitySlot) -> String: return slot._key.text)).is_equal(["Q", "M3", "T"])
	hud.show_hint(player.abilities.use(2))
	assert_str(hud._hint.text).ends_with("(U)")
	var recipes: Dictionary = GameData.load_json(GameData.RECIPES_PATH)
	assert_bool(recipes.values().any(func(recipe: Dictionary) -> bool:
		return Crafting.problem(recipe, "", null, GameData.load_json(GameData.BUILDINGS_PATH)).ends_with("Bauen: O, öffnen: J"))).is_true()
	for entry: Array in [[hud.research_tree, "H oder Esc"], [hud.magic_tree, "L oder Esc"], [hud.class_tree, "U oder Esc"], [hud.convert_window, "J oder Esc"],
			[hud.enchant_window, "J oder Esc"], [hud.train_window, "J oder Esc"], [hud.stock_window, "J oder Esc"], [hud.inventory_window, "N oder Esc"]]:
		entry[0].open()
		assert_bool(entry[0].find_children("*", "KeyText", true, false).any(func(line: KeyText) -> bool: return line.text.contains(entry[1]))) \
			.override_failure_message("%s nennt nicht '%s'" % [entry[0].name, entry[1]]).is_true()
		entry[0].close()
	assert_str(hud.class_tree._keys["frost_ring"].text).is_equal("M3")
	player._build_mode.active = true
	player._build_mode._process(0.0)
	assert_str(hud._hint.text).contains("– Strg: bauen, Z: drehen, P/Esc: abbrechen")
	player._build_mode.set_active(false)
	player._ground_loaded = true
	_window.queue_free()
	await _press(KEY_I)
	assert_object(player._window).is_null()
	await _press(KEY_N)
	assert_object(player._window).is_same(hud.inventory_window)
	await _press(KEY_N)
	assert_object(player._window).is_null()
	# Reiter im Tuch der Forschung: Die andere Seite geht auf, und ihre eigene Taste schließt sie. „Ziele“ hat keine, dort ist es Esc.
	await _press(KEY_H)
	assert_object(player._window).is_same(hud.research_tree)
	for page: Array in [[hud.research_tree, "class_tree", hud.class_tree, KEY_U], [hud.research_tree, "magic", hud.magic_tree, KEY_L],
			[hud.magic_tree, "goals", player._goals, KEY_ESCAPE], [player._goals, "class_tree", hud.class_tree, KEY_U]]:
		player._set_window(page[0], "research")
		var tab: Array = page[0]._frame.head.find_children("*", "Button", true, false).filter(func(one: Button) -> bool: return one.text == ResearchTree.PAGES[page[1]])
		(tab[0] as Button).pressed.emit()
		assert_object(player._window).is_same(page[2])
		assert_array([page[0].visible, page[2].visible]).is_equal([false, true])
		await _press(page[3])
		assert_object(player._window).is_null()
	# Auf jeder anderen Seite springt eine Taste auf ihre.
	player._show_page("goals")
	for page: Array in [[KEY_H, hud.research_tree], [KEY_L, hud.magic_tree], [KEY_U, hud.class_tree], [KEY_H, hud.research_tree], [KEY_H, null]]:
		await _press(page[0])
		assert_object(player._window).is_same(page[1])
	# Taste eines Fensters auf der Maus: Der Klick schließt es auch dann, wenn er mitten hineingeht. Rechts bedient Inventar und Lager.
	Controls.rebind("inventory", MOUSE_BUTTON_XBUTTON1)
	Controls.rebind("interact", MOUSE_BUTTON_RIGHT)
	for change: Array in [[hud.inventory_window, "inventory", MOUSE_BUTTON_XBUTTON1, true], [hud.train_window, "interact", MOUSE_BUTTON_RIGHT, true],
			[hud.stock_window, "interact", MOUSE_BUTTON_RIGHT, false], [hud.inventory_window, "interact", MOUSE_BUTTON_RIGHT, false]]:
		player._set_window(change[0], change[1])
		await get_tree().process_frame
		await _press(change[2], change[0])
		assert_bool(player._window == null).override_failure_message("%s, Taste auf %s" % [change[0].name, Controls.name_of(change[2])]).is_equal(change[3])
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Kein Text auf dem Bildschirm nennt eine Taste, die der Spieler umlegen kann: Dafür gibt es Platzhalter wie {interact}.
func test_no_text_names_a_fixed_key() -> void:
	var named: RegEx = RegEx.create_from_string(NAMED_KEY)
	for old: String in ["B/Esc", "E: %s benutzen", "erst im Klassenbaum lernen (K)", "Neuer Klassenpunkt (Taste K)", "Q/E: drehen", " (Tab, dann Leiste unten)",
			"linke Maustaste darauf halten", "E oder Esc: schließen"]:
		assert_object(named.search(old)).override_failure_message("Das Muster übersieht: " + old).is_not_null()
	var texts: RegEx = RegEx.create_from_string("\"(?:[^\"\\\\]|\\\\.)*\"|#.*")  # Texte und, damit sie nicht mitzählen, Kommentare
	var found: int = 0
	for folder: String in ["scripts", "scenes", "data"]:
		for file: String in _files_in("res://" + folder):
			if file in ["res://scripts/ui/controls.gd", GameData.CONTROLS_PATH]:  # hier stehen die Namen der Tasten
				continue
			for line: String in FileAccess.get_file_as_string(file).split("\n"):
				for text: RegExMatch in texts.search_all(line):
					found += 1
					assert_bool(text.get_string().begins_with("#") or named.search(text.get_string()) == null).override_failure_message(
						"%s nennt eine feste Taste: %s" % [file, text.get_string()]).is_true()
	assert_int(found).is_greater(5000)


func _files_in(folder: String) -> PackedStringArray:
	var files: PackedStringArray = []
	for file: String in DirAccess.get_files_at(folder):
		if file.get_extension() in ["gd", "tscn", "json"]:
			files.append(folder.path_join(file))
	for inner: String in DirAccess.get_directories_at(folder):
		files.append_array(_files_in(folder.path_join(inner)))
	return files
