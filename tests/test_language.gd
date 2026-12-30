extends GdUnitTestSuite
## Sprachen: Die englische Tabelle passt zum Spiel, kein Text geht an ihr vorbei, und umstellen lässt es sich beliebig oft. Ob auch auf
## Englisch alles ins Bild, auf jede Kachel und in jeden Kasten passt, prüfen die anderen Reihen (["en"]), ob die Schriften alle Zeichen haben, test_theme.

const Pseudo := preload("res://tests/pseudo_translation.gd")
const TEST_PATH: String = "user://test_language.cfg"
const PART: String = "user://test_part.po"

var _real_path: String
var _pc: String = Options._system


func before_test() -> void:
	_real_path = Options.path
	Options.path = TEST_PATH
	SaveGame.dir = "user://test_saves_none"


func after_test() -> void:
	Options._unsaved.clear()
	for file: String in [TEST_PATH, PART]:
		DirAccess.remove_absolute(file)
	Options.path = _real_path
	Options._system = _pc
	SaveGame.dir = "user://saves"
	Pseudo.speak("de")


## Was tools/texte.py dazu sagt; leer, wenn es nichts auszusetzen hat.
func _tool(args: Array[String]) -> String:
	var output: Array = []
	var code: int = OS.execute("python3", [ProjectSettings.globalize_path("res://tools/texte.py")] + args, output, true)
	return "" if code == 0 else "tools/texte.py, Rückgabe %d: %s" % [code, "".join(output)]


## Jeder Text aus data/, scenes/ und scripts/ steht genau einmal darin, und was schon übersetzt ist, hat dieselben Platzhalter.
func test_the_table_fits_the_game() -> void:
	assert_str(_tool(["--pruefen"])).is_empty()


func test_every_text_is_translated() -> void:
	assert_str(_tool(["--fertig"])).is_empty()


func test_the_tool_finds_each_mistake() -> void:
	var mistakes: Array = [["Stufe %d", "Level", "müssen dieselben sein"], ["%s und %s", "%s and %d", "müssen dieselben sein"],
		["{release_mouse}: schließen", "{release_mause}: close", "die Platzhalter in Klammern"], [" und ", "and", "Leerzeichen am Anfang"],
		["Zurück", "Zurück", "da steht noch Deutsch"], ["Gibt es nicht", "Nowhere", "gibt es im Spiel nicht"], ["Kein Platz (%d von %d)", "No room: %d of %d", "Dort trennt das Spiel"],
		["Herstellen", "Crafting Table", "bitte anders"], ["Holz", "Sand", "ist zugleich ein deutscher Schlüssel"]]
	var good: String = "msgid \"Speichern\"\nmsgstr \"Save\"\n\nmsgid \"Sand\"\nmsgstr \"Silt\"\n\n"
	FileAccess.open(PART, FileAccess.WRITE).store_string(good)
	assert_str(_tool(["--pruefen", ProjectSettings.globalize_path(PART)])).is_empty()
	var content: String = good + good + "msgctxt \"Kurzname\"\nmsgid \"Leer\"\nmsgstr \"Spacebar\"\n\n"
	for row: Array in mistakes:
		content += "msgid \"%s\"\nmsgstr \"%s\"\n\n" % row.slice(0, 2)
	FileAccess.open(PART, FileAccess.WRITE).store_string(content)
	var said: String = _tool(["--pruefen", ProjectSettings.globalize_path(PART)])
	for expected: String in mistakes.map(func(row: Array) -> String: return row[2]) + ["steht doppelt da: „Sand“", "sonst passt es nicht ins Kästchen"]:
		assert_str(said).contains(expected)
	assert_str(said).contains("%d Fehler" % (mistakes.size() + 3))  # „Speichern“ und „Sand“ stehen doppelt da


func test_the_pseudo_translation_keeps_the_gaps() -> void:
	assert_str(Pseudo.of("Kein Platz (%d von %d) – {places} zu 100 %%\n$1")).is_equal("[Kéêíîn Pláâtz (%d vóôn %d) – {places} zúû 100 %%\n$1]")
	assert_str(Pseudo.of(" und ")).is_equal(" [úûnd] ")
	assert_str(Pseudo.of("%s · %d")).is_equal("%s · %d")
	assert_str(Pseudo.leak("[Láâgéêr] · E: [Kríîéêgéêr, Stúûféê [zwóôéêlf]] 12/30 (II)")).is_empty()
	for wrong: String in ["Lager", "[Láâgéêr] frei", "[Láâgéêr Stein]", "12 Blöcke"]:
		assert_str(Pseudo.leak(wrong)).is_equal(wrong)


## Spiel beenden und neu starten: Die gewählte Sprache steht dann nur noch in der Datei.
func _restart() -> void:
	if is_instance_valid(Options._node):
		Options._node.free()
	TranslationServer.set_locale("fr")
	Options.start(get_tree())
	await get_tree().process_frame


func test_the_language_of_the_pc_counts_until_the_player_chooses() -> void:
	for locale: String in ["de", "de_AT", "de_CH", "en", "en_GB", "fr", "zh_CN", ""]:
		assert_str(Options.language_of(locale)).is_equal("de" if locale.begins_with("de") else "en")
	for pc: String in ["en", "de"]:
		Options._system = pc
		await _restart()
		assert_str(TranslationServer.get_locale()).is_equal(pc)
	for chosen: String in ["en", "de"]:
		Options._system = "de" if chosen == "en" else "en"
		Options.set_value("language", "locale", chosen)
		assert_str(TranslationServer.get_locale()).is_equal(chosen)
		await _restart()
		assert_str(TranslationServer.get_locale()).is_equal(chosen)
	Options._system = "de"
	FileAccess.open(TEST_PATH, FileAccess.WRITE).store_string("[language]\nlocale=\"kauderwelsch\"")  # von Hand oder aus einer späteren Fassung
	Options._node.free()
	Options._unsaved.clear()
	await _restart()
	assert_str(TranslationServer.get_locale()).is_equal("de")


func _shown(window: Node) -> Array:
	return window.find_children("*", "Control", true, false).filter(func(part: Control) -> bool: return part.is_visible_in_tree() and (part is Label or part is Button)) \
		.map(func(part: Control) -> String: return part.atr(part.text))


## Deutsch, Englisch, Deutsch, ohne Neustart: Danach steht alles wieder da wie zuerst. Dazwischen ist jede Seite übersetzt, auch die Namen aus data/.
func test_switching_in_the_start_screen_works_at_once() -> void:
	Pseudo.start()
	Pseudo.speak("de")
	Options.start(get_tree())
	var menu: MainMenu = auto_free(load("res://scenes/menu.tscn").instantiate())
	add_child(menu)
	var before: Array = _shown(menu._home)
	assert_array(before).contains(["Neues Spiel", "Einstellungen"])
	for chosen: String in ["English", "Deutsch"]:
		SettingsWindow.open_over(menu, menu._home)
		var settings: SettingsWindow = menu.find_children("*", "SettingsWindow", true, false)[0]
		(settings.find_children("*", "Button", true, false).filter(func(button: Button) -> bool: return button.text == chosen)[0] as Button).pressed.emit()
		if chosen == "English":
			assert_array(Pseudo.leaks(settings)).is_empty()
		settings.free()
		await get_tree().process_frame
		assert_bool(menu._home.visible).is_true()
		if chosen == "English":
			assert_array(Pseudo.leaks(menu)).is_empty()
			menu._show_modes(1)
			assert_array(Pseudo.leaks(menu)).is_empty()
			menu._show_home()
	assert_array(_shown(menu._home)).is_equal(before)
	Pseudo.stop()


## Im laufenden Spiel ist die Zeile zu sehen, aber gesperrt: Die Welt hat ihre Texte beim Laden übersetzt.
func test_the_language_is_locked_in_a_running_game(language: String, _test_parameters := [["de"], ["en"]]) -> void:
	Pseudo.speak(language)
	for in_game: bool in [true, false]:
		var window: SettingsWindow = auto_free(SettingsWindow.new())
		window.theme = WindowFrame.look()
		window._in_menu = not in_game
		add_child(window)
		var buttons: Array = window.find_children("*", "Button", true, false).filter(func(button: Button) -> bool: return button.text in ["Deutsch", "English"])
		assert_int(buttons.size()).is_equal(2)
		for button: Button in buttons:
			assert_bool(button.mouse_filter == Control.MOUSE_FILTER_IGNORE).is_equal(in_game)
		var hint: Array = window.find_children("*", "Label", true, false).filter(func(label: Label) -> bool: return label.text == "Umstellen im Startbildschirm")
		assert_int(hint.size()).is_equal(1 if in_game else 0)
		if in_game:
			await get_tree().process_frame
			assert_int((hint[0] as Label).get_line_count()).override_failure_message("„%s“ braucht mehr als zwei Zeilen" % tr(hint[0].text)).is_less_equal(2)


## Sonst springen Reiter und Knöpfe beim Blättern.
func test_every_settings_page_has_the_same_size(language: String, _test_parameters := [["de"], ["en"]]) -> void:
	Pseudo.speak(language)
	var window: SettingsWindow = auto_free(SettingsWindow.new())
	window.theme = WindowFrame.look()
	add_child(window)
	for page: String in window._pages:
		window._show_page(page)
		for i: int in 3:
			await get_tree().process_frame
		assert_vector(window._frame.size).override_failure_message("Seite „%s“ ist %s groß" % [page, window._frame.size]).is_equal(ResearchTree.WINDOW)


func test_numbers_and_days_follow_the_language() -> void:
	assert_array([GameData.decimal("3.5"), GameData.decimal("3.0"), GameData.dated("24.12.2026 14:03")]).is_equal(["3,5", "3", "24.12.2026 14:03"])
	var english := Translation.new()
	english.locale = "en"
	english.add_message(",", ".", "Dezimalzeichen")
	english.add_message("$1.$2.$3", "$3-$2-$1", "Datum")
	english.add_message("Splitter", "shard")
	english.add_message("Splitter", "shards", "Mehrzahl")
	english.add_message("Pos1", "Home", "controls")
	english.add_message("Pos1", "Hom.", "Kurzname")
	var real: Translation = load(Pseudo.TABLE)
	TranslationServer.remove_translation(real)
	TranslationServer.add_translation(english)
	TranslationServer.set_locale("en")
	assert_array([GameData.decimal("3.5"), GameData.decimal("3.0"), GameData.dated("24.12.2026 14:03")]).is_equal(["3.5", "3", "2026-12-24 14:03"])
	assert_dict(GameData._translated({"id": "wood", "counted": ["Splitter", "Splitter"]}, "items")).is_equal({"id": "wood", "counted": ["shard", "shards"]})
	assert_dict(GameData._translated({"name": "Pos1", "short": "Pos1"}, "controls")).is_equal({"name": "Home", "short": "Hom."})
	TranslationServer.remove_translation(english)
	TranslationServer.add_translation(real)


## Eine echte Partie mit der Probe-Übersetzung: die Anzeige, das Fenster am Ende und jede Funktion, die einen Satz zusammensetzt, mit allem,
## was in data/ steht. Die übrigen Fenster prüft test_screen genauso.
func test_no_text_in_the_game_slips_past_the_table() -> void:
	Pseudo.start()
	GameSession.load_save = false
	GameSession.class_id = "mage"
	var world: Node = auto_free((load("res://scenes/world.tscn") as PackedScene).instantiate())
	add_child(world)
	GameSession.class_id = ""
	world._terrain.set_process(false)  # hier braucht niemand Boden
	var player: Player = world._player
	var hud: Hud = player._hud
	var village: Village = world._village
	var research: Research = village.research
	var bag: Inventory = player.inventory
	var items: Dictionary = player._items
	var buildings: Dictionary = world._buildings_data
	var units: Dictionary = world._units_data
	var recipes: Dictionary = GameData.load_json(GameData.RECIPES_PATH)
	var classes: Dictionary = GameData.load_json(GameData.CLASSES_PATH)
	var said: Array = [village.room_problem(), VillagePanel.waiting_text(village), TrainWindow.queue_text(["gatherer", "clubman", "clubman"] as Array[String], 7.0, units)]
	for id: String in items:
		var one: Dictionary = {"item": id, "count": 1}
		said.append(ItemSlot.tooltip(one, items, player._enchantments))
		if items[id].has("equipment"):
			for magic: String in player._enchantments:
				said.append(ItemSlot.tooltip(one.merged({"enchantments": {magic: 1}, "durability": 3}), items, player._enchantments))
				for on_item: Dictionary in [{}, {"a": 1, "b": 1, "c": 1}, {magic: 1}, {magic: 9}]:
					said.append(Enchanting.problem(one.merged({"enchantments": on_item}), magic, items, player._enchantments, village, bag))
	for id: String in buildings:
		said.append_array([Hud.about_text(buildings[id], items, village), research.building_problem(buildings[id]), BuildMode.missing_text(buildings[id].get("cost", {}), items),
			BuildMode.limit_problem(id, buildings[id], village)])
	for block: Dictionary in player._blocks.values():
		said.append_array([player._interaction._age_problem(block), player._interaction._tool_problem(block) if block.has("tool") else ""])
	for id: String in units:
		said.append(research.building_problem(units[id]))
	for id: String in recipes:
		said.append_array([Crafting.ingredients_text(recipes[id], items), Crafting.problem(recipes[id], "", null, buildings), Crafting.problem(recipes[id], "smithy", research, buildings)])
	for id: String in research.get_techs():
		said.append_array([research.research_problem(id, village, bag), ResearchTree.news_of(id, buildings, units, recipes, items)])
		for age: int in [1, 9]:
			research.age = age
			said.append_array([research.research_problem(id, village, bag), research.advance_problem(village, bag)])
		research.age = 1
	for class_id: String in classes["classes"]:
		var hero := Hero.new(classes, class_id, items)
		for experience: float in [0.0, 400.0, 1e6]:
			hero.gain("milestone", experience)
			said.append_array([hero.advance_problem(village, bag), hero.respec_problem(village, bag)])
		for id: String in hero.get_techs():
			said.append_array([hero.description(id), hero.research_problem(id, village, bag)])
	for i: int in world._guide.steps.size() + 1:
		said.append_array([world._guide.line(i, "name"), world._guide.line(i, "text")])
	for i: int in world._guide.steps.size():
		world._guide.open = i
		said.append(world._guide.status())
	world._guide.open = 0
	var modes: Dictionary = GameData.load_json(GameData.MODES_PATH)
	for mode_id: String in modes:
		said.append_array([modes[mode_id]["description"], GameMode.goal_text(modes[mode_id], false), GameMode.goal_text(modes[mode_id], true)])
		for difficulty_id: String in GameData.load_json(GameData.DIFFICULTIES_PATH):
			said.append(GameMode.difficulty_text(mode_id, difficulty_id))
	var school: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	school.setup("barracks", buildings["barracks"], Vector3i.ZERO, false, village)
	said.append_array([school.demolish_problem(), school.train_problem("clubman", units, items, bag), world._portal_text(village), world._portal_text(world._ai.village)])
	school.health *= 0.5
	for calm: float in [0.0, 99.0]:
		school.calm = calm
		said.append(school.repair_problem(items))
	said.append(world._missing({"villages": [{"buildings": [{"id": "weg"}], "units": [{"id": "weg"}, {"id": "fort"}]}],
		"player": {"inventory": {"slots": [{"item": "weg", "count": 2}]}, "hero": {"learned": ["weg"]}}}, items))
	for title: String in ["Wald", "Wiese"]:  # Szenen der Leistungs-Probe, ihre echten Namen stehen in der Tabelle
		var scene: Dictionary = {"title": Pseudo.of(title), "mean": 70.0, "low": 20.0 if title == "Wald" else 60.0, "gpu": 3.0}
		said.append_array(Array(Benchmark.report([scene], {"Grafikkarte": "[]", "Auflösung": "[]"}).split("\n")).filter(func(line: String) -> bool: return not line.begins_with("{")))
	for change: Array in [["inventory", KEY_R], ["jump", MOUSE_BUTTON_MIDDLE], ["build", KEY_F11], ["build", KEY_META], ["hotbar_next", KEY_SPACE], ["interact", KEY_KP_7]]:
		said.append(Controls.rebind(change[0], change[1]))
	Controls.apply({})
	var map: MapView = player._map_view
	map.selected.append(world._add_unit(village, "clubman", "", Vector3(5.0, 90.0, 5.0)))
	said.append_array([map._store_group(1), map._call_group(1), map._call_group(2), map.toggle_follow(player), map.toggle_follow(player), map.release()])
	map.selected.clear()
	for slot: int in 3:
		said.append(player.abilities.use(slot))
	assert_int(said.size()).is_greater(900)
	assert_array(said.map(func(text: String) -> String: return Pseudo.leak(GameData.say(Controls.fill(text)))).filter(func(text: String) -> bool: return not text.is_empty())).is_empty()
	for amount: int in [1, 2]:
		hud._warn_of_raid([world._add_unit(world._ai.village, "clubman", "", Vector3(amount, 90.0, 0.0))], Vector3.ZERO)
		assert_str(Pseudo.leak(hud._raid_cloth.number.text)).is_empty()
	for mark: Dictionary in hud._compass.marks:
		assert_str(Pseudo.leak(mark["name"])).is_empty()
	hud._show_level_up(3)
	hud.show_age(GameData.load_json(GameData.AGES_PATH)["bronze_age"])
	hud.show_interact_hint(GameData.say("{interact}: %s benutzen") % buildings["workbench"]["name"])
	for i: int in 3:
		await get_tree().process_frame
	assert_array(Pseudo.leaks(hud)).is_empty()
	village.counts = {"incomplete": 1, "enemy": 3}
	world._easiest = "easy"
	player.show_end("won", world._end_text("won"), world._summary(), world._summary_note(), world._again_text("won"))
	await get_tree().process_frame
	assert_bool(hud.end_window.is_visible_in_tree()).is_true()
	assert_array(Pseudo.leaks(hud.end_window)).is_empty()
	LoadingScreen.open(self, GameMode.goal_text(GameData.mode(), false))
	assert_array(Pseudo.leaks(LoadingScreen._node)).is_empty()
	LoadingScreen._node.free()
	player._set_window(null)
	Pseudo.stop()
