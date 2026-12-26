extends GdUnitTestSuite
## Forschung: Werte-Rechnung, Voraussetzungen, Punkte, Kosten, Zeitalter-Aufstieg, Sperren, Platz für Leute.

var _research: Research
var _village: Village
var _inventory: Inventory


func before_test() -> void:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	_research = Research.new(GameData.load_json(GameData.TECHS_PATH), GameData.load_json(GameData.AGES_PATH), items,
		GameData.load_json(GameData.MILESTONES_PATH))
	_village = Village.new(200)
	_village.research = _research
	_inventory = Inventory.new(items, 9, 18)


func test_apply_effects_add_before_mul() -> void:
	var effects: Array = [
		{"stat": "carry_capacity", "op": "mul", "value": 2.0},
		{"stat": "carry_capacity", "op": "add", "value": 5},
		{"stat": "mining_speed", "op": "mul", "value": 10.0},  # anderer Wert: zählt nicht
	]
	assert_float(Research.apply_effects(effects, "carry_capacity", 10.0)).is_equal(30.0)  # (10 + 5) × 2
	assert_float(Research.apply_effects(effects, "unit_speed", 4.0)).is_equal(4.0)
	assert_float(Research.apply_effects([], "mining_speed", 1.0)).is_equal(1.0)


func test_research_needs_points_cost_and_requirements() -> void:
	assert_str(_research.research_problem("baskets", _village, _inventory)).is_equal("Braucht Steinwerkzeug")
	assert_str(_research.research_problem("stone_tools", _village, _inventory)).is_equal("Es fehlen: 10 Forschungspunkte, 10 Holz, 5 Stein")
	_research.points = 12.0
	assert_str(_research.research_problem("stone_tools", _village, _inventory)).starts_with("Es fehlen: ")
	assert_bool(_research.research("stone_tools", _village, _inventory)).is_false()
	_village.stock["wood"] = 4  # direkt, ohne Punkte durchs Abliefern
	_inventory.add("wood", 20)
	_inventory.add("stone", 5)
	assert_bool(_research.research("stone_tools", _village, _inventory)).is_true()
	assert_float(_research.points).is_equal(2.0)
	_research.points = 14.5
	assert_str(_research.research_problem("baskets", _village, _inventory)).starts_with("Es fehlen: 1 Forschungspunkt, ")
	assert_int(_village.get_stock("wood")).is_equal(0)  # erst aus dem Vorrat
	assert_int(_inventory.count("wood")).is_equal(14)
	assert_int(_inventory.count("stone")).is_equal(0)
	assert_str(_research.research_problem("stone_tools", _village, _inventory)).is_equal("Schon erforscht")
	assert_float(_research.stat("mining_speed", 1.0)).is_equal(1.25)
	_research.points = 100.0
	assert_str(_research.research_problem("baskets", _village, _inventory)).is_equal("Es fehlen: 6 Holz")  # Voraussetzung erfüllt
	_inventory.add("wood", 6)
	assert_str(_research.research_problem("baskets", _village, _inventory)).is_empty()


## Eins von beiden, und das für immer, auch nach dem Laden.
func test_a_choice_closes_the_other_side() -> void:
	assert_array(_research.rivals("stone_tools")).is_empty()
	_village.stock = {"wood": 500, "clay": 500, "stone": 500, "flint": 500, "iron": 500}
	for choice: Array in [["overseers", "scribes", 2, "Vorarbeiter"], ["guards", "warlords", 3, "Wächter"], ["elite", "recruits", 5, "Garde"]]:
		var taken: String = choice[0]
		var other: String = choice[1]
		assert_array(_research.rivals(other)).is_equal([taken])
		assert_array(_research.rivals(taken)).is_equal([other])
		_research.age = choice[2]
		_research.points = 500.0
		assert_str(_research.research_problem(other, _village, _inventory)).is_empty()
		assert_bool(_research.research(taken, _village, _inventory)).is_true()
		var loaded := Research.new(_research.get_techs(), GameData.load_json(GameData.AGES_PATH), {})
		loaded.load_state(_research.save_state())
		for research: Research in [_research, loaded]:
			assert_bool(research.researched.has(taken)).is_true()
			assert_str(research.research_problem(other, _village, _inventory)).is_equal("Du hast „%s“ gewählt" % choice[3])
			assert_bool(research.research(other, _village, _inventory)).is_false()
			assert_float(research.points).is_equal(500.0 - float(_research.get_techs()[taken]["points"]))


func test_unknown_and_later_age() -> void:
	assert_str(_research.research_problem("does_not_exist", _village, _inventory)).is_equal("Unbekannte Forschung")
	var research := Research.new({"later": {"name": "Später", "age": 2}}, GameData.load_json(GameData.AGES_PATH), {})
	assert_str(research.research_problem("later", _village, _inventory)).is_equal("Ab Bronzezeit")


func test_advance_to_bronze_age() -> void:
	assert_int(_research.age).is_equal(1)
	assert_str(_research.advance_problem(_village, _inventory)).is_equal("Braucht Steinwerkzeug und Feuer. Es fehlen: 100 Holz, 60 Stein, 5 Feuerstein")
	_research.researched = {"stone_tools": true, "fire": true}
	assert_str(_research.advance_problem(_village, _inventory)).starts_with("Es fehlen: ")
	for item: String in ["wood", "stone", "flint"]:
		_village.stock[item] = 100
	assert_bool(_research.advance(_village, _inventory)).is_true()
	assert_int(_research.age).is_equal(2)
	assert_str(_research.age_name(_research.age)).is_equal("Bronzezeit")
	assert_int(_village.get_stock("wood")).is_equal(0)
	assert_str(_research.advance_problem(_village, _inventory)).starts_with("Braucht Bronzewerkzeug. Es fehlen: ")


func test_advance_to_iron_age() -> void:
	_research.age = 2
	_research.researched = {"bronze_tools": true}
	_village.stock = {"wood": 150, "stone": 200, "bronze": 19}
	assert_str(_research.advance_problem(_village, _inventory)).is_equal("Es fehlt: 1 Bronze")
	_village.stock["bronze"] = 20
	assert_bool(_research.advance(_village, _inventory)).is_true()
	assert_str(_research.age_name(_research.age)).is_equal("Eisenzeit")
	assert_str(_research.advance_problem(_village, _inventory)).starts_with("Braucht Eisenwerkzeug und Mauerwerk. Es fehlen: ")  # fürs Mittelalter
	_research.age = 5
	assert_str(_research.advance_problem(_village, _inventory)).is_equal("Letztes Zeitalter erreicht")
	_research.age = 3
	assert_str(_research.mine_problem(GameData.load_json(GameData.BLOCKS_PATH)["crystal_ore"])).is_equal("Braucht die Forschung „Eisenwerkzeug“ (R)")


## Kommt ein Zeitalter dazwischen, rücken die Nummern dahinter weiter. Wer schon da war, bleibt trotzdem, wo er war.
func test_saved_age_survives_a_new_one_in_between() -> void:
	var today: Dictionary = GameData.load_json(GameData.AGES_PATH)
	var later: Dictionary = GameData.load_json(GameData.AGES_PATH)
	for age: Dictionary in later.values():
		age["number"] = age["number"] + (1.0 if age["number"] >= 3.0 else 0.0)
	later["between"] = {"name": "Dazwischen", "number": 3}
	for i: int in Research.OLD_AGES.size():
		var name: String = today[Research.OLD_AGES[i]]["name"]
		var research := Research.new({}, later, {})
		research.load_state({"age": i + 1})  # ein Stand von früher: nur die Nummer
		assert_str(research.age_name(research.age)).is_equal(name)
		var saving := Research.new({}, today, {})
		saving.age = int(today[Research.OLD_AGES[i]]["number"])
		research.load_state(saving.save_state())  # einer von heute: mit Kennung
		assert_str(research.age_name(research.age)).is_equal(name)
		assert_dict(research.save_state()).contains_key_value("age_id", Research.OLD_AGES[i])
	assert_array(Research.OLD_AGES).is_equal(["stone_age", "bronze_age", "iron_age", "powder_age"])  # so sind die alten Stände entstanden
	var unknown := Research.new({}, today, {})
	unknown.load_state({"age": 3, "age_id": "from_a_newer_version"})  # lieber die Nummer als zurück in die Steinzeit
	assert_int(unknown.age).is_equal(3)


## „Runenkunde II“ gehörte früher zur Eisenzeit. Wer sie dort schon erforscht hat, behält sie und darf damit weiter verzaubern.
func test_research_that_moved_to_a_later_age_stays() -> void:
	var research := Research.new(GameData.load_json(GameData.TECHS_PATH), GameData.load_json(GameData.AGES_PATH), {})
	research.load_state({"age": 3, "age_id": "iron_age", "researched": {"rune_lore": true, "rune_lore_2": true}})
	assert_int(research.age).is_equal(3)
	assert_str(research.building_problem({"requires_tech": "rune_lore_2"})).is_empty()  # so fragt auch der Runentisch


## Das Ziel zum Mittelalter kam später dazu als die Pulverzeit: Wer schon weiter ist, hat es still erreicht. Wer noch davor steht, bekommt es
## beim Aufstieg wie jeder.
func test_an_age_that_came_later_counts_as_reached() -> void:
	var goals: Dictionary = GameData.load_json(GameData.MILESTONES_PATH)
	var expected: Dictionary = {3: ["bronze_age", "iron_age"], 4: ["bronze_age", "iron_age", "medieval_age", "powder_age"]}
	for number: int in expected:  # die Nummern von damals: 3 = Eisenzeit, 4 = Pulverzeit
		var research := Research.new({}, GameData.load_json(GameData.AGES_PATH), {}, goals)
		var told: Array = []
		research.milestone.connect(func(title: String, _points: int) -> void: told.append(title))
		research.load_state({"age": number, "points": 12.0, "reached": {"bronze_age": true}})
		assert_array(research.reached.keys()).contains_exactly_in_any_order(expected[number])
		assert_array(told).is_empty()
		assert_float(research.points).is_equal(12.0)


func test_mine_and_building_problems() -> void:
	var ore := {"age": 2, "required_tool": "stone_tools"}
	assert_str(_research.mine_problem(ore)).is_equal("Ab Bronzezeit")
	_research.age = 2
	assert_str(_research.mine_problem(ore)).is_equal("Braucht die Forschung „Steinwerkzeug“ (R)")
	assert_str(_research.mine_problem(ore, false)).is_empty()  # die Figur: Zeitalter ja, Werkzeug-Forschung nein
	_research.researched["stone_tools"] = true
	assert_str(_research.mine_problem(ore)).is_empty()
	assert_str(_research.mine_problem({"age": 1, "required_tool": "none"})).is_empty()
	assert_str(_research.building_problem({"age": 3})).starts_with("Ab ")
	assert_str(_research.building_problem({"age": 2, "requires_tech": "fire"})).is_equal("Braucht die Forschung „Feuer“ (R)")
	assert_str(_research.building_problem({"age": 2, "requires_tech": "rune_lore"})).is_equal("Braucht die Forschung „Runenkunde“ (M)")
	assert_str(_research.building_problem({"age": 1})).is_empty()


func test_population_limit() -> void:
	assert_int(_village.population_limit()).is_equal(4)  # Start-Platz aus ages.json
	for i: int in 4:
		_village.units.append(auto_free(Node3D.new()))
	assert_bool(_village.has_room_for_unit()).is_false()
	_research.researched["community"] = true
	assert_int(_village.population_limit()).is_equal(9)
	assert_bool(_village.has_room_for_unit()).is_true()
	var hut: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	hut.setup("hut", GameData.load_json(GameData.BUILDINGS_PATH)["hut"], Vector3i.ZERO, true)
	_village.buildings.append(hut)
	assert_int(_village.population_limit()).is_equal(9)  # Baustelle zählt noch nicht
	hut.add_work(hut.build_time())
	assert_int(_village.population_limit()).is_equal(14)
	_village.unit_limit = 5  # Leistungsgrenze aus settings.json gilt trotzdem
	_village.units.append(auto_free(Node3D.new()))
	assert_bool(_village.has_room_for_unit()).is_false()


func test_existing_villager_gets_research_at_once() -> void:
	var villager: Villager = auto_free(load("res://scenes/units/villager.tscn").instantiate())
	villager.setup(GameData.load_json(GameData.UNITS_PATH)["gatherer"], "stone", null, _village)
	var before: float = villager.mining_duration(1.0)
	var capacity: int = villager._carry_limit()
	_research.researched = {"stone_tools": true, "baskets": true}
	assert_float(villager.mining_duration(1.0)).is_equal_approx(before / 1.25, 0.0001)
	assert_int(villager._carry_limit()).is_equal(capacity + 5)


## Stein, Holz und Erz bringen nichts: Davon kommt genug von selbst. Bronze zählt halb.
func test_points_from_stock_and_signal_only_on_whole_points() -> void:
	_research.reached["first_bronze"] = true
	var counter: Array[int] = [0]
	_research.changed.connect(func() -> void: counter[0] += 1)
	for item_id: String in ["wood", "stone", "dirt", "clay"]:
		_village.add_stock(item_id, 500)
	assert_float(_research.points).is_equal(0.0)
	_village.add_stock("bronze", 1)
	assert_float(_research.points).is_equal_approx(0.5, 0.0001)
	assert_int(counter[0]).is_equal(0)  # noch kein ganzer Punkt: die Anzeige muss nicht neu
	_village.add_stock("flint", 2)  # nur der Meilenstein „Erster Feuerstein“ +5
	assert_float(_research.points).is_equal_approx(5.5, 0.0001)
	assert_int(counter[0]).is_greater(0)


func test_half_milestone_points_are_rounded_up() -> void:
	_research._milestones = {"half": {"points": 2.5, "trigger": {"type": "item", "id": "x"}}}  # wie im Modus „Lang“: 5 × 0,67
	_research.notice("item", "x")
	assert_float(_research.points).is_equal(3.0)


func test_milestone_counts_once() -> void:
	var seen: Array[String] = []
	_research.milestone.connect(func(title: String, points: int) -> void: seen.append("%s %d" % [title, points]))
	_research.notice("building", "storehouse")
	_research.notice("building", "storehouse")
	_research.notice("building", "nothing")
	_research.notice("item", "storehouse")  # falsche Art
	assert_array(seen).is_equal(["Erstes Lager 10"])
	assert_float(_research.points).is_equal(10.0)


func test_age_milestone_on_advance() -> void:
	_research.researched = {"stone_tools": true, "fire": true}
	for item: String in ["wood", "stone", "flint"]:
		_village.stock[item] = 100  # direkt, ohne Punkte durchs Abliefern
	var before: float = _research.points
	_research.advance(_village, _inventory)
	assert_float(_research.points - before).is_equal(20.0)


func test_research_buildings_only_when_finished() -> void:
	var study: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	study.setup("study", GameData.load_json(GameData.BUILDINGS_PATH)["study"], Vector3i.ZERO, true)
	_village.buildings.append(study)
	assert_float(_village.research_per_second()).is_equal(0.0)  # Baustelle
	study.add_work(study.build_time())
	assert_float(_village.research_per_second()).is_equal(0.2)  # 12 pro Minute
	_research.researched["scribes"] = true
	assert_float(_village.research_per_second()).is_equal_approx(0.2 * 1.33, 0.0001)
	var scriptorium: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	scriptorium.setup("scriptorium", GameData.load_json(GameData.BUILDINGS_PATH)["scriptorium"], Vector3i(9, 0, 0))
	_village.buildings.append(scriptorium)
	assert_float(_village.research_per_second()).is_equal_approx(0.4 * 1.33, 0.0001)  # „Schreiber“ gilt für beide Häuser


## Testwelt nur aus einer Liste von Blöcken, ohne echtes Gelände.
class FakeWorld extends WorldAccess:
	var cells: Dictionary = {}

	func _init(terrain: VoxelTerrain) -> void:
		super(terrain, null, GameData.load_json(GameData.BLOCKS_PATH), WorldGenerator.new())

	func block_at(pos: Vector3i) -> String:
		return cells.get(pos, "")

	func remove(pos: Vector3i) -> void:
		cells.erase(pos)


func _stonecutter(world: WorldAccess) -> Villager:
	var villager: Villager = auto_free(load("res://scenes/units/villager.tscn").instantiate())
	villager.setup(GameData.load_json(GameData.UNITS_PATH)["gatherer"], "stone", world, _village)
	return villager


func test_stonecutter_skips_locked_ore_and_starts_new_staircase() -> void:
	var world := FakeWorld.new(auto_free(VoxelTerrain.new()))
	var cell := Vector3i(3, -2, 0)
	world.cells[cell] = "copper_ore"
	var villager: Villager = _stonecutter(world)
	villager._target = cell
	villager._quarry_step = 3
	villager._begin_mining(cell, Villager.State.WALK)
	villager._mine(100.0)
	assert_str(world.block_at(cell)).is_equal("copper_ore")  # bleibt für die Bronzezeit liegen
	assert_int(villager._quarry_step).is_equal(0)
	assert_int(villager._state).is_equal(Villager.State.FIND)
	assert_dict(villager.carried).is_empty()


func test_locked_obstacle_is_cleared_without_yield() -> void:
	var world := FakeWorld.new(auto_free(VoxelTerrain.new()))
	var cell := Vector3i(1, 0, 0)
	world.cells[cell] = "tin_ore"
	var villager: Villager = _stonecutter(world)
	villager.order_move(Vector3(9, 0, 0))
	villager._begin_mining(cell, Villager.State.MOVE)
	villager._mine(0.01)
	assert_str(world.block_at(cell)).is_empty()
	assert_dict(villager.carried).is_empty()
	assert_int(villager._state).is_equal(Villager.State.MOVE)  # Befehl geht weiter


func test_ore_minable_in_bronze_age_with_stone_tools() -> void:
	var world := FakeWorld.new(auto_free(VoxelTerrain.new()))
	var cell := Vector3i(3, -2, 0)
	world.cells[cell] = "copper_ore"
	var villager: Villager = _stonecutter(world)
	_research.age = 2
	_research.researched["stone_tools"] = true
	villager._target = cell
	villager._begin_mining(cell, Villager.State.WALK)
	villager._mine(100.0)
	assert_str(world.block_at(cell)).is_empty()
	assert_dict(villager.carried).is_equal({"copper_ore": 1})
