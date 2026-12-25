extends GdUnitTestSuite
## Oberfläche auf jedem Bildschirm: Alle Fenster passen in die kleinste Bildgröße, die Maus dreht und trifft überall gleich.

const SMALLEST := Vector2i(1152, 648)  ## so viel Platz bleibt bei der größten Oberfläche (110 % von 1280 x 720)

var _screen: SubViewport


func before_test() -> void:
	_screen = auto_free(SubViewport.new())
	_screen.size = SMALLEST
	add_child(_screen)


func test_every_window_fits_the_smallest_screen() -> void:
	var hud: Hud = (load("res://scenes/ui/hud.tscn") as PackedScene).instantiate()
	_screen.add_child(hud)
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var buildings: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)
	var player: Dictionary = GameData.load_json(GameData.PLAYER_PATH)
	var village := Village.new(10)
	village.research = Research.new(GameData.load_json(GameData.TECHS_PATH), GameData.load_json(GameData.AGES_PATH), items)
	village.planner = WorkPlanner.new(GameData.load_json(GameData.WORK_PATH))
	var inventory := Inventory.new(items, player["hotbar_slots"], player["inventory_slots"])
	for item_id: String in items:
		village.add_stock(item_id, 9999)
		if items[item_id].has("equipment"):
			inventory.add(item_id, 1)
	hud.setup(inventory, items, buildings, GameData.load_json(GameData.ENCHANTMENTS_PATH))
	hud.show_village(village)
	hud.end_window.show_result("won", "Das Hauptlager des Gegners ist zerstört.", [
		[["Spielzeit", "101 Std 23 min"], ["Zeitalter", "Schwarzpulverzeit"], ["Besiegte Gegner", "1054"], ["Abgebaute Blöcke", "124000"]],
		[["Klasse", "Baumeister, Stufe 10"], ["Gegner", "Schwer"], ["Verlorene Leute", "1012"]]],
		"Gegner, Leute und Blöcke zählen erst seit dem Laden in dieser Fassung.\nGewertet wird der leichteste Grad dieser Partie.",
		["Noch eine Partie, eine Stufe schwerer", "Schnell, Gegner: Schwer · Dieses Spiel bleibt gespeichert"])
	for window: Control in [hud.inventory_window, hud.research_tree, hud.magic_tree, hud.enchant_window, hud.stock_window,
			hud.pause_menu, hud.end_window]:
		await _check(window, "open", window in [hud.inventory_window, hud.stock_window, hud.research_tree, hud.magic_tree])
	for id: String in buildings:
		for as_site: bool in [false, true]:
			var building: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
			building.setup(id, buildings[id], Vector3i.ZERO, as_site, village)
			building.health *= 0.5  # beschädigt steht eine Zeile mehr im Fenster
			building.calm = 99.0
			hud.train_window.show_building(building, true)  # in der Karte bekommt jedes Gebäude dieses Fenster, auch als Baustelle
			await _check(hud.train_window)
			if not as_site:  # dasselbe mit der Frage „Wirklich abreißen?“
				hud.train_window.open()
				hud.train_window._on_demolish(false)
				await _check(hud.train_window, "")
				hud.train_window.close()
			if buildings[id].has("convert"):
				hud.convert_window.show_building(building)
				await _check(hud.convert_window)
	var classes: Dictionary = GameData.load_json(GameData.CLASSES_PATH)
	for class_id: String in classes["classes"]:
		var tree := ResearchTree.new()
		tree.set_anchors_preset(Control.PRESET_FULL_RECT)
		hud.add_child(tree)
		tree.setup(village, inventory, items, Hero.new(classes, class_id, items))
		await _check(tree, "open", true)
	village.enemies = [Village.new(10)]  # nur mit Gegner gibt es alle Ziele
	village.research.age = 2  # ab hier stehen darüber drei Zeilen zum Zeitalter
	village.counts = {"block": 999, "enemy": 49}
	var goals := GoalsWindow.new()
	hud.add_child(goals)
	goals.setup(village, GameData.load_json(GameData.MILESTONES_PATH), true)
	await _check(goals, "open", true)


## Oben links: Zeitalter, Punkte und Leute in einer Zeile, darunter der Vorrat als Bilder mit Zahl. Leeres fehlt, nichts läuft aus dem Bild.
func test_the_whole_stock_fits_in_two_rows() -> void:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var village := Village.new(10)
	village.research = Research.new(GameData.load_json(GameData.TECHS_PATH), GameData.load_json(GameData.AGES_PATH), items)
	var hud: Hud = (load("res://scenes/ui/hud.tscn") as PackedScene).instantiate()
	_screen.add_child(hud)
	hud.setup(Inventory.new(items, 1, 1), items, GameData.load_json(GameData.BUILDINGS_PATH))
	hud.show_village(village)
	var shown := func() -> Array: return hud._stock.get_children().filter(func(entry: Control) -> bool: return entry.visible)
	assert_array(shown.call()).is_empty()
	var raw: Dictionary = {}  # was Leute abbauen und Gebäude herstellen
	for block: Dictionary in GameData.load_json(GameData.BLOCKS_PATH).values():
		if block.get("drop") != null and block.get("solid", true):  # eine Fackel holt sich nur die Figur zurück
			raw[block["drop"]["item"]] = 9999
	for building: Dictionary in GameData.load_json(GameData.BUILDINGS_PATH).values():
		for work: String in ["recipe", "convert"]:
			for item_id: String in building.get(work, {}).get("output", {}):
				raw[item_id] = 9999
	assert_int(raw.size()).is_equal(15)
	for item_id: String in raw:
		village.add_stock(item_id, 9999)
	for size: Vector2i in [SMALLEST, Vector2i(1280, 720), Vector2i(1920, 1080)]:
		_screen.size = size
		for i: int in 3:
			await get_tree().process_frame
		var rows: Dictionary = {}
		for entry: Control in shown.call():
			assert_bool(_screen.get_visible_rect().encloses(entry.get_global_rect())).is_true()
			rows[entry.position.y] = true
		assert_int(shown.call().size()).is_equal(15)
		assert_int(rows.size()).is_equal(2)
		assert_float(hud._stock.global_position.y).is_greater_equal(hud._raid_label.get_global_rect().end.y)  # die Warnung vor einem Angriff bleibt frei
	assert_str(hud._stock_counts["wood"].text).is_equal("9999")
	assert_str(hud._village_label.text).starts_with("Steinzeit · ").contains(" FP · Leute 0/")
	assert_bool(village.pay({"wood": 9999}, null)).is_true()
	assert_int(shown.call().size()).is_equal(14)


## Mit allem, was es gibt, im Vorrat werden es mehr Reihen: Nichts läuft hinter den Kasten „Nächster Schritt“.
func test_a_huge_stock_leaves_the_card_free() -> void:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var village := Village.new(10)
	var hud: Hud = (load("res://scenes/ui/hud.tscn") as PackedScene).instantiate()
	_screen.add_child(hud)
	hud.setup(Inventory.new(items, 1, 1), items, GameData.load_json(GameData.BUILDINGS_PATH))
	hud.show_village(village)
	for size: Vector2i in [SMALLEST, Vector2i(1280, 720)]:
		_screen.size = size
		for item_id: String in items:
			village.stock[item_id] = 9999
		village.changed.emit()
		for i: int in 3:
			await get_tree().process_frame
		assert_int(hud._stock.get_children().filter(func(entry: Control) -> bool: return entry.visible).size()).is_equal(items.size())
		for entry: Control in hud._stock.get_children():
			assert_float(entry.get_global_rect().end.x).is_less_equal(size.x - GuideCard.MARGIN - GuideCard.AREA.x - WindowFrame.GAP)


## In der Karte hält das Fenster der Kaserne die unterste Reihe der Gebäude-Leiste frei, auch wenn es zwei sind. Leben und Energie darüber sind
## ganz zu sehen oder ganz verdeckt, und der lange Hinweis, der hinter dem Fenster hervorragte, ist weg.
func test_the_barracks_on_the_map_leave_the_bar_free() -> void:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var buildings: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)
	var village := Village.new(10)
	village.research = Research.new(GameData.load_json(GameData.TECHS_PATH), GameData.load_json(GameData.AGES_PATH), items)
	village.planner = WorkPlanner.new(GameData.load_json(GameData.WORK_PATH))
	village.research.age = 4
	for tech_id: String in GameData.load_json(GameData.TECHS_PATH):
		village.research.researched[tech_id] = true
	var hud: Hud = (load("res://scenes/ui/hud.tscn") as PackedScene).instantiate()
	_screen.add_child(hud)
	hud.setup(Inventory.new(items, 1, 1), items, buildings)
	hud.show_village(village)
	hud._energy_bar.visible = true  # wie bei einer Klasse mit Fähigkeiten
	var barracks: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	barracks.setup("barracks", buildings["barracks"], Vector3i.ZERO, false, village)
	var frame: WindowFrame = hud.train_window._frame
	for size: Vector2i in [SMALLEST, Vector2i(1280, 720)]:
		_screen.size = size
		for on_map: bool in [true, false]:
			hud.set_map_mode(on_map)
			assert_bool(hud._hint.visible).is_equal(on_map)
			hud.train_window.show_building(barracks, on_map)
			await _check(hud.train_window)
			hud.train_window.open()
			for i: int in 3:
				await get_tree().process_frame
			var area: Rect2 = frame.get_global_rect()
			if on_map:
				assert_float(area.end.y).is_less_equal(hud._tiles["barracks"].global_position.y + PictureButton.INSET)  # die letzte Kachel
				for bar: Control in [hud._health_bar, hud._energy_bar]:
					assert_bool(area.encloses(bar.get_global_rect()) or not area.intersects(bar.get_global_rect())).override_failure_message(
						"%s ist halb verdeckt: %s hinter %s" % [bar.name, bar.get_global_rect(), area]).is_true()
				assert_bool(hud._hint.visible).is_false()
			else:
				assert_float(area.get_center().y).is_equal_approx(size.y / 2.0, 1.0)  # bei der Figur steht es in der Mitte
			hud.train_window.close()


## Auf einem Full-HD-Bildschirm ist die Oberfläche genauso eingeteilt wie auf 1280 x 720, nur größer gezeichnet.
func test_everything_grows_with_the_window() -> void:
	var root: Window = get_tree().root
	var before: Vector2i = root.size
	root.size = Vector2i(1920, 1080)
	var seen: Vector2 = root.get_visible_rect().size
	root.size = before
	assert_vector(seen).is_equal(Vector2(1280, 720))


## Voller geht es nicht: auf jedem Platz ein beschädigter Stand, der vorige und noch ein zweites Spiel, dazu die Meldung nach einem Absturz.
## Die erste Seite ist am vollsten, solange auf dem dritten Platz noch einer lädt.
func test_every_page_of_the_menu_fits_the_smallest_screen() -> void:
	SaveGame.dir = "user://test_saves_screen"
	SaveGame.settle_seconds = 0.0
	var header: Dictionary = {"mode": "endless_peaceful", "block_names": [], "class": "builder", "level": 8, "play_time": 360000.0, "saved_at": "24.12.2026 14:03"}
	for slot: int in range(1, SaveGame.SLOTS + 1):
		for game: int in [1, 2, 2]:
			SaveGame.write(slot, header.merged({"game": game}), {"wood": game})
	for slot: int in [1, 2]:
		FileAccess.open(SaveGame.path(slot), FileAccess.WRITE).store_string("kaputt")
	SaveGame._sound.clear()
	Wins.path = "user://test_siege.cfg"
	Wins.add("builder", "hard")  # die Tafel der Siege
	var menu: MainMenu = auto_free(load("res://scenes/menu.tscn").instantiate())
	_screen.add_child(menu)
	Program.crash_report = "user://berichte/bericht.log"
	assert_vector(get_window().min_size).is_equal(MainMenu.SMALLEST_WINDOW)
	menu._show_home()  # jetzt mit dem Hinweis
	assert_int(menu.find_children("*", "Button", true, false).size()).is_equal(7)
	await _check_home(menu)
	FileAccess.open(SaveGame.path(3), FileAccess.WRITE).store_string("kaputt")
	SaveGame._sound.clear()
	menu._show_slots("Alle drei Plätze sind belegt. Wähle, wo das neue Spiel hin soll.")
	menu._say(MainMenu.CHANGED)
	assert_int(menu.find_children("*", "Button", true, false).size()).is_equal(3 * 4 + 1)
	await _check(menu, "")
	menu._show_delete(1)
	await _check(menu, "")
	menu._show_credits()
	assert_int((menu.find_children("*", "RichTextLabel", true, false)[0] as RichTextLabel).text.length()).is_greater(50000)
	await _check(menu, "")
	menu._show_home()
	SettingsWindow.open_over(menu, menu._home)
	var settings: SettingsWindow = menu.find_children("*", "SettingsWindow", true, false)[0]
	for page: String in settings._pages:
		settings._show_page(page)
		await _check(settings, "")
	settings.free()
	assert_bool(menu._home.visible).is_true()
	menu._show_modes(1)
	await _check(menu, "")
	for mode_id: String in menu._modes:
		menu._show_difficulties(1, mode_id)
		await _check(menu, "")
		menu._show_classes(1, mode_id, false)
		await _check(menu, "")
		menu._show_classes(1, mode_id, true)
		await _check(menu, "")
		menu._show_classes(1, mode_id, false, "medium", true)  # „Noch eine Partie“, wenn alle Plätze voll sind
		await _check(menu, "")
	Program.crash_report = ""
	GameSession.slot = 1  # noch ein drittes Spiel auf dem vollen Platz: die längste Frage vor dem Überschreiben
	var question := OverwriteWindow.new()
	_screen.add_child(auto_free(question))
	question._build(header.merged({"game": 3}), true, true)
	assert_int(question.find_children("*", "Label", true, false).size()).is_equal(6)
	await _check(question, "")
	GameSession.slot = 0
	for file: String in DirAccess.get_files_at(SaveGame.dir):
		DirAccess.remove_absolute(SaveGame.dir.path_join(file))
	DirAccess.remove_absolute(SaveGame.dir)
	SaveGame.dir = "user://saves"
	SaveGame.settle_seconds = 60.0
	DirAccess.remove_absolute(Wins.path)
	Wins.path = "user://siege.cfg"


## Wechselt die Seite im selben Bild wie die Bildgröße, darf das Fenster nicht unter dem Rand hängen bleiben.
func test_a_window_stays_in_the_middle() -> void:
	var settings: SettingsWindow = auto_free(SettingsWindow.new())
	settings.theme = WindowFrame.look()
	_screen.add_child(settings)
	for page: String in ["general", "graphics", "controls", "graphics"]:
		settings._show_page(page)
		_screen.size = SMALLEST if _screen.size == Vector2i(1280, 720) else Vector2i(1280, 720)
		await _check(settings, "")
		var panel: Control = settings.find_children("*", "WindowFrame", true, false)[0]
		assert_vector(panel.get_global_rect().get_center()).is_equal_approx(_screen.size / 2.0, Vector2.ONE)


func _tap(key: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.unicode = key if down and key < KEY_SPECIAL else 0
		event.pressed = down
		Input.parse_input_event(event)
		await get_tree().process_frame


## Der helle Rand steht immer da, wo Enter drückt, auch auf einer neuen Seite und in den Einstellungen. Mit der Maus bleibt er weg.
func test_the_start_screen_works_without_a_mouse() -> void:
	SaveGame.dir = "user://test_saves_none"
	var menu: MainMenu = auto_free(load("res://scenes/menu.tscn").instantiate())
	add_child(menu)
	var chosen := func(ignore_hidden: bool) -> String:
		var button := get_viewport().gui_get_focus_owner() as Button
		return button.text if button != null and button.has_focus(ignore_hidden) else ""
	assert_array([chosen.call(false), chosen.call(true)]).is_equal(["Neues Spiel", ""])
	for step: Array in [[KEY_DOWN, "Spielstände"], [KEY_DOWN, "Einstellungen"], [KEY_ENTER, "Allgemein"],
			[KEY_RIGHT, "Grafik"], [KEY_ENTER, "Grafik"], [KEY_ESCAPE, "Neues Spiel"], [KEY_ENTER, "Schnell"], [KEY_DOWN, "Normal"],
			[KEY_ENTER, "Leicht"], [KEY_ENTER, "Magier"], [KEY_RIGHT, "Heiler"], [KEY_ESCAPE, "Leicht"]]:
		await _tap(step[0])
		assert_str(chosen.call(true)).override_failure_message("Nach %s: „%s“ statt „%s“" % [
			OS.get_keycode_string(step[0]), chosen.call(true), step[1]]).is_equal(step[1])
	SaveGame.dir = "user://saves"


## Unter den Modi liegt das Feld „Zahl der Welt“: Dort tippt man gleich los, Enter führt zurück zu den Modi und Esc eine Seite zurück.
func test_the_number_of_the_world_works_without_a_mouse() -> void:
	SaveGame.dir = "user://test_saves_none"
	var menu: MainMenu = auto_free(load("res://scenes/menu.tscn").instantiate())
	add_child(menu)
	menu._show_modes(1)
	var field := menu.find_child("WorldNumber", true, false) as LineEdit
	for keys: Array in [[KEY_4, KEY_X, KEY_2, KEY_SPACE, KEY_ENTER], [KEY_7, KEY_ESCAPE]]:
		for i: int in menu._modes.size():
			await _tap(KEY_DOWN)
		assert_bool(field.has_focus()).is_true()
		for key: Key in keys:
			await _tap(key)
		if keys.has(KEY_ENTER):
			assert_str(field.text).is_equal("42")
			assert_str((get_viewport().gui_get_focus_owner() as Button).text).is_equal("Schnell")
	assert_str(menu._number).is_equal("7")  # wer wiederkommt, tippt eine neue
	assert_bool(menu._home.visible).is_true()
	SaveGame.dir = "user://saves"


## Auf der ersten Seite steht alles frei auf dem Bild: Nichts ragt hinaus, nichts liegt übereinander.
func _check_home(menu: MainMenu) -> void:
	for i: int in 3:
		await get_tree().process_frame
	var parts: Array = menu._home.get_children().slice(1)  # das erste ist der dunkle Verlauf
	assert_int(parts.size()).is_equal(5)
	for part: Control in parts:
		assert_bool(_screen.get_visible_rect().encloses(part.get_global_rect())).override_failure_message("%s ragt hinaus: %s" % [part, part.get_global_rect()]).is_true()
		for other: Control in parts:
			assert_bool(part == other or not part.get_global_rect().intersects(other.get_global_rect())).override_failure_message(
				"%s und %s liegen übereinander: %s, %s" % [part, other, part.get_global_rect(), other.get_global_rect()]).is_true()


## still: Hier ist alles auf einmal zu sehen, nichts rollt.
func _check(window: Control, open: String = "open", still: bool = false) -> void:
	if not open.is_empty():
		window.call(open)
	for i: int in 3:
		await get_tree().process_frame
	var panel: PanelContainer = window.find_children("*", "PanelContainer", true, false)[0]
	var up: float = WindowFrame.PICTURE_UP if panel is WindowFrame and (panel as WindowFrame)._picture_place.is_visible_in_tree() else 0.0
	assert_bool(_screen.get_visible_rect().encloses(panel.get_global_rect().grow_side(SIDE_TOP, up))).override_failure_message(
		"%s passt nicht ins Bild: %s" % [window.name, panel.get_global_rect()]).is_true()
	for bar: Control in window.find_children("*", "ScrollBar", true, false):
		assert_bool(still and bar.is_visible_in_tree()).override_failure_message("%s zeigt einen Rollbalken" % window.name).is_false()
	if not open.is_empty():
		window.call("close")


## 100 Bildpunkte Mausweg sind 25 Grad, egal wie stark die Oberfläche vergrößert ist (das steckt in relative).
func test_mouse_turns_the_same_on_every_screen() -> void:
	var player: Player = auto_free((load("res://scenes/player.tscn") as PackedScene).instantiate())
	add_child(player)
	var event := InputEventMouseMotion.new()
	event.screen_relative = Vector2(100, 40)
	event.relative = Vector2(33, 13)
	player._look(event)
	assert_float(rad_to_deg(player.rotation.y)).is_equal_approx(-25.0, 0.01)
	assert_float(rad_to_deg((player.get_node("Head") as Node3D).rotation.x)).is_equal_approx(-10.0, 0.01)
