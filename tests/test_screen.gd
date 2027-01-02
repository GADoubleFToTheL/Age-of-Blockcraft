extends GdUnitTestSuite
## Oberfläche auf jedem Bildschirm: Alle Fenster passen in die kleinste Bildgröße, die Maus dreht und trifft überall gleich.

const Pseudo := preload("res://tests/pseudo_translation.gd")
const SMALLEST := Vector2i(1152, 648)  ## so viel Platz bleibt bei der größten Oberfläche (110 % von 1280 x 720)

var _screen: SubViewport
var _pseudo: bool = false  ## Es gilt die Probe-Übersetzung: _check sieht nach, ob ein Text an ihr vorbeigeht


func before_test() -> void:
	_screen = auto_free(SubViewport.new())
	_screen.size = SMALLEST
	add_child(_screen)


func after_test() -> void:
	if _pseudo:
		Pseudo.stop()
	_pseudo = false
	Pseudo.speak("de")


func _speak(language: String) -> void:
	_pseudo = language == "pseudo"
	if _pseudo:
		Pseudo.start()
	else:
		Pseudo.speak(language)


func test_every_window_fits_the_smallest_screen(language: String, _test_parameters := [["de"], ["en"], ["pseudo"]]) -> void:
	_speak(language)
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
		[["Klasse", "Baumeister, Stufe 10"], ["Gegner", "Köhlerleute, Schwer"], ["Verlorene Leute", "1012"]]],
		"Gegner, Leute und Blöcke zählen erst seit dem Laden in dieser Version.\nGewertet wird der leichteste Schwierigkeitsgrad dieser Partie.",
		["Noch eine Partie auf Schwer", "Schnell, Gegner: Schwer · Dieses Spiel bleibt gespeichert"])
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


## Oben links: Zeitalter, Punkte und Leute, darunter der Vorrat, vier Fächer je Reihe mit Bild und Zahl. Leeres fehlt, nichts läuft aus dem Bild.
func test_the_whole_stock_fits_on_the_board() -> void:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var village := Village.new(10)
	village.research = Research.new(GameData.load_json(GameData.TECHS_PATH), GameData.load_json(GameData.AGES_PATH), items)
	var hud: Hud = (load("res://scenes/ui/hud.tscn") as PackedScene).instantiate()
	_screen.add_child(hud)
	hud.setup(Inventory.new(items, 1, 1), items, GameData.load_json(GameData.BUILDINGS_PATH))
	hud.show_village(village)
	var panel: VillagePanel = hud._village_panel
	var shown := func() -> Array: return panel._stock.get_children().filter(func(entry: Control) -> bool: return entry.visible)
	assert_array(shown.call()).is_empty()
	var made: Array = GameData.load_json(GameData.RECIPES_PATH).values().map(func(recipe: Dictionary) -> String: return recipe["result"]["item"])
	var raw: Dictionary = {}  # was Leute abbauen und Gebäude herstellen
	for block: Dictionary in GameData.load_json(GameData.BLOCKS_PATH).values():
		if block.get("drop") != null and block.get("solid", true) and not block["drop"]["item"] in made:  # Fackeln, Baublöcke und Stroh holt sich nur die Figur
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
		assert_int(rows.size()).is_equal(4)
		assert_vector(panel.size).is_equal_approx(Vector2(VillagePanel.WIDTH, 200.0), Vector2(1.0, 20.0))
	assert_str(panel._counts["wood"].text).is_equal("9999")
	assert_str(panel._age.text).is_equal("Steinzeit")
	assert_str(panel._points.text).is_equal(str(floori(village.research.points)))
	assert_str(panel._people.text).is_equal("0/4")
	panel._age.text = "Gunpowder Age"  # auf Englisch der längste Name, daneben die größten Zahlen: Er wird kleiner, die Tafel nicht breiter
	panel._points.text = "99999"
	panel._people.text = "200/200"
	panel._fit_name()
	await get_tree().process_frame
	assert_float(panel.size.x).is_equal(VillagePanel.WIDTH)
	assert_int(panel._age.get_theme_font_size(&"font_size")).is_between(14, 19)
	assert_bool(village.pay({"wood": 9999}, null)).is_true()
	assert_int(shown.call().size()).is_equal(14)


## Mit allem, was es gibt, im Vorrat werden es mehr Reihen, und die sind flacher: Die Tafel endet über dem Brett der Figur.
func test_a_huge_stock_leaves_the_figure_free() -> void:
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
		assert_int(hud._village_panel._stock.get_children().filter(func(entry: Control) -> bool: return entry.visible).size()).is_equal(items.size())
		assert_float(hud._village_panel.size.x).is_equal(VillagePanel.WIDTH)
		assert_float(hud._village_panel.get_global_rect().end.y).is_less(size.y - 130.0)


## Ein offenes Fenster hat den Bildschirm für sich: Von der Anzeige bleibt nur die Warnung vor einem Angriff, und die immer. Danach ist alles
## wieder da, wo es war. Ein offener Kasten zu einer Kachel des Bau-Bretts schließt.
func test_an_open_window_has_the_screen_to_itself() -> void:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var buildings: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)
	var classes: Dictionary = GameData.load_json(GameData.CLASSES_PATH)
	var ages: Dictionary = GameData.load_json(GameData.AGES_PATH)
	var village := Village.new(10)
	village.research = Research.new(GameData.load_json(GameData.TECHS_PATH), ages, items)
	village.planner = WorkPlanner.new(GameData.load_json(GameData.WORK_PATH))
	village.research.age = 5
	for tech_id: String in GameData.load_json(GameData.TECHS_PATH):
		village.research.researched[tech_id] = true
	for item_id: String in items:
		village.stock[item_id] = 230
	var hud: Hud = (load("res://scenes/ui/hud.tscn") as PackedScene).instantiate()
	_screen.add_child(hud)
	var inventory := Inventory.new(items, 9, 27)
	inventory.add("musket", 1)  # darüber steht die Munition
	hud.setup(inventory, items, buildings, GameData.load_json(GameData.ENCHANTMENTS_PATH))
	hud.show_village(village)
	hud.set_process(false)  # sonst laufen die Meldungen ab, und ohne Kamera ginge die Zeile zum Gegner aus
	var player: Player = auto_free(Player.new())
	player.hero = Hero.new(classes, "builder", items)
	player.hero.points = 2.0  # sie stehen über dem Bild der Klasse
	hud.show_hero(player)
	hud.set_health(40.0, 100.0)  # verletzt, sonst ist der Balken in der Karte aus
	hud.end_window.show_result("won", "Das Hauptlager des Gegners ist zerstört.", [[["Spielzeit", "1 Std"]], [["Gegner", "Schwer"]]], "", ["Noch eine", ""])
	for cloth: WarningCloth in hud._cloths.get_children():
		cloth.say("Ein Tuch, wie es im Spiel dahängt", "4:12")
		cloth.show()
	hud.show_unsaved(true)
	hud.show_age(ages["bronze_age"])
	hud._banner._tween.custom_step(AgeBanner.UNROLL)
	hud._banner._tween.pause()
	var house: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	house.setup("crystal_shrine", buildings["crystal_shrine"], Vector3i.ZERO, false, village)
	hud.convert_window.show_building(house)
	var goals := GoalsWindow.new()
	hud.add_child(goals)
	goals.setup(village, GameData.load_json(GameData.MILESTONES_PATH), true)
	var windows: Array[Control] = [hud.inventory_window, hud.research_tree, hud.magic_tree, hud.class_tree, goals, hud.convert_window, hud.enchant_window,
		hud.train_window, hud.stock_window, hud.end_window, hud.pause_menu]
	for size: Vector2i in [Vector2i(1600, 900), Vector2i(1280, 720), SMALLEST]:  # Oberfläche 80, 100 und 110 %
		_screen.size = size
		for on_map: bool in [false, true]:
			hud.set_map_mode(on_map)
			hud.show_hint("Ein Hinweis, der weit nach links und rechts reicht: verschieben, zoomen, drehen, zurück, ein Gebäude bedienen", INF)
			if not on_map:
				hud.show_interact_hint("{interact}: Werkbank benutzen")
			hud.train_window.show_building(house, on_map)
			for i: int in 3:
				await get_tree().process_frame
			var before: Dictionary[Control, Rect2] = _parts_seen(hud)
			assert_int(before.size()).is_greater(40)
			for window: Control in windows:
				var title: String = "%s, %s, Karte: %s" % [window.get_script().get_global_name(), size, on_map]
				if on_map:
					hud._build_board._tiles["barracks"].mouse_entered.emit()
				get_tree().paused = window == hud.pause_menu  # die Anzeige steht dort still, weggeräumt wird trotzdem
				window.call("open")
				for i: int in 3:
					await get_tree().process_frame
				var seen: Dictionary[Control, Rect2] = _parts_seen(hud)
				var warning: Array = before.keys().filter(func(part: Control) -> bool: return hud._raid_cloth == part or hud._raid_cloth.is_ancestor_of(part))
				assert_int(warning.size()).is_equal(4)  # das Tuch, sein Bild, der Text und die Zahl
				assert_array(seen.keys()).override_failure_message("%s: zu sehen ist %s" % [title, seen.keys()]).contains_exactly_in_any_order(warning)
				for part: Control in warning:
					assert_bool(_screen.get_visible_rect().encloses(seen[part])).override_failure_message(title).is_true()
				assert_bool(hud._build_board.about.visible).override_failure_message(title).is_false()
				window.call("close")
				await get_tree().process_frame
				get_tree().paused = false
				var after: Dictionary[Control, Rect2] = _parts_seen(hud)
				var changed: Array = after.merged(before).keys().filter(func(part: Control) -> bool: return after.get(part) != before.get(part)) \
					.map(func(part: Control) -> String: return "%s: %s statt %s" % [hud.get_path_to(part), after.get(part), before.get(part)])
				assert_array(changed).override_failure_message("%s, danach: %s" % [title, changed]).is_empty()


## In der Karte bleibt von der Figur nur der Lebensbalken, und der nur, solange sie verletzt ist.
func test_the_map_shows_the_figure_only_when_hurt() -> void:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var hud: Hud = (load("res://scenes/ui/hud.tscn") as PackedScene).instantiate()
	_screen.add_child(hud)
	hud.setup(Inventory.new(items, 9, 27), items, GameData.load_json(GameData.BUILDINGS_PATH))
	var shown := func() -> Array: return [hud._hero_bar._life, hud._hero_bar.belt, hud._build_board].map(func(part: Control) -> bool: return part.is_visible_in_tree())
	for case: Array in [[false, 100.0, [true, true, false]], [true, 100.0, [false, false, true]], [true, 40.0, [true, false, true]], [false, 40.0, [true, true, false]]]:
		hud.set_map_mode(case[0])
		hud.set_health(case[1], 100.0)
		assert_array(shown.call()).override_failure_message(str(case)).is_equal(case[2])


## Hinter einem Fenster geht keine Meldung verloren: Die eben noch dastand, läuft danach weiter, und was in der Zwischenzeit kam, folgt eins nach
## dem anderen, jedes für seine Zeit. Dasselbe doppelt steht einmal da. Verdrängt etwas eine davon gleich wieder, kommt sie noch einmal.
func test_no_message_gets_lost_behind_a_window() -> void:
	var hud: Hud = (load("res://scenes/ui/hud.tscn") as PackedScene).instantiate()
	_screen.add_child(hud)
	hud.set_process(false)
	var window := Control.new()
	hud.add_child(window)
	WindowFrame.open_in(window, "Fenster")
	window.hide()
	var says := func(seconds: float) -> String:
		hud._clear_behind_windows()
		hud._process(seconds)
		return hud._hint.text if hud._hint.visible and hud._hint.visibility_layer > 0 else ""
	hud.show_hint("Rauch am Himmel", 6.0)
	assert_str(says.call(1.0)).is_equal("Rauch am Himmel")
	window.show()
	assert_str(says.call(99.0)).is_empty()
	for text: String in ["Ziel A", "Ziel B", "Ziel A", "Gespeichert"]:
		hud.show_hint(text, 4.0)
		assert_str(says.call(99.0)).is_empty()
	window.hide()
	assert_str(says.call(4.5)).is_equal("Rauch am Himmel")
	assert_str(says.call(1.0)).is_equal("Ziel A")
	assert_str(says.call(3.9)).is_equal("Ziel A")
	assert_str(says.call(0.2)).is_equal("Ziel B")
	hud.show_hint("Zu wenig Energie")  # nach 0 von 4 Sekunden verdrängt
	assert_str(says.call(1.9)).is_equal("Zu wenig Energie")
	assert_str(says.call(0.2)).is_equal("Ziel B")
	assert_str(says.call(2.1)).is_equal("Ziel B")
	window.show()  # zwischendurch wieder eins offen
	assert_str(says.call(99.0)).is_empty()
	window.hide()
	assert_str(says.call(1.8)).is_equal("Ziel B")
	assert_str(says.call(0.2)).is_equal("Gespeichert")
	assert_str(says.call(2.1)).is_equal("Gespeichert")
	hud.show_hint("Zu wenig Energie")  # nach der halben Zeit gilt sie als gelesen
	assert_str(says.call(1.9)).is_equal("Zu wenig Energie")
	assert_str(says.call(0.2)).is_empty()
	assert_array(hud._waiting).is_empty()
	window.show()
	hud._clear_behind_windows()
	hud.show_hint("Kaserne: Leute", 4.0)
	window.hide()
	hud.show_hint("Du wurdest besiegt", 6.0)  # gleich beim Schließen, noch im selben Bild: Das geht vor
	assert_str(says.call(0.1)).is_equal("Du wurdest besiegt")
	assert_str(says.call(6.0)).is_equal("Kaserne: Leute")


## Mit dem letzten freien Klassenpunkt geht auch das Tuch, das ihn meldet. Kam die Stufe hinter einem Fenster und der Punkt ist beim Schließen schon
## vergeben, meldet es nur die Stufe, und die nächste Erfahrung nimmt es nicht weg.
func test_the_level_cloth_goes_with_the_last_class_point() -> void:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var classes: Dictionary = GameData.load_json(GameData.CLASSES_PATH)
	var hud: Hud = (load("res://scenes/ui/hud.tscn") as PackedScene).instantiate()
	_screen.add_child(hud)
	var inventory := Inventory.new(items, 9, 27)
	hud.setup(inventory, items, GameData.load_json(GameData.BUILDINGS_PATH))
	var village := Village.new(10)
	hud.show_village(village)
	var player: Player = auto_free(Player.new())
	player.hero = Hero.new(classes, "builder", items)
	hud.show_hero(player)
	var window := Control.new()
	hud.add_child(window)
	WindowFrame.open_in(window, "Fenster")
	var hero: Hero = player.hero
	var rise := func(level: int) -> void:
		hero.xp = float(classes["levels"][level - 1]) - 1.0
		hero.gain("block", 1.0 / float(classes["experience"]["block"]))
	var learn := func() -> void:
		var free: float = hero.points
		for id: String in hero.get_techs():
			if hero.points == free:
				hero.research(id, village, inventory)
		assert_float(hero.points).is_equal(free - 1.0)
	var says := func() -> String:
		await get_tree().process_frame
		return hud._level_cloth.text if _parts_seen(hud).has(hud._level_cloth) else ""
	window.hide()
	rise.call(2)
	assert_str(await says.call()).is_equal("Stufe 2 erreicht! Neuer Klassenpunkt (K)")
	window.show()
	learn.call()
	window.hide()
	assert_str(await says.call()).is_empty()
	window.show()
	rise.call(3)
	assert_str(await says.call()).is_empty()
	learn.call()
	window.hide()
	assert_str(await says.call()).is_equal("Stufe 3 erreicht!")
	hero.gain("block", 1.0 / float(classes["experience"]["block"]))
	assert_str(await says.call()).is_equal("Stufe 3 erreicht!")
	rise.call(4)
	rise.call(5)
	await get_tree().process_frame
	learn.call()
	assert_str(await says.call()).is_equal("Stufe 5 erreicht! Neuer Klassenpunkt (K)")  # einer ist noch frei


## Auch ohne Fenster nicht: Zwei Nachrichten im selben Augenblick folgen einander, und die, die Karte oder Klick gleich wieder verdrängt, kommt
## danach noch einmal, ohne ihren Ton. Die Bedienung der Karte und Antworten auf einen Klick kommen nicht wieder, Gelesenes auch nicht.
func test_news_come_back_when_something_pushes_them_away() -> void:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var hud: Hud = (load("res://scenes/ui/hud.tscn") as PackedScene).instantiate()
	_screen.add_child(hud)
	hud.setup(Inventory.new(items, 9, 27), items, GameData.load_json(GameData.BUILDINGS_PATH))
	hud.set_process(false)
	var says := func(seconds: float) -> String:
		hud._process(seconds)
		return hud._hint.text.get_slice(" ", 0) if hud._hint.visible else ""
	hud.show_hint("Feuerstein!", 4.0, null, "milestone")
	hud.show_hint("Kupfer!", 4.0, null, "milestone")
	assert_str(says.call(3.9)).is_equal("Kupfer!")
	assert_str(says.call(0.2)).is_equal("Feuerstein!")
	assert_str(says.call(0.7)).is_equal("Feuerstein!")
	hud.set_map_mode(true)
	assert_str(says.call(0.1)).is_equal("Kartenansicht")
	hud.show_hint("Zu weit weg", 3.0)
	assert_str(says.call(2.9)).is_equal("Zu")
	assert_str(says.call(0.2)).is_equal("Feuerstein!")
	assert_str(hud._waiting[0]["sound"]).is_empty()
	hud.set_map_mode(false)
	assert_str(says.call(0.1)).is_equal("Feuerstein!")
	assert_str(says.call(2.1)).is_equal("Feuerstein!")
	hud.show_hint("Zu weit weg", 3.0)
	assert_str(says.call(2.9)).is_equal("Zu")
	assert_str(says.call(0.2)).is_empty()
	hud.show_hint("Hütte bauen", INF)
	hud.show_hint("Lager!", 4.0)
	assert_str(says.call(0.1)).is_equal("Lager!")
	hud.show_hint("Hütte drehen", INF)  # ein Blick weiter
	assert_str(says.call(9.0)).is_equal("Hütte")
	hud.show_hint("")
	assert_str(says.call(0.1)).is_equal("Lager!")
	assert_str(says.call(4.0)).is_empty()


## „Stufe N erreicht!“ samt Ton und das Banner zum neuen Zeitalter warten ebenso. Eine Warnung vor einem Angriff wartet nie.
func test_the_celebrations_wait_behind_a_window() -> void:
	var hud: Hud = (load("res://scenes/ui/hud.tscn") as PackedScene).instantiate()
	_screen.add_child(hud)
	var window := Control.new()
	hud.add_child(window)
	WindowFrame.open_in(window, "Fenster")
	await get_tree().process_frame
	hud._show_level_up(3)
	hud._raid_cloth.say("Angriff!")
	hud._raid_cloth.show()
	await get_tree().process_frame
	assert_bool(hud._level_cloth.visible).is_false()
	assert_bool(_parts_seen(hud).has(hud._raid_cloth)).is_true()
	window.hide()
	await get_tree().process_frame
	assert_bool(_parts_seen(hud).has(hud._level_cloth)).is_true()
	assert_str(hud._level_cloth.text).starts_with("Stufe 3 erreicht!")
	for celebration: String in ["Stufe", "Zeitalter"]:  # stehen sie schon da, läuft ihre Zeit hinter dem Fenster nicht ab
		if celebration == "Zeitalter":
			hud._level_fade.custom_step(Hud.LEVEL_SECONDS + 1.1)
			assert_bool(hud._level_cloth.visible).is_false()
			hud.show_age(GameData.load_json(GameData.AGES_PATH)["bronze_age"])
		var part: Control = hud._level_cloth if celebration == "Stufe" else hud._banner
		for open: bool in [true, false]:
			window.visible = open
			await get_tree().process_frame
			assert_array([part.visible, part.visibility_layer, part.can_process()]).override_failure_message(celebration).is_equal([true, 1 - int(open), not open])


## Was beim Bauen unten steht (Preis, Tasten, warum es nicht geht), kommt nach einer kurzen Meldung wieder. Erst wer aufhört, ist es los.
func test_the_building_hint_returns_after_a_message() -> void:
	var hud: Hud = (load("res://scenes/ui/hud.tscn") as PackedScene).instantiate()
	_screen.add_child(hud)
	hud.set_process(false)
	for building: bool in [true, false]:
		hud.show_hint("Hütte bauen", INF)
		if not building:
			hud.show_hint("")
		hud.show_hint("Ziel geschafft", 2.0)
		hud._process(1.9)
		assert_str(hud._hint.text).is_equal("Ziel geschafft")
		hud._process(0.2)
		assert_array([hud._hint.visible, hud._hint.text]).is_equal([true, "Hütte bauen"] if building else [false, "Ziel geschafft"])


## Was von der Anzeige zu sehen ist, ohne Fenster: Teil -> wo. Schrift und Bilder haben oben und unten 4 Punkte Luft, und rechts von einer Zahl
## ist nichts mehr.
func _parts_seen(hud: Hud) -> Dictionary[Control, Rect2]:
	var seen: Dictionary[Control, Rect2] = {}
	for child: Node in hud.get_children():
		if not child.find_children("*", "WindowFrame", true, false).is_empty():
			continue
		for part: Control in [child] + child.find_children("*", "Control", true, false):
			var at: Node = part
			while at is Control and (at as Control).visible and (at as Control).visibility_layer > 0 and (at as Control).modulate.a > 0.0:
				at = at.get_parent()
			if at == hud and (part in hud._parts() or part is Label or part is KeyText or part is TextureRect or part is PanelContainer or part is Button):
				seen[part] = part.get_global_rect()
				if part is Label or part is TextureRect:
					seen[part] = seen[part].grow_individual(0.0, -4.0, 0.0, -4.0)
				if part is Label and (part as Label).horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT:
					seen[part].size.x = part.get_minimum_size().x
	return seen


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
func test_every_page_of_the_menu_fits_the_smallest_screen(language: String, _test_parameters := [["de"], ["en"], ["pseudo"]]) -> void:
	_speak(language)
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
	assert_int(menu._home.find_children("*", "Button", true, false).size()).is_equal(7)
	for demo: bool in [true, false]:  # in der Probefassung stehen zwei Zeilen mehr da
		Program.demo = demo
		menu._show_home()
		await _check_home(menu)
	var hint: Label = menu._home.find_children("*", "Label", true, false).filter(func(label: Label) -> bool: return label.text.contains("in einem Bericht"))[0]
	hint.text = "Der Bericht vom letzten Mal: bericht.log"  # wie nach „Bericht-Ordner öffnen“: Die Tafel wird so klein wie ihr Text
	for i: int in 2:
		await get_tree().process_frame
	var card: Control = hint.get_parent().get_parent()
	assert_float(card.size.y).is_equal(card.get_combined_minimum_size().y)
	FileAccess.open(SaveGame.path(3), FileAccess.WRITE).store_string("kaputt")
	SaveGame._sound.clear()
	menu._show_slots("Alle drei Plätze sind belegt. Wähle, wohin das neue Spiel soll.")
	menu._say(MainMenu.CHANGED)
	assert_int(menu._page.find_children("*", "Button", true, false).size()).is_equal(3 * 4)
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
	assert_int(question._frame.body.get_child_count()).is_equal(5)  # Text, zwei Karten, was verschwindet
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
		return "" if button == null or not button.has_focus(ignore_hidden) else button.title.text if button is PictureButton else button.text
	assert_array([chosen.call(false), chosen.call(true)]).is_equal(["Neues Spiel", ""])
	for step: Array in [[KEY_DOWN, "Spielstände"], [KEY_DOWN, "Einstellungen"], [KEY_ENTER, "Allgemein"],
			[KEY_RIGHT, "Grafik"], [KEY_ENTER, "Grafik"], [KEY_ESCAPE, "Neues Spiel"], [KEY_ENTER, "Normal"], [KEY_RIGHT, "Lang"],
			[KEY_ENTER, "Mittel"], [KEY_LEFT, "Leicht"], [KEY_ENTER, "Magier"], [KEY_RIGHT, "Heiler"], [KEY_DOWN, "Als Heiler beginnen"],
			[KEY_LEFT, "Zurück"], [KEY_RIGHT, "Als Heiler beginnen"], [KEY_UP, "Heiler"], [KEY_UP, ""], [KEY_DOWN, "Heiler"], [KEY_ESCAPE, "Leicht"]]:
		while step[0] == KEY_ENTER and menu._is_fresh():  # so schnell drückt es niemand mit Absicht
			await get_tree().process_frame
		await _tap(step[0])
		assert_str(chosen.call(true)).override_failure_message("Nach %s: „%s“ statt „%s“" % [
			OS.get_keycode_string(step[0]), chosen.call(true), step[1]]).is_equal(step[1])
	SaveGame.dir = "user://saves"


## Unter den Modi liegt das Feld „Zahl der Welt“: Dort tippt man gleich los, Pfeile führen hindurch, Enter zum gewählten Modus und Esc eine Seite zurück.
func test_the_number_of_the_world_works_without_a_mouse() -> void:
	SaveGame.dir = "user://test_saves_none"
	var menu: MainMenu = auto_free(load("res://scenes/menu.tscn").instantiate())
	add_child(menu)
	menu._show_modes(1)
	while menu._is_fresh():
		await get_tree().process_frame
	var field := menu.find_child("WorldNumber", true, false) as LineEdit
	for keys: Array in [[KEY_4, KEY_X, KEY_2, KEY_SPACE, KEY_ENTER], [KEY_7, KEY_ESCAPE]]:
		await _tap(KEY_DOWN)
		assert_bool(field.has_focus()).is_true()
		for step: Array in [[KEY_DOWN, "Weiter mit „Normal“"], [KEY_LEFT, "Zurück"], [KEY_UP, ""], [KEY_UP, "Normal"], [KEY_DOWN, ""]]:
			await _tap(step[0])
			var focus: Control = get_viewport().gui_get_focus_owner()
			assert_str("" if focus == field else focus.title.text if focus is PictureButton else (focus as Button).text).is_equal(step[1])
		for key: Key in keys:
			await _tap(key)
		if keys.has(KEY_ENTER):
			assert_str(field.text).is_equal("42")
			assert_str((get_viewport().gui_get_focus_owner() as PictureButton).title.text).is_equal("Normal")
	assert_str(menu._number).is_equal("7")  # wer wiederkommt, tippt eine neue
	assert_bool(menu._home.visible).is_true()
	SaveGame.dir = "user://saves"


## Auf der ersten Seite steht alles frei auf dem Bild: Nichts ragt hinaus, nichts liegt übereinander.
func _check_home(menu: MainMenu) -> void:
	for i: int in 3:
		await get_tree().process_frame
	_check_words(menu)
	var parts: Array = menu._home.get_children().slice(1)  # das erste ist der dunkle Verlauf
	assert_int(parts.size()).is_equal(5)
	for part: Control in parts:
		assert_bool(_screen.get_visible_rect().encloses(part.get_global_rect())).override_failure_message("%s ragt hinaus: %s" % [part, part.get_global_rect()]).is_true()
		for other: Control in parts:
			assert_bool(part == other or not part.get_global_rect().intersects(other.get_global_rect())).override_failure_message(
				"%s und %s liegen übereinander: %s, %s" % [part, other, part.get_global_rect(), other.get_global_rect()]).is_true()


func _check_words(window: Node) -> void:
	if _pseudo:
		assert_array(Pseudo.leaks(window)).override_failure_message("%s: Das geht am Übersetzen vorbei: %s" % [window.name, Pseudo.leaks(window)]).is_empty()


## Mit den Pfeiltasten kommt man von der ersten Wahl zu allem, was sich drücken lässt.
func _check_arrows(window: Control) -> void:
	var able: Array = window.find_children("*", "Control", true, false).filter(func(part: Control) -> bool:
		return part.focus_mode == Control.FOCUS_ALL and part.is_visible_in_tree())
	var reached: Array = able.slice(0, 1)
	for part: Control in reached:  # wächst unterwegs
		for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			var next: Control = part.find_valid_focus_neighbor(side)
			if next != null and not next in reached:
				reached.append(next)
	var lost: Array = able.filter(func(part: Control) -> bool: return not part in reached)
	assert_array(lost).override_failure_message("%s: Mit den Pfeiltasten nicht zu erreichen: %s" % [window.name, lost]).is_empty()


## still: Hier ist alles auf einmal zu sehen, nichts rollt.
func _check(window: Control, open: String = "open", still: bool = false) -> void:
	if not open.is_empty():
		window.call(open)
	for i: int in 3:
		await get_tree().process_frame
	if not window is EndWindow:  # was darin steht, setzt dieser Test selbst ein; das echte prüft test_language
		_check_words(window)
	_check_arrows(window)
	var panel: PanelContainer = window.find_children("*", "PanelContainer", true, false)[0]
	var up: float = WindowFrame.PICTURE_UP if panel is WindowFrame and (panel as WindowFrame)._picture_place.is_visible_in_tree() else 0.0
	assert_bool(_pseudo or _screen.get_visible_rect().encloses(panel.get_global_rect().grow_side(SIDE_TOP, up))).override_failure_message(
		"%s passt nicht ins Bild: %s" % [window.name, panel.get_global_rect()]).is_true()  # 40 % länger als auf Deutsch passt nicht überall
	for bar: Control in window.find_children("*", "ScrollBar", true, false):
		assert_bool(still and not _pseudo and bar.is_visible_in_tree()).override_failure_message("%s zeigt einen Rollbalken" % window.name).is_false()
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
