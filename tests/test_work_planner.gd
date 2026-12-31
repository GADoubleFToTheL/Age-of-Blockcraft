extends GdUnitTestSuite
## Entscheidungen freier Dorfbewohner: Rohstoff wählen, Vorkommen finden, Treppentiefe, Baustellen-Zuteilung.

const WANTED: Dictionary = {"wood": 60, "stone": 40, "clay": 20}
const ALL: Array = ["wood", "stone", "clay"]
## Sammler, der nur graben kann, und Regeln, nach denen nur Lehm (offen liegend) und Stein (Treppe) gefragt sind.
const DIGGER: Dictionary = {"health": 25.0, "carry_capacity": 10, "jobs": {"stone": {"method": "quarry", "blocks": ["stone", "dirt", "clay"]},
	"wood": {"method": "trees", "blocks": ["log"]}}}
const SOLDIER: Dictionary = {"health": 40.0, "damage": 4.0}
const WORK: Dictionary = {"wanted_stock": {"clay": 20}, "follow_veins_of": ["clay"], "dig_stairs_for": ["stone"], "builders_per_site": 2,
	"flee_radius": 10.0, "calm_seconds": 2.0}
const BLOCKS: Dictionary = {
	"stone": {"drop": {"item": "stone", "amount": 1}},
	"dirt": {"drop": {"item": "dirt", "amount": 1}},
	"grass": {"drop": {"item": "dirt", "amount": 1}},
	"log": {"drop": {"item": "wood", "amount": 1}, "plant": true},
	"leaves": {"drop": null, "plant": true},
	"clay": {"drop": {"item": "clay", "amount": 1}},
	"tin_ore": {"age": 2, "required_tool": "stone_tools", "drop": {"item": "tin_ore", "amount": 1}, "ore": {"min_depth": 3, "max_depth": 12}},
	"torch": {"drop": {"item": "torch", "amount": 1}, "solid": false, "model": "torch"},
}


class FlatLand extends WorldGenerator:
	var tree: Variant = null  ## Fußpunkt des einzigen Baums

	func get_height(_x: int, _z: int) -> int:
		return 0

	func tree_in_cell(cell_x: int, cell_z: int) -> Dictionary:
		return super(cell_x, cell_z) if tree == null else {"base": tree, "height": 4}


## Testwelt aus einzelnen Blöcken; alles andere ist Luft.
class BlockWorld extends WorldAccess:
	var cells: Dictionary = {}
	var rock: int = -1000  ## tiefer als hier ist alles Stein, was nicht in cells steht ("" = ausgegraben)
	var edge: int = 1000  ## ab hier (x) trägt der Boden nicht mehr
	var loaded: bool = true

	func _init(terrain: VoxelTerrain, block_data: Dictionary) -> void:
		super(terrain, null, block_data, FlatLand.new())

	func block_at(pos: Vector3i) -> String:
		return cells.get(pos, "stone" if pos.y < rock else "")

	func is_solid(pos: Vector3i) -> bool:
		return not block_at(pos).is_empty()

	func remove(pos: Vector3i) -> void:
		cells.erase(pos)
		if pos.y < rock:
			cells[pos] = ""

	func fill_in(pos: Vector3i) -> void:
		cells[pos] = "grass" if pos.y == generator.get_height(pos.x, pos.z) else "dirt"

	func has_collision(pos: Vector3i) -> bool:
		return pos.x < edge

	func is_area_loaded(_area: AABB) -> bool:
		return loaded


## Gelände nach einer Formel: shape(x, z) ist der oberste Block.
class Hills extends FlatLand:
	var shape: Callable

	func _init(land: Callable) -> void:
		shape = land

	func get_height(x: int, z: int) -> int:
		return shape.call(x, z)


class HillWorld extends BlockWorld:
	func _init(terrain: VoxelTerrain, block_data: Dictionary, land: Callable) -> void:
		super(terrain, block_data)
		generator = Hills.new(land)

	func block_at(pos: Vector3i) -> String:
		return cells.get(pos, "stone" if pos.y <= generator.get_height(pos.x, pos.z) else "")

	func remove(pos: Vector3i) -> void:
		cells[pos] = ""


func test_pick_item_takes_what_is_furthest_below_its_wish() -> void:
	assert_str(WorkPlanner.pick_item(WANTED, {"wood": 30, "stone": 10, "clay": 15}, {}, {}, 10, ALL)).is_equal("stone")  # 25 % voll
	assert_str(WorkPlanner.pick_item(WANTED, {"wood": 6, "stone": 10, "clay": 15}, {}, {}, 10, ALL)).is_equal("wood")
	assert_str(WorkPlanner.pick_item(WANTED, {}, {}, {}, 10, ["stone", "dirt"])).is_equal("stone")  # Erde ist nicht gewünscht
	assert_str(WorkPlanner.pick_item(WANTED, {}, {}, {}, 10, ["dirt"])).is_empty()
	# alles über dem Wunsch: trotzdem weiterarbeiten, am wenigsten Überfüllten zuerst
	assert_str(WorkPlanner.pick_item(WANTED, {"wood": 600, "stone": 80, "clay": 100}, {}, {}, 10, ALL)).is_equal("stone")


func test_pick_item_spreads_workers() -> void:
	var stock: Dictionary = {"wood": 30, "stone": 10, "clay": 15}
	assert_str(WorkPlanner.pick_item(WANTED, stock, {}, {"stone": 2}, 10, ALL)).is_equal("wood")  # 2 holen schon Stein: 30 von 40 so gut wie da
	assert_str(WorkPlanner.pick_item(WANTED, stock, {}, {"stone": 2, "wood": 3}, 10, ALL)).is_equal("stone")


## Mit den echten Daten: Kristall findet man langsam, darum sucht ihn einer, und die anderen lassen dafür nichts liegen.
func test_one_at_a_time_looks_for_crystal() -> void:
	var work: Dictionary = GameData.load_json(GameData.WORK_PATH)
	var wanted: Dictionary = work["wanted_stock"]
	var picks := func(busy: Dictionary) -> String:
		return WorkPlanner.pick_item(wanted, wanted.merged({"crystal": 0}, true), {}, busy, 10, wanted.keys(), work["per_trip"])
	assert_str(picks.call({})).is_equal("crystal")
	assert_str(picks.call({"crystal": 1})).is_not_equal("crystal")


func test_pick_item_puts_the_next_project_first() -> void:
	var stock: Dictionary = {"wood": 0, "stone": 0, "clay": 20}
	assert_str(WorkPlanner.pick_item(WANTED, stock, {"clay": 10}, {}, 10, ALL)).is_equal("clay")  # fehlt fürs Vorhaben, obwohl der Wunsch erfüllt ist
	assert_str(WorkPlanner.pick_item(WANTED, stock, {"clay": 10}, {"clay": 1}, 10, ALL)).is_equal("wood")  # einer holt die 10 schon
	assert_str(WorkPlanner.pick_item(WANTED, stock, {"clay": 10, "stone": 30}, {"clay": 1}, 10, ALL)).is_equal("stone")
	assert_str(WorkPlanner.pick_item(WANTED, stock, {"tin_ore": 5}, {}, 10, ALL)).is_equal("wood")  # was er nicht holen darf, wählt er nicht


func test_pick_item_sends_several_for_rare_things() -> void:
	# 5 Zinnerz fehlen, und einer bringt im Schnitt nur 2 heim: Ein Dritter sucht noch mit, ein Vierter nicht mehr.
	var pick := func(searching: int) -> String: return WorkPlanner.pick_item(WANTED, {}, {"tin_ore": 5}, {"tin_ore": searching}, 10,
		["wood", "tin_ore"], {"tin_ore": 2})
	assert_str(pick.call(2)).is_equal("tin_ore")
	assert_str(pick.call(3)).is_equal("wood")


## Was schon verarbeitet im Lager liegt, zählt mit: Wo genug Bronze ist, gräbt niemand mehr nach Zinn, auch wenn die Schmelze keins übrig lässt.
func test_finished_goods_count_as_their_ore() -> void:
	var village: Village = _village({"wanted_stock": {"wood": 60, "clay": 20}, "made_into": {"clay": "bronze"}})
	village.stock = {"wood": 60, "clay": 5, "bronze": 9}
	assert_dict(village.planner.with_products(village.stock)).is_equal({"wood": 60, "clay": 14, "bronze": 9})
	assert_dict(village.stock).is_equal({"wood": 60, "clay": 5, "bronze": 9})  # nur gerechnet, nicht verschoben
	assert_bool(village.planner.is_short_of("clay", village.stock)).is_true()
	var unit: Villager = _unit(village, DIGGER, Vector3.ZERO, BlockWorld.new(auto_free(VoxelTerrain.new()), BLOCKS))
	unit._choose_item({})
	assert_str(unit.wanted_item()).is_equal("clay")
	village.stock["bronze"] = 30
	assert_bool(village.planner.is_short_of("clay", village.stock)).is_false()
	unit._choose_item({})
	assert_str(unit.wanted_item()).is_equal("wood")
	village.planner.needs = {"clay": 1}
	unit._choose_item({})
	assert_str(unit.wanted_item()).is_equal("clay")  # was gerade fehlt, geht trotzdem vor


func test_gatherable_follows_jobs_drops_and_research() -> void:
	var jobs: Dictionary = {"wood": {"blocks": ["log", "leaves"]}, "stone": {"blocks": ["stone", "dirt", "clay", "tin_ore"]}}
	assert_dict(WorkPlanner.gatherable(jobs, BLOCKS, null)).is_equal({"wood": "wood", "stone": "stone", "dirt": "stone", "clay": "stone", "tin_ore": "stone"})
	var research := Research.new(GameData.load_json(GameData.TECHS_PATH), GameData.load_json(GameData.AGES_PATH), {})
	assert_bool(WorkPlanner.gatherable(jobs, BLOCKS, research).has("tin_ore")).is_false()  # Steinzeit: Erz ist gesperrt
	research.age = 2
	research.researched["stone_tools"] = true
	assert_bool(WorkPlanner.gatherable(jobs, BLOCKS, research).has("tin_ore")).is_true()
	assert_array(WorkPlanner.blocks_dropping("dirt", BLOCKS)).contains_exactly(["dirt", "grass"])


func test_stair_steps_reach_the_ore() -> void:
	assert_int(WorkPlanner.stair_steps("stone", BLOCKS, 3, 10, 16)).is_equal(10)
	assert_int(WorkPlanner.stair_steps("tin_ore", BLOCKS, 3, 10, 16)).is_equal(16)  # 3 Erde + 12 tief + 1
	assert_int(WorkPlanner.stair_steps("tin_ore", BLOCKS, 3, 10, 12)).is_equal(12)  # Obergrenze


func test_scan_remembers_top_blocks_and_finds_nearest_deposit() -> void:
	var world := BlockWorld.new(auto_free(VoxelTerrain.new()), BLOCKS)
	for x: int in range(-3, 4):
		for z: int in range(-3, 4):
			world.cells[Vector3i(x, 0, z)] = "grass"
			world.cells[Vector3i(x, -1, z)] = "clay" if x == 2 else "dirt"
			world.cells[Vector3i(x, -2, z)] = "tin_ore"  # zu tief: wird nicht gesehen
	world.cells[Vector3i(-3, 1, -3)] = "log"  # Baum zählt nicht als Boden
	var planner := WorkPlanner.new({"search_radius": 3, "search_depth": 2})
	for i: int in ceili(49.0 / WorkPlanner.COLUMNS_PER_FRAME):
		planner.scan(world, Vector3i.ZERO)
	assert_int(planner.known.size()).is_equal(49)
	assert_array(planner.known[Vector2i(-3, -3)]).contains_exactly([[Vector3i(-3, 0, -3), "grass"], [Vector3i(-3, -1, -3), "dirt"]])
	var nowhere := func(_cell: Vector3i) -> bool: return false
	assert_that(planner.nearest_deposit(["clay"], Vector3(0.5, 1, 1.5), 24.0, nowhere)).is_equal(Vector3i(2, -1, 1))
	assert_that(planner.nearest_deposit(["tin_ore"], Vector3.ZERO, 24.0, nowhere)).is_null()
	assert_that(planner.nearest_deposit(["clay"], Vector3(-30, 0, 0), 24.0, nowhere)).is_null()  # zu weit
	var not_here := func(cell: Vector3i) -> bool: return cell == Vector3i(2, -1, 1)
	assert_that(planner.nearest_deposit(["clay"], Vector3(0.5, 1, 1.5), 24.0, not_here)).is_not_equal(Vector3i(2, -1, 1))
	world.cells.erase(Vector3i(2, 0, 1))  # abgebaut: die nächste Runde merkt es
	world.cells.erase(Vector3i(2, -1, 1))
	for i: int in ceili(49.0 / WorkPlanner.COLUMNS_PER_FRAME):
		planner.scan(world, Vector3i.ZERO)
	assert_array(planner.known[Vector2i(2, 1)]).contains_exactly([[Vector3i(2, -2, 1), "tin_ore"]])
	assert_that(planner.nearest_deposit(["clay"], Vector3(0.5, 1, 1.5), 24.0, nowhere)).is_not_equal(Vector3i(2, -1, 1))
	assert_that(planner.nearest_deposit(["tin_ore"], Vector3.ZERO, 24.0, nowhere)).is_equal(Vector3i(2, -2, 1))


func test_site_needing_builder() -> void:
	var village := Village.new(5)
	var sites: Array[Node3D] = []
	for x: int in [10, 30]:
		var site: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
		add_child(site)
		site.setup("hut", {"size": [3, 2, 3], "build_time": 20.0}, Vector3i(x, 0, 0), true, village)
		sites.append(site)
	assert_object(WorkPlanner.site_needing_builder(sites, {}, 2, Vector3.ZERO)).is_same(sites[0])
	assert_object(WorkPlanner.site_needing_builder(sites, {sites[0]: 2}, 2, Vector3.ZERO)).is_same(sites[1])  # die nahe hat genug Leute
	assert_object(WorkPlanner.site_needing_builder(sites, {sites[0]: 2, sites[1]: 2}, 2, Vector3.ZERO)).is_null()
	(sites[0] as Building).add_work(100.0)
	assert_object(WorkPlanner.site_needing_builder(sites, {}, 2, Vector3.ZERO)).is_same(sites[1])  # fertige Gebäude brauchen niemanden


func test_vein_neighbor_finds_more_of_the_same() -> void:
	var cells: Dictionary = {Vector3i(1, 0, 0): "clay", Vector3i(0, -1, 0): "dirt", Vector3i(0, 1, 0): "clay"}
	var block_at := func(cell: Vector3i) -> String: return cells.get(cell, "")
	var nowhere := func(_cell: Vector3i) -> bool: return false
	assert_that(WorkPlanner.vein_neighbor(Vector3i.ZERO, ["clay"], block_at, nowhere)).is_equal(Vector3i(1, 0, 0))  # Seite vor oben
	assert_that(WorkPlanner.vein_neighbor(Vector3i.ZERO, ["clay"], block_at,
		func(cell: Vector3i) -> bool: return cell == Vector3i(1, 0, 0))).is_equal(Vector3i(0, 1, 0))
	assert_that(WorkPlanner.vein_neighbor(Vector3i.ZERO, ["stone"], block_at, nowhere)).is_null()
	assert_that(WorkPlanner.vein_neighbor(Vector3i(5, 5, 5), ["clay"], block_at, nowhere)).is_null()  # nur direkte Nachbarn


func _village(world_config: Dictionary = WORK) -> Village:
	var village := Village.new(10)
	village.planner = WorkPlanner.new(world_config)
	return village


func _unit(village: Village, data: Dictionary, at: Vector3, world: WorldAccess) -> Villager:
	var unit: Villager = auto_free(load("res://scenes/units/villager.tscn").instantiate())
	add_child(unit)
	unit.global_position = at
	unit.setup(data, "stone", world, village)
	village.units.append(unit)
	return unit


func _building(village: Village, at: Vector3i, as_site: bool) -> Building:
	var building: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	add_child(building)
	building.setup("storehouse", {"size": [3, 2, 3], "build_time": 20.0, "dropoff": true}, at, as_site, village)
	village.buildings.append(building)
	return building


## Alle Plätze für Treppen, die näher als reach an einem Lager bei (0, 0) beginnen, sind vergeben.
func _use_up(village: Village, reach: float) -> void:
	for spot: Array in WorkPlanner.stair_spots():
		if spot[0] < reach:
			village.stairs[WorkPlanner.stair_key(spot[2], spot[3])] = true


func test_free_villagers_share_out_the_work() -> void:
	var world := BlockWorld.new(auto_free(VoxelTerrain.new()), BLOCKS)
	var village: Village = _village({"wanted_stock": {"wood": 60, "stone": 40}})
	var first: Villager = _unit(village, DIGGER, Vector3.ZERO, world)
	var second: Villager = _unit(village, DIGGER, Vector3(2, 0, 0), world)
	first._choose_item({})
	second._choose_item({})
	assert_str(first.wanted_item()).is_equal("stone")
	assert_str(second.wanted_item()).is_equal("wood")  # Stein holt schon einer
	assert_str(second.job).is_equal("wood")
	second._choose_item({"wood": true})  # findet er kein Holz, nimmt er das Nächste
	assert_str(second.wanted_item()).is_equal("stone")
	village.planner.needs = {"wood": 30}
	first._choose_item({})
	assert_str(first.wanted_item()).is_equal("wood")  # fehlt fürs Vorhaben: geht vor
	village.planner.config["per_trip"] = {"clay": 2}
	village.planner.needs = {"clay": 5}
	second._choose_item({})
	first._choose_item({})
	assert_array([first.wanted_item(), second.wanted_item()]).is_equal(["clay", "clay"])  # einer bringt nur 2 heim: beide suchen


func test_an_order_stops_own_decisions_until_release() -> void:
	var world := BlockWorld.new(auto_free(VoxelTerrain.new()), BLOCKS)
	var village: Village = _village()
	var unit: Villager = _unit(village, DIGGER, Vector3.ZERO, world)
	var other: Villager = _unit(village, DIGGER, Vector3(2, 0, 0), world)
	_building(village, Vector3i(10, 0, 0), true)
	unit._choose_item({})
	assert_bool(unit.is_ordered()).is_false()
	unit.order_move(Vector3(5, 0, 0))
	assert_bool(unit.is_ordered()).is_true()
	assert_str(unit.wanted_item()).is_empty()  # zählt nicht mehr als "holt schon Lehm"
	unit._find_work()
	assert_object(unit.building_site()).is_null()  # mit Befehl geht er nicht von selbst zur Baustelle
	other._find_work()
	assert_object(other.building_site()).is_not_null()
	unit.release()
	assert_bool(unit.is_ordered()).is_false()
	unit._find_work()
	assert_object(unit.building_site()).is_not_null()
	var soldier: Villager = _unit(village, SOLDIER, Vector3(4, 0, 0), world)
	soldier.order_move(Vector3(5, 0, 0))
	soldier.release()
	assert_int(soldier._state).is_equal(Villager.State.MOVE)  # Soldaten laufen weiter, wohin sie sollten


func test_free_villagers_build_sites_two_per_site() -> void:
	var world := BlockWorld.new(auto_free(VoxelTerrain.new()), BLOCKS)
	var village: Village = _village()
	var site: Building = _building(village, Vector3i(10, 0, 0), true)
	var units: Array[Villager] = []
	for x: int in 3:
		units.append(_unit(village, DIGGER, Vector3(x * 2, 0, 0), world))
		units[x]._find_work()
	assert_object(units[0].building_site()).is_same(site)
	assert_object(units[1].building_site()).is_same(site)
	assert_object(units[2].building_site()).is_null()  # zwei reichen: der dritte sucht sich Arbeit
	assert_bool(units[0].is_ordered()).is_false()  # Bauen aus eigenem Antrieb ist kein Befehl
	site.add_work(100.0)
	units[0]._physics_process(0.1)
	assert_object(units[0].building_site()).is_null()  # fertig: zurück an die eigene Arbeit


## Nach dem Angriff: Erst die Baustelle, dann gehen zwei ans Haus und bringen ein halbes Lager in 80 Sekunden für 5 Holz in Ordnung.
func test_free_villagers_repair_two_per_house_when_it_is_calm() -> void:
	var world := BlockWorld.new(auto_free(VoxelTerrain.new()), BLOCKS)
	var village: Village = _village(WORK.merged({"repair": {"calm_seconds": 10, "health_per_second": 10, "cost_share": 0.5}}))
	var foes: Village = _village()
	village.enemies = [foes]
	village.stock = {"wood": 50}
	var house: Building = _building(village, Vector3i(10, 0, 0), false)
	house.data = {"cost": {"wood": 20}, "dropoff": true}
	house.max_health = 3200.0
	house.health = 1600.0
	house.calm = 10.0
	var site: Building = _building(village, Vector3i(60, 0, 0), true)
	var units: Array[Villager] = []
	for x: int in 5:
		units.append(_unit(village, DIGGER, Vector3(9.5, 0, 1.5), world))
		units[x]._find_work()
	assert_array(units.map(func(unit: Villager) -> Building: return unit.building_site())).is_equal([site, site, house, house, null])
	var work := func() -> void:
		for unit: Villager in [units[2], units[3]]:
			unit.global_position = Vector3(9.5, 0, 1.5)  # sie stehen davor, einen Boden gibt es hier nicht
			unit.velocity = Vector3.ZERO
			unit._physics_process(0.1)
	var steps: int = 0
	while house.is_damaged() and steps < 1000:
		work.call()
		steps += 1
	assert_float(steps * 0.1).is_between(75.0, 85.0)
	assert_dict(village.stock).is_equal({"wood": 45})
	work.call()
	assert_object(units[2].building_site()).is_null()

	house.health = 1600.0
	for step: int in 300:  # alle fünf Sekunden ein Treffer: Es kommt nie zur Ruhe
		if step % 50 == 0:
			house.take_damage(1.0)
		var before: float = house.health
		house.calm += 0.1
		work.call()
		units[2]._find_work()
		assert_float(house.health).is_equal(before)
	house.calm = 10.0
	units[2]._find_work()
	assert_object(units[2].building_site()).is_same(house)
	work.call()
	assert_int(units[2]._state).is_equal(Villager.State.BUILD)
	_unit(foes, SOLDIER, Vector3(16, 0, 1.5), world)
	for step: int in 6:
		work.call()
	assert_int(units[2]._state).is_equal(Villager.State.FLEE)


## Wie weit Holzfäller gehen, legt ihr Dorf fest (das des Gegners je nach Schwierigkeitsgrad).
func test_woodcutters_go_as_far_as_their_village_allows() -> void:
	var world := BlockWorld.new(auto_free(VoxelTerrain.new()), BLOCKS)
	world.generator = WorldGenerator.new()
	var village: Village = _village()
	var home: Vector3 = _building(village, Vector3i(-1, 0, -1), false).get_aabb().get_center()
	var tree: Vector3i = _plant(world, home, 49.0, 71.0)
	var unit: Villager = _unit(village, DIGGER, Vector3.ZERO, world)
	unit.set_job("wood")
	assert_that(unit._find_target()).is_null()
	village.tree_radius = 72
	assert_that(unit._find_target()).is_equal(tree)


## Der einzige Baum der Testwelt, so weit von home weg.
func _plant(world: BlockWorld, home: Vector3, from: float, to: float) -> Vector3i:
	for cell_x: int in range(1, 10):
		var tree: Dictionary = world.generator.tree_in_cell(cell_x, 0)
		var distance: float = 0.0 if tree.is_empty() else Vector2(tree["base"].x + 0.5 - home.x, tree["base"].z + 0.5 - home.z).length()
		if distance > from and distance < to:
			world.cells[tree["base"]] = "log"
			return tree["base"]
	fail("Hier wächst kein Baum")
	return Vector3i.ZERO


## Nachts holt Holz von weit draußen nur, wer den Befehl dazu hat, wer dort seine Ladung voll macht oder wer sonst nichts zu tun hätte.
func test_at_night_free_people_stay_near_the_storehouse() -> void:
	for radius: int in [48, 72]:  # dein Dorf und das des Gegners auf „Schwer“
		var world := BlockWorld.new(auto_free(VoxelTerrain.new()), BLOCKS)
		world.generator = WorldGenerator.new()
		var village: Village = _village(WORK.merged({"wanted_stock": {"wood": 60, "clay": 20}}, true))
		village.tree_radius = radius
		village.stock = {"clay": 10}  # Holz fehlt mehr
		var home: Vector3 = _building(village, Vector3i(-1, 0, -1), false).get_aabb().get_center()
		var tree: Vector3i = _plant(world, home, radius * 0.5 + 3.0, radius - 1.0)
		var clay := Vector3i(5, -1, 0)
		world.cells[clay] = "clay"
		village.planner.remember(Vector2i(5, 0), [[clay, "clay"]])
		var unit: Villager = _unit(village, DIGGER, Vector3.ZERO, world)
		var outside: Vector3 = Vector3(tree) + Vector3(2, 0, 0)
		var goes_to := func(night_reach: float, from: Vector3, wood: int) -> Vector3i:
			village.night_reach = night_reach
			unit.release()
			unit.set_job("wood")
			unit._wanted_item = "wood"
			unit.global_position = from
			unit.carried = {"wood": wood} if wood > 0 else {}
			unit._find_work()
			return unit._target if unit._state == Villager.State.WALK else Vector3i.ZERO
		assert_that(goes_to.call(1.0, Vector3.ZERO, 0)).is_equal(tree)  # am Tag
		village.night_reach = 0.5
		for i: int in 10:
			unit._physics_process(0.1)
		assert_that([unit._state, unit._target]).is_equal([Villager.State.WALK, tree])  # auf halbem Weg dreht niemand um
		assert_that(goes_to.call(0.5, Vector3.ZERO, 0)).is_equal(clay)
		assert_that(goes_to.call(0.5, Vector3.ZERO, 5)).is_equal(clay)  # wer am Lager steht, füllt mit etwas anderem auf
		assert_that(goes_to.call(0.5, outside, 5)).is_equal(tree)  # wer noch draußen ist, macht die Ladung dort voll
		assert_that(goes_to.call(0.5, outside, 0)).is_equal(clay)  # und kommt dann heim
		assert_that(goes_to.call(0.5, outside, 10)).is_equal(Vector3i.ZERO)
		assert_int(unit._state).is_equal(Villager.State.RETURN)
		unit.carried = {}
		unit.order_work("wood", Vector3i.ZERO)
		unit._find_work()
		assert_that(unit._target).is_equal(tree)  # ein Befehl gilt auch nachts
		village.planner.remember(Vector2i(5, 0), [])
		assert_that(goes_to.call(0.5, Vector3.ZERO, 0)).is_equal(tree)  # sonst nichts zu tun: lieber weit weg als herumstehen


## Auch eine Treppe zählt nachts nur, wenn sie nahe am Lager liegt. Eine weit draußen bleibt bis zum Morgen, wie sie ist.
func test_at_night_stairs_far_out_wait_for_the_morning() -> void:
	var world := BlockWorld.new(auto_free(VoxelTerrain.new()), BLOCKS)
	world.rock = 0
	var village: Village = _village(WORK.merged({"wanted_stock": {"tin_ore": 10, "stone": 40, "clay": 20}, "dig_stairs_for": ["tin_ore", "stone"],
		"max_stair_steps": 16}, true))
	village.stock = {"stone": 10, "clay": 10}  # am meisten fehlt Zinn, dann Stein
	_building(village, Vector3i(-1, 0, -1), false)
	var unit: Villager = _unit(village, DIGGER.merged({"jobs": {"stone": {"method": "quarry", "blocks": ["stone", "tin_ore", "clay"]}}}, true),
		Vector3.ZERO, world)
	var clay := Vector3i(0, -1, 5)
	world.cells[clay] = "clay"
	village.planner.remember(Vector2i(0, 5), [[clay, "clay"]])
	var goes_to := func(night_reach: float) -> Vector3i:
		village.night_reach = night_reach
		unit._find_work()
		return unit._target if unit._state == Villager.State.WALK else Vector3i.ZERO
	assert_that(goes_to.call(0.5)).is_equal(Vector3i(7, -1, 0))  # seine erste Treppe beginnt sechs Blöcke vom Lager
	unit._quarry_step = 0
	_use_up(village, 36.0)  # die nächste beginnt 36 Blöcke weit weg
	assert_that(goes_to.call(0.5)).is_equal(clay)
	assert_that(goes_to.call(1.0)).is_equal(Vector3i(37, -1, 0))
	unit._quarry_step = 12  # so tief gräbt er nur für Zinn
	assert_that(goes_to.call(0.5)).is_equal(clay)
	village.stock["clay"] = 20  # genug: Für mehr gräbt er nachts keine Grube neben das Lager, er macht da weiter, wo er war
	assert_that(goes_to.call(0.5)).is_equal(Vector3i(48, -10, 0))
	unit._quarry_step = 0
	village.stairs.clear()  # jetzt ginge auch wieder eine Treppe in der Nähe
	village.planner.needs = {"clay": 5}
	assert_that(goes_to.call(0.5)).is_equal(clay)  # aber Lehm fehlt fürs nächste Vorhaben


## Früher zählte jeder für sich mit, und jede Treppe begann weiter draußen als die davor, auch an einem neuen Lager. Nach anderthalb Stunden
## gruben alle 60 bis 90 Blöcke weit weg und brachten kaum noch etwas heim. Jetzt zählt, wie nahe an irgendeinem Lager noch Platz ist.
func test_a_new_camp_brings_the_stairs_back_home() -> void:
	var world := BlockWorld.new(auto_free(VoxelTerrain.new()), BLOCKS)
	world.rock = 0
	var village: Village = _village()
	_building(village, Vector3i(-1, 0, -1), false)
	var unit: Villager = _unit(village, DIGGER, Vector3.ZERO, world)
	assert_bool(unit._start_quarry()).is_true()
	assert_that(unit._quarry_origin).is_equal(Vector3i(6, 0, 0))
	_use_up(village, 36.0)
	assert_bool(unit._start_quarry()).is_true()
	assert_that(unit._quarry_origin).is_equal(Vector3i(36, 0, 0))
	_building(village, Vector3i(49, 0, -1), false)
	assert_bool(unit._start_quarry()).is_true()
	assert_that(unit._quarry_origin).is_equal(Vector3i(44, 0, 0))  # die Seite des neuen Lagers, die ihm am nächsten liegt
	world.edge = 40  # drüben ist gerade kein Gelände da: Auch das Ende der Treppe muss davor liegen
	assert_bool(unit._start_quarry()).is_true()
	assert_int(maxi(unit._quarry_origin.x, unit._quarry_origin.x + unit._quarry_direction.x * unit._stair_steps)).is_less(world.edge)
	unit.order_work("stone", Vector3i(-30, -1, -30))  # Befehl „hier graben“: danach weiter rund um diese Stelle, nicht irgendwo draußen
	assert_bool(unit._start_quarry()).is_true()
	assert_float(Vector3(unit._quarry_origin).distance_to(Vector3(-30, 0, -30))).is_equal_approx(6.0, 0.01)


## Eine Grube und wer sie wieder schließt. Der Sammler hat zehn Stufen gegraben und steht unten auf der letzten.
func _pit(village: Village, world: WorldAccess) -> Array:
	var unit: Villager = _unit(village, DIGGER, Vector3(1, 1, 0), world)
	assert_bool(unit._start_quarry()).is_true()
	_dig_stairs(village, world, village.pits[0], 10)
	unit._quarry_step = 10
	unit.global_position = Vector3(unit._quarry_origin + unit._quarry_direction * 10) + Vector3(0.5, -10.0, 0.5)
	var figure: Node3D = auto_free(Node3D.new())
	add_child(figure)
	figure.global_position = Vector3(-30.0, 1.0, 0.0)
	return [unit, figure, Pits.new(world, [village] as Array[Village], figure)]


## Gräbt so viele Stufen dieser Grube, wie ein Sammler es tut.
func _dig_stairs(village: Village, world: WorldAccess, pit: Array, steps: int) -> void:
	if not village.pits.has(pit):
		village.pits.append(pit)
	var unit: Villager = _unit(village, DIGGER, Vector3(0, 200, 0), world)
	unit._resume = Walker.State.WALK
	unit._quarry_origin = pit[Pits.START]
	unit._quarry_direction = pit[Pits.WAY]
	for step: int in range(1, steps + 1):
		for cell: Vector3i in Villager.quarry_step_blocks(unit._quarry_origin, unit._quarry_direction, step):
			unit._mine_cell = cell
			unit._target = cell
			unit._dig()
	village.units.erase(unit)


func _let_pass(pits: Pits, seconds: float) -> void:
	for i: int in ceili(seconds / Pits.LOOK_SECONDS):
		pits.tick(pits._next)


## Ohne das ist der Boden rund ums Dorf nach einer Stunde voller Löcher, und man fällt ständig hinein.
func test_a_pit_closes_when_nobody_needs_it() -> void:
	var world := HillWorld.new(auto_free(VoxelTerrain.new()), BLOCKS, func(_x: int, _z: int) -> int: return 0)
	var village: Village = _village()
	_building(village, Vector3i(-1, 1, -1), false)
	var parts: Array = _pit(village, world)
	var unit: Villager = parts[0]
	var pits: Pits = parts[2]
	var hole: Array = [Vector3i(7, 0, 0), Vector3i(8, 0, 0), Vector3i(8, -1, 0), Vector3i(9, 0, 0), Vector3i(9, -1, 0), Vector3i(9, -2, 0)]
	var closed := func() -> int: return hole.filter(world.is_solid).size()
	_let_pass(pits, 500.0)
	assert_int(closed.call()).is_equal(0)  # er gräbt noch
	unit.global_position = Vector3(1, 1, 0)
	_let_pass(pits, 500.0)
	assert_int(closed.call()).is_equal(0)  # er ist nur beim Lager
	unit.set_job("wood")
	_let_pass(pits, Pits.KEEP_SECONDS - 5.0)
	assert_int(closed.call()).is_equal(0)  # vielleicht holt er nur schnell Holz
	_let_pass(pits, 10.0)
	assert_int(closed.call()).is_equal(6)
	assert_array(hole.map(world.block_at)).is_equal(["grass", "grass", "dirt", "grass", "dirt", "dirt"])
	assert_bool(world.is_solid(Vector3i(10, -2, 0))).is_false()  # tiefer ist sie noch hohl
	unit._stair_steps = 14
	unit.set_job("stone")  # er kommt zurück, gräbt den Eingang auf und dann dort weiter, wo er war
	assert_that(unit._next_quarry_block()).is_equal(Vector3i(7, 0, 0))
	_dig_stairs(village, world, village.pits[0], 3)
	assert_int(closed.call()).is_equal(0)
	assert_that(unit._next_quarry_block()).is_equal(Vector3i(17, -8, 0))
	unit.global_position = Vector3(14.5, -7.0, 0.5)
	unit._quarry_step = 0  # fertig, aber noch drin
	_let_pass(pits, 100.0)
	assert_int(closed.call()).is_equal(0)
	unit.global_position = Vector3(6.5, 1.0, 0.5)  # oben am Rand
	_let_pass(pits, 5.0)
	assert_int(closed.call()).is_equal(6)
	assert_array(village.pits).is_empty()


## Mitten im Zuschütten steigt jemand hinunter, die Figur ist in der Nähe unter der Erde, oder dort unten brennt eine Fackel.
func test_a_pit_stays_open_for_whoever_is_down_there() -> void:
	var world := HillWorld.new(auto_free(VoxelTerrain.new()), BLOCKS, func(_x: int, _z: int) -> int: return 0)
	var village: Village = _village()
	_building(village, Vector3i(-1, 1, -1), false)
	var parts: Array = _pit(village, world)
	var unit: Villager = parts[0]
	var figure: Node3D = parts[1]
	var pits: Pits = parts[2]
	var pit: Array = village.pits[0]
	unit._quarry_step = 0
	unit.global_position = Vector3(1, 1, 0)
	_let_pass(pits, 3 * Pits.LOOK_SECONDS)
	assert_array([Vector3i(9, -2, 0), Vector3i(9, -1, 0), Vector3i(9, 0, 0), Vector3i(8, -1, 0)].map(world.is_solid)).is_equal([true, true, true, false])
	figure.global_position = Vector3(8.5, -1.0, 0.5)
	_let_pass(pits, 60.0)
	assert_bool(world.is_solid(Vector3i(8, -1, 0))).is_false()
	figure.global_position = Vector3(20.5, -4.0, 20.5)  # in ihrem eigenen Stollen nebenan
	_let_pass(pits, 60.0)
	assert_bool(world.is_solid(Vector3i(8, -1, 0))).is_false()
	figure.global_position = Vector3(20.5, 1.0, 20.5)
	world.cells[Vector3i(14, -7, 0)] = "torch"
	_let_pass(pits, 60.0)
	assert_bool(world.is_solid(Vector3i(8, -1, 0))).is_false()
	assert_array(village.pits).is_empty()  # die bleibt jetzt für immer
	village.pits.append(pit)
	world.cells[Vector3i(14, -7, 0)] = ""
	world.by_hand[Vector3i(11, -4, 0)] = true  # etwas Gebautes ebenso
	_let_pass(pits, 60.0)
	assert_bool(world.is_solid(Vector3i(8, -1, 0))).is_false()
	world.by_hand.clear()
	village.pits.append(pit)
	_let_pass(pits, 5.0)
	assert_bool(world.is_solid(Vector3i(8, -1, 0))).is_true()


## Quer über die alte Treppe führt eine neuere, drei Blöcke höher. Fällt die alte zu, bleibt die neue ganz: Niemand wird eingegraben oder muss sie
## noch einmal graben. Das gilt auch, wenn die alte dort nur geplant war.
func test_an_old_pit_leaves_the_newer_one_alone() -> void:
	for steps: int in [10, 4]:
		var world := HillWorld.new(auto_free(VoxelTerrain.new()), BLOCKS, func(_x: int, _z: int) -> int: return 0)
		var village: Village = _village()
		var pits := Pits.new(world, [village] as Array[Village], auto_free(Node3D.new()))
		add_child(pits._player)
		pits._player.global_position = Vector3(-60.0, 1.0, 0.0)
		_dig_stairs(village, world, [Vector3i(6, 1, 0), Vector3i.RIGHT, 16, 16, 0.0, []], steps)
		var newer: Array = [Vector3i(12, 1, -3), Vector3i(0, 0, 1), 16, 16, 0.0, []]
		_dig_stairs(village, world, newer, 10)
		var unit: Villager = _unit(village, DIGGER, Vector3(12.5, -5.0, 3.5), world)  # weiter vorn auf der neuen
		unit._method = "quarry"
		unit._quarry_origin = newer[Pits.START]
		unit._quarry_direction = newer[Pits.WAY]
		unit._quarry_step = 6
		_let_pass(pits, 60.0)
		assert_array(village.pits).is_equal([newer])
		assert_bool(world.is_solid(Vector3i(8, 0, 0))).is_true()
		for step: int in range(1, 11):
			for cell: Vector3i in Villager.quarry_step_blocks(newer[Pits.START], newer[Pits.WAY], step):
				assert_bool(world.is_solid(cell)).override_failure_message("%d Stufen: %s ist wieder voll" % [steps, cell]).is_false()


## Der Spieler hat einen Schacht und quer über eine Treppe einen Graben gegraben. Seine Leute holen unten noch etwas heraus: Nur das fällt wieder zu.
func test_the_shaft_of_the_player_stays_open() -> void:
	var world := HillWorld.new(auto_free(VoxelTerrain.new()), BLOCKS, func(_x: int, _z: int) -> int: return 0)
	var village: Village = _village()
	var pits := Pits.new(world, [village] as Array[Village], auto_free(Node3D.new()))
	add_child(pits._player)
	pits._player.global_position = Vector3(-60.0, 1.0, 0.0)
	var own: Array[Vector3i] = []
	for y: int in range(0, -5, -1):
		own.append(Vector3i(20, y, 0))
	for z: int in range(-3, 4):
		own.append(Vector3i(8, 0, z))
	own.map(world.remove)
	var unit: Villager = _unit(village, DIGGER, Vector3(1, 1, 0), world)
	unit._resume = Walker.State.WALK
	unit._mine_cell = Vector3i(20, -5, 0)
	unit._target = unit._mine_cell
	unit._target_is_deposit = true
	unit._dig()
	_dig_stairs(village, world, [Vector3i(6, 1, 0), Vector3i.RIGHT, 16, 16, 0.0, []], 10)
	_let_pass(pits, Pits.KEEP_SECONDS + 10.0)
	assert_array(village.pits).is_empty()
	assert_array([Vector3i(20, -5, 0), Vector3i(7, 0, 0), Vector3i(8, -1, 0), Vector3i(9, 0, 0)].map(world.is_solid)).is_equal([true, true, true, true])
	assert_array(own.filter(world.is_solid)).is_empty()


## Auch ein einzelnes Loch fällt zu: wer nach einem Vorkommen unter dem Gras gräbt oder aus dem Boden heraus. Was man von oben nicht sieht, was der Spieler
## befohlen hat und was weit draußen liegt, bleibt.
func test_a_single_hole_closes_too() -> void:
	var world := HillWorld.new(auto_free(VoxelTerrain.new()), BLOCKS, func(_x: int, _z: int) -> int: return 0)
	var village: Village = _village()
	_building(village, Vector3i(-1, 1, -1), false)
	var pits := Pits.new(world, [village] as Array[Village], auto_free(Node3D.new()))
	add_child(pits._player)
	pits._player.global_position = Vector3(-60.0, 1.0, 0.0)
	var unit: Villager = _unit(village, DIGGER, Vector3(8.5, 1.0, 0.5), world)
	var dig := func(cell: Vector3i, as_deposit: bool) -> void:
		unit._mine_cell = cell
		unit._target = cell
		unit._target_is_deposit = as_deposit
		unit._resume = Walker.State.WALK
		unit._dig()
	for y: int in range(0, -7, -1):
		dig.call(Vector3i(7, y, 0), true)
	dig.call(Vector3i(20, -6, 0), true)  # tief unter der Erde
	dig.call(Vector3i(30, 0, 0), false)  # seine Treppe, die ein anderer im Auge behält
	unit._resume = Walker.State.MOVE
	unit._mine_cell = Vector3i(7, 0, 1)  # ein Graben längs: Links und rechts davon steht Boden, vorn und hinten nicht
	unit._dig()
	assert_int(village.pits.size()).is_equal(2)
	_let_pass(pits, Pits.KEEP_SECONDS - 5.0)
	assert_bool(world.is_solid(Vector3i(7, 0, 0))).is_false()
	unit.global_position = Vector3(6.5, -1.0, 0.5)  # er ist noch unten, eine Nische weiter
	_let_pass(pits, 100.0)
	assert_bool(world.is_solid(Vector3i(7, 0, 0))).is_false()
	unit.global_position = Vector3(1.0, 1.0, 0.0)
	_let_pass(pits, 5.0)
	world.loaded = false  # eben geladen: Das Gelände drüben im anderen Dorf ist noch nicht da
	_let_pass(pits, 100.0)
	assert_int(village.pits.size()).is_equal(2)
	world.loaded = true
	_let_pass(pits, 5.0)
	assert_array(range(0, -7, -1).map(func(y: int) -> String: return world.block_at(Vector3i(7, y, 0)))).is_equal(["grass", "dirt", "dirt", "dirt", "dirt", "dirt", "dirt"])
	assert_str(world.block_at(Vector3i(7, 0, 1))).is_equal("grass")
	assert_array([Vector3i(20, -6, 0), Vector3i(30, 0, 0)].map(world.is_solid)).is_equal([false, false])
	assert_array(village.pits).is_empty()
	dig.call(Vector3i(40, 0, 0), true)
	_let_pass(pits, 1.0)
	world.loaded = false
	_let_pass(pits, Pits.FORGET_SECONDS + 5.0)
	assert_array(village.pits).is_empty()


## Am Hang ist eine Treppe länger oder kürzer offen. Danach liegt überall wieder genau so viel Boden wie zuvor.
func test_the_ground_looks_untouched_on_every_slope() -> void:
	for land: Callable in [func(x: int, _z: int) -> int: return floori(x / 2.0), func(x: int, _z: int) -> int: return floori(-x / 2.0),
			func(_x: int, z: int) -> int: return z, func(x: int, _z: int) -> int: return -x, func(x: int, _z: int) -> int: return absi(x - 14) / 2,
			func(x: int, z: int) -> int: return floori((x + z) / 3.0) * 2]:
		var world := HillWorld.new(auto_free(VoxelTerrain.new()), BLOCKS, land)
		var village: Village = _village()
		var pits := Pits.new(world, [village] as Array[Village], auto_free(Node3D.new()))
		add_child(pits._player)
		pits._player.global_position = Vector3(-60.0, 40.0, 0.0)
		for way: Vector3i in Walker.QUARRY_DIRECTIONS:
			var start: Vector3i = way * 6
			start.y = land.call(start.x, start.z) + 1
			_dig_stairs(village, world, [start, way, 16, 16, 0.0, []], 16)
		_let_pass(pits, 60.0)
		assert_array(village.pits).is_empty()
		for x: int in range(-24, 25):
			for z: int in range(-24, 25):
				var top: int = land.call(x, z)
				assert_bool(world.is_solid(Vector3i(x, top, z)) and not world.is_solid(Vector3i(x, top + 1, z))) \
					.override_failure_message("Loch oder Säule bei %d, %d im Gelände %s" % [x, z, land]).is_true()


## Wo inzwischen ein Haus steht oder jemand eingeebnet hat, wächst keine Erde hinein.
func test_no_earth_in_a_house_and_no_pillars() -> void:
	var world := HillWorld.new(auto_free(VoxelTerrain.new()), BLOCKS, func(_x: int, _z: int) -> int: return 0)
	var village: Village = _village()
	var pits := Pits.new(world, [village] as Array[Village], auto_free(Node3D.new()))
	add_child(pits._player)
	pits._player.global_position = Vector3(-60.0, 1.0, 0.0)
	for case: Array in [["Haus", Vector3i(8, 0, -1)], ["eingeebnet", null]]:
		world.cells.clear()
		village.buildings.clear()
		_dig_stairs(village, world, [Vector3i(6, 1, 0), Vector3i.RIGHT, 16, 16, 0.0, []], 16)
		if case[1] != null:
			_building(village, case[1], false)
		else:
			for x: int in range(4, 14):
				for z: int in range(-3, 4):
					world.remove(Vector3i(x, 0, z))
		_let_pass(pits, 10.0)
		assert_array(village.pits).is_empty()
		assert_bool(world.is_solid(Vector3i(9, 0, 0))).override_failure_message(case[0]).is_false()
		assert_bool(world.is_solid(Vector3i(7, 0, 0))).override_failure_message(case[0]).is_equal(case[1] != null)
		assert_bool(world.is_solid(Vector3i(9, -1, 0))).override_failure_message(case[0]).is_equal(case[1] == null)


## Löcher nebeneinander fallen alle zu, auch das mittlere, das zuerst dran ist: Es wartet, bis neben ihm wieder Boden steht. Ist ringsum eingeebnet,
## wartet keins ewig auf das andere.
func test_holes_side_by_side_all_close() -> void:
	var world := HillWorld.new(auto_free(VoxelTerrain.new()), BLOCKS, func(_x: int, _z: int) -> int: return 0)
	var village: Village = _village()
	var pits := Pits.new(world, [village] as Array[Village], auto_free(Node3D.new()))
	add_child(pits._player)
	pits._player.global_position = Vector3(-60.0, 1.0, 0.0)
	pits._next = 1.0  # bei 0 hieße USED noch „nie“, und das mittlere käme zuletzt dran
	var dig := func(cells: Array) -> void:
		for cell: Vector3i in cells:
			world.remove(cell)
			Pits.remember(village, world, cell)
	var holes: Array = [Vector3i(20, 0, 0), Vector3i(20, -1, 0), Vector3i(21, 0, 0), Vector3i(21, -1, 0), Vector3i(19, 0, 0), Vector3i(19, -1, 0),
		Vector3i(20, 0, 1), Vector3i(20, -1, 1), Vector3i(20, 0, -1), Vector3i(20, -1, -1)]
	dig.call(holes)
	_let_pass(pits, Pits.KEEP_SECONDS + 10.0)
	assert_array(holes.filter(world.is_solid)).is_equal(holes)
	assert_array(village.pits).is_empty()
	for x: int in range(17, 25):
		for z: int in range(-3, 4):
			world.remove(Vector3i(x, 0, z))
	dig.call([Vector3i(20, 0, 0), Vector3i(21, 0, 0)])
	_let_pass(pits, Pits.FORGET_SECONDS + 10.0)
	assert_array(village.pits).is_empty()
	assert_bool(world.is_solid(Vector3i(20, 0, 0))).is_false()


## Auf der zugefallenen Treppe steht inzwischen ein Haus. Kommt ihr Sammler zurück, gräbt er ihm nicht den Boden weg, sondern fängt woanders an.
func test_nobody_digs_under_a_house() -> void:
	var world := HillWorld.new(auto_free(VoxelTerrain.new()), BLOCKS, func(_x: int, _z: int) -> int: return 0)
	var village: Village = _village()
	_building(village, Vector3i(-1, 1, -1), false)
	var parts: Array = _pit(village, world)
	var unit: Villager = parts[0]
	unit.global_position = Vector3(1, 1, 0)
	unit.set_job("wood")
	_let_pass(parts[2], Pits.KEEP_SECONDS + 10.0)
	assert_int(unit._quarry_step).is_equal(1)
	var start: Vector3i = unit._quarry_origin
	var house: Building = _building(village, start + Vector3i(1, 0, -1), false)
	unit.set_job("stone")
	var next: Vector3i = unit._next_quarry_block()
	assert_that(unit._quarry_origin).is_not_equal(start)
	assert_bool(BuildMode.edit_area(house.origin, house.size).has_point(Vector3(next) + Vector3.ONE * 0.5)).is_false()


## Von sich aus beginnt niemand eine Treppe vor einer Haustür. Befiehlt der Spieler genau das, gräbt er dort, und die Grube bleibt.
func test_no_pit_at_the_doorstep() -> void:
	var world := HillWorld.new(auto_free(VoxelTerrain.new()), BLOCKS, func(_x: int, _z: int) -> int: return 0)
	var village: Village = _village(WORK.merged({"yard": 4}))
	for at: Vector3i in [Vector3i(-1, 1, -1), Vector3i(12, 1, 3), Vector3i(-14, 1, -6), Vector3i(2, 1, 16)]:
		_building(village, at, false)
	var unit: Villager = _unit(village, DIGGER, Vector3(3, 1, 0), world)
	for i: int in 60:
		assert_bool(unit._start_quarry()).is_true()
		for step: int in 4:
			var column: Vector3i = unit._quarry_origin + unit._quarry_direction * step
			for house: Building in village.buildings:
				var away := Vector2i(maxi(maxi(house.origin.x - column.x, column.x - house.origin.x - house.size.x + 1), 0),
					maxi(maxi(house.origin.z - column.z, column.z - house.origin.z - house.size.z + 1), 0))
				assert_int(maxi(away.x, away.y)).override_failure_message("Grube %s vor dem Haus %s" % [column, house.origin]).is_greater(4)
	assert_int(village.pits.size()).is_equal(60)
	unit.global_position = Vector3(12.5, 1, 0.5)
	assert_bool(unit.order_work("stone", Vector3i(12, 0, 1))).is_true()
	assert_int(village.pits.size()).is_equal(60)
	assert_bool(village.pits.any(unit.has_pit)).is_false()


## Rund um ein Lager ist viel Platz, aber keine Treppe darf einer anderen den Boden wegnehmen, auch keiner in eine andere Richtung.
func test_no_two_stairs_cross() -> void:
	var owner: Dictionary[Vector3i, int] = {}
	for spot: Array in WorkPlanner.stair_spots():
		if spot[0] < 40.0:
			for step: int in range(1, 17):
				for cell: Vector3i in Villager.quarry_step_blocks(spot[2], spot[3], step):
					assert_bool(owner.has(cell)).override_failure_message("%s und Platz %d" % [spot, owner.get(cell, -1)]).is_false()
					owner[cell] = spot[1]
	assert_int(owner.size()).is_greater(200 * 16 * 3)


## Jeder gräbt für sich, sonst stehen sie vorn nur an. Was einer angefangen oder ausgegraben hat, weiß das ganze Dorf.
func test_everyone_digs_stairs_of_his_own() -> void:
	var world := BlockWorld.new(auto_free(VoxelTerrain.new()), BLOCKS)
	world.rock = 0
	var village: Village = _village()
	_building(village, Vector3i(-1, 0, -1), false)
	var starts: Array = []
	for i: int in 6:
		var unit: Villager = _unit(village, DIGGER, Vector3(1, 0, 0), world)
		assert_bool(unit._start_quarry()).is_true()
		assert_array(starts).not_contains([[unit._quarry_origin, unit._quarry_direction]])
		starts.append([unit._quarry_origin, unit._quarry_direction])
	assert_that(starts[0]).is_equal([Vector3i(6, 0, 0), Vector3i.RIGHT])
	var first := village.units[0] as Villager
	first._quarry_step = 11  # fertig: Die nächste ist wieder eine neue
	first._next_quarry_block()
	assert_array(starts).not_contains([[first._quarry_origin, first._quarry_direction]])


## Neben einer alten Treppe hat schon jemand das Erz aus den Wänden geholt, auch vor dem Laden: Der Spielstand merkt sich die Plätze nicht, das
## Dorf sieht es dem Boden an. Eine kaum angefangene lohnt noch.
func test_ore_is_searched_in_fresh_ground() -> void:
	var world := BlockWorld.new(auto_free(VoxelTerrain.new()), BLOCKS)
	world.rock = 0
	var village: Village = _village()
	_building(village, Vector3i(-1, 0, -1), false)
	var unit: Villager = _unit(village, DIGGER, Vector3(1, 0, 0), world)
	unit._stair_steps = 14
	for case: Array in [[3, 0, true], [14, 0, false], [14, 1, false], [14, 2, true]]:  # bis zu dieser Stufe gegraben, so weit daneben, taugt noch
		world.cells.clear()
		village.stairs.clear()
		for step: int in range(1, int(case[0]) + 1):
			for cell: Vector3i in Villager.quarry_step_blocks(Vector3i(6, 0, case[1]), Vector3i.RIGHT, step):
				world.remove(cell)
		assert_bool(unit._start_quarry()).is_true()
		assert_bool(unit._quarry_direction == Vector3i.RIGHT).override_failure_message(str(case)).is_equal(case[2])


## Der Stollen ist seine zweite Grabung: Dazwischen holt er anderes und findet danach dorthin zurück. Von oben geht er zuerst zum Eingang, sonst fände er nicht hinein.
func test_everyone_digs_a_tunnel_of_his_own() -> void:
	var world := BlockWorld.new(auto_free(VoxelTerrain.new()), BLOCKS)
	for x: int in range(-50, 51):
		for z: int in range(-50, 51):
			for y: int in range(-6, 0):
				world.cells[Vector3i(x, y, z)] = "stone"
	var village: Village = _village(WORK.merged({"wanted_stock": {"stone": 40}, "dig_stairs_for": ["tin_ore", "stone"], "max_stair_steps": 4,
		"tunnel_steps": {"tin_ore": 5}}, true))
	_building(village, Vector3i(-1, 0, -1), false)
	var miner: Dictionary = DIGGER.merged({"jobs": {"stone": {"method": "quarry", "blocks": ["stone", "tin_ore"]}}}, true)
	var both: Array[Villager] = [_unit(village, miner, Vector3.ZERO, world), _unit(village, miner, Vector3.ZERO, world)]
	var goes_to := func(unit: Villager) -> Vector3i:
		unit._find_work()
		return unit._target
	assert_array(both.map(goes_to)).is_equal([Vector3i(7, -1, 0), Vector3i(0, -1, 7)])
	village.planner.needs = {"tin_ore": 99}
	var own: Array = both.map(goes_to)
	assert_that(own[0]).is_not_equal(own[1])
	var unit: Villager = both[1]
	unit._quarry_step = 8
	var deep: Vector3i = goes_to.call(unit)
	assert_int(deep.y).is_equal(-2)  # oberster von drei Blöcken über dem Boden in Tiefe 4
	assert_that(unit._path_target()[0].position.floor()).is_equal(Vector3(unit._quarry_origin))
	unit.global_position = Vector3(unit._quarry_origin) + Vector3(0.5, 0.0, 0.5)
	assert_that(unit._path_target()[0].position).is_equal(unit._goal)
	village.planner.needs = {}
	assert_int(goes_to.call(unit).y).is_equal(-1)  # die Treppe für Stein, noch auf Stufe 1
	village.planner.needs = {"tin_ore": 99}
	assert_that(goes_to.call(unit)).is_equal(deep)


func test_free_villager_digs_up_a_known_deposit() -> void:
	var world := BlockWorld.new(auto_free(VoxelTerrain.new()), BLOCKS)
	world.cells = {Vector3i(5, -1, 0): "grass", Vector3i(5, -2, 0): "clay", Vector3i(5, -2, 1): "clay", Vector3i(5, 0, 0): "log"}
	var village: Village = _village()
	village.planner.remember(Vector2i(5, 0), [[Vector3i(5, -1, 0), "grass"], [Vector3i(5, -2, 0), "clay"]])
	var unit: Villager = _unit(village, DIGGER, Vector3.ZERO, world)
	unit._choose_item({})
	assert_str(unit.wanted_item()).is_equal("clay")
	assert_that(unit._find_target()).is_equal(Vector3i(5, -1, 0))  # erst das Gras darüber (der Stamm zählt nicht als Deckschicht)
	world.cells.erase(Vector3i(5, -1, 0))
	assert_that(unit._find_target()).is_equal(Vector3i(5, -2, 0))
	world.cells[Vector3i(5, -1, 0)] = "torch"  # sie bliebe ohne Boden zurück: Dieses Vorkommen lässt er liegen
	assert_that(unit._find_target()).is_null()
	world.cells[Vector3i(5, -1, 0)] = "grass"
	world.cells[Vector3i(5, 0, 0)] = "torch"  # ebenso auf der Deckschicht
	assert_that(unit._find_target()).is_null()
	world.cells.erase(Vector3i(5, 0, 0))
	world.cells.erase(Vector3i(5, -1, 0))
	var store: Building = _building(village, Vector3i(4, 0, -1), false)  # jetzt steht ein Gebäude darüber
	assert_that(unit._find_target()).is_null()  # Lehm gibt es nur offen: keine Treppe dafür
	village.buildings.erase(store)
	world.cells.erase(Vector3i(5, -2, 0))  # abgebaut, der Planer weiß es noch nicht
	assert_that(unit._find_target()).is_null()


## Eine Treppe nimmt keiner Fackel den Boden: Dann beginnt er in einer anderen Richtung.
func test_stairs_leave_torches_standing() -> void:
	var world := BlockWorld.new(auto_free(VoxelTerrain.new()), BLOCKS)
	world.rock = 0
	var village: Village = _village()
	_building(village, Vector3i(-1, 0, -1), false)
	var unit: Villager = _unit(village, DIGGER, Vector3.ZERO, world)
	for x: int in [7, 8, 9, 10]:  # über den ersten drei Stufen, erst über der vierten bleibt der Boden stehen
		world.cells[Vector3i(x, 0, 0)] = "torch"
		village.stairs.clear()
		assert_bool(unit._start_quarry()).is_true()
		assert_bool(unit._quarry_direction == Vector3i.RIGHT).override_failure_message("Fackel bei %d" % x).is_equal(x == 10)
		world.cells.erase(Vector3i(x, 0, 0))
	assert_that(unit._next_quarry_block()).is_equal(Vector3i(7, -1, 0))
	world.cells[Vector3i(9, 0, 0)] = "torch"  # erst aufgestellt, als er schon gräbt
	unit._quarry_step = 3
	assert_that(unit._next_quarry_block()).is_equal(Vector3i(0, -1, 7))


## Selbst gebaute Häuser lässt er stehen: Er gräbt weder durch eine Wand noch vom Dach aus hinunter. Ein Baum im Weg stört ihn nicht.
func test_stairs_leave_houses_standing() -> void:
	var world := BlockWorld.new(auto_free(VoxelTerrain.new()), BLOCKS.merged({"cobbles": {"made": true}}))
	for x: int in range(-20, 21):
		for z: int in range(-20, 21):
			for y: int in range(-12, 1):
				world.cells[Vector3i(x, y, z)] = "grass" if y == 0 else "stone"
	var village: Village = _village()
	_building(village, Vector3i(-1, 1, -1), false)
	var unit: Villager = _unit(village, DIGGER, Vector3.ZERO, world)
	var trunk: Array = [Vector3i(8, 1, 0), "log"]
	for case: Array in [[[Vector3i(8, 1, 0), "dirt"], false], [trunk, false], [[Vector3i(8, 0, 0), "cobbles"], false], [[Vector3i(6, 4, 0), "stone"], false],
			[[Vector3i(8, 1, 0), "leaves"], true], [[Vector3i(8, 3, 0), "dirt"], true]]:  # Wand, Blockhütte, Pflaster, Dach, Laub, hoch darüber
		var before: String = world.block_at(case[0][0])
		world.cells[case[0][0]] = case[0][1]
		village.stairs.clear()
		assert_bool(unit._start_quarry()).is_true()
		assert_bool(unit._quarry_direction == Vector3i.RIGHT).override_failure_message(str(case)).is_equal(case[1])
		world.cells.erase(case[0][0])
		if not before.is_empty():
			world.cells[case[0][0]] = before
	(world.generator as FlatLand).tree = Vector3i(8, 1, 0)  # derselbe Stamm, aber gewachsen
	world.cells[trunk[0]] = trunk[1]
	village.stairs.clear()
	assert_bool(unit._start_quarry()).is_true()
	assert_that(unit._next_quarry_block()).is_equal(Vector3i(7, 0, 0))
	world.cells[Vector3i(9, 0, 0)] = "cobbles"  # erst gebaut, als er schon gräbt
	unit._quarry_step = 3
	assert_that(unit._next_quarry_block()).is_equal(Vector3i(0, 0, 7))  # neue Treppe in einer anderen Richtung
	assert_bool(unit._deposit_blocked(Vector3i(9, -1, 0))).is_true()
	assert_bool(unit._deposit_blocked(Vector3i(12, -1, 0))).is_false()


## Er war schon unterwegs, da hat jemand anderes an seinem Ziel gegraben und eine Fackel aufgestellt.
func test_a_torch_at_the_target_stays() -> void:
	var world := BlockWorld.new(auto_free(VoxelTerrain.new()), BLOCKS)
	var unit: Villager = _unit(_village(), DIGGER, Vector3.ZERO, world)
	world.cells = {Vector3i(3, 0, 0): "torch"}
	unit._target = Vector3i(3, 0, 0)
	unit._begin_mining(unit._target, Villager.State.WALK)
	unit._mine(10.0)
	assert_dict(world.cells).is_equal({Vector3i(3, 0, 0): "torch"})
	assert_int(unit._state).is_not_equal(Villager.State.MINE)


func test_free_villager_skips_a_deposit_he_cannot_get() -> void:
	var world := BlockWorld.new(auto_free(VoxelTerrain.new()), BLOCKS)
	world.cells = {Vector3i(5, -1, 0): "tin_ore", Vector3i(5, -2, 0): "clay", Vector3i(-5, -1, 0): "grass", Vector3i(-5, -2, 0): "clay"}
	var village: Village = _village()
	village.research = Research.new(GameData.load_json(GameData.TECHS_PATH), GameData.load_json(GameData.AGES_PATH), {})
	village.planner.remember(Vector2i(5, 0), [[Vector3i(5, -1, 0), "tin_ore"], [Vector3i(5, -2, 0), "clay"]])
	village.planner.remember(Vector2i(-5, 0), [[Vector3i(-5, -1, 0), "grass"], [Vector3i(-5, -2, 0), "clay"]])
	var unit: Villager = _unit(village, DIGGER, Vector3(1, 0, 0), world)
	unit._choose_item({})
	# Über dem nächsten Lehm liegt Zinnerz, das in der Steinzeit gesperrt ist: einmal versuchen, dann nie wieder
	unit._target = unit._find_target()
	assert_that(unit._target).is_equal(Vector3i(5, -1, 0))
	unit._begin_mining(unit._target, Villager.State.WALK)
	unit._mine(0.1)
	assert_str(world.block_at(Vector3i(5, -1, 0))).is_equal("tin_ore")  # das Erz bleibt liegen
	unit._target = unit._find_target()
	assert_that(unit._target).is_equal(Vector3i(-5, -1, 0))  # der andere Lehm, zuerst das Gras darüber
	# Kommt er an den nicht heran, merkt er sich den Lehm (nicht das Gras) und sucht ihn nicht wieder
	unit._state = Villager.State.WALK
	unit._give_up()
	assert_that(unit._find_target()).is_null()


func test_orders_and_release_decide_what_happens_after_fleeing() -> void:
	var world := BlockWorld.new(auto_free(VoxelTerrain.new()), BLOCKS)
	var village: Village = _village()
	_building(village, Vector3i(-2, 0, -1), false)
	var unit: Villager = _unit(village, DIGGER, Vector3.ZERO, world)
	assert_bool(unit.order_work("stone", Vector3i(8, -1, 0))).is_true()
	unit.order_move(Vector3(1, 0, 0))  # zurückgeholt: der Befehl "dort warten" gilt, die alte Arbeitsstelle nicht mehr
	unit.take_damage(1.0)
	assert_int(unit._state).is_equal(Villager.State.FLEE)
	assert_int(unit._after_flee).is_equal(Villager.State.IDLE)
	unit.release()  # mitten in der Flucht freigegeben: danach arbeitet er wieder
	assert_int(unit._state).is_equal(Villager.State.FLEE)
	assert_int(unit._after_flee).is_equal(Villager.State.FIND)


func test_full_villagers_still_build_when_there_is_no_storehouse() -> void:
	var world := BlockWorld.new(auto_free(VoxelTerrain.new()), BLOCKS)
	var village: Village = _village()
	var unit: Villager = _unit(village, DIGGER, Vector3.ZERO, world)
	unit.carried = {"clay": 10}
	unit._find_work()
	assert_int(unit._state).is_equal(Villager.State.WAIT)  # voll und kein Lager: warten
	var site: Building = _building(village, Vector3i(4, 0, 0), true)
	unit._find_work()
	assert_object(unit.building_site()).is_same(site)  # das neue Lager baut er trotzdem
	assert_int(unit.carried_total()).is_equal(10)


func test_gatherers_flee_to_the_storehouse_until_it_is_calm() -> void:
	var world := BlockWorld.new(auto_free(VoxelTerrain.new()), BLOCKS)
	var village: Village = _village()
	var foes: Village = _village()
	village.enemies = [foes]
	foes.enemies = [village]
	var unit: Villager = _unit(village, DIGGER, Vector3.ZERO, world)
	var soldier: Villager = _unit(foes, SOLDIER, Vector3(50, 0, 0), world)
	_unit(foes, DIGGER, Vector3(3, 0, 0), world)  # ein fremder Sammler ist keine Gefahr
	assert_bool(Combat.soldier_near([foes], unit.global_position, 10.0)).is_false()
	unit.take_damage(1.0)
	assert_int(unit._state).is_not_equal(Villager.State.FLEE)  # ohne Lager weiß er nicht wohin
	_building(village, Vector3i(-2, 0, -1), false)
	soldier.global_position = Vector3(8, 0, 0)
	assert_bool(Combat.soldier_near([foes], unit.global_position, 10.0)).is_true()
	unit._physics_process(0.6)
	assert_int(unit._state).is_equal(Villager.State.FLEE)
	for i: int in 10:
		unit._physics_process(0.6)
	assert_int(unit._state).is_equal(Villager.State.FLEE)  # der Feind ist noch da
	soldier.global_position = Vector3(50, 0, 0)
	for i: int in 3:
		unit._physics_process(0.6)
	assert_int(unit._state).is_equal(Villager.State.FLEE)  # erst nach 2 ruhigen Sekunden
	for i: int in 3:
		unit._physics_process(0.6)
	assert_int(unit._state).is_not_equal(Villager.State.FLEE)
	var leader: Node3D = auto_free(Node3D.new())
	add_child(leader)
	unit.order_follow(leader)
	unit.take_damage(1.0)
	assert_bool(unit.is_following()).is_true()  # wer der Figur folgt, bleibt bei ihr
	unit.order_stop()
	unit.take_damage(1.0)
	assert_int(unit._state).is_equal(Villager.State.FLEE)  # ein Treffer reicht, auch ohne Soldat in der Nähe
	soldier.take_damage(1.0)
	assert_int(soldier._state).is_equal(Villager.State.IDLE)  # Soldaten fliehen nicht


func test_free_villagers_leave_unwanted_blocks_behind() -> void:
	var world := BlockWorld.new(auto_free(VoxelTerrain.new()), BLOCKS)
	var village: Village = _village()
	var unit: Villager = _unit(village, DIGGER, Vector3.ZERO, world)
	for cell: Vector3i in [Vector3i(1, 0, 0), Vector3i(2, 0, 0), Vector3i(3, 0, 0), Vector3i(4, 0, 0)]:
		world.cells[cell] = "clay" if cell.x == 2 else "dirt"
	var mine := func(cell: Vector3i) -> void:
		unit._begin_mining(cell, Villager.State.RETURN)
		unit._mine(100.0)
	mine.call(Vector3i(1, 0, 0))
	assert_dict(unit.carried).is_empty()  # Erde will das Dorf nicht (kein Wunsch-Vorrat)
	assert_bool(world.cells.has(Vector3i(1, 0, 0))).is_false()  # abgebaut ist sie trotzdem
	mine.call(Vector3i(2, 0, 0))
	assert_dict(unit.carried).is_equal({"clay": 1})
	village.planner.needs = {"dirt": 5}
	mine.call(Vector3i(3, 0, 0))
	assert_dict(unit.carried).is_equal({"clay": 1, "dirt": 1})  # fehlt dem Dorf gerade: mitnehmen
	village.planner.needs = {}
	village.planner.config = WORK.merged({"also_pick_up": ["stone"]})  # z. B. Kristall: nie gezielt geholt, aber mitgenommen
	world.cells[Vector3i(5, 0, 0)] = "stone"
	mine.call(Vector3i(5, 0, 0))
	assert_int(int(unit.carried.get("stone", 0))).is_equal(1)
	unit.carried.erase("stone")
	unit.order_stop()
	mine.call(Vector3i(4, 0, 0))
	assert_dict(unit.carried).is_equal({"clay": 1, "dirt": 2})  # mit Befehl sammelt er wie bisher alles
