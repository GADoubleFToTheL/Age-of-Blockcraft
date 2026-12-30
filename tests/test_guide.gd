extends GdUnitTestSuite
## Einführung „Nächster Schritt“: Die Daten passen zum Spiel, jeder Schritt hakt sich richtig ab, und der Kasten steht nur da, wo er soll.

const Pseudo := preload("res://tests/pseudo_translation.gd")
const OPTIONS_PATH: String = "user://test_guide.cfg"

var _items: Dictionary
var _buildings: Dictionary
var _units: Dictionary
var _techs: Dictionary = GameData.load_json(GameData.TECHS_PATH)
var _milestones: Dictionary = GameData.load_json(GameData.MILESTONES_PATH)
var _village: Village
var _inventory: Inventory
var _guide: Guide
var _hud: Hud
var _real_path: String


func before_test() -> void:
	_real_path = Options.path
	Options.path = OPTIONS_PATH
	_start()


func after_test() -> void:
	Options._unsaved.clear()
	DirAccess.remove_absolute(OPTIONS_PATH)
	Options.path = _real_path
	GameSession.mode_id = "normal"
	Pseudo.speak("de")


## Ein leeres Dorf und die Einführung dazu.
func _start(enemy: bool = true) -> void:
	_items = GameData.load_json(GameData.ITEMS_PATH)
	_buildings = GameData.load_json(GameData.BUILDINGS_PATH)
	_units = GameData.load_json(GameData.UNITS_PATH)
	_village = Village.new(50)
	_village.planner = WorkPlanner.new(GameData.load_json(GameData.WORK_PATH))
	_village.research = Research.new(_techs, GameData.load_json(GameData.AGES_PATH), _items, _milestones)
	if enemy:
		_village.enemies = [Village.new(50)]
	_inventory = Inventory.new(_items, 9, 18)
	_guide = _new_guide()


func _new_guide() -> Guide:
	return Guide.new(GameData.load_json(GameData.GUIDE_PATH), _village, _inventory, _items, _buildings, _units)


func _build(id: String, progress: float = 1.0) -> Building:
	var building: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	building.setup(id, _buildings[id], Vector3i.ZERO, true, _village)
	building.progress = progress
	_village.buildings.append(building)
	return building


## Der Kasten in einem Bildschirm dieser Größe. Seine Uhr läuft nur, wenn der Test sie stellt.
func _show_card(size: Vector2i = Vector2i(1280, 720)) -> GuideCard:
	var screen: SubViewport = auto_free(SubViewport.new())
	screen.size = size
	add_child(screen)
	_hud = (load("res://scenes/ui/hud.tscn") as PackedScene).instantiate()
	screen.add_child(_hud)
	_hud.setup(_inventory, _items, _buildings)
	_hud.show_village(_village)
	_hud.show_guide(_guide)
	var card: GuideCard = _hud.find_children("*", "GuideCard", true, false)[0]
	card.set_process(false)
	return card


## Welcher Schritt gerade offen ist, z. B. "building storehouse".
func _open() -> String:
	_guide.update()
	return "Ende" if _guide.open == _guide.steps.size() else "{type} {id}".format(_guide.steps[_guide.open]["trigger"])


func test_the_data_fits_the_game() -> void:
	var known: Dictionary = {"item": _items, "building": _buildings, "tech": _techs, "milestone": _milestones}
	assert_int(_guide.steps.size()).is_equal(11)
	for i: int in _guide.steps.size():
		var trigger: Dictionary = _guide.steps[i]["trigger"]
		assert_bool(known.get(trigger["type"], {}).has(trigger["id"])).override_failure_message("Schritt %d: %s gibt es nicht" % [i + 1, trigger]).is_true()
		assert_bool(trigger["type"] == "milestone").is_equal(_guide.steps[i].has("unit"))  # „Erster Soldat“: Der Stand braucht die Einheit
		assert_int(int(known[trigger["type"]][trigger["id"]].get("age", 1))).is_equal(1)  # alles in der Steinzeit
		if _guide.steps[i].has("unit"):
			assert_str(_units[_guide.steps[i]["unit"]]["trained_in"]).is_equal(_guide.steps[i - 1]["trigger"]["id"])
	for mode_id: String in GameData.load_json(GameData.MODES_PATH):
		GameSession.mode_id = mode_id
		for i: int in _guide.steps.size() + 1:
			for key: String in ["name", "text"]:  # eine unbekannte Eingabe bliebe als {…} stehen
				assert_str(Controls.fill(_guide.line(i, key))).is_not_empty().not_contains("{")
	assert_str(_guide.line(11, "text")).contains("Friedliche Welt")


## Wer genau so viel hackt und macht, wie verlangt wird, kann Lager, Werkbank und Spitzhacke auch bezahlen.
func test_the_amounts_are_enough() -> void:
	var recipes: Dictionary = GameData.load_json(GameData.RECIPES_PATH)
	var uses := func(recipe: String, item_id: String) -> float:  # so viel davon braucht ein Stück des Ergebnisses
		var cells: String = "".join(recipes[recipe]["pattern"])
		return cells.count(recipes[recipe]["key"].find_key(item_id)) / float(recipes[recipe]["result"]["count"])
	var planks: int = _guide.count(3)
	assert_str(_guide.steps[3]["trigger"]["id"]).is_equal("planks")
	assert_float(float(planks)).is_greater_equal(_buildings["workbench"]["cost"]["planks"]
		+ uses.call("wood_pickaxe", "planks") + uses.call("wood_pickaxe", "stick") * uses.call("stick", "planks"))
	assert_str(_guide.steps[1]["trigger"]["id"]).is_equal("wood")
	assert_float(float(_guide.count(1))).is_greater_equal(_buildings["storehouse"]["cost"]["wood"] + ceilf(planks * uses.call("planks", "wood")))


func test_every_step_is_ticked_off() -> void:
	assert_str(_open()).is_equal("item wood")
	assert_str(_guide.status()).is_equal("Ausschalten: Esc, Einstellungen")
	_inventory.add("wood", 10)
	_inventory.click(0)  # ein Stapel am Mauszeiger zählt mit
	_village.add_stock("wood", 3)
	assert_str(_open()).is_equal("item wood")
	assert_int(_guide.open).is_equal(1)
	assert_str(_guide.status()).is_equal("Holz: 13 von 24")
	_inventory.add("wood", 11)
	_inventory.stow()
	assert_str(_open()).is_equal("building storehouse")
	assert_str(_guide.status()).is_equal("Alles da!")
	_village.pay({"wood": 22}, _inventory)
	assert_str(_open()).is_equal("building storehouse")  # Ausgeben nimmt nichts zurück
	assert_str(_guide.status()).is_equal("Es fehlen: 18 Holz")
	var storehouse: Building = _build("storehouse", 0.358)
	assert_str(_open()).is_equal("building storehouse")
	assert_str(_guide.status()).is_equal("Im Bau: 35 %")
	storehouse.progress = 1.0
	assert_str(_open()).is_equal("item planks")
	assert_str(_guide.status()).is_equal("Bretter: 0 von 12")
	_inventory.remove_item("wood", 2)
	assert_str(_guide.status()).is_equal("Dir fehlt Holz")
	_inventory.grid[0] = {"item": "wood", "count": 2}  # im Raster liegt es schon richtig
	assert_str(_guide.status()).is_equal("Bretter: 0 von 12")
	_inventory.stow()
	_inventory.hand = {"item": "planks", "count": 12}  # so liegen sie nach dem Herstellen am Mauszeiger
	assert_str(_open()).is_equal("building workbench")
	assert_str(_guide.status()).is_equal("Alles da!")
	_build("workbench")
	assert_str(_open()).is_equal("item wood_pickaxe")
	assert_str(_guide.status()).is_equal("Dafür: 3 Bretter und 2 Stöcke")  # wer besiegt wurde, hat keine Bretter mehr
	_inventory.add("wood_pickaxe", 1)
	assert_str(_open()).is_equal("building study")
	_build("study")
	assert_str(_open()).is_equal("tech stone_tools")
	assert_str(_guide.status()).is_equal("Es fehlen: 10 Forschungspunkte, 8 Holz, 5 Stein")
	_village.research.researched["stone_tools"] = true
	assert_str(_open()).is_equal("building barracks")
	var barracks: Building = _build("barracks")
	assert_str(_open()).is_equal("milestone first_soldier")
	assert_str(_guide.status()).is_equal("Es fehlen: 23 Holz")
	barracks.train_queue.append("clubman")
	assert_str(_guide.status()).is_equal("In Ausbildung: Keulenkämpfer – noch 15 s")
	_village.research.notice("unit", "clubman")
	assert_str(_open()).is_equal("building hut")
	assert_bool(_guide.done).is_false()
	_build("hut")
	assert_str(_open()).is_equal("Ende")
	assert_bool(_guide.done).is_true()
	_village.buildings.clear()
	assert_str(_open()).is_equal("Ende")  # danach nie wieder


## Wer anders vorgeht, sieht Erledigtes nie. Fällt ein Gebäude, kommt sein Schritt wieder.
func test_any_order_and_destroyed_buildings() -> void:
	_inventory.add("wood", 24)
	assert_str(_open()).is_equal("building storehouse")
	_village.pay({"wood": 24}, _inventory)
	_build("hut")
	_build("storehouse")
	assert_str(_open()).is_equal("item planks")  # die Hütte beweist keine Bretter
	_build("workbench", 0.0)
	assert_str(_open()).is_equal("building workbench")  # dafür hat er sie gehabt
	_village.buildings[2].progress = 1.0
	_village.research.researched["stone_tools"] = true
	assert_str(_open()).is_equal("item wood_pickaxe")  # ohne sie kommt er an keinen Stein für die Denkerhütte
	_build("study")
	assert_str(_open()).is_equal("building barracks")
	_village.remove_building(_village.buildings[1])
	assert_str(_open()).is_equal("building storehouse")
	assert_str(_guide.status()).is_equal("Es fehlen: 20 Holz")
	_start()
	_build("storehouse", 0.0)
	assert_str(_open()).is_equal("building storehouse")  # schon die Baustelle hakt das Holz ab
	_village.buildings.clear()
	assert_str(_open()).is_equal("building storehouse")  # und das bleibt so, auch wenn sie wieder weg ist


func test_without_an_enemy_there_are_no_soldiers() -> void:
	_start(false)
	assert_int(_guide.steps.size()).is_equal(9)
	for step: Dictionary in _guide.steps:
		assert_bool(step["trigger"]["id"] in ["barracks", "first_soldier"]).is_false()


func test_the_bronze_age_ends_it() -> void:
	_village.research.age = 2
	assert_bool(_new_guide().done).is_true()
	var card: GuideCard = _show_card()  # der Aufstieg mitten in der Einführung
	card._process(4.1)
	assert_bool(card.is_queued_for_deletion()).is_true()


func test_the_card_shows_one_step_after_the_other() -> void:
	var card: GuideCard = _show_card()
	card._process(3.9)
	assert_bool(card.visible).is_false()  # erst liest man unten das Ziel
	card._process(0.2)
	assert_bool(card.visible).is_true()
	assert_array([card._number.text, card._name.text, card._status.text]).is_equal(["1/11", "Erstes Holz hacken", "Ausschalten: Esc, Einstellungen"])
	_inventory.add("wood", 13)
	card._process(0.01)
	assert_array([card._number.text, card._text.text, card._status.visible]).is_equal(["1/11", "Geschafft!", false])
	card._process(1.9)
	assert_str(card._text.text).is_equal("Geschafft!")
	card._process(0.2)
	assert_array([card._number.text, card._name.text, card._status.text]).is_equal(["2/11", "24 Holz sammeln", "Holz: 13 von 24"])
	_build("storehouse")
	card._process(1.0)
	card._process(2.1)
	assert_str(card._name.text).is_equal("12 Bretter machen")
	_village.buildings[0].take_damage(99999.0)
	card._process(0.01)
	assert_array([card._number.text, card._name.text, card._text.text == "Geschafft!"]).is_equal(["3/11", "Lager bauen", false])  # zurück ohne Lob
	for id: String in ["storehouse", "workbench", "study", "barracks", "hut"]:
		_build(id)
	_inventory.add("wood_pickaxe", 1)
	_village.research.researched["stone_tools"] = true
	_village.research.notice("unit", "clubman")
	card._process(1.0)
	card._process(2.1)
	assert_array([card._number.text, card._name.text]).is_equal(["", "Dein Dorf läuft!"])
	assert_str(card._text.text).starts_with("Ab jetzt entscheidest du. Ziel: ")
	card._process(11.9)
	assert_bool(card.is_queued_for_deletion()).is_false()
	card._process(0.2)
	assert_bool(card.is_queued_for_deletion()).is_true()
	_hud.show_guide(_new_guide())
	assert_int(_hud.find_children("*", "GuideCard", true, false).size()).is_equal(1)  # ist alles schon erledigt, kommt kein neuer


## Ausgeschaltet zählt er mit: Danach steht gleich der richtige Schritt da, ohne „Geschafft!“ für einen, den man nie gesehen hat.
func test_it_can_be_switched_off() -> void:
	var card: GuideCard = _show_card()
	card._process(5.0)
	assert_bool(card.visible).is_true()
	Options.set_value("display", "guide", false)
	card._process(0.1)
	assert_bool(card.visible).is_false()
	_inventory.add("wood", 24)
	card._process(1.0)
	Options.set_value("display", "guide", true)
	card._process(0.1)
	assert_bool(card.visible).is_true()
	assert_str(card._name.text).is_equal("Lager bauen")
	assert_str(card._text.text).is_not_equal("Geschafft!")


func test_every_step_fits_the_card(language: String, _test_parameters := [["de"], ["en"]]) -> void:
	Pseudo.speak(language)
	_start()
	var card: GuideCard = _show_card()
	card._process(5.0)
	_build("barracks").train_queue.assign(["clubman", "clubman", "clubman"])  # die längste Zeile zum Stand
	for mode_id: String in GameData.load_json(GameData.MODES_PATH):
		GameSession.mode_id = mode_id
		for i: int in _guide.steps.size() + 1:
			_guide.open = i
			card._shown = i
			card._write()
			for frame: int in 3:
				await get_tree().process_frame
			var rect: Rect2 = card._panel.get_global_rect()
			assert_float(rect.size.y).override_failure_message("Schritt %d ist %d hoch" % [i + 1, rect.size.y]).is_between(80.0, GuideCard.AREA.y)
			assert_vector(Vector2(rect.position.x, rect.end.x)).is_equal(Vector2(1280 - 248, 1280 - 12))
			assert_float(rect.position.x).is_greater(_hud._compass.get_global_rect().end.x)  # daneben, die Tücher hängen darunter


## Käme er, während ein Fenster offen ist, rückte es unter der Maus weg: So lange zählt seine Pause am Anfang nicht.
func test_the_card_does_not_push_an_open_window_aside() -> void:
	var card: GuideCard = _show_card(Vector2i(1280, 720))
	for open: bool in [true, false]:
		_hud.inventory_window.visible = open
		for frame: int in 2:
			card._process(5.0)
		assert_bool(card.visible).is_equal(not open)


## Neben dem Fenster, in dem man einen Schritt ausführt, muss man ihn lesen können, auch bei der größten Oberfläche (110 %): Dort rückt das
## Fenster nach links. Neben jedem anderen ist er weg, auch wenn Platz wäre, und das Fenster steht in der Mitte.
func test_the_card_stays_only_beside_the_window_of_a_step() -> void:
	for small: bool in [false, true]:
		var card: GuideCard = _show_card(Vector2i(1152, 648) if small else Vector2i(1280, 720))
		card._process(5.0)
		_hud.inventory_window.show_station("workbench")
		var free: Array = ["barracks", "hut", _hud.stock_window, _hud.inventory_window]
		_hud.convert_window.show_building(_build("crystal_shrine"))
		for place: Variant in ["barracks", "hut", "watchtower", _hud.inventory_window, _hud.stock_window, _hud.convert_window, _hud.enchant_window,
				_hud.research_tree, _hud.end_window]:
			var window: Control = _hud.train_window if place is String else place
			if place is String:
				_hud.train_window.show_building(_build(place), true)
			window.call("open")
			for frame: int in 3:
				await get_tree().process_frame
			card._process(0.1)
			var name: String = "%s, klein: %s" % [place if place is String else window.get_script().get_global_name(), small]
			assert_bool(card.visible).override_failure_message(name).is_equal(place in free)
			var frame: Rect2 = (window.find_children("*", "PanelContainer", true, false)[0] as Control).get_global_rect()
			if place in free:
				assert_float(card.area().position.x - frame.end.x).override_failure_message(name).is_greater_equal(WindowFrame.GAP)
				assert_float(frame.position.x).override_failure_message(name).is_greater_equal(WindowFrame.EDGE)
			else:
				assert_float(frame.get_center().x).override_failure_message(name).is_equal_approx(576.0 if small else 640.0, 1.0)
			window.call("close")
		card._process(0.1)
		assert_bool(card.visible).is_true()
		get_tree().paused = true  # Esc-Menü, Einstellungen und Ladebild
		card._process(0.1)
		get_tree().paused = false
		assert_bool(card.visible).is_false()
		_hud.free()  # es gibt immer nur eine Anzeige, das Fenster sucht den Kasten im ganzen Spiel
