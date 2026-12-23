extends GdUnitTestSuite
## Speichern und Laden: die Datei selbst und der Stand jedes Teils (Inventar, Forschung, Gebäude, Einheit, Gegner, Wald, Gelände).

const ITEMS: Dictionary = {"wood": {"stack_size": 64}, "axe": {"stack_size": 1, "equipment": {"slot": "tool"}},
	"coat": {"stack_size": 1, "equipment": {"slot": "armor"}}}
const BARRACKS: Dictionary = {"size": [4, 2, 3], "build_time": 20.0, "health": 400.0, "opens": "training"}
const UNITS: Dictionary = {"clubman": {"trained_in": "barracks", "train_time": 10.0, "health": 40.0, "damage": 4.0}}
const BLOCKS: Array = ["stone", "dirt", "grass"]
const MODES: Dictionary = {"normal": {"name": "Normal"}}


func before() -> void:
	SaveGame.dir = "user://test_saves"


func after() -> void:
	for slot: int in range(1, SaveGame.SLOTS + 1):
		DirAccess.remove_absolute(SaveGame.path(slot))
	DirAccess.remove_absolute(SaveGame.dir)
	SaveGame.dir = "user://saves"


func test_file_keeps_whole_numbers_and_block_positions() -> void:
	var state: Dictionary = {"stock": {"wood": 12}, "terrain": {Vector3i(-1, 0, 2): PackedByteArray([1, 2, 3])}, "at": Vector3(1.5, 2, 3)}
	assert_bool(SaveGame.write(1, {"mode": "normal", "play_time": 90.0}, state)).is_true()
	var header: Dictionary = SaveGame.read_header(1)
	assert_str(header["mode"]).is_equal("normal")
	assert_int(header["version"]).is_equal(SaveGame.VERSION)
	var loaded: Dictionary = SaveGame.read(1)
	assert_dict(loaded).is_equal(state)
	assert_int(typeof(loaded["stock"]["wood"])).is_equal(TYPE_INT)  # JSON würde 12.0 daraus machen
	assert_bool(loaded["terrain"].has(Vector3i(-1, 0, 2))).is_true()
	assert_bool(FileAccess.file_exists(SaveGame.path(1) + ".tmp")).is_false()
	# Ein zweites Speichern ersetzt den Stand.
	assert_bool(SaveGame.write(1, {"mode": "normal"}, {"stock": {"wood": 13}})).is_true()
	assert_int(SaveGame.read(1)["stock"]["wood"]).is_equal(13)


func test_empty_or_broken_slot_reads_as_nothing() -> void:
	assert_dict(SaveGame.read_header(2)).is_empty()
	assert_dict(SaveGame.read(2)).is_empty()
	SaveGame.write(3, {"mode": "normal"}, {"a": 1})
	var file := FileAccess.open(SaveGame.path(3), FileAccess.WRITE)
	file.store_var({"mode": "normal"})  # nur Kopfdaten, der Stand fehlt (abgeschnittene Datei)
	file.close()
	assert_dict(SaveGame.read_header(3)).is_not_empty()
	assert_dict(SaveGame.read(3)).is_empty()


func test_broken_file_is_not_offered_but_still_counts_as_occupied() -> void:
	assert_str(SaveGame.slot_problem(2, BLOCKS, MODES)).is_equal(SaveGame.NO_SAVE)
	assert_bool(SaveGame.exists(2)).is_false()
	var header: Dictionary = {"mode": "normal", "block_names": BLOCKS}
	SaveGame.write(3, header, {"a": 1})
	assert_str(SaveGame.slot_problem(3, BLOCKS, MODES)).is_empty()
	var file := FileAccess.open(SaveGame.path(3), FileAccess.WRITE)
	file.store_var(header)  # Kopfdaten heil, der Stand fehlt
	file.close()
	assert_str(SaveGame.slot_problem(3, BLOCKS, MODES)).is_equal(SaveGame.BROKEN)
	file = FileAccess.open(SaveGame.path(3), FileAccess.WRITE)
	file.store_string("x")  # gar nicht lesbar: trotzdem belegt, damit vor dem Überschreiben gewarnt wird
	file.close()
	assert_str(SaveGame.slot_problem(3, BLOCKS, MODES)).is_equal(SaveGame.BROKEN)
	assert_bool(SaveGame.exists(3)).is_true()
	assert_str(MainMenu.slot_text(3, {}, MODES, SaveGame.BROKEN)).contains("nicht ladbar")


func test_failed_write_keeps_the_old_save() -> void:
	SaveGame.write(1, {"mode": "normal"}, {"wood": 5})
	DirAccess.make_dir_absolute(SaveGame.path(1) + ".tmp")  # so lässt sich die Zwischendatei nicht anlegen
	assert_bool(SaveGame.write(1, {"mode": "normal"}, {"wood": 6})).is_false()
	DirAccess.remove_absolute(SaveGame.path(1) + ".tmp")
	assert_int(SaveGame.read(1)["wood"]).is_equal(5)


func test_finished_temp_file_is_used_when_the_save_is_missing() -> void:
	SaveGame.write(1, {"mode": "normal"}, {"wood": 5})
	DirAccess.rename_absolute(SaveGame.path(1), SaveGame.path(1) + ".tmp")  # Absturz zwischen Löschen und Verschieben
	assert_int(SaveGame.read(1)["wood"]).is_equal(5)
	assert_bool(FileAccess.file_exists(SaveGame.path(1))).is_true()


func test_pause_menu_stops_the_game_while_open() -> void:
	var menu: PauseMenu = auto_free(PauseMenu.new())
	add_child(menu)
	menu.open()
	assert_bool(get_tree().paused).is_true()
	menu.close()
	var still_paused: bool = get_tree().paused
	get_tree().paused = false  # bliebe es angehalten, hinge der ganze Testlauf
	assert_bool(still_paused).is_false()


## Der Knopf im Esc-Menü geht alle Schwierigkeitsgrade durch; ohne Gegner gibt es ihn nicht.
func test_pause_menu_changes_the_difficulty() -> void:
	var menu: PauseMenu = auto_free(PauseMenu.new())
	add_child(menu)
	var actions: Array[String] = []
	menu.chosen.connect(func(action: String) -> void: actions.append(action))
	var names: Array[String] = []
	for i: int in 4:
		names.append(menu._difficulty.text.trim_prefix("Schwierigkeitsgrad: "))
		menu._difficulty.pressed.emit()
	assert_array(names).is_equal(["Mittel", "Schwer", "Leicht", "Mittel"])
	assert_array(actions).is_equal(["difficulty", "difficulty", "difficulty", "difficulty"])
	GameSession.difficulty_id = GameSession.DEFAULT_DIFFICULTY
	GameSession.mode_id = "endless_peaceful"
	menu = auto_free(PauseMenu.new())
	add_child(menu)
	GameSession.mode_id = "normal"
	assert_object(menu._difficulty).is_null()


func test_problem_tells_why_a_save_cannot_be_loaded() -> void:
	var good: Dictionary = {"version": SaveGame.VERSION, "mode": "normal", "block_names": BLOCKS}
	assert_str(SaveGame.problem(good, BLOCKS, MODES)).is_empty()
	assert_str(SaveGame.problem(good, BLOCKS + ["marble"], MODES)).is_empty()  # neuer Block am Ende: Nummern bleiben
	assert_str(SaveGame.problem({}, BLOCKS, MODES)).is_not_empty()
	assert_str(SaveGame.problem(good.merged({"version": SaveGame.VERSION + 1}, true), BLOCKS, MODES)).contains("Spielversion")
	assert_str(SaveGame.problem(good.merged({"mode": "gone"}, true), BLOCKS, MODES)).contains("Spielmodus")
	assert_str(SaveGame.problem(good, ["dirt", "stone", "grass"], MODES)).contains("Blöcken")  # umsortiert: Nummern stimmen nicht mehr
	assert_str(SaveGame.problem(good, ["stone", "dirt"], MODES)).contains("Blöcken")  # einer fehlt


func test_play_time_and_slot_text() -> void:
	assert_str(SaveGame.play_time_text(59.0)).is_equal("0 min")
	assert_str(SaveGame.play_time_text(42 * 60.0 + 5.0)).is_equal("42 min")
	assert_str(SaveGame.play_time_text(3900.0)).is_equal("1:05 h")
	assert_str(MainMenu.slot_text(2, {}, MODES, "Kein Spielstand")).is_equal("Platz 2 – leer")
	var header: Dictionary = {"mode": "normal", "play_time": 2520.0, "saved_at": "17.12.2026 14:03"}
	assert_str(MainMenu.slot_text(1, header, MODES, "")).is_equal("Platz 1 – Normal · 42 min · 17.12.2026 14:03")
	assert_str(MainMenu.slot_text(1, header, MODES, "Zu alt")).is_equal("Platz 1 – nicht ladbar: Zu alt")
	var difficulties: Dictionary = {"medium": {"name": "Mittel"}, "hard": {"name": "Schwer"}}
	assert_str(MainMenu.slot_text(1, header, MODES, "", {}, difficulties)).contains(" · Gegner: Mittel · ")  # Stand von früher
	header["difficulty"] = "hard"
	assert_str(MainMenu.slot_text(1, header, MODES, "", {}, difficulties)).contains(" · Gegner: Schwer · ")
	assert_str(MainMenu.slot_text(1, header, {"normal": {"enemy": false}}, "", {}, difficulties)).not_contains("Gegner")


func test_inventory_comes_back() -> void:
	var inv := Inventory.new(ITEMS, 2, 2)
	inv.add("wood", 70)
	inv.add("axe", 1)
	inv.set_enchantment(2, "sharp", 2)
	inv.add("coat", 1)
	inv.swap_armor(3)
	inv.select(1)
	inv.grid[4] = {"item": "wood", "count": 3}  # lag beim Speichern noch im Raster bzw. am Mauszeiger
	inv.hand = {"item": "axe", "count": 1}
	var state: Dictionary = inv.save_state()
	inv.remove_item("wood", 5)  # der Stand ist eine Kopie: spätere Änderungen wirken nicht hinein
	var loaded := Inventory.new(ITEMS, 2, 2)
	loaded.load_state(state)
	assert_dict(loaded.get_slot(0)).is_equal({"item": "wood", "count": 64})
	assert_dict(loaded.get_slot(1)).is_equal({"item": "wood", "count": 9})  # 6 und die 3 aus dem Raster
	assert_dict(loaded.get_slot(2)).is_equal({"item": "axe", "count": 1, "enchantments": {"sharp": 2}})
	assert_dict(loaded.armor).is_equal({"item": "coat", "count": 1})
	assert_int(loaded.selected).is_equal(1)
	assert_dict(loaded.get_slot(3)).is_equal({"item": "axe", "count": 1})  # hing am Mauszeiger: liegt wieder im Inventar
	assert_dict(loaded.grid[4]).is_empty()  # das Fenster ist nach dem Laden zu, also liegt dort nichts mehr
	assert_dict(loaded.hand).is_empty()
	state.erase("grid")  # ältere Spielstände kennen Raster und Hand nicht
	state.erase("hand")
	loaded.load_state(state)
	assert_dict(loaded.grid[4]).is_empty()
	assert_dict(loaded.hand).is_empty()
	# Was es nicht mehr gibt, bleibt weg; ein kleineres Inventar nimmt, was hineinpasst.
	var smaller := Inventory.new({"wood": {"stack_size": 64}}, 2, 0)
	smaller.load_state(inv.save_state())
	assert_int(smaller.count("wood")).is_equal(68)  # 65 in den Feldern und die 3 aus dem Raster
	assert_dict(smaller.hand).is_empty()  # die Axt gibt es dort nicht
	assert_dict(smaller.armor).is_empty()
	loaded.load_state({})  # leerer Stand: leeres Inventar statt Absturz
	assert_int(loaded.count("wood")).is_equal(0)


func test_research_comes_back() -> void:
	var research := Research.new({}, {}, {})
	research.age = 2
	research.points = 37.5
	research.researched["fire"] = true
	research.reached["first_flint"] = true
	var loaded := Research.new({}, {}, {})
	loaded.load_state(research.save_state())
	assert_int(loaded.age).is_equal(2)
	assert_float(loaded.points).is_equal(37.5)
	assert_dict(loaded.researched).is_equal({"fire": true})
	assert_dict(loaded.reached).is_equal({"first_flint": true})


func _barracks(as_site: bool) -> Building:
	var building: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	add_child(building)
	building.setup("barracks", BARRACKS, Vector3i(3, 5, -7), as_site)
	return building


func test_building_site_and_queue_come_back() -> void:
	var site: Building = _barracks(true)
	site.add_work(8.0)  # 40 % gebaut
	site.take_damage(100.0)
	site.train_queue.append("clubman")
	site.train_queue.append("clubman")
	site._train_time = 4.0
	var state: Dictionary = site.save_state()
	assert_str(state["id"]).is_equal("barracks")
	assert_that(state["origin"]).is_equal(Vector3i(3, 5, -7))
	var loaded: Building = _barracks(true)
	loaded.load_state(state)
	assert_float(loaded.progress).is_equal_approx(0.4, 0.001)
	assert_bool(loaded.is_finished()).is_false()
	assert_float(loaded.health).is_equal(300.0)
	assert_array(loaded.train_queue).is_equal(["clubman", "clubman"])
	assert_float(loaded.train_seconds_left(UNITS)).is_equal(6.0)
	loaded.add_work(12.0)  # der Rest wird ganz normal fertig gebaut
	assert_bool(loaded.is_finished()).is_true()
	# Leben ist ein Anteil: Hält das Gebäude inzwischen mehr aus, bleibt heil heil und halb halb.
	var tougher: Dictionary = BARRACKS.merged({"health": 4000.0, "worth": 400.0}, true)
	for saved: Dictionary in [{"health": 300.0, "max_health": 400.0}, {"health": 300.0}]:  # der zweite wie früher, ohne volles Leben
		var stronger: Building = _barracks(true)
		stronger.setup("barracks", tougher, Vector3i.ZERO)
		stronger.load_state(saved)
		assert_float(stronger.health).is_equal(3000.0)
	# Ein fertiges Gebäude bleibt fertig, auch wenn es beim Laden erst als Baustelle entsteht.
	var done: Building = _barracks(true)
	done.load_state(_barracks(false).save_state())
	assert_bool(done.is_finished()).is_true()


func _unit(unit_id: String, job: String, village: Village) -> Villager:
	var unit: Villager = auto_free(load("res://scenes/units/villager.tscn").instantiate())
	add_child(unit)
	unit.unit_id = unit_id
	unit.setup(GameData.load_json(GameData.UNITS_PATH)[unit_id], job, null, village)
	return unit


func _reloaded(unit: Villager, leader: Node3D) -> Villager:
	var state: Dictionary = unit.save_state()
	var loaded: Villager = _unit(String(state["id"]), String(state["job"]), unit.village)
	loaded.global_position = state["position"]
	loaded.load_state(state, leader)
	return loaded


func test_unit_keeps_health_load_and_order() -> void:
	var village := Village.new(10)
	var leader: Node3D = auto_free(Node3D.new())
	add_child(leader)
	var free: Villager = _unit("gatherer", "stone", village)
	free.global_position = Vector3(4, 2, -6)
	free.carried = {"stone": 7}
	free.take_damage(5.0)
	var loaded: Villager = _reloaded(free, leader)
	assert_vector(loaded.global_position).is_equal(Vector3(4, 2, -6))
	assert_str(loaded.job).is_equal("stone")
	assert_dict(loaded.carried).is_equal({"stone": 7})
	assert_float(loaded.health).is_equal(free.health)
	assert_bool(loaded.is_ordered()).is_false()  # wer frei war, entscheidet weiter selbst

	var waiting: Villager = _unit("gatherer", "wood", village)
	waiting.order_stop()
	loaded = _reloaded(waiting, leader)
	assert_bool(loaded.is_ordered()).is_true()
	assert_bool(loaded.is_idle()).is_true()

	var follower: Villager = _unit("clubman", "", village)
	follower.order_follow(leader)
	loaded = _reloaded(follower, leader)
	assert_bool(loaded.is_following()).is_true()

	# Mitten im Kampf gespeichert: nach dem Laden folgt er wieder, statt stehen zu bleiben.
	var fighter: Villager = _unit("clubman", "", village)
	fighter.order_follow(leader)
	fighter._attack(leader, Villager.State.FOLLOW)
	assert_bool(_reloaded(fighter, leader).is_following()).is_true()
	follower.release()  # X: ein Soldat folgt trotzdem weiter – also auch nach dem Laden
	assert_bool(follower.is_following()).is_true()
	assert_bool(_reloaded(follower, leader).is_following()).is_true()

	var worker: Villager = _unit("gatherer", "wood", village)
	worker.order_work("wood", Vector3i(20, 3, 9))
	loaded = _reloaded(worker, leader)
	assert_bool(loaded.is_ordered()).is_true()
	assert_bool(loaded._has_work_center).is_true()
	assert_vector(loaded._work_center).is_equal(Vector3(20, 3, 9))
	assert_bool(loaded.is_idle()).is_false()  # er arbeitet weiter, statt herumzustehen

	# Ein Soldat, der gerade auf Befehl zu einem Punkt lief, wartet nach dem Laden an Ort und Stelle.
	var walker: Villager = _unit("clubman", "", village)
	walker.order_move(Vector3(30, 0, 0))
	loaded = _reloaded(walker, leader)
	assert_bool(loaded.is_ordered()).is_true()
	assert_bool(loaded.is_idle()).is_true()


func test_enemy_clock_and_raid_come_back() -> void:
	var village := Village.new(10)
	village.research = Research.new({}, {}, {})
	var soldiers: Array[Villager] = [_unit("clubman", "", village), _unit("clubman", "", village), _unit("clubman", "", village)]
	village.units.assign(soldiers)
	var config: Dictionary = {"attack": {"first_after": 1200.0, "size": 3}}
	var ai: AiVillage = auto_free(AiVillage.new())
	ai.configure(village, config, {}, UNITS, ITEMS)
	ai._started = true
	ai._time = 1500.0
	ai._next_attack = 1740.0
	ai._attack_size = 5
	ai._raiding = true
	village.raid = [soldiers[2], soldiers[0]]
	var loaded: AiVillage = auto_free(AiVillage.new())
	loaded.configure(village, config, {}, UNITS, ITEMS)
	var state: Dictionary = ai.save_state()
	village.raid.clear()
	loaded.load_state(state)
	assert_bool(loaded._started).is_true()  # sonst stellt es ein zweites Start-Lager hin
	assert_float(loaded._time).is_equal(1500.0)
	assert_float(loaded._next_attack).is_equal(1740.0)  # nicht wieder die Schonfrist vom Anfang
	assert_int(loaded._attack_size).is_equal(5)
	assert_bool(loaded._raiding).is_true()
	assert_array(village.raid).is_equal([soldiers[2], soldiers[0]])
	# Spielstand von früher: dort stand während eines Angriffs noch kein spätestes Ende – er läuft trotzdem weiter.
	loaded.load_state(state.merged({"next_attack": 1490.0}, true))
	assert_float(loaded._next_attack).is_equal(1500.0 + 3.0 * 240.0)
	loaded.load_state(state.merged({"next_attack": 1490.0, "raiding": false, "raid": []}, true))
	assert_float(loaded._next_attack).is_equal(1490.0)  # läuft keiner, ist der nächste einfach fällig
	# Nach einer Daten-Änderung können die Plätze verrutschen: ein Sammler kommt nie in den Trupp.
	village.units[0] = _unit("gatherer", "wood", village)
	loaded.load_state(state)
	assert_array(village.raid).is_equal([soldiers[2]])
	village.units.clear()


## Blockwelt ohne Gelände, die nur den Generator für die Bäume braucht.
class TreeWorld extends WorldAccess:
	func _init(terrain: VoxelTerrain) -> void:
		super(terrain, null, {}, WorldGenerator.new())


func test_forest_remembers_growing_trees() -> void:
	var world := TreeWorld.new(auto_free(VoxelTerrain.new()))
	var tree: Dictionary = {}
	for cell: int in 100:
		tree = world.generator.tree_in_cell(cell, 0)
		if not tree.is_empty():
			break
	var base: Vector3i = tree["base"]
	var forest: Forest = auto_free(Forest.new())
	forest.setup(world, Village.new(5), {})
	forest._left[base] = 42.0
	world.growing_trees[base] = true
	var state: Dictionary = forest.save_state()
	state["left"][Vector3i(base.x, base.y, base.z + 1)] = 5.0  # hier sieht die Welt keinen Baum vor
	var loaded_world := TreeWorld.new(auto_free(VoxelTerrain.new()))
	var loaded: Forest = auto_free(Forest.new())
	loaded.setup(loaded_world, Village.new(5), {})
	loaded.load_state(state)
	assert_dict(loaded._left).is_equal({base: 42.0})
	assert_dict(loaded_world.growing_trees).is_equal({base: true})


func test_terrain_changes_come_back() -> void:
	var blocks: Dictionary = GameData.load_json(GameData.BLOCKS_PATH)
	var library: VoxelBlockyLibrary = BlockLibrary.build(blocks)
	var mesher := VoxelMesherBlocky.new()
	mesher.library = library
	var generator := VoxelGeneratorFlat.new()
	generator.channel = VoxelBuffer.CHANNEL_TYPE
	generator.voxel_type = library.get_model_index_from_resource_name("dirt")
	generator.height = 2.0
	var terrain: VoxelTerrain = auto_free(VoxelTerrain.new())
	terrain.stream = WorldAccess.stream_with({})
	terrain.mesher = mesher
	terrain.generator = generator
	terrain.max_view_distance = 48
	add_child(terrain)
	var viewer := VoxelViewer.new()
	viewer.view_distance = 48
	terrain.add_child(viewer)
	var world := WorldAccess.new(terrain, library, blocks, null)
	var dug := Vector3i(-3, 1, 5)  # liegt im Abschnitt (-1, 0, 0): prüft auch negative Abschnitte
	var built := Vector3i(17, 4, 2)  # Abschnitt (1, 0, 0)
	for frame: int in 600:
		if world.is_loaded(dug) and world.is_loaded(built):
			break
		await get_tree().process_frame
	assert_str(world.block_at(dug)).is_equal("dirt")
	world.remove(dug)
	world.place(built, "stone")
	var sections: Dictionary = await world.save_terrain()
	assert_array(sections.keys()).contains_exactly_in_any_order([Vector3i(-1, 0, 0), Vector3i(1, 0, 0)])
	# So kommt es aus der Datei zurück: in einem frischen Zwischenspeicher liegen genau diese Abschnitte.
	var stream: VoxelStreamMemory = WorldAccess.stream_with(sections)
	var buffer := VoxelBuffer.new()
	buffer.create(WorldAccess.SECTION, WorldAccess.SECTION, WorldAccess.SECTION)
	assert_int(stream.load_voxel_block(buffer, Vector3i(-1, 0, 0), 0)).is_equal(VoxelStream.RESULT_BLOCK_FOUND)
	assert_int(buffer.get_voxel(13, 1, 5, VoxelBuffer.CHANNEL_TYPE)).is_equal(BlockLibrary.AIR_ID)  # x = -3 liegt im Abschnitt bei 13
	assert_int(buffer.get_voxel(13, 0, 5, VoxelBuffer.CHANNEL_TYPE)).is_equal(generator.voxel_type)
	assert_int(stream.load_voxel_block(buffer, Vector3i(1, 0, 0), 0)).is_equal(VoxelStream.RESULT_BLOCK_FOUND)
	assert_int(buffer.get_voxel(1, 4, 2, VoxelBuffer.CHANNEL_TYPE)).is_equal(library.get_model_index_from_resource_name("stone"))
	assert_int(stream.load_voxel_block(buffer, Vector3i(0, 0, 0), 0)).is_equal(VoxelStream.RESULT_BLOCK_NOT_FOUND)  # unberührt
