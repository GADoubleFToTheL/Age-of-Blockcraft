extends GdUnitTestSuite
## Klasse der Figur: Erfahrung, Stufen, Klassenbaum, Umlernen, Zahlen der Fähigkeiten und die Auswahl im Startbildschirm.

const ITEMS: Dictionary = {"wood": {"name": "Holz", "stack_size": 64}, "stone": {"name": "Stein", "stack_size": 64}}
const CONFIG: Dictionary = {
	"experience": {"block": 1.0, "building": 2.0},
	"levels": [0.0, 10.0, 30.0, 60.0],
	"per_level": [{"stat": "ability_power", "op": "add", "value": 0.1}],
	"respec_cost": {"wood": 10, "stone": 5},
	"classes": {"test": {"name": "Prüfer", "effects": [{"stat": "max_health", "op": "mul", "value": 1.5}], "tree": {
		"bolt": {"name": "Blitz", "level": 1, "free": true, "description": "{damage} Schaden, Umkreis {radius}",
			"ability": {"slot": 1.0, "kind": "shot", "energy": 20.0, "cooldown": 2.5, "damage": 10.0, "radius": 1.5}},
		"tough": {"name": "Zäh", "level": 1, "effects": [{"stat": "max_health", "op": "add", "value": 20.0}]},
		"wide": {"name": "Weit", "level": 1, "effects": [{"stat": "bolt.radius", "op": "add", "value": 2.0}]},
		"late": {"name": "Spät", "level": 3, "requires": ["bolt", "wide"], "effects": [{"stat": "bolt.damage", "op": "mul", "value": 2.0}]},
	}}},
}

var _village: Village
var _inventory: Inventory


func before_test() -> void:
	_village = Village.new(5)
	_inventory = Inventory.new(ITEMS, 9, 9)


func _hero() -> Hero:
	return Hero.new(CONFIG, "test", ITEMS)


func test_without_a_class_nothing_changes() -> void:
	for hero: Hero in [Hero.new(), Hero.new(CONFIG, "gone", ITEMS)]:
		hero.gain("block", 500.0)
		assert_float(hero.xp).is_equal(0.0)
		assert_int(hero.age).is_equal(1)
		for stat_name: String in Research.STATS + Hero.HERO_STATS:
			assert_float(hero.stat(stat_name, 7.5)).is_equal(7.5)


func test_experience_raises_the_level_and_gives_points() -> void:
	var hero: Hero = _hero()
	var levels: Array[int] = []
	hero.level_up.connect(func(level: int) -> void: levels.append(level))
	assert_float(hero.level_share()).is_equal(0.0)
	hero.gain("block", 9.5)
	assert_int(hero.age).is_equal(1)
	assert_float(hero.level_share()).is_equal_approx(0.95, 0.001)
	hero.gain("unknown", 100.0)  # wofür es keine Erfahrung gibt, das zählt nicht
	hero.gain("block", 0.5)
	assert_int(hero.age).is_equal(2)
	assert_float(hero.level_share()).is_equal(0.0)
	assert_float(hero.points).is_equal(1.0)
	assert_str(hero.advance_problem(_village, _inventory)).is_equal("noch 20 Erfahrung bis Stufe 3")
	hero.gain("building", 30.0)  # 60 Erfahrung auf einmal: zwei Stufen, zwei Punkte
	assert_int(hero.age).is_equal(4)
	assert_float(hero.points).is_equal(3.0)
	assert_array(levels).contains_exactly([2, 4])
	assert_float(hero.level_share()).is_equal(1.0)  # höher geht es nicht
	assert_str(hero.advance_problem(_village, _inventory)).is_equal("höchste Stufe erreicht")


func test_learning_needs_level_point_and_requirement() -> void:
	var hero: Hero = _hero()
	assert_bool(hero.researched.has("bolt")).is_true()  # von Anfang an gelernt
	assert_float(hero.stat("max_health", 100.0)).is_equal(150.0)
	assert_str(hero.research_problem("tough", _village, _inventory)).is_equal("Kein Klassenpunkt frei")
	assert_str(hero.research_problem("late", _village, _inventory)).is_equal("Ab Stufe 3")
	hero.gain("block", 30.0)
	assert_str(hero.research_problem("late", _village, _inventory)).is_equal("Braucht Weit")
	assert_bool(hero.research("wide", _village, _inventory)).is_true()
	assert_bool(hero.research("late", _village, _inventory)).is_true()
	assert_bool(hero.research("tough", _village, _inventory)).is_false()  # beide Punkte sind weg
	assert_float(hero.points).is_equal(0.0)


func test_ability_numbers_follow_level_and_upgrades() -> void:
	var hero: Hero = _hero()
	assert_str(hero.description("bolt")).is_equal("10 Schaden, Umkreis 1,5 Wartezeit: 2,5 s.")
	hero.gain("block", 30.0)  # Stufe 3: 20 % stärker, aber weder teurer noch weiter
	assert_float(hero.ability("bolt")["damage"]).is_equal_approx(12.0, 0.001)
	assert_float(hero.ability("bolt")["energy"]).is_equal(20.0)
	hero.research("wide", _village, _inventory)
	hero.research("late", _village, _inventory)
	assert_str(hero.description("bolt")).is_equal("24 Schaden, Umkreis 3,5 Wartezeit: 2,5 s.")
	assert_float(CONFIG["classes"]["test"]["tree"]["bolt"]["ability"]["damage"]).is_equal(10.0)  # die Daten bleiben, wie sie sind


func test_respec_costs_per_learned_field_and_gives_all_points_back() -> void:
	var hero: Hero = _hero()
	assert_str(hero.respec_problem(_village, _inventory)).is_equal("Noch keine Punkte verteilt")
	hero.gain("block", 60.0)
	hero.research("tough", _village, _inventory)
	hero.research("wide", _village, _inventory)
	assert_dict(hero.respec_cost()).is_equal({"wood": 20, "stone": 10})
	_village.stock = {"wood": 15, "stone": 50}
	assert_str(hero.respec_problem(_village, _inventory)).is_equal("Es fehlen: 5 Holz")
	assert_bool(hero.respec(_village, _inventory)).is_false()
	assert_float(hero.points).is_equal(1.0)
	_inventory.add("wood", 5)  # der Rest kommt aus dem Rucksack, wie beim Bauen
	assert_bool(hero.respec(_village, _inventory)).is_true()
	assert_float(hero.points).is_equal(3.0)
	assert_array(hero.researched.keys()).contains_exactly(["bolt"])
	assert_int(_inventory.count("wood")).is_equal(0)
	assert_dict(_village.stock).is_equal({"stone": 40})


func test_saved_hero_comes_back_without_fields_that_are_gone() -> void:
	var hero: Hero = _hero()
	hero.gain("block", 30.5)
	hero.research("tough", _village, _inventory)
	hero.research("wide", _village, _inventory)
	var loaded: Hero = _hero()
	loaded.load_state(hero.save_state())
	assert_dict(loaded.save_state()).is_equal(hero.save_state())
	assert_int(loaded.age).is_equal(3)
	assert_float(loaded.points).is_equal(0.0)
	loaded = _hero()
	loaded.load_state({"xp": 30.0, "learned": ["bolt", "tough", "gone"]})
	assert_array(loaded.researched.keys()).contains_exactly(["bolt", "tough"])
	assert_float(loaded.points).is_equal(1.0)
	loaded = _hero()
	loaded.load_state({})  # Stand von früher, ohne Klasse
	assert_int(loaded.age).is_equal(1)
	assert_float(loaded.points).is_equal(0.0)


## Mit den echten Daten: jedes Feld ist erreichbar, aber nie alle zugleich.
func test_every_field_of_every_class_can_be_learned() -> void:
	var config: Dictionary = GameData.load_json(GameData.CLASSES_PATH)
	for class_id: String in config["classes"]:
		var nodes: Dictionary = Hero.new(config, class_id, ITEMS).get_techs()
		for wanted: String in nodes:
			var hero := Hero.new(config, class_id, ITEMS)
			hero.gain("block", 1000000.0)
			for required: String in nodes[wanted].get("requires", []):
				hero.research(required, _village, _inventory)
			hero.research(wanted, _village, _inventory)
			assert_bool(hero.researched.has(wanted)).override_failure_message("'%s' lässt sich nicht lernen" % wanted).is_true()
		var all := Hero.new(config, class_id, ITEMS)
		all.gain("block", 1000000.0)
		assert_float(all.points).override_failure_message("'%s': es muss etwas zu entscheiden geben" % class_id).is_less(nodes.size() - 1.0)


## Startbildschirm: Modus, Schwierigkeitsgrad (nur mit Gegner), eine Karte je Klasse. Ein Spielstand von früher führt beim
## Weiterspielen zur Auswahl der Klasse, statt gleich zu starten.
func test_menu_asks_for_difficulty_and_class() -> void:
	SaveGame.dir = "user://test_saves_hero"
	SaveGame.write(1, {"mode": "endless_peaceful", "block_names": []}, {"play_time": 1.0})
	SaveGame.write(2, {"mode": "normal", "block_names": [], "class": "mage", "level": 3, "play_time": 60.0, "saved_at": "heute"}, {"play_time": 1.0})
	var menu: MainMenu = auto_free(load("res://scenes/menu.tscn").instantiate())
	add_child(menu)
	menu._show_slots()
	assert_array(_texts(menu)).contains(["Magier, Stufe 3", "Normal · Gegner: Mittel · 1 min", "heute"])
	(_button(menu, "Weiterspielen")).pressed.emit()
	assert_int(menu.find_children("*", "SubViewport", true, false).size()).is_equal(menu._classes.size())
	assert_int(_texts(menu).filter(func(text: String) -> bool: return text == "Diese Klasse ist vor allem zum Kämpfen da.").size()).is_equal(3)  # friedliche Welt
	assert_bool(_button(menu, "Als Heiler weiterspielen") != null).is_true()  # die erste, die auch dort etwas bringt
	_button(menu, "Zurück").pressed.emit()
	assert_bool(_button(menu, "Weiterspielen") != null).is_true()
	menu._show_modes(3)
	_choose(menu, "Lang")
	assert_bool(_button(menu, "Heiler") == null and _button(menu, "Leicht") != null).is_true()
	assert_bool(_texts(menu).any(func(text: String) -> bool: return text.contains("ersten 30 Minuten"))).is_true()  # „Mittel“ ist empfohlen
	for i: int in 3:
		await get_tree().process_frame
	OS.delay_msec(MainMenu.FRESH)
	_button(menu, "Schwer").mouse_entered.emit()
	assert_bool(_texts(menu).any(func(text: String) -> bool: return text.contains("ersten 22 Minuten") and text.contains("nach 12 Minuten"))).is_true()  # „Schwer“ im Modus „Lang“
	_choose(menu, "Schwer")
	assert_bool(_button(menu, "Heiler") != null).is_true()
	assert_int(_texts(menu).filter(func(text: String) -> bool: return text == "Diese Klasse ist vor allem zum Kämpfen da.").size()).is_equal(0)
	_button(menu, "Zurück").pressed.emit()
	assert_bool(_button(menu, "Heiler") == null and _button(menu, "Leicht") != null).is_true()
	_button(menu, "Zurück").pressed.emit()
	assert_bool(_button(menu, "Leicht") == null and _button(menu, "Schnell") != null).is_true()
	_choose(menu, "Endlose Welt, friedlich")
	assert_bool(_button(menu, "Heiler") != null).is_true()
	_button(menu, "Zurück").pressed.emit()
	assert_bool(_button(menu, "Schnell") != null).is_true()
	for choice: String in ["Lang", "Schwer", "Heiler"]:
		_choose(menu, choice)
	assert_array([GameSession.slot, GameSession.mode_id, GameSession.difficulty_id, GameSession.class_id]).is_equal([3, "long", "hard", "healer"])
	menu.free()  # sonst startet gleich die Welt
	GameSession.slot = 0
	GameSession.mode_id = "normal"
	GameSession.difficulty_id = GameSession.DEFAULT_DIFFICULTY
	GameSession.class_id = ""
	for slot: int in [1, 2]:
		DirAccess.remove_absolute(SaveGame.path(slot))
	DirAccess.remove_absolute(SaveGame.dir)
	SaveGame.dir = "user://saves"


func _button(menu: Node, text: String) -> Button:
	for button: Button in menu.find_children("*", "Button", true, false):
		if (button.title.text if button is PictureButton else button.text) == text:
			return button
	return null


## Kachel wählen, dann der blaue Knopf.
func _choose(menu: MainMenu, text: String) -> void:
	_button(menu, text).pressed.emit()
	(menu._panel.actions.get_child(0) as Button).pressed.emit()


func _texts(menu: Node) -> Array:
	return menu.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
