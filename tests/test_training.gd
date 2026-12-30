extends GdUnitTestSuite
## Kaserne und Soldaten: Ausbilden (Sperren, Bezahlen, Platz, Warteschlange) und der Angriff der Einheiten.

const Pseudo := preload("res://tests/pseudo_translation.gd")
const UNITS: Dictionary = {
	"club": {"name": "Keule", "trained_in": "barracks", "cost": {"wood": 25}, "train_time": 10.0, "health": 40.0, "damage": 4.0,
		"attack_range": 1.6, "attack_cooldown": 1.0, "sight": 12.0},
	"spear": {"name": "Speer", "trained_in": "barracks", "age": 2, "requires_tech": "bronze_tools", "cost": {"wood": 20}, "train_time": 5.0},
	"gatherer": {"name": "Sammler", "trained_in": "hut", "health": 25.0, "jobs": {"wood": {"method": "trees"}}},
}
const ITEMS: Dictionary = {"wood": {"name": "Holz", "stack_size": 64}}


## Welt ohne Gelände: alles geladen, nirgends ein Block.
class EmptyWorld extends WorldAccess:
	func _init(terrain: VoxelTerrain) -> void:
		super(terrain, null, {}, WorldGenerator.new())

	func has_collision(_pos: Vector3i) -> bool:
		return true

	func block_at(_pos: Vector3i) -> String:
		return ""

	func is_solid(_pos: Vector3i) -> bool:
		return false


## Ebener Boden bis y = 0.
class FlatWorld extends EmptyWorld:
	func is_solid(pos: Vector3i) -> bool:
		return pos.y < 0


func after_test() -> void:
	Pseudo.speak("de")


func _barracks(village: Village, as_site: bool = false, at: Vector3i = Vector3i(20, 0, 0)) -> Building:
	var building: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	add_child(building)
	building.setup("barracks", {"name": "Kaserne", "size": [4, 2, 3], "build_time": 20.0, "opens": "training"}, at, as_site, village)
	village.buildings.append(building)
	return building


func _unit(village: Village, unit_id: String, at: Vector3, world: WorldAccess = null) -> Villager:
	var unit: Villager = auto_free(load("res://scenes/units/villager.tscn").instantiate())
	add_child(unit)
	unit.global_position = at
	unit.setup(UNITS[unit_id], "", world, village)
	village.units.append(unit)
	return unit


func test_train_problem_names_the_reason() -> void:
	var village := Village.new(2)
	village.research = Research.new(GameData.load_json(GameData.TECHS_PATH), GameData.load_json(GameData.AGES_PATH), ITEMS)
	village.unit_limit = 2
	var barracks: Building = _barracks(village)
	assert_str(barracks.train_problem("gatherer", UNITS, ITEMS, null)).is_equal("Wird hier nicht ausgebildet")
	assert_str(barracks.train_problem("spear", UNITS, ITEMS, null)).starts_with("Ab ")
	village.research.age = 2
	assert_str(barracks.train_problem("spear", UNITS, ITEMS, null)).is_equal("Braucht die Forschung „Bronzewerkzeug“ (R)")
	assert_str(barracks.train_problem("club", UNITS, ITEMS, null)).is_equal("Es fehlen: 25 Holz")
	village.add_stock("wood", 100)
	assert_str(barracks.train_problem("club", UNITS, ITEMS, null)).is_empty()
	assert_str(_barracks(village, true).train_problem("club", UNITS, ITEMS, null)).is_equal("Wird hier nicht ausgebildet")  # Baustelle


func test_training_pays_and_reserves_the_place() -> void:
	var village := Village.new(2)  # ohne Forschung zählt nur die Leistungsgrenze: 2 Plätze
	var barracks: Building = _barracks(village)
	village.add_stock("wood", 100)
	assert_bool(barracks.train("club", UNITS, ITEMS, null)).is_true()
	assert_int(village.get_stock("wood")).is_equal(75)
	assert_bool(barracks.train("club", UNITS, ITEMS, null)).is_true()
	assert_bool(village.has_room_for_unit()).is_false()  # beide Plätze sind schon vergeben
	assert_str(barracks.train_problem("club", UNITS, ITEMS, null)).is_equal("Kein Platz (2 von 2)")
	assert_bool(barracks.train("club", UNITS, ITEMS, null)).is_false()
	assert_int(village.get_stock("wood")).is_equal(50)  # der dritte wurde nicht bezahlt


func test_no_room_says_what_helps() -> void:
	var village := Village.new(5)
	village.research = Research.new(GameData.load_json(GameData.TECHS_PATH), GameData.load_json(GameData.AGES_PATH), ITEMS)
	for i: int in 4:  # in der Steinzeit ist ohne Hütte Platz für vier
		village.units.append(auto_free(Node3D.new()))
	var barracks: Building = _barracks(village)
	assert_str(barracks.train_problem("club", UNITS, ITEMS, null)).is_equal("Kein Platz (4 von 4) – bau eine Hütte")
	village.unit_limit = 4  # an der Leistungsgrenze hilft keine Hütte
	assert_str(barracks.train_problem("club", UNITS, ITEMS, null)).is_equal("Kein Platz (4 von 4)")


## Ein Klick auf die Kachel bildet aus. Auf ihr steht der Preis oder was der Einheit noch im Weg steht, darunter in Worten, wofür die unter
## der Maus gut ist, und was zu ihr fehlt oder was für alle gilt.
func test_a_tile_trains_and_says_why_not() -> void:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var village := Village.new(5)
	village.research = Research.new(GameData.load_json(GameData.TECHS_PATH), GameData.load_json(GameData.AGES_PATH), items)
	village.planner = WorkPlanner.new(GameData.load_json(GameData.WORK_PATH))
	var inventory := Inventory.new(items, 9, 18)
	var barracks: Building = _barracks(village)
	var window: TrainWindow = auto_free(TrainWindow.new())
	add_child(window)
	var units: Dictionary = GameData.load_json(GameData.UNITS_PATH)
	window.setup(village, inventory, items, units)
	window.show_building(barracks)
	window.open()
	var club: PictureButton = window.get_button("clubman")
	var spear: PictureButton = window.get_button("spearman")
	assert_int(window._tiles.size()).is_equal(8)
	assert_bool(club.disabled and club.cost.visible and not club.note.visible).is_true()
	assert_bool(spear.disabled and spear.note.visible and not spear.cost.visible).is_true()
	assert_str(spear.note.text).is_equal("Ab Bronzezeit")
	assert_array([window._use.text, window._reason.text]).is_equal(["Zum Ausbilden auf ein Bild klicken.", ""])
	club.mouse_entered.emit()
	assert_array([window._use.text, window._reason.text]).is_equal([units["clubman"]["description"], "Es fehlen: 25 Holz"])
	assert_bool(window._price.is_visible_in_tree()).is_false()  # er steht auf der Kachel
	club.mouse_exited.emit()
	spear.mouse_entered.emit()
	assert_array([window._use.text, window._reason.text]).is_equal([units["spearman"]["description"], ""])  # der Grund steht schon auf der Kachel …
	assert_bool(window._price.is_visible_in_tree()).is_true()  # … und der Preis darum hier
	spear.mouse_exited.emit()
	inventory.add("wood", 5)
	village.add_stock("wood", 30)
	await await_idle_frame()
	assert_bool(club.disabled).is_false()
	assert_that(club.cost._numbers["wood"].get_theme_color("font_color")).is_equal(WindowFrame.TEXT)
	assert_object(window.get_button("clubman")).is_same(club)  # ein Neubau verschluckte den Klick
	club.pressed.emit()
	assert_array(barracks.train_queue).is_equal(["clubman"])
	assert_int(village.get_stock("wood")).is_equal(5)
	village.unit_limit = 1  # der eine Platz ist vergeben
	village.changed.emit()
	await await_idle_frame()
	assert_array([window._use.text, window._reason.text]).is_equal(["", "Kein Platz (1 von 1)"])
	assert_bool(club.disabled and club.cost.visible).is_true()
	assert_str(spear.note.text).is_equal("Ab Bronzezeit")


## Zu jeder Einheit, die man ausbilden kann, steht beim Zeigen ein Satz da, wofür sie gut ist. Er passt in eine Zeile, und das Fenster
## bleibt dabei so groß, wie es war: Sonst sprängen die Kacheln unter der Maus weg.
func test_every_unit_says_what_it_is_good_for(language: String, _test_parameters := [["de"], ["en"]]) -> void:
	Pseudo.speak(language)
	var units: Dictionary = GameData.load_json(GameData.UNITS_PATH)
	var buildings: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)
	var village := Village.new(5)
	village.planner = WorkPlanner.new(GameData.load_json(GameData.WORK_PATH))
	var window: TrainWindow = auto_free(TrainWindow.new())
	window.theme = WindowFrame.look()
	add_child(window)
	window.setup(village, Inventory.new(ITEMS, 9, 18), GameData.load_json(GameData.ITEMS_PATH), units)
	var checked: int = 0
	for building_id: String in buildings:
		if buildings[building_id].get("opens") != "training":
			continue
		var building: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
		add_child(building)
		building.setup(building_id, buildings[building_id], Vector3i.ZERO, false, village)
		window.show_building(building)
		window.open()
		await await_idle_frame()
		var before: Vector2 = window._frame.size
		for unit_id: String in window._tiles:
			window._tiles[unit_id].mouse_entered.emit()
			await await_idle_frame()
			assert_str(window._use.text).override_failure_message("'%s': \"description\" fehlt" % unit_id).ends_with(".")
			assert_float(window._words.get_combined_minimum_size().x).override_failure_message("„%s“ ist zu lang" % window._use.text).is_less_equal(TrainWindow.TEXT_WIDTH)
			assert_vector(window._frame.size).is_equal(before)
			window._tiles[unit_id].mouse_exited.emit()
			checked += 1
	assert_int(checked).is_greater_equal(8)


## Wo es nur eine oder zwei Einheiten gibt, hat jede eine Karte mit Satz, Preis und hellem Knopf. Das Fenster bleibt gleich groß, wenn etwas fehlt und
## wenn gefragt wird, ob das Haus wirklich weg soll: Die Frage passt bei jedem Gebäude in die zwei Zeilen der Fußzeile.
func test_few_units_get_a_card_with_a_button(language: String, _test_parameters := [["de"], ["en"]]) -> void:
	Pseudo.speak(language)
	var units: Dictionary = GameData.load_json(GameData.UNITS_PATH)
	var buildings: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)
	var village := Village.new(5)
	village.planner = WorkPlanner.new(GameData.load_json(GameData.WORK_PATH))
	var window: TrainWindow = auto_free(TrainWindow.new())
	window.theme = WindowFrame.look()
	add_child(window)
	window.setup(village, Inventory.new(ITEMS, 9, 18), GameData.load_json(GameData.ITEMS_PATH), units)
	for building_id: String in buildings:
		var building: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
		add_child(building)
		building.setup(building_id, buildings[building_id], Vector3i.ZERO, false, village)
		village.stock = {"wood": 99, "iron": 99}
		window.show_building(building)
		window.open()
		await await_idle_frame()
		var before: Vector2 = window._frame.size
		if building_id in ["hut", "castle"]:
			var id: String = {"hut": "gatherer", "castle": "knight"}[building_id]
			var button: Button = window.get_button(id)
			assert_array([window._tiles.size(), window._card_of.size(), button.text]).is_equal([0, 1 if building_id == "hut" else 2, "Ausbilden"])
			assert_bool(button.disabled or window._grid.visible or window._words.visible).is_false()
			village.stock = {}
			village.changed.emit()
			await await_idle_frame()
			assert_bool(button.disabled).is_true()
			assert_str(window._card_of[id].reason.text).is_not_empty()
			assert_vector(window._frame.size).is_equal(before)
			village.stock = {"wood": 99, "iron": 99}
			window._refresh()
			button.pressed.emit()
			assert_array(building.train_queue).is_equal([id])
			building.train_queue.clear()
		if not building.demolish_problem().is_empty():
			continue  # das letzte Lager
		var place: Rect2 = window._demolish.get_global_rect()
		assert_float(place.position.x).is_equal(window._frame.body.global_position.x)  # ganz links, weit weg von allem anderen
		assert_float(window._frame.foot.global_position.x - place.end.x).is_greater_equal(WindowFrame.APART)
		window._on_demolish(false)
		for i: int in 2:
			await await_idle_frame()
		assert_bool(window._demolish.is_visible_in_tree()).is_false()
		for button: Button in [window._yes, window._no]:  # wo eben noch „Abreißen“ stand, liegt jetzt nichts zum Drücken
			assert_bool(button.is_visible_in_tree()).is_true()
			assert_bool(button.get_global_rect().intersects(place)).is_false()
		assert_float(window._no.global_position.x - window._yes.get_global_rect().end.x).is_greater_equal(WindowFrame.APART)
		assert_vector(window._frame.size).override_failure_message("„%s“ ist zu lang" % window._frame.foot.text).is_equal(before)


## Eine Kachel, die sich nicht drücken lässt, antwortet mit einem dumpfen Klopfen, eine fertige gar nicht.
func test_a_click_on_a_locked_tile_knocks() -> void:
	var sounds: Sounds = Sounds._get_node()
	var tile: PictureButton = auto_free(PictureButton.new(null, "Speerträger", TrainWindow.TILE, TrainWindow.PORTRAIT))
	add_child(tile)
	await await_idle_frame()
	var pressed: Array[int] = [0]
	tile.pressed.connect(func() -> void: pressed[0] += 1)
	for state: PictureButton.State in [PictureButton.State.OPEN, PictureButton.State.LOCKED, PictureButton.State.DONE]:
		tile.set_state(state)
		sounds._last.clear()
		for down: bool in [true, false]:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = down
			click.position = tile.get_global_rect().get_center()
			click.global_position = click.position
			tile.get_viewport().push_input(click, true)
		var heard: Array = sounds._last.keys().map(func(key: Array) -> String: return key[0])
		assert_array(heard).is_equal([["click"], ["denied"], []][state])
	assert_int(pressed[0]).is_equal(1)


## Jeder Grund, den eine Kachel tragen kann, passt in zwei Zeilen und mit Bild und Name zwischen ihre Ränder (je 4 Punkte).
func test_every_reason_fits_its_tile(language: String, _test_parameters := [["de"], ["en"]]) -> void:
	Pseudo.speak(language)
	var units: Dictionary = GameData.load_json(GameData.UNITS_PATH)
	var research := Research.new(GameData.load_json(GameData.TECHS_PATH), GameData.load_json(GameData.AGES_PATH), ITEMS)
	for age: int in [1, 4]:
		research.age = age
		for unit_id: String in units:
			var tile: PictureButton = auto_free(TrainWindow.tile_for(units[unit_id]))
			tile.theme = WindowFrame.look()
			add_child(tile)
			tile.show_note(research.building_problem(units[unit_id]), true)
			await get_tree().process_frame
			await get_tree().process_frame
			assert_int(tile.note.get_line_count()).override_failure_message("„%s“ ist zu breit" % tile.note.text).is_less_equal(2)
			var inside: Rect2 = Rect2(tile.global_position, TrainWindow.TILE).grow(-4.0)
			for part: Control in [tile._picture, tile.title, tile.note]:
				assert_bool(inside.encloses(part.get_global_rect())).override_failure_message("„%s“ passt nicht auf die Kachel: %s" % [tile.note.text, part.get_global_rect()]).is_true()


func test_queue_trains_one_after_the_other() -> void:
	var village := Village.new(5)
	var barracks: Building = _barracks(village)
	village.add_stock("wood", 100)
	barracks.train("club", UNITS, ITEMS, null)
	barracks.train("club", UNITS, ITEMS, null)
	assert_str(barracks.tick_training(6.0, UNITS)).is_empty()
	assert_float(barracks.train_seconds_left(UNITS)).is_equal(4.0)
	assert_str(TrainWindow.queue_text(barracks.train_queue, 4.0, UNITS)).is_equal("In Ausbildung: Keule – noch 4 s · 1 weiterer wartet")
	assert_str(TrainWindow.queue_text(["club", "club", "club"], 4.0, UNITS)).ends_with("noch 4 s · 2 weitere warten")
	assert_str(barracks.tick_training(4.0, UNITS)).is_equal("club")
	assert_str(barracks.tick_training(6.0, UNITS)).is_empty()  # der zweite beginnt von vorn
	assert_str(barracks.tick_training(4.0, UNITS)).is_equal("club")
	assert_str(barracks.tick_training(100.0, UNITS)).is_empty()
	assert_str(TrainWindow.queue_text(barracks.train_queue, 0.0, UNITS)).is_equal("Niemand in Ausbildung")
	assert_array(TrainWindow.units_at("barracks", UNITS)).contains_exactly(["club", "spear"])


## „Rekruten“ und „Garde“ gelten sofort, auch für die laufende Ausbildung und für Leute, die schon da sind, und nach dem Laden genauso.
func test_the_last_choice_counts_at_once_and_for_everyone() -> void:
	var techs: Dictionary = GameData.load_json(GameData.TECHS_PATH)
	var ages: Dictionary = GameData.load_json(GameData.AGES_PATH)
	var village := Village.new(99)
	village.stock = {"wood": 500, "iron": 500}
	var enemy := Village.new(5)
	village.enemies = [enemy]
	var barracks: Building = _barracks(village)
	var foe: Villager = _unit(enemy, "gatherer", Vector3(1.2, 0, 0))
	var soldier: Villager = _unit(village, "club", Vector3.ZERO, EmptyWorld.new(auto_free(VoxelTerrain.new())))
	soldier.set_physics_process(false)
	## So viel nimmt ein Schlag von ihm, so viel nimmt ihm ein Schlag mit 6.
	var fight := func() -> Array:
		foe.health = 100.0
		soldier.health = 40.0
		soldier._attack_left = 0.0
		while foe.health == 100.0:
			soldier.global_position = Vector3.ZERO
			soldier._physics_process(0.1)
		soldier.take_damage(6.0)
		return [100.0 - foe.health, 40.0 - soldier.health]
	for id: String in ["recruits", "elite"]:
		var research := Research.new(techs, ages, ITEMS)
		research.age = 5
		research.points = 250.0
		village.research = research
		village.changed.emit()
		barracks.train_queue.assign(["club", "club"])
		var room: int = village.population_limit()
		assert_float(barracks.train_seconds_left(UNITS)).is_equal(10.0)
		assert_array(fight.call()).is_equal([4.0, 6.0])
		assert_bool(research.research(id, village, null)).is_true()
		var loaded := Research.new(techs, ages, ITEMS)
		loaded.load_state(research.save_state())
		for now: Research in [research, loaded]:
			village.research = now
			assert_int(village.population_limit() - room).is_equal(10 if id == "recruits" else 0)
			assert_float(barracks.train_seconds_left(UNITS)).is_equal(5.0 if id == "recruits" else 10.0)
			assert_array(fight.call()).is_equal([4.0, 6.0] if id == "recruits" else [5.0, 5.0])
	village.research.researched = {"recruits": true}
	assert_str(barracks.tick_training(4.5, UNITS)).is_empty()
	assert_str(TrainWindow.queue_text(barracks.train_queue, barracks.train_seconds_left(UNITS), UNITS)).starts_with("In Ausbildung: Keule – noch 1 s")
	assert_str(barracks.tick_training(0.5, UNITS)).is_equal("club")
	assert_float(barracks.train_seconds_left(UNITS)).is_equal(5.0)  # der zweite beginnt von vorn
	village.enemies.clear()


func test_only_soldiers_take_the_attack_order() -> void:
	var village := Village.new(5)
	var enemy := Village.new(5)
	var foe: Villager = _unit(enemy, "gatherer", Vector3(50, 0, 0))
	var gatherer: Villager = _unit(village, "gatherer", Vector3.ZERO)
	var soldier: Villager = _unit(village, "club", Vector3.ZERO)
	assert_int(soldier._state).is_equal(Villager.State.IDLE)  # Soldaten suchen keine Arbeit
	assert_bool(gatherer.order_attack(foe)).is_false()
	assert_bool(gatherer.is_attacking()).is_false()
	assert_bool(soldier.order_attack(foe)).is_true()
	assert_bool(soldier.is_attacking()).is_true()


func test_soldier_strikes_in_range_with_pause() -> void:
	var world := EmptyWorld.new(auto_free(VoxelTerrain.new()))
	var village := Village.new(5)
	var enemy := Village.new(5)
	village.enemies = [enemy]
	var foe: Villager = _unit(enemy, "gatherer", Vector3(1.2, 0, 0))
	var soldier: Villager = _unit(village, "club", Vector3.ZERO, world)
	var step := func(delta: float) -> void:
		soldier.global_position = Vector3.ZERO  # hier gibt es keinen Boden: Bei langsamen Bildern fiele er aus der Reichweite
		soldier._physics_process(delta)
	step.call(0.6)  # sieht den Feind von selbst (ohne Befehl)
	assert_bool(soldier.is_attacking()).is_true()
	step.call(0.1)
	assert_float(foe.health).is_equal(21.0)
	step.call(0.5)  # Pause von 1 s noch nicht um
	assert_float(foe.health).is_equal(21.0)
	step.call(0.6)
	assert_float(foe.health).is_equal(17.0)
	foe.take_damage(100.0)
	step.call(0.1)
	step.call(0.1)
	assert_int(soldier._state).is_equal(Villager.State.IDLE)  # Ziel besiegt und noch auf seinem Platz: wieder bereit
	village.enemies.clear()


## Wer Ruhe hat, wird gesund: 15 von 25 Leben sind nach spätestens zwei Minuten voll, auch bei jemandem, der steht oder nicht im Bild ist
## (beide rechnen seltener). Ein Treffer und ein eigener Schlag fangen die 20 Sekunden von vorn an.
func test_the_wounded_recover_in_peace() -> void:
	var village := Village.new(9)
	village.planner = WorkPlanner.new(GameData.load_json(GameData.WORK_PATH))
	for seldom: String in ["", "_rests", "_unseen"]:
		var hurt: Villager = _unit(village, "gatherer", Vector3(50, 0, 0))
		hurt.set_physics_process(false)
		hurt._state = Villager.State.IDLE
		if not seldom.is_empty():
			hurt.set(seldom, true)
		var wait := func(seconds: float) -> void:
			for i: int in roundi(seconds * 60.0):
				hurt._physics_process(1.0 / 60.0)
		hurt.take_damage(9.0)
		wait.call(19.0)
		hurt.take_damage(1.0)
		wait.call(19.0)
		assert_float(hurt.health).is_equal(15.0)
		wait.call(120.0 - 19.0)
		assert_float(hurt.health).is_equal(25.0)

	var enemy := Village.new(5)
	village.enemies = [enemy]
	var foe: Villager = _unit(enemy, "gatherer", Vector3(1.2, 0, 0))
	foe.health = 9999.0
	var soldier: Villager = _unit(village, "club", Vector3.ZERO, EmptyWorld.new(auto_free(VoxelTerrain.new())))
	soldier.set_physics_process(false)
	soldier.take_damage(20.0)
	var fight := func(seconds: int) -> void:
		for i: int in seconds:
			soldier.global_position = Vector3.ZERO
			soldier._physics_process(1.0)
	fight.call(40)
	assert_bool(soldier.is_attacking()).is_true()
	assert_float(soldier.health).is_equal(20.0)
	foe.take_damage(99999.0)
	fight.call(40)
	assert_float(soldier.health).is_between(23.0, 25.0)  # 0,2 je Sekunde
	village.enemies.clear()


func test_nearest_target() -> void:
	var enemy := Village.new(5)
	var near: Villager = _unit(enemy, "gatherer", Vector3(5, 0, 0))
	var far: Villager = _unit(enemy, "gatherer", Vector3(9, 0, 0))
	var targets: Array[Node3D] = Combat.targets_of([enemy])
	assert_object(Combat.nearest(targets, Vector3.ZERO, 12.0)).is_same(near)
	assert_object(Combat.nearest(targets, Vector3.ZERO, 3.0)).is_null()  # außer Sichtweite
	assert_object(Combat.nearest(targets, Vector3.ZERO, 12.0, 6.0)).is_same(far)  # wer zu nah ist, zählt nicht
	assert_object(Combat.nearest(targets, Vector3.ZERO, 12.0, 10.0)).is_null()
	var house: Building = _barracks(enemy, false, Vector3i(2, 0, 0))
	assert_object(Combat.nearest([house], Vector3.ZERO, 12.0, 10.0)).is_same(house)  # ein Gebäude ist nie zu nah
	near.health = 0.0
	assert_object(Combat.nearest(targets, Vector3.ZERO, 12.0)).is_same(far)  # Besiegte zählen nicht
	assert_float(Combat.distance_to_box(Vector3(3, 1, 0), AABB(Vector3.ZERO, Vector3(1, 2, 1)))).is_equal(2.0)
	assert_float(Combat.distance_to_box(Vector3(0.5, 1, 0.5), AABB(Vector3.ZERO, Vector3(1, 2, 1)))).is_equal(0.0)


## Findet die Wegsuche nichts, zählt die Zeit des Feststeckens weiter (sonst gäbe er nie auf: er plant jede Sekunde neu).
func test_empty_path_does_not_reset_stuck_time() -> void:
	var world := EmptyWorld.new(auto_free(VoxelTerrain.new()))  # kein Boden: kein Weg
	var soldier: Villager = _unit(Village.new(5), "club", Vector3.ZERO, world)
	soldier.order_move(Vector3(10, 0, 0))
	soldier._stuck_time = 2.0
	soldier._plan_path()
	assert_array(soldier._path).is_empty()
	assert_float(soldier._stuck_time).is_equal(2.0)


## Vorrücken: Unterwegs fällt, was in Sicht kommt, danach geht es weiter bis ans Ziel. Ein einfacher Befehl führt an den Gegnern vorbei.
func test_soldiers_fight_their_way_to_the_goal() -> void:
	var world := FlatWorld.new(auto_free(VoxelTerrain.new()))
	var ground: StaticBody3D = auto_free(StaticBody3D.new())
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(60, 1, 40)
	shape.position = Vector3(15, -0.5, 0)
	ground.add_child(shape)
	add_child(ground)
	var goal := Vector3(30.5, 0, 0.5)
	for advance: bool in [true, false]:
		var village := Village.new(9)
		var enemy := Village.new(9)
		village.enemies = [enemy]
		enemy.enemies = [village]
		for z: int in 5:
			_unit(village, "club", Vector3(0.5, 0.02, z - 1.5), world)
		for x: float in [8.5, 16.5]:  # vom Ziel aus sieht sie keiner mehr
			_unit(enemy, "club", Vector3(x, 0.02, 0.5), world)
		var house: Building = _barracks(enemy, false, Vector3i(11, 0, 4))  # näher als der zweite Kämpfer: Der geht trotzdem vor
		house.health = 20.0
		var soldiers: Array = village.units.duplicate()
		var everyone: Array = soldiers + enemy.units.duplicate()
		for unit: Villager in everyone:
			unit.set_physics_process(false)
		await get_tree().physics_frame
		for soldier: Villager in soldiers:
			if advance:
				soldier.order_advance(goal)
			else:
				soldier.order_move(goal)
		for i: int in 3000:
			for unit: Villager in everyone if advance else soldiers:  # beim Vorbeigehen halten die Gegner still
				if unit.health > 0.0:
					unit._physics_process(1.0 / 60.0)
			if soldiers.all(func(soldier: Villager) -> bool: return soldier.is_idle()):
				break
		assert_array(enemy.units).has_size(0 if advance else 2)
		assert_bool(Combat.is_alive(house)).is_equal(not advance)
		assert_array(village.units).has_size(5)
		for soldier: Villager in soldiers:
			assert_float(soldier.global_position.distance_to(goal)).override_failure_message("vorrücken: %s, steht bei %s" % [advance, soldier.global_position]).is_less(3.0)
		(soldiers[0] as Villager).order_advance(goal)
		(soldiers[0] as Villager).order_move(goal)  # jeder andere Befehl beendet das Vorrücken
		assert_that((soldiers[0] as Villager)._march).is_null()


## Wer schon am Ziel steht, ist für nachrückende Angreifer ein Hindernis; Laufende, das Ziel und man selbst nicht.
func test_standing_units_block_the_path_of_attackers() -> void:
	var village := Village.new(9)
	var me: Villager = _unit(village, "club", Vector3(0.5, 0, 0.5))
	var standing: Villager = _unit(village, "club", Vector3(2.5, 3, 0.5))
	var walking: Villager = _unit(village, "club", Vector3(3.5, 0, 0.5))
	walking.velocity = Vector3(4, 0, 0)
	var foe: Villager = _unit(village, "gatherer", Vector3(4.5, 0, 0.5))
	_unit(village, "club", Vector3(30.5, 0, 0.5))  # zu weit weg
	_unit(village, "club", Vector3(0.2, 0, 0.8))  # steht im selben Feld wie ich: mein Startfeld bleibt frei
	var columns: Dictionary = Villager.standing_columns(village.units, me, foe, me.global_position, 6.0)
	assert_dict(columns).is_equal({Vector2i(2, 0): Vector2i(3, 5)})


## Ausweichfeld: das nächste mit festem Boden und Platz für den Körper, nicht besetzt, und nur wo keep es erlaubt.
func test_free_spot_is_nearest_standable_and_allowed() -> void:
	var solid := func(cell: Vector3i) -> bool: return cell.y < 0 or cell == Vector3i(1, 0, 0) or (cell.x == 0 and cell.z == 1 and cell.y == 1)
	var everywhere := func(_point: Vector3) -> bool: return true
	# +x ist ein Block, +z hat keinen Platz für den Kopf, -x ist besetzt: bleibt -z
	assert_that(Villager.free_spot(Vector3(0.5, 0, 0.5), solid, {Vector2i(-1, 0): true}, everywhere)).is_equal(Vector3(0.5, 0, -0.5))
	var only_far := func(point: Vector3) -> bool: return point.x > 2.0
	assert_that(Villager.free_spot(Vector3(0.5, 0, 0.5), solid, {}, only_far)).is_equal(Vector3(2.5, 0, -1.5))  # geradeaus steht der Block davor
	var flat := func(cell: Vector3i) -> bool: return cell.y < 0
	assert_that(Villager.free_spot(Vector3(0.5, 0, 0.5), flat, {}, only_far)).is_equal(Vector3(2.5, 0, 0.5))
	assert_that(Villager.free_spot(Vector3(0.5, 0, 0.5), solid, {}, func(_point: Vector3) -> bool: return false)).is_null()
	var hole := func(cell: Vector3i) -> bool: return cell.y < -1  # Boden überall eine Stufe tiefer: dort darf er hin
	assert_float((Villager.free_spot(Vector3(0.5, 0, 0.5), hole, {}, everywhere) as Vector3).y).is_equal(-1.0)


## Er geht geradeaus auf das Feld zu: Liegt dazwischen eine Lücke (oben auf einer Mauer) oder eine Wand, bleibt er stehen.
func test_free_spot_is_never_behind_a_gap_or_a_wall() -> void:
	var everywhere := func(_point: Vector3) -> bool: return true
	var from := Vector3(0.5, 5, 0.5)
	var gap := func(cell: Vector3i) -> bool: return cell.y < 0 or (cell.y < 5 and cell.z == 0 and cell.x in [-2, 0, 2])
	assert_that(Villager.free_spot(from, gap, {}, everywhere)).is_null()
	var stairs := func(cell: Vector3i) -> bool: return cell.y < 0 or (cell.y < 5 and cell.z == 0 and cell.x in [0, 2]) or (cell.y < 4 and cell == Vector3i(1, cell.y, 0))
	assert_that(Villager.free_spot(from, stairs, {Vector2i(1, 0): true}, everywhere)).is_null()  # hinunter ja, danach nicht wieder hinauf
	# um die Ecke: das Feld quer daneben ist besetzt, der gerade Weg zum übernächsten führt über die Lücke
	var corner := func(cell: Vector3i) -> bool: return cell.y < 0 or (cell.y < 5 and Vector2i(cell.x, cell.z) in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(2, 1)])
	assert_that(Villager.free_spot(from, corner, {Vector2i(1, 1): true}, everywhere)).is_null()
	assert_that(Villager.free_spot(from, corner, {}, everywhere)).is_equal(Vector3(1.5, 5, 1.5))
	for open_side: bool in [false, true]:  # über Eck zwischen zwei Blöcken bliebe er hängen, an einem vorbei kommt er
		var pillars := func(cell: Vector3i) -> bool: return cell.y < 5 or (cell.y < 7 and Vector2i(cell.x, cell.z) != Vector2i(0, 0) \
			and Vector2i(cell.x, cell.z) != Vector2i(1, 1) and not (open_side and Vector2i(cell.x, cell.z) == Vector2i(0, 1)))
		assert_that(Villager.free_spot(from, pillars, {Vector2i(0, 1): true}, everywhere)).is_equal(Vector3(1.5, 5, 1.5) if open_side else null)
	# vom Rand seines Feldes aus (die Mitte ragt schon über die Kante) darf er zurück auf die Mauer
	var wall := func(cell: Vector3i) -> bool: return cell.y < 0 or (cell.y < 5 and cell.z == 0 and cell.x <= 0)
	assert_that(Villager.free_spot(Vector3(1.1, 5, 0.5), wall, {}, everywhere)).is_equal(Vector3(0.5, 5, 0.5))
	var closed := func(cell: Vector3i) -> bool: return cell.y < 5 or (cell.y < 7 and maxi(absi(cell.x), absi(cell.z)) == 1)
	assert_that(Villager.free_spot(from, closed, {}, everywhere)).is_null()  # rundum eingemauert, dahinter ist alles frei


func test_soldier_stands_ready_again_after_building() -> void:
	var village := Village.new(5)
	var site: Building = _barracks(village, true)
	var soldier: Villager = _unit(village, "club", Vector3(18, 0, 1), EmptyWorld.new(auto_free(VoxelTerrain.new())))
	soldier.order_build(site)
	site.add_work(100.0)
	for i: int in 3:
		soldier._physics_process(0.1)
	assert_int(soldier._state).is_equal(Villager.State.IDLE)  # nicht "Arbeit suchen": dort hält er nicht nach Feinden Ausschau


## Zum Bauen zurückgeholt gilt das alte Ziel zum Vorrücken nicht mehr: Sonst lief er nach dem übernächsten Kampf allein dorthin.
func test_a_build_order_ends_the_advance() -> void:
	var village := Village.new(5)
	var soldier: Villager = _unit(village, "club", Vector3(3, 0, 6), EmptyWorld.new(auto_free(VoxelTerrain.new())))
	soldier.order_advance(Vector3(100, 0, 0))
	soldier.order_build(_barracks(village, true))
	assert_that(soldier._march).is_null()


## Wer baut, hält keine Ausschau. Wird er dabei selbst getroffen, wehrt er sich und baut danach weiter.
func test_soldier_hits_back_while_building() -> void:
	var village := Village.new(5)
	var enemy := Village.new(5)
	village.enemies = [enemy]
	enemy.enemies = [village]
	var world := EmptyWorld.new(auto_free(VoxelTerrain.new()))
	var site: Building = _barracks(village, true)
	var soldier: Villager = _unit(village, "club", Vector3(19.5, 0, 1), world)
	var gatherer: Villager = _unit(village, "gatherer", Vector3(19.5, 0, 2), world)
	var foe: Villager = _unit(enemy, "club", Vector3(18.5, 0, 1), world)
	for unit: Villager in [soldier, gatherer, foe]:
		unit.set_physics_process(false)
	for unit: Villager in [soldier, gatherer]:
		unit.order_build(site)
		unit._physics_process(0.1)
		assert_object(unit.building_site()).is_same(site)
		unit.take_damage(1.0, foe)
	assert_object(soldier.foe()).is_same(foe)
	assert_object(gatherer.foe()).is_null()
	foe.take_damage(999.0, soldier)
	soldier._physics_process(0.1)
	assert_object(soldier.building_site()).is_same(site)
	foe = _unit(enemy, "club", Vector3(-20.0, 0, 1), world)  # wer aus der Ferne schießt, lockt ihn nicht weg
	soldier.take_damage(1.0, foe)
	assert_object(soldier.building_site()).is_same(site)


## Wer auf ein Haus einschlägt, auch als Angreifer des Gegner-Volks, wehrt sich gegen den, der ihn trifft, und macht danach am Haus weiter. Die
## anderen schlagen weiter zu. Einen Turm und jemanden in der Ferne beachtet er nicht.
func test_attackers_of_a_house_hit_back() -> void:
	var village := Village.new(5)
	var enemy := Village.new(5)
	village.enemies = [enemy]
	enemy.enemies = [village]
	var world := EmptyWorld.new(auto_free(VoxelTerrain.new()))
	var house: Building = _barracks(village)
	var raiders: Array[Villager] = []
	for z: int in 2:
		raiders.append(_unit(enemy, "club", Vector3(19.5, 0, 1 + z), world))
	enemy.raid.assign(raiders)
	var defender: Villager = _unit(village, "club", Vector3(18.5, 0, 1), world)
	for unit: Villager in [raiders[0], raiders[1], defender]:
		unit.set_physics_process(false)
	for raider: Villager in raiders:
		raider.order_attack(house)
	raiders[0].take_damage(1.0, house)
	raiders[0].take_damage(1.0, _unit(village, "club", Vector3(-20.0, 0, 1), world))
	assert_object(raiders[0].foe()).is_same(house)
	raiders[0].take_damage(1.0, defender)
	assert_object(raiders[0].foe()).is_same(defender)
	assert_object(raiders[1].foe()).is_same(house)
	defender.take_damage(999.0, raiders[0])
	raiders[0]._physics_process(0.1)
	assert_object(raiders[0].foe()).is_same(house)


## Wer bereitsteht, folgt oder vorrückt und von weiter weg getroffen wird, als er sieht, geht auf den Schützen los, und wer bei ihm
## bereitsteht, geht mit. Wer nur irgendwohin gehen soll, geht weiter, und gegen etwas ohne Schützen kann er nichts tun.
func test_ready_soldiers_answer_fire_from_beyond_their_sight() -> void:
	var village := Village.new(5)
	var enemy := Village.new(5)
	var shooter: Villager = _unit(enemy, "club", Vector3(19, 0, 0))
	var soldier: Villager = _unit(village, "club", Vector3.ZERO, EmptyWorld.new(auto_free(VoxelTerrain.new())))
	assert_float(soldier.sight()).is_less(19.0)
	soldier.take_damage(1.0)
	assert_object(soldier.foe()).is_null()
	soldier.take_damage(1.0, shooter)
	assert_object(soldier.foe()).is_same(shooter)
	var mate: Villager = _unit(village, "club", Vector3(5, 0, 0))
	var far: Villager = _unit(village, "club", Vector3(-20, 0, 0))
	var gatherer: Villager = _unit(village, "gatherer", Vector3(0, 0, 3))
	soldier.order_stop()
	soldier.take_damage(1.0, shooter)
	assert_array([soldier.foe(), mate.foe(), far.foe(), gatherer.foe()]).is_equal([shooter, shooter, null, null])
	soldier.order_move(Vector3(0, 0, 40))
	soldier.take_damage(1.0, shooter)
	assert_object(soldier.foe()).is_null()
	soldier.order_advance(Vector3(0, 0, 40))
	soldier.take_damage(1.0, shooter)
	assert_object(soldier.foe()).is_same(shooter)
	var leader: Node3D = auto_free(Node3D.new())
	add_child(leader)
	soldier.order_follow(leader)
	soldier.take_damage(1.0, shooter)
	assert_object(soldier.foe()).is_same(shooter)
	assert_int(soldier._after_attack).is_equal(Villager.State.FOLLOW)


## Wird das Haus abgerissen, an dem jemand baut oder das jemand angreift, macht er mit etwas anderem weiter.
func test_builders_and_attackers_forget_a_demolished_house() -> void:
	var village := Village.new(5)
	var enemy := Village.new(5)
	var world := EmptyWorld.new(auto_free(VoxelTerrain.new()))
	var site: Building = _barracks(village, true)
	var builder: Villager = _unit(village, "club", Vector3(19.5, 0, 1), world)
	var attacker: Villager = _unit(enemy, "club", Vector3(24.5, 0, 1), world)
	builder.order_build(site)
	attacker.order_attack(site)
	for unit: Villager in [builder, attacker, builder, attacker]:  # beim ersten Mal kommen sie erst an
		unit.set_physics_process(false)
		unit._physics_process(0.1)
	assert_float(site.progress).is_greater(0.0)
	assert_float(site.health).is_less(site.max_health)
	site.demolish()
	for i: int in 3:
		for unit: Villager in [builder, attacker]:
			unit._physics_process(0.1)
		await get_tree().process_frame  # vom zweiten Mal an ist es wirklich gelöscht
	assert_bool(is_instance_valid(site)).is_false()
	assert_array([builder._state, attacker._state]).is_equal([Villager.State.IDLE, Villager.State.IDLE])


func test_follower_only_steps_aside_within_stopping_distance() -> void:
	var leader := Vector3(0.5, 0, 0.5)
	assert_bool(Villager.follow_spot_ok(Vector3(2.5, 0, 0.5), leader)).is_true()
	assert_bool(Villager.follow_spot_ok(Vector3(2.5, -3, 0.5), leader)).is_true()  # die Höhe zählt nicht, wie beim Anhalten
	assert_bool(Villager.follow_spot_ok(Vector3(3.5, 0, 0.5), leader)).is_false()  # von dort liefe er sofort wieder los


func test_new_order_forgets_the_old_free_spot() -> void:
	var village := Village.new(5)
	var soldier: Villager = _unit(village, "club", Vector3.ZERO, EmptyWorld.new(auto_free(VoxelTerrain.new())))
	soldier._spot = Vector3(1.5, 0, 0.5)
	soldier.order_move(Vector3(40, 0, 0))
	assert_that(soldier._spot).is_null()
	# auch wer beim Folgen weiterläuft (kein neuer Befehl), vergisst es
	var leader: Node3D = auto_free(Node3D.new())
	add_child(leader)
	leader.global_position = Vector3(30, 0, 0)
	soldier.order_follow(leader)
	soldier._spot = Vector3(1.5, 0, 0.5)
	soldier._physics_process(0.1)
	assert_that(soldier._spot).is_null()
