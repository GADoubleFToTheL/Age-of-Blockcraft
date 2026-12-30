extends GdUnitTestSuite
## Nachwachsende Bäume: Stamm erkennen, Reihenfolge des Wachsens, Abstand zum Dorf, Pause und Hindernisse.

const CONFIG: Dictionary = {"regrow_seconds": 100.0, "grow_seconds": 10.0, "village_clearance": 6.0}


## Blockwelt aus einem Wörterbuch; abgebaut und gesetzt wird wie im Spiel (mit Meldung an den Wald).
class TreeWorld extends WorldAccess:
	var cells: Dictionary = {}

	func _init(terrain: VoxelTerrain) -> void:
		super(terrain, null, {}, WorldGenerator.new())

	func block_at(pos: Vector3i) -> String:
		return cells.get(pos, "")

	func remove(pos: Vector3i) -> void:
		var block_name: String = block_at(pos)
		cells.erase(pos)
		removed.emit(pos, block_name)

	func set_block(pos: Vector3i, block_name: String) -> void:
		cells[pos] = block_name

	func is_area_loaded(_area: AABB) -> bool:
		return true

	func has_collision(_pos: Vector3i) -> bool:
		return true


func _first_tree(g: WorldGenerator) -> Dictionary:
	for cell: int in 100:
		var tree: Dictionary = g.tree_in_cell(cell, 0)
		if not tree.is_empty():
			return tree
	return {}


## Wald mit einem gewachsenen Baum (Boden, Stamm, Krone) in einer Test-Welt.
func _forest(village: Village) -> Array:
	var world := TreeWorld.new(auto_free(VoxelTerrain.new()))
	var tree: Dictionary = _first_tree(world.generator)
	var base: Vector3i = tree["base"]
	world.cells[base + Vector3i.DOWN] = "grass"
	for y: int in int(tree["height"]):
		world.cells[base + Vector3i(0, y, 0)] = "log"
	var forest: Forest = auto_free(Forest.new())
	forest.setup(world, village, CONFIG)
	return [forest, world, tree]


func _logs(world: TreeWorld, tree: Dictionary) -> int:
	var count: int = 0
	for y: int in int(tree["height"]):
		count += int(world.block_at(tree["base"] + Vector3i(0, y, 0)) == "log")
	return count


func test_trunk_base_knows_the_trees_of_the_world() -> void:
	var g := WorldGenerator.new()
	var tree: Dictionary = _first_tree(g)
	var base: Vector3i = tree["base"]
	var height: int = tree["height"]
	assert_that(Forest.trunk_base(g, base)).is_equal(base)
	assert_that(Forest.trunk_base(g, base + Vector3i(0, height - 1, 0))).is_equal(base)
	assert_that(Forest.trunk_base(g, base + Vector3i(0, height, 0))).is_null()  # über dem Stamm
	assert_that(Forest.trunk_base(g, base + Vector3i.DOWN)).is_null()
	assert_that(Forest.trunk_base(g, base + Vector3i(1, 0, 0))).is_null()  # daneben: ein selbst gesetzter Stamm zählt nicht


func test_next_step_grows_from_the_bottom_then_the_crown() -> void:
	var tree: Dictionary = {"base": Vector3i(4, 1, 4), "height": 3, "leaves": "leaves"}
	var blocks: Dictionary = {Vector3i(4, 0, 4): "grass"}
	var block_at: Callable = func(pos: Vector3i) -> String: return blocks.get(pos, "")
	assert_dict(Forest.next_step(tree, block_at)).is_equal({"log": Vector3i(4, 1, 4)})
	blocks[Vector3i(4, 1, 4)] = "log"
	blocks[Vector3i(4, 3, 4)] = "log"  # oben steht noch ein Rest: die Lücke darunter kommt zuerst
	blocks[Vector3i(4, 2, 4)] = "leaves"  # altes Laub im Weg wird Stamm
	assert_dict(Forest.next_step(tree, block_at)).is_equal({"log": Vector3i(4, 2, 4)})
	blocks[Vector3i(4, 2, 4)] = "log"
	assert_dict(Forest.next_step(tree, block_at)).is_equal({"crown": true})
	blocks[Vector3i(4, 2, 4)] = "stone"
	assert_dict(Forest.next_step(tree, block_at)).is_empty()  # dort wurde gebaut: aufgeben
	blocks[Vector3i(4, 2, 4)] = "log"
	blocks.erase(Vector3i(4, 0, 4))
	assert_dict(Forest.next_step(tree, block_at)).is_empty()  # kein Boden mehr darunter


func test_too_close_keeps_the_village_free() -> void:
	var house: Array[AABB] = [AABB(Vector3(10, 0, 10), Vector3(3, 2, 3))]
	assert_bool(Forest.too_close(Vector3i(5, 0, 11), house, 6.0)).is_true()  # 4,5 Blöcke vor der Wand
	assert_bool(Forest.too_close(Vector3i(2, 0, 11), house, 6.0)).is_false()  # 7,5 Blöcke
	assert_bool(Forest.too_close(Vector3i(5, 0, 5), house, 6.0)).is_false()  # schräg: 4,5 und 4,5 = 6,4
	assert_bool(Forest.too_close(Vector3i(11, 9, 11), house, 6.0)).is_true()  # die Höhe zählt nicht
	assert_bool(Forest.too_close(Vector3i(5, 0, 11), [], 6.0)).is_false()


func test_felled_tree_grows_back_block_by_block() -> void:
	var parts: Array = _forest(Village.new(5))
	var forest: Forest = parts[0]
	var world: TreeWorld = parts[1]
	var tree: Dictionary = parts[2]
	var base: Vector3i = tree["base"]
	var height: int = tree["height"]
	world.cells[base + Vector3i(1, 0, 0)] = "log"
	world.remove(base + Vector3i(1, 0, 0))  # selbst gesetztes Holz neben dem Stamm: nichts vorgemerkt
	assert_dict(forest._left).is_empty()
	for y: int in height:
		world.remove(base + Vector3i(0, y, 0))
		forest._process(60.0)  # jeder gefällte Block startet die Pause (100 s) neu
	assert_int(_logs(world, tree)).is_equal(0)
	assert_bool(world.growing_trees.has(base)).is_false()  # in der Pause dürften Sammler einen Rest noch holen
	forest._process(41.0)
	assert_int(_logs(world, tree)).is_equal(1)  # Pause um: der erste Block steht
	assert_str(world.block_at(base)).is_equal("log")
	assert_bool(world.growing_trees.has(base)).is_true()  # ab jetzt lassen ihn die Sammler stehen
	forest._process(9.0)
	assert_int(_logs(world, tree)).is_equal(1)
	forest._process(1.0)
	assert_int(_logs(world, tree)).is_equal(2)  # alle 10 s ein Block
	for i: int in height - 2:
		forest._process(10.0)
	assert_int(_logs(world, tree)).is_equal(height)
	assert_str(world.block_at(base + Vector3i(0, height, 0))).is_empty()  # die Krone kommt erst im nächsten Schritt
	forest._process(10.0)
	for offset: Vector3i in WorldGenerator.crown_offsets(height):
		if offset.x != 0 or offset.z != 0 or offset.y >= height:
			assert_str(world.block_at(base + offset)).is_equal("leaves")
	assert_dict(forest._left).is_empty()  # fertig: wieder ein ganz normaler Baum
	assert_bool(world.growing_trees.has(base)).is_false()


func test_cutting_a_growing_tree_starts_the_pause_again() -> void:
	var parts: Array = _forest(Village.new(5))
	var forest: Forest = parts[0]
	var world: TreeWorld = parts[1]
	var base: Vector3i = parts[2]["base"]
	for y: int in int(parts[2]["height"]):
		world.remove(base + Vector3i(0, y, 0))
	forest._process(100.0)
	assert_str(world.block_at(base)).is_equal("log")
	world.remove(base)  # die Figur fällt den Schössling
	assert_bool(world.growing_trees.has(base)).is_false()
	forest._process(99.0)
	assert_str(world.block_at(base)).is_empty()
	forest._process(1.0)
	assert_str(world.block_at(base)).is_equal("log")


func test_nothing_grows_near_buildings_or_into_someone() -> void:
	var village := Village.new(5)
	var parts: Array = _forest(village)
	var forest: Forest = parts[0]
	var world: TreeWorld = parts[1]
	var base: Vector3i = parts[2]["base"]
	world.remove(base)
	var house := Building.new()
	house.origin = base + Vector3i(4, 0, 0)
	house.size = Vector3i(3, 2, 3)
	village.buildings.append(house)
	forest._process(100.0)
	assert_str(world.block_at(base)).is_empty()  # 3,5 Blöcke neben einem Gebäude: das Dorf bleibt frei
	village.buildings.clear()
	forest._process(Forest.RETRY_SECONDS)
	assert_str(world.block_at(base)).is_equal("log")  # Gebäude weg: er wächst
	assert_bool(world.growing_trees.has(base)).is_true()
	village.buildings.append(house)  # während er wächst, wird daneben gebaut
	forest._process(CONFIG["grow_seconds"])
	assert_str(world.block_at(base + Vector3i(0, int(parts[2]["height"]), 0))).is_empty()  # er wächst nicht weiter (keine Krone)
	assert_bool(world.growing_trees.has(base)).is_false()  # und die Sammler dürfen den Stumpf wegräumen
	village.buildings.clear()
	house.free()
	world.remove(base)
	forest._process(CONFIG["regrow_seconds"] - Forest.RETRY_SECONDS)
	var unit: Villager = auto_free(load("res://scenes/units/villager.tscn").instantiate())
	add_child(unit)
	unit.global_position = Vector3(base) + Vector3(0.5, 0.0, 0.5)
	village.units.append(unit)
	forest._process(Forest.RETRY_SECONDS)
	assert_str(world.block_at(base)).is_empty()  # jemand steht auf dem Stumpf: warten
	unit.global_position += Vector3(3.0, 0.0, 0.0)
	forest._process(Forest.RETRY_SECONDS)
	assert_str(world.block_at(base)).is_equal("log")  # Platz frei: jetzt wächst er
	village.units.clear()


func test_nothing_grows_where_the_player_builds() -> void:
	var parts: Array = _forest(Village.new(5))
	var forest: Forest = parts[0]
	var world: TreeWorld = parts[1]
	var base: Vector3i = parts[2]["base"]
	world.remove(base)
	world.place(base + Vector3i(0, int(parts[2]["height"]) + 1, 0), "stone")  # über der Krone: ohne Folgen
	assert_dict(forest._left).has_size(1)
	world.place(base + Vector3i(2, 1, -1), "log")  # eine Wand im Platz der Krone
	assert_dict(forest._left).is_empty()
	forest._process(100.0)
	assert_str(world.block_at(base)).is_empty()  # dieser Baum kommt nicht wieder


func test_gatherers_leave_growing_trees_alone() -> void:
	var parts: Array = _forest(Village.new(5))
	var world: TreeWorld = parts[1]
	var base: Vector3i = parts[2]["base"]
	var gatherer: Villager = auto_free(load("res://scenes/units/villager.tscn").instantiate())
	add_child(gatherer)
	gatherer.global_position = Vector3(base) + Vector3(1.5, 0.0, 0.5)
	gatherer.setup(GameData.load_json(GameData.UNITS_PATH)["gatherer"], "wood", world, Village.new(5))
	assert_that(gatherer._find_target()).is_equal(base)
	world.growing_trees[base] = true
	assert_that(gatherer._find_target()).is_null()  # der einzige Baum weit und breit wächst gerade


func test_gatherers_share_out_the_trees() -> void:
	var village := Village.new(5)
	var parts: Array = _forest(village)
	var world: TreeWorld = parts[1]
	var base: Vector3i = parts[2]["base"]
	var gatherers: Array[Villager] = []
	for i: int in 2:
		var gatherer: Villager = auto_free(load("res://scenes/units/villager.tscn").instantiate())
		add_child(gatherer)
		gatherer.global_position = Vector3(base) + Vector3(1.5, 0.0, 0.5 + i)
		gatherer.setup(GameData.load_json(GameData.UNITS_PATH)["gatherer"], "wood", world, village)
		village.units.append(gatherer)
		gatherers.append(gatherer)
	gatherers[0]._find_work()
	assert_that(gatherers[0]._target).is_equal(base)
	assert_that(gatherers[1]._find_target()).is_null()  # der einzige Baum ist vergeben
	gatherers[0]._begin_mining(base, Villager.State.WALK)
	assert_that(gatherers[1]._find_target()).is_null()  # auch solange der Erste noch fällt
	gatherers[0]._state = Villager.State.RETURN  # trägt das Holz heim: der Rest des Baums ist wieder frei
	assert_that(gatherers[1]._find_target()).is_equal(base)


## Lebt beim Gegner kein Sammler mehr, muss sein Anführer das Dorf allein wieder auf die Beine bringen: Er holt Holz, auch wenn dem
## Dorf etwas anderes fehlt, liefert es ab, und steht eine Baustelle da, baut er zuerst.
func test_leader_fetches_wood_and_builds() -> void:
	var village := Village.new(5)
	village.planner = WorkPlanner.new(GameData.load_json(GameData.WORK_PATH))
	village.planner.needs = {"stone": 40}
	var parts: Array = _forest(village)
	(parts[1] as TreeWorld).blocks = GameData.load_json(GameData.BLOCKS_PATH)
	var base: Vector3i = parts[2]["base"]
	var leader: Villager = auto_free(load("res://scenes/units/villager.tscn").instantiate())
	add_child(leader)
	leader.global_position = Vector3(base) + Vector3(1.5, 0.0, 0.5)
	leader.setup(GameData.load_json(GameData.UNITS_PATH)["leader"], "", parts[1], village)
	village.leader = leader
	leader.order_stop()
	leader.release()
	leader._find_work()
	assert_that(leader._target).is_equal(base)
	var storehouse: Dictionary = {"size": [3, 2, 3], "build_time": 20.0, "dropoff": true}
	var buildings: Array[Building] = []
	for x: int in [2, 6]:
		var building: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
		add_child(building)
		building.setup("storehouse", storehouse, base + Vector3i(x, 0, 0), x == 6, village)
		buildings.append(building)
	village.buildings.append(buildings[0])
	leader.carried = {"wood": 10}
	leader._find_work()
	assert_int(leader._state).is_equal(Villager.State.RETURN)  # volle Ladung: ab zum Lager
	leader._walk(0.1)
	assert_int(village.get_stock("wood")).is_equal(10)
	village.buildings.append(buildings[1])
	leader._find_work()
	assert_object(leader.building_site()).is_same(buildings[1])


## Wer eine Fackel neben einen gefällten Baum stellt, baut dort noch nichts: Er wächst nach, die Fackel bleibt.
func test_a_torch_does_not_stop_a_tree() -> void:
	var village := Village.new(5)
	var parts: Array = _forest(village)
	var forest: Forest = parts[0]
	var world: TreeWorld = parts[1]
	world.blocks = GameData.load_json(GameData.BLOCKS_PATH)
	var base: Vector3i = parts[2]["base"]
	world.remove(base)
	world.place(base + Vector3i.RIGHT, "torch")
	forest._process(101.0)
	assert_str(world.block_at(base)).is_equal("log")
	assert_str(world.block_at(base + Vector3i.RIGHT)).is_equal("torch")


## Gras auf seinem Platz hält ihn nicht auf, er wächst hindurch.
func test_grass_does_not_stop_a_tree() -> void:
	var parts: Array = _forest(Village.new(5))
	var world: TreeWorld = parts[1]
	world.blocks = GameData.load_json(GameData.BLOCKS_PATH)
	var base: Vector3i = parts[2]["base"]
	world.remove(base)
	world.set_block(base, "tall_grass")
	(parts[0] as Forest)._process(101.0)
	assert_str(world.block_at(base)).is_equal("log")


## Auf dem Platz des Stamms oder auf dem Stumpf hält sie ihn nur auf. In dem Loch, in dem sie steht, wächst nichts über ihr.
func test_a_tree_waits_for_a_torch_on_its_place() -> void:
	var parts: Array = _forest(Village.new(5))
	var forest: Forest = parts[0]
	var world: TreeWorld = parts[1]
	world.blocks = GameData.load_json(GameData.BLOCKS_PATH)
	var base: Vector3i = parts[2]["base"]
	for y: int in int(parts[2]["height"]):
		world.remove(base + Vector3i(0, y, 0))
	world.place(base, "torch")
	forest._process(101.0)
	assert_str(world.block_at(base)).is_equal("torch")
	world.remove(base)
	forest._process(Forest.RETRY_SECONDS)
	assert_str(world.block_at(base)).is_equal("log")
	world.place(base + Vector3i.UP, "torch")
	forest._process(CONFIG["grow_seconds"])
	assert_int(_logs(world, parts[2])).is_equal(1)
	world.remove(base + Vector3i.UP)
	forest._process(Forest.RETRY_SECONDS)
	assert_int(_logs(world, parts[2])).is_equal(2)
	for y: int in 2:
		world.remove(base + Vector3i(0, y, 0))
	world.cells[base + Vector3i.DOWN] = "torch"
	forest._process(101.0)
	assert_int(_logs(world, parts[2])).is_equal(0)
	assert_dict(forest._left).is_empty()
