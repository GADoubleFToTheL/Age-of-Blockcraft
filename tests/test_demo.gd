extends GdUnitTestSuite
## Die kostenlose Probefassung: Sie endet sauber vor dem ersten Zeitalter, das es nur im vollen Spiel gibt, nichts darin ist unerreichbar,
## und ihre Spielstände gehen dort weiter. Ohne den Schalter Program.demo ist alles wie immer.

const Pseudo := preload("res://tests/pseudo_translation.gd")
const WORLD: PackedScene = preload("res://scenes/world.tscn")
const LAST: int = 2  ## die Bronzezeit
const FULL_GOALS: Array[String] = ["iron_age", "first_iron", "first_crystal", "first_mana", "first_enchant", "medieval_age", "powder_age", "first_sulfur",
	"first_gunpowder", "iron_armor", "enchant_3", "great_portal"]  ## diese Ziele gibt es nur im vollen Spiel


func before() -> void:
	SaveGame.dir = "user://test_demo"
	DirAccess.make_dir_recursive_absolute(SaveGame.dir)
	Wins.path = "user://test_siege.cfg"
	OverwriteWindow.lock_seconds = 0.0


func before_test() -> void:
	Program.demo = true
	GameSession.slot = 1
	GameSession.world_seed = 7
	GameSession.mode_id = "normal"
	GameSession.class_id = "warrior"
	GameSession.load_save = false


func after_test() -> void:
	get_tree().paused = false  # ein offenes Endfenster hält auch den Testlauf an
	Program.demo = false
	Pseudo.speak("de")
	GameSession.nation = GameSession.DEFAULT_NATION


func after() -> void:
	for file: String in DirAccess.get_files_at(SaveGame.dir):
		DirAccess.remove_absolute(SaveGame.dir.path_join(file))
	DirAccess.remove_absolute(SaveGame.dir)
	DirAccess.remove_absolute(Wins.path)
	SaveGame.dir = "user://saves"
	Wins.path = "user://siege.cfg"
	OverwriteWindow.lock_seconds = 1.0
	GameSession.slot = 0
	GameSession.world_seed = 0
	GameSession.class_id = ""
	GameSession.load_save = false
	GameSession.difficulty_id = GameSession.DEFAULT_DIFFICULTY
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _village(age: int = 1) -> Village:
	var village := Village.new(99)
	village.research = Research.new(GameData.load_json(GameData.TECHS_PATH), GameData.load_json(GameData.AGES_PATH), GameData.load_json(GameData.ITEMS_PATH))
	village.research.age = age
	return village


## Reif für den Aufstieg: Die Forschungen sind da, der Preis liegt im Vorrat.
func _let_advance(village: Village) -> void:
	for tech: String in village.research.next_age()["required_techs"]:
		village.research.researched[tech] = true
	for item_id: String in village.research.next_age()["advance_cost"]:
		village.add_stock(item_id, int(village.research.next_age()["advance_cost"][item_id]))


func test_the_switch_is_off_and_the_data_names_one_end() -> void:
	assert_bool(OS.has_feature("probe")).is_false()
	var ages: Array = GameData.load_json(GameData.AGES_PATH).values()
	var ends: Array = ages.filter(func(age: Dictionary) -> bool: return age.get("demo_ends", false))
	assert_array(ends.map(func(age: Dictionary) -> int: return age["number"])).is_equal([LAST])
	assert_int(LAST).is_less(ages.size())
	for age: Dictionary in ages.slice(LAST):  # was das Endfenster über jedes spätere Zeitalter sagt
		assert_int(age.get("outlook", []).size()).override_failure_message(age["name"]).is_equal(3)
		for entry: Dictionary in age["outlook"]:
			assert_object(ItemSlot.icon_of(entry)).override_failure_message("kein Bild: %s" % entry).is_not_null()


## Wer auf etwas Späteres zeigt, liest überall, dass es im vollen Spiel kommt. Was hier noch kommt, heißt wie immer.
func test_later_things_say_so() -> void:
	var blocks: Dictionary = GameData.load_json(GameData.BLOCKS_PATH)
	var units: Dictionary = GameData.load_json(GameData.UNITS_PATH)
	var buildings: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)
	var pickaxe: Dictionary = GameData.load_json(GameData.RECIPES_PATH)["iron_pickaxe"]
	var village: Village = _village()
	var said := func() -> Array: return [village.research.research_problem("iron_working", village, null), village.research.mine_problem(blocks["iron_ore"]),
		village.research.building_problem(units["swordsman"]), Crafting.problem(pickaxe, "smithy", village.research, buildings)]
	assert_array(said.call()).is_equal(["Ab Eisenzeit, im vollen Spiel", "Ab Eisenzeit, im vollen Spiel", "Ab Eisenzeit, im vollen Spiel", "Ab Eisenzeit, im vollen Spiel"])
	assert_str(village.research.research_problem("smelting", village, null)).is_equal("Ab Bronzezeit")
	village.research.age = 4  # Stand aus dem vollen Spiel: Was er erreicht hat, bleibt offen
	assert_str(village.research.research_problem("firearms", village, null)).is_equal("Ab Pulverzeit, im vollen Spiel")
	assert_str(village.research.building_problem({"age": 4, "requires_tech": "castles"})).starts_with("Braucht die Forschung")
	Program.demo = false
	village.research.age = 1
	assert_array(said.call().slice(0, 3)).is_equal(["Ab Eisenzeit", "Ab Eisenzeit", "Ab Eisenzeit"])
	assert_str(said.call()[3]).starts_with("Braucht die Forschung „Eisenwerkzeug“")
	for path: String in [GameData.MODES_PATH, GameData.BUILDINGS_PATH, GameData.AI_PATH, GameData.CLASSES_PATH, GameData.TECHS_PATH, GameData.ITEMS_PATH,
			GameData.WORLD_PATH]:  # ohne den Schalter gilt, was in den Daten steht
		assert_dict(GameData.load_json(path)).is_equal(JSON.parse_string(FileAccess.get_file_as_string(path)))


## Die Seite „Magie“ gibt es hier nur zum Ansehen: Das Schild sagt es, und nichts darauf steht golden als Nächstes da. Ein Stand aus dem vollen
## Spiel, der schon so weit ist, sieht sie wie dort.
func test_the_magic_page_is_only_to_look_at() -> void:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	for case: Array in [[true, LAST, "Runenkunde", "Ab Eisenzeit, im vollen Spiel"], [true, LAST + 1, "Als Nächstes: Runenkunde", "Braucht Eisenwerkzeug"],
			[false, LAST, "Als Nächstes: Runenkunde", "Ab Eisenzeit"]]:
		Program.demo = case[0]
		var tree: ResearchTree = auto_free(ResearchTree.new())
		tree.magic = true
		add_child(tree)
		tree.setup(_village(case[1]), Inventory.new(items, 9, 18), items)
		tree.open()
		await get_tree().process_frame
		var only_to_look: bool = not case[2].begins_with("Als")
		assert_str(tree._explain.title.text).is_equal(case[2])
		assert_str(tree._explain.state.text).is_equal(case[3])
		assert_bool(tree._next_mark.visible).is_equal(not only_to_look)
		assert_bool(tree._full_sign.is_visible_in_tree()).is_equal(only_to_look)


## Auch beim Herstellen: Die Kachel sagt „Im vollen Spiel“ statt der Forschung, und die Tafel sagt es leise. Orange hieße: Das fehlt dir noch.
func test_recipes_of_the_full_game_say_so() -> void:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	for demo: bool in [true, false]:
		Program.demo = demo
		var window: InventoryWindow = auto_free(InventoryWindow.new())
		add_child(window)
		window.setup(Inventory.new(items, 9, 18), items)
		window.setup_crafting(GameData.load_json(GameData.RECIPES_PATH), GameData.load_json(GameData.BUILDINGS_PATH), _village(LAST).research)
		window.show_station("smithy")
		window.open()
		for recipe: String in ["iron_armor", "bronze_armor", ""]:
			window._pointed = recipe
			window._describe()
			assert_object(window._problem.get_theme_color("font_color")).override_failure_message("%s, Probefassung: %s" % [recipe, demo]) \
				.is_equal(WindowFrame.QUIET if demo and recipe == "iron_armor" else WindowFrame.MISSING)
		assert_str((window._locks["iron_armor"].get_child(1).get_child(0) as Label).text).is_equal("Im vollen Spiel" if demo else "Forschung")
		assert_str((window._locks["bronze_armor"].get_child(1).get_child(0) as Label).text).is_equal("Forschung")
		assert_str(window._tiles["iron_armor"].note.text).is_equal("Eisenwerkzeug")  # die breite sagt beides
		for lock: Array in [["iron_sword", "Eisenwerkzeug"], ["pistol", "Schusswaffen"], ["iron_pickaxe", "Eisenwerkzeug"]]:
			assert_str(window._tiles[lock[0]].note.text).is_equal("Im vollen Spiel" if demo else lock[1])
		assert_str(window._tiles["bronze_sword"].note.text).is_equal("Bronzewerkzeug")


## Das Große Portal kommt erst nach dem Ende: Kein Spielmodus darf es hier als Weg zum Sieg nennen.
func test_no_mode_promises_what_never_comes() -> void:
	var modes: Dictionary = GameData.load_json(GameData.MODES_PATH)
	for id: String in modes:
		assert_str(modes[id]["description"] + modes[id].get("goal_text", "")).not_contains("Portal")
		assert_str(modes[id]["description"]).is_not_empty()
		assert_int(int(modes[id].get("goal_age", 1))).override_failure_message("'%s' ist nicht zu gewinnen" % id).is_less_equal(LAST)
	assert_str(modes["long"]["description"]).contains("Gewonnen hast du, wenn alle seine Gebäude")


## Was man bis zur Bronzezeit abbauen, schmelzen oder herstellen kann, als Gegenstände. Kisten zählen nicht: Sie sind irgendwann leer.
func _makeable() -> Array:
	var recipes: Array = GameData.load_json(GameData.RECIPES_PATH).values()
	var techs: Dictionary = GameData.load_json(GameData.TECHS_PATH)
	var crafted: Array = recipes.map(func(recipe: Dictionary) -> String: return recipe["result"]["item"])
	var made: Array = GameData.load_json(GameData.BLOCKS_PATH).values().filter(func(block: Dictionary) -> bool:
		return int(block["age"]) <= LAST and block["drop"] != null and not block["drop"]["item"] in crafted).map(func(block: Dictionary) -> String: return block["drop"]["item"])
	var ways: Array = recipes.filter(func(recipe: Dictionary) -> bool: return int(techs.get(recipe.get("requires_tech", ""), {}).get("age", 1)) <= LAST) \
		.map(func(recipe: Dictionary) -> Array: return [recipe["key"].values(), recipe["result"]["item"]])
	for building: Dictionary in GameData.load_json(GameData.BUILDINGS_PATH).values():
		if int(building["age"]) <= LAST and building.has("recipe"):
			ways.append([building["recipe"]["input"].keys(), building["recipe"]["output"].keys()[0]])
	for i: int in ways.size():  # jede Runde kommt mindestens ein Gegenstand dazu, oder es ist Schluss
		for way: Array in ways:
			if not way[1] in made and way[0].all(func(item_id: String) -> bool: return item_id in made):
				made.append(way[1])
	return made


## Alle Texte eines Eintrags aus data/, ohne das, was es erst in späteren Zeitaltern gibt.
func _texts(entry: Variant) -> Array:
	if entry is String:
		return [entry]
	if entry is Array:
		return entry.reduce(func(all: Array, part: Variant) -> Array: return all + _texts(part), [])
	if not entry is Dictionary or int(entry.get("age", 1)) > LAST:
		return []
	return _texts(entry.keys().filter(func(key: String) -> bool: return key != "demo").map(func(key: String) -> Variant: return entry[key]))


## Kein Text nennt beim Namen, was es hier nie gibt: keine Klasse verspricht Schusswaffen, keine Forschung die Schreibstube.
func test_no_text_names_what_never_comes() -> void:
	var made: Array = _makeable()
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var never: Array = items.keys().filter(func(id: String) -> bool: return not id in made).map(func(id: String) -> String: return items[id]["name"])
	for path: String in [GameData.AGES_PATH, GameData.TECHS_PATH, GameData.BUILDINGS_PATH, GameData.UNITS_PATH]:
		for entry: Dictionary in GameData.load_json(path).values():
			if int(entry.get("number", entry.get("age", 1))) > LAST:
				never.append(entry["name"])
	never.erase("Wächter")  # so heißt auch der Mann im Wachturm
	assert_array(never).contains(["Eisen", "Mana", "Markt", "Ritter", "Schusswaffen", "Eisenzeit"])
	for path: String in [GameData.CLASSES_PATH, GameData.TECHS_PATH, GameData.BUILDINGS_PATH, GameData.UNITS_PATH, GameData.MODES_PATH, GameData.DIFFICULTIES_PATH,
			GameData.GUIDE_PATH, GameData.AI_PATH]:
		var texts: Array = _texts(GameData.load_json(path))
		assert_int(texts.size()).is_greater(5)
		for text: String in texts:
			for name: String in never:
				assert_str(text).override_failure_message("%s nennt „%s“: %s" % [path, name, text]).not_contains(name)


## Auch nicht beim Zeigen auf die Forschungspunkte oder auf Ausrüstung. Im vollen Spiel steht es da.
func test_hints_name_nothing_that_never_comes() -> void:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	for demo: bool in [true, false]:
		Program.demo = demo
		var tree: ResearchTree = auto_free(ResearchTree.new())
		add_child(tree)
		tree.setup(_village(), Inventory.new(items, 9, 18), items)
		assert_str((tree._points.get_parent() as Control).tooltip_text).is_equal("Forschungspunkte bringen Denkerhütte, Ziele\nund Bronze im Dorf-Vorrat" if demo
			else "Forschungspunkte bringen Denkerhütte, Schreibstube, Ziele\nund seltene Rohstoffe im Dorf-Vorrat (Bronze, Eisen, Kristall)")
		assert_str(ItemSlot.tooltip({"item": "bronze_pickaxe", "count": 1}, items)).starts_with("Bronze-Spitzhacke (Werkzeug)" if demo
			else "Bronze-Spitzhacke (Werkzeug, Platz für 1 Verzauberung)")


## Was hier offen ist, lässt sich auch bezahlen: mit dem, was man bis zur Bronzezeit gewinnen kann. Nur das Eisen für die Laterne liegt allein
## in Kisten, und die Tafel sagt es. In keiner Kiste liegt etwas, das hier niemand braucht.
func test_everything_open_can_be_paid() -> void:
	var made: Array = _makeable()
	var techs: Dictionary = GameData.load_json(GameData.TECHS_PATH)
	var lacking: Dictionary = {}
	for path: String in [GameData.TECHS_PATH, GameData.BUILDINGS_PATH, GameData.UNITS_PATH, GameData.RECIPES_PATH, GameData.AGES_PATH]:
		var entries: Dictionary = GameData.load_json(path)
		for id: String in entries:
			var entry: Dictionary = entries[id]
			var age: int = maxi(int(entry.get("age", 1)), int(techs.get(entry.get("requires_tech", ""), {}).get("age", 1)))
			if int(entry.get("number", age + 1)) > LAST + 1 or age > LAST:  # der letzte Aufstieg beendet die Demo, auch ihn bezahlt man
				continue
			for item_id: String in entry.get("cost", {}).keys() + entry.get("advance_cost", {}).keys() + entry.get("key", {}).values():
				if not item_id in made:
					lacking.get_or_add(id, []).append(item_id)
	assert_dict(lacking).is_equal({"lantern": ["iron"]})
	assert_str(GameData.load_json(GameData.ITEMS_PATH)["iron"].get("source", "")).is_equal("Eisen gibt es nur in Kisten")
	var loot: Dictionary = {}
	for find: Dictionary in GameData.load_json(GameData.WORLD_PATH)["finds"].values():
		loot.merge(find["loot"])
	assert_array(loot.keys().filter(func(item_id: String) -> bool: return not item_id in made)).is_equal(["iron"])


## Jedes Ziel auf der Seite ist zu schaffen, und keins fehlt ohne Grund.
func test_every_goal_can_be_reached() -> void:
	var goals: Dictionary = GameData.load_json(GameData.MILESTONES_PATH)
	for demo: bool in [true, false]:
		Program.demo = demo
		var village: Village = _village()
		village.enemies = [Village.new(10)]
		var page: GoalsWindow = auto_free(GoalsWindow.new())
		add_child(page)
		page.setup(village, goals, true)
		assert_array(page._goals.keys()).is_equal(goals.keys().filter(func(id: String) -> bool: return not demo or not id in FULL_GOALS))


## Der Gegner kann in der Probefassung jeden Schritt seines Plans wirklich tun: Was offen bliebe, dafür legte er für immer alles zurück. Er hat
## am Ende genug Leute für Angriffe, die wachsen, und im vollen Spiel ist sein Plan unverändert.
func test_every_nation_finishes_its_plan() -> void:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var buildings: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)
	var units: Dictionary = GameData.load_json(GameData.UNITS_PATH)
	var written: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GameData.AI_PATH))["nations"]
	var made: Array = _makeable()  # anderes bekommt auch er nie
	for nation: String in written:
		GameSession.nation = nation
		for grade: String in GameData.load_json(GameData.DIFFICULTIES_PATH):
			for mode: String in ["normal", "fast", "long"]:
				var name: String = "%s, %s, %s: " % [nation, grade, mode]
				var config: Dictionary = GameData.load_game(GameData.AI_PATH, mode, grade)
				var village: Village = _village()
				var brain: AiVillage = auto_free(AiVillage.new())
				brain.configure(village, config, buildings, units, items)
				for item_id: String in made:
					village.add_stock(item_id, 99999)
				village.research.points = 99999.0
				var people: Dictionary = {}
				var built: Dictionary = {config["start_building"]: 1}
				for step: Dictionary in brain._plan:
					if step.has("advance"):
						assert_bool(village.research.advance(village, null)).override_failure_message(name + "kein Aufstieg bei %s" % step).is_true()
					elif step.has("research"):
						assert_bool(village.research.research(step["research"], village, null)).override_failure_message(name + "geht nie: %s" % step).is_true()
					else:
						var what: Dictionary = buildings[step["build"]] if step.has("build") else units[step["train"]]
						assert_str(village.research.building_problem(what)).override_failure_message(name + "geht nie: %s" % step).is_empty()
						assert_bool(step.has("build") or built.has(what["trained_in"])).override_failure_message(name + "kein Gebäude für %s" % step).is_true()
						(built if step.has("build") else people)[step.get("build", step.get("train"))] = roundi(step.get("count", 1))
				assert_int(village.research.age).is_equal(LAST)
				var soldiers: int = people.values().reduce(func(a: int, b: int) -> int: return a + b, 0)
				var gatherers: int = built["storehouse"] * buildings["storehouse"]["spawns"].size()
				assert_int(soldiers + gatherers).override_failure_message(name + "mehr Leute als Platz").is_less_equal(int(config["unit_limit"]))
				assert_int(soldiers - int(config["attack"]["guard"])).override_failure_message(name + "zu wenige greifen an") \
					.is_greater_equal(12 if grade == "medium" else 5)
		Program.demo = false
		var full: AiVillage = auto_free(AiVillage.new())
		full.configure(_village(), GameData.load_game(GameData.AI_PATH, "normal", "medium"), buildings, units, items)
		assert_array(full._plan).is_equal(written[nation]["plan"])
		Program.demo = true


func _world() -> Node:
	var world: Node = auto_free(WORLD.instantiate())
	add_child(world)
	for viewer: VoxelViewer in world.find_children("*", "VoxelViewer", true, false):
		viewer.view_distance = mini(viewer.view_distance, 32)
	return world


func _press(action: String) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
	for i: int in 2:
		await get_tree().process_frame


func _click(part: Control) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = part.get_global_rect().get_center() * get_viewport().get_stretch_transform().get_scale()
		event.global_position = event.position
		Input.parse_input_event(event)
	for i: int in 2:
		await get_tree().process_frame


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().process_frame


func _words(part: Node) -> String:
	return " | ".join(part.find_children("*", "Label", true, false).filter(func(label: Label) -> bool: return label.is_visible_in_tree()) \
		.map(func(label: Label) -> String: return label.text))


## Forschung öffnen und auf „Aufsteigen“ drücken.
func _advance(world: Node) -> void:
	await _press("research")
	var tree: ResearchTree = world._player._hud.research_tree
	assert_bool(tree.visible).is_true()
	assert_bool(tree._advances[tree._next].disabled).is_false()
	await _click(tree._advances[tree._next])


## Alles für die Eisenzeit beisammen: Der Klick auf „Aufsteigen“ zeigt das Fenster statt des Aufstiegs, bezahlt ist nichts, Esc spielt weiter,
## und der Knopf führt zum Startbildschirm. Der Stand von dort lädt im vollen Spiel, und dort klappt der Aufstieg.
func test_the_demo_ends_in_a_window_and_its_save_goes_on_in_the_full_game() -> void:
	var world: Node = _world()
	var village: Village = world._village
	var window: EndWindow = world._player._hud.end_window
	_let_advance(village)
	await _advance(world)  # in die Bronzezeit geht es wie immer
	assert_int(village.research.age).is_equal(LAST)
	assert_bool(window.visible).is_false()
	_let_advance(village)
	var stock: Dictionary = village.stock.duplicate()
	var chosen: Array = []
	world._player.menu_chosen.disconnect(world._on_menu_chosen)  # sonst wechselte mitten im Testlauf die Szene; das Speichern steht unten
	world._player.menu_chosen.connect(func(action: String) -> void: chosen.append(action))
	for leaves: bool in [false, true]:
		await _advance(world)
		assert_bool(window.visible).is_true()
		assert_bool(world._player._hud.research_tree.visible).is_false()
		assert_str(_words(window)).contains("Geschafft!").contains("Steinzeit und Bronzezeit gemeistert").contains("Hier endet die Demo") \
			.contains("Eisenzeit").contains("Mittelalter").contains("Pulverzeit").not_contains("Spielzeit")
		assert_bool(window._again.is_visible_in_tree()).is_false()
		assert_str(window._to_menu.text).is_equal("Speichern und zum Startbildschirm")
		assert_int(village.research.age).is_equal(LAST)
		assert_dict(village.stock).is_equal(stock)
		if leaves:
			await _click(window._to_menu)
			assert_array(chosen).is_equal(["menu"])
			assert_bool(await world.save_game("leave")).is_true()  # das Speichern klappt auch, während das Spiel steht
			assert_bool(get_tree().paused and window.visible).is_true()
		else:
			await _press("release_mouse")
			assert_bool(window.visible).is_false()
			assert_object(world._player._window).is_null()
			assert_bool(get_tree().paused).is_false()
	assert_bool(window._note.visible).is_true()
	var slot: int = GameSession.slot
	GameSession.slot = 0  # diese Partie wird nicht gespeichert, also geht auch nichts weiter
	window.show_demo_end(village.research)
	world._player._hud.research_tree._describe()
	assert_bool(window._note.visible).is_false()
	assert_str(window._to_menu.text).is_equal("Zum Startbildschirm")
	assert_str(world._player._hud.research_tree._explain.text.text).is_equal("Hier endet die Demo.")
	GameSession.slot = slot
	world._player.show_end("won", "Sieg", [[["Spielzeit", "1 min"]], []], "", ["Noch eine Partie", ""])  # danach gewonnen: wieder das gewohnte Fenster
	assert_str(_words(window)).contains("Gewonnen!").contains("Spielzeit").not_contains("Demo").not_contains("Eisenzeit")
	assert_bool(window._again.is_visible_in_tree()).is_true()
	assert_bool(await world.save_game("leave")).is_true()
	world.free()

	Program.demo = false
	GameSession.load_save = true
	world = _world()
	village = world._village
	assert_int(village.research.age).is_equal(LAST)
	assert_dict(village.stock).is_equal(stock)
	await _advance(world)
	assert_int(village.research.age).is_equal(LAST + 1)
	assert_bool(world._player._hud.end_window.visible).is_false()
	assert_object(world._player._hud._banner).is_not_null()
	assert_int(village.get_stock("bronze")).is_less(int(stock["bronze"]))


## Solange der Spieler das Ende der Probefassung liest, steht das Spiel, auch hinter einem anderen Programm (Alt+Tab): Hier gibt niemand auf wie
## bei „Gewonnen!“. Der Nachbar griff sonst weiter an, und das automatische Speichern sicherte den Verlust. Danach geht alles weiter.
func test_no_time_passes_behind_the_demo_end(in_map: bool, _test_parameters := [[false], [true]]) -> void:
	var world: Node = _world()
	var player: Player = world._player
	var window: EndWindow = player._hud.end_window
	world._village.research.age = LAST
	_let_advance(world._village)
	player._ground_loaded = true  # sonst gälte das Spiel noch als Laden, und Alt+Tab bliebe ohne Folge
	world._ai._started = true  # das Dorf des Nachbarn braucht hier niemand, nur seine Uhr
	if in_map:
		await _press("map_view")
	await _advance(world)
	assert_bool(window.visible).is_true()
	DirAccess.remove_absolute(SaveGame.path(1))
	world._autosave_seconds = 0.001  # in jedem Bild fällig
	world._autosave_left = 0.0
	var clocks := func() -> Array: return [world._play_time, world._daylight.time, world._ai._time]
	var before: Array = clocks.call()
	for what: int in [0, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_IN]:
		if what > 0:
			get_tree().notification(what)
		await _frames(20)
		assert_array(clocks.call()).is_equal(before)
		assert_bool(FileAccess.file_exists(SaveGame.path(1))).is_false()
		assert_bool(window.visible).is_true()
		assert_bool(player._hud.pause_menu.visible).is_false()
	await _press("release_mouse")
	assert_bool(window.visible or player._hud.pause_menu.visible).is_false()
	assert_bool(player._map_view.active).is_equal(in_map)
	await _frames(20)
	var after: Array = clocks.call()
	for i: int in before.size():
		assert_float(after[i]).is_greater(before[i])
	assert_bool(FileAccess.file_exists(SaveGame.path(1))).is_true()


## Ein Stand aus dem vollen Spiel, weiter als die Probefassung reicht: Er lädt, behält alles und lässt sich wieder speichern.
func test_a_later_save_keeps_everything() -> void:
	assert_int(DirAccess.copy_absolute("res://tests/saves/pulverzeit.sav", SaveGame.path(1))).is_equal(OK)
	GameSession.load_save = true
	GameSession.class_id = String(SaveGame.read_header(1).get("class", ""))
	var before_load: Dictionary = SaveGame.read(1)["villages"][0]["research"]
	var world: Node = _world()
	await _press("research")
	assert_bool(world._player._hud.research_tree._full_sign.visible).is_false()
	assert_bool(await world.save_game()).is_true()
	world.free()
	var after_save: Dictionary = SaveGame.read(1)["villages"][0]["research"]
	assert_str(after_save["age_id"]).is_equal("powder_age")
	assert_dict(after_save["researched"]).is_equal(before_load["researched"])
	assert_dict(after_save["reached"]).contains_keys(before_load["reached"].keys())


## Wer nur die Anleitung liest, erfährt es ganz oben, und unter der Tabelle der Kisten steht, was hier anders darin liegt. tools/bauen.sh setzt
## die Zeilen mit @PROBE@ nur in die Probefassung.
func test_the_guides_say_it_first() -> void:
	var loot: Array = GameData.load_json(GameData.WORLD_PATH)["finds"].values().slice(2).map(func(find: Dictionary) -> String: return str(int(find["loot"].get("bronze", 0))))
	for guide: String in ["anleitung", "anleitung_en"]:
		var lines: PackedStringArray = FileAccess.get_file_as_string("res://tools/bau/%s.txt" % guide).split("\n")
		var marked: Array = range(lines.size()).filter(func(i: int) -> bool: return lines[i].begins_with("@PROBE@"))
		assert_int(lines.size() - 1 - marked.size()).override_failure_message(guide + ": zu lang").is_less_equal(430)
		var chests: int = marked.pop_back()
		assert_str(lines[chests - 1]).starts_with("Altes Portal  " if guide == "anleitung" else "Ancient Portal  ")
		assert_array(RegEx.create_from_string("\\d+").search_all(lines[chests]).map(func(hit: RegExMatch) -> String: return hit.get_string())).is_equal(loot)
		assert_array(marked).override_failure_message(guide + ": nicht unter dem Titel").is_equal(range(4, 4 + marked.size()))
		assert_int(marked.size()).is_greater(2)
		for i: int in marked + [chests]:
			assert_int(lines[i].trim_prefix("@PROBE@").length()).override_failure_message("%s: zu lang: %s" % [guide, lines[i]]).is_less_equal(80)


## In der kleinsten Bildgröße ist alles Neue ganz zu sehen und liegt auf nichts anderem, in beiden Sprachen.
func test_everything_new_fits_the_smallest_screen(language: String, _test_parameters := [["de"], ["en"]]) -> void:
	Pseudo.speak(language)
	var screen: SubViewport = auto_free(SubViewport.new())
	screen.size = Vector2i(1152, 648)
	add_child(screen)
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	for page: Array in [[1, false], [LAST, false], [LAST, true]]:
		var village: Village = _village(page[0])
		var tree := ResearchTree.new()
		tree.magic = page[1]
		tree.theme = WindowFrame.look()
		tree.set_anchors_preset(Control.PRESET_FULL_RECT)
		screen.add_child(tree)
		tree.setup(village, Inventory.new(items, 9, 18), items)
		tree.open()
		await get_tree().process_frame
		var sign: Label = tree._full_sign
		assert_bool(sign.visible).is_true()
		assert_bool((tree._frame.body if tree.magic else tree._canvas).get_global_rect().encloses(sign.get_global_rect())).is_true()
		assert_float(sign.size.x).is_greater_equal(sign.get_minimum_size().x)
		for part: Control in tree._tiles.values() + tree._advances.values():
			assert_bool(part.visible and part.get_global_rect().intersects(sign.get_global_rect())).override_failure_message("%s liegt auf dem Schild" % part).is_false()
		tree._point_at("rune_mastery" if tree.magic else "firearms")
		assert_str(tree._explain.state.text).is_equal("Ab Pulverzeit, im vollen Spiel" if language == "de" else "Gunpowder Age, in the full game")
		tree.free()
	var bag := InventoryWindow.new()
	bag.theme = WindowFrame.look()
	screen.add_child(bag)
	bag.setup(Inventory.new(items, 9, 18), items)
	bag.setup_crafting(GameData.load_json(GameData.RECIPES_PATH), GameData.load_json(GameData.BUILDINGS_PATH), _village(LAST).research)
	bag._research.researched["fire"] = true
	bag.open()
	bag._pointed = "lantern"
	bag._describe()
	await _frames(3)
	assert_str(bag._problem.text).ends_with(" – Eisen gibt es nur in Kisten" if language == "de" else " – iron is only found in chests")
	assert_float((bag._problem.get_parent() as Control).size.y).override_failure_message("die Tafel schneidet den Grund ab").is_less_equal(InventoryWindow.SLATE.size.y)
	bag.free()
	var window := EndWindow.new()
	window.theme = WindowFrame.look()
	screen.add_child(window)
	window.show_demo_end(_village(LAST).research)
	window.open()
	for i: int in 3:
		await get_tree().process_frame
	assert_bool(screen.get_visible_rect().encloses(window._frame.get_global_rect())).override_failure_message("Endfenster: %s" % window._frame.get_global_rect()).is_true()
	assert_int(window._ages.get_child_count()).is_equal(3)
	assert_str(_words(window)).contains("Sieg durch das Große Portal" if language == "de" else "Victory through the Great Portal")
	window.free()
	var menu: MainMenu = auto_free(load("res://scenes/menu.tscn").instantiate())
	screen.add_child(menu)
	for i: int in 3:
		await get_tree().process_frame
	var ribbon: Label = menu._home.find_children("*", "Label", true, false).filter(func(label: Label) -> bool: return label.theme_type_variation == &"Ribbon")[0]
	assert_str(_words(menu._home)).contains("Steinzeit und Bronzezeit" if language == "de" else "Stone Age and Bronze Age")
	for part: Control in menu._home.get_children().slice(1):
		assert_bool(screen.get_visible_rect().encloses(part.get_global_rect())).override_failure_message("%s ragt hinaus" % part).is_true()
		assert_bool(part.is_ancestor_of(ribbon) or not part.get_global_rect().intersects(ribbon.get_global_rect())).override_failure_message(
			"%s liegt auf dem Fähnchen: %s, %s" % [part, part.get_global_rect(), ribbon.get_global_rect()]).is_true()
