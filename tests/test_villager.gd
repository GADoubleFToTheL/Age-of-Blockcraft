extends GdUnitTestSuite
## Dorfbewohner: Entscheidung an Hindernissen und Baumsuche.


func test_step_action() -> void:
	# Eingaben: vorne Fuß, vorne Kopf, vorne darüber, über dem eigenen Kopf
	assert_int(Villager.step_action(false, false, false, false)).is_equal(Villager.Step.NONE)  # frei
	assert_int(Villager.step_action(true, false, false, false)).is_equal(Villager.Step.JUMP)  # Stufe
	assert_int(Villager.step_action(true, true, false, false)).is_equal(Villager.Step.MINE_FRONT_HEAD)  # Wand
	assert_int(Villager.step_action(false, true, false, false)).is_equal(Villager.Step.MINE_FRONT_HEAD)  # Laub auf Kopfhöhe
	assert_int(Villager.step_action(true, false, true, false)).is_equal(Villager.Step.MINE_FRONT_ABOVE)  # Stufe mit Decke
	assert_int(Villager.step_action(true, false, false, true)).is_equal(Villager.Step.MINE_CEILING)  # kein Platz zum Springen


func test_emergency_digging_goes_around_buildings() -> void:
	var from := Vector3(0.5, 0.0, 0.5)
	var east := Vector2(1, 0)
	var house: Dictionary = {Vector2i(1, 0): Vector2i(0, 2)}  # Gebäude direkt östlich
	assert_vector(Villager.around_building(from, east, {})).is_equal(east)  # nichts im Weg: geradeaus
	assert_vector(Villager.around_building(from, east, house)).is_equal(Vector2(0, 1))  # sonst an der Wand entlang
	assert_vector(Villager.around_building(from, east, house, Vector2(0, -1))).is_equal(Vector2(0, -1))  # weiter wie zuletzt
	house[Vector2i(0, 1)] = Vector2i(0, 2)
	assert_vector(Villager.around_building(from, east, house)).is_equal(Vector2(0, -1))  # dort auch zu: andere Seite
	house[Vector2i(0, -1)] = Vector2i(0, 2)
	assert_vector(Villager.around_building(from, east, house)).is_equal(Vector2(-1, 0))  # sonst zurück
	house[Vector2i(-1, 0)] = Vector2i(0, 2)
	assert_vector(Villager.around_building(from, east, house)).is_equal(east)  # rundum zu: wie bisher


## Läuft in kleinen Schritten wie im Spiel; true, wenn er am Ziel ankommt (statt an der Wand zu pendeln).
func _gets_around(from: Vector3, goal: Vector3, blocked: Dictionary) -> bool:
	var last := Vector2.ZERO
	for i: int in 400:
		var to_goal := Vector2(goal.x - from.x, goal.z - from.z)
		if to_goal.length() < 0.5:
			return true
		var turn: Vector2 = Villager.around_building(from, to_goal.normalized(), blocked, last)
		last = Vector2.ZERO if turn == to_goal.normalized() else turn
		from += Vector3(turn.x, 0.0, turn.y) * 0.07
	return false


func test_emergency_digging_does_not_swing_at_a_wall() -> void:
	var house := Building.new()
	house.origin = Vector3i.ZERO
	house.size = Vector3i(3, 2, 3)
	var blocked: Dictionary = Building.blocked_columns([house])
	assert_bool(_gets_around(Vector3(-0.4, 0, 0.69), Vector3(5, 0, 4), blocked)).is_true()  # Ziel schräg hinter dem Haus
	assert_bool(_gets_around(Vector3(-0.5, 0, 1.5), Vector3(5, 0, 1.5), blocked)).is_true()  # Ziel genau dahinter
	assert_bool(_gets_around(Vector3(1.5, 0, 5), Vector3(1.4, 0, -3), blocked)).is_true()
	# ein Ziel im Haus wird schon beim Befehl vor die nächste Wand gelegt
	assert_vector(Building.beside(Vector3(0.4, 1, 1.5), [house])).is_equal(Vector3(-0.5, 1, 1.5))
	assert_vector(Building.beside(Vector3(1.5, 1, 2.8), [house])).is_equal(Vector3(1.5, 1, 3.5))
	assert_vector(Building.beside(Vector3(5, 1, 5), [house])).is_equal(Vector3(5, 1, 5))
	house.free()


func _trees_near_origin(g: WorldGenerator) -> Array[Dictionary]:
	var trees: Array[Dictionary] = []
	for cz: int in range(-6, 7):
		for cx: int in range(-6, 7):
			var t: Dictionary = g.tree_in_cell(cx, cz)
			if not t.is_empty():
				t["distance"] = Vector2(t["base"].x + 0.5, t["base"].z + 0.5).length()
				trees.append(t)
	trees.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["distance"] < b["distance"])
	return trees


func test_find_tree_returns_nearest_standing_trunk() -> void:
	var g := WorldGenerator.new()
	var trees: Array[Dictionary] = _trees_near_origin(g)
	assert_int(trees.size()).is_greater(1)
	var all_logs: Callable = func(_pos: Vector3i) -> bool: return true
	assert_that(Villager.find_tree(g, Vector3.ZERO, 48, all_logs, {})).is_equal(trees[0]["base"])


func test_find_tree_skips_felled_and_ignored_trees() -> void:
	var g := WorldGenerator.new()
	var trees: Array[Dictionary] = _trees_near_origin(g)
	var nearest: Vector3i = trees[0]["base"]
	# Vom nächsten Baum stehen nur noch die oberen Stämme: der unterste verbliebene wird gefunden.
	var lower_felled: Callable = func(pos: Vector3i) -> bool: return not (pos.x == nearest.x and pos.z == nearest.z and pos.y < nearest.y + 2)
	assert_that(Villager.find_tree(g, Vector3.ZERO, 48, lower_felled, {})).is_equal(nearest + Vector3i(0, 2, 0))
	# Ganz gefällt: der zweitnächste Baum.
	var felled: Callable = func(pos: Vector3i) -> bool: return not (pos.x == nearest.x and pos.z == nearest.z)
	assert_that(Villager.find_tree(g, Vector3.ZERO, 48, felled, {})).is_equal(trees[1]["base"])
	# Übersprungen (kam nicht hin): ebenfalls der zweitnächste.
	var all_logs: Callable = func(_pos: Vector3i) -> bool: return true
	assert_that(Villager.find_tree(g, Vector3.ZERO, 48, all_logs, {nearest: true})).is_equal(trees[1]["base"])


func test_find_tree_none_in_range() -> void:
	var g := WorldGenerator.new()
	var no_logs: Callable = func(_pos: Vector3i) -> bool: return false
	assert_that(Villager.find_tree(g, Vector3.ZERO, 48, no_logs, {})).is_null()


func test_quarry_steps_go_one_further_and_one_deeper() -> void:
	var origin := Vector3i(10, 5, 0)
	var direction := Vector3i(1, 0, 0)
	assert_array(Villager.quarry_step_blocks(origin, direction, 1)).is_equal(
		[Vector3i(11, 6, 0), Vector3i(11, 5, 0), Vector3i(11, 4, 0)])
	var seen: Dictionary = {}
	for step: int in range(1, Villager.QUARRY_MAX_STEPS + 1):
		var cells: Array[Vector3i] = Villager.quarry_step_blocks(origin, direction, step)
		assert_int(cells.size()).is_equal(3)
		assert_int(cells[2].y).is_equal(origin.y - step)  # Boden der Stufe
		assert_int(cells[0].x).is_equal(origin.x + step)
		for cell: Vector3i in cells:
			assert_bool(seen.has(cell)).override_failure_message("Block %s doppelt" % cell).is_false()
			seen[cell] = true


func test_quarry_steps_leave_room_to_walk_up() -> void:
	# Auf Stufe k stehend: vorne (Stufe k-1) Fußblock fest, darüber 2 frei, über dem Kopf frei -> springen.
	var origin := Vector3i(0, 0, 0)
	var direction := Vector3i(0, 0, 1)
	var cleared: Dictionary = {}
	for step: int in range(1, 6):
		for cell: Vector3i in Villager.quarry_step_blocks(origin, direction, step):
			cleared[cell] = true
	var is_solid: Callable = func(cell: Vector3i) -> bool: return not cleared.has(cell) and cell.y < origin.y
	for k: int in range(2, 6):
		var feet := Vector3i(0, origin.y - k, k)
		var front: Vector3i = feet - direction  # Richtung Lager = Treppe hoch
		var action: Villager.Step = Villager.step_action(is_solid.call(front), is_solid.call(front + Vector3i.UP),
			is_solid.call(front + Vector3i.UP * 2), is_solid.call(feet + Vector3i.UP * 2))
		assert_int(action).override_failure_message("Stufe %d: %s" % [k, Villager.Step.keys()[action]]).is_equal(Villager.Step.JUMP)


func test_quarry_area_covers_whole_staircase() -> void:
	var origin := Vector3i(10, 5, 0)
	var direction := Vector3i(1, 0, 0)
	var area: AABB = Villager.quarry_area(origin, direction)
	for step: int in range(1, Villager.QUARRY_MAX_STEPS + 1):
		for cell: Vector3i in Villager.quarry_step_blocks(origin, direction, step):
			assert_bool(area.has_point(Vector3(cell) + Vector3.ONE * 0.5)).override_failure_message("%s fehlt" % cell).is_true()
	# Ein Gebäude am Treppenanfang wird erkannt, eines daneben nicht.
	assert_bool(area.intersects(BuildMode.edit_area(Vector3i(12, 3, -1), Vector3i(3, 2, 3)))).is_true()
	assert_bool(area.intersects(BuildMode.edit_area(Vector3i(12, 3, 1), Vector3i(3, 2, 3)))).is_false()


func _villager() -> Villager:
	var villager: Villager = auto_free(load("res://scenes/units/villager.tscn").instantiate())
	villager.setup(GameData.load_json(GameData.UNITS_PATH)["gatherer"], "wood", null, Village.new(5))
	return villager


func test_job_for_block_uses_units_json() -> void:
	var jobs: Dictionary = GameData.load_json(GameData.UNITS_PATH)["gatherer"]["jobs"]
	assert_str(Villager.job_for_block(jobs, "log")).is_equal("wood")
	assert_str(Villager.job_for_block(jobs, "leaves")).is_equal("wood")  # von oben klickt man aufs Laub
	assert_str(Villager.job_for_block(jobs, "stone")).is_equal("stone")
	assert_str(Villager.job_for_block(jobs, "dirt")).is_equal("stone")
	assert_str(Villager.job_for_block(jobs, "grass")).is_empty()  # Gras = hingehen
	assert_str(Villager.job_for_block(jobs, "")).is_empty()


func test_axis_direction() -> void:
	assert_that(Villager.axis_direction(Vector3.ZERO, Vector3(5, 0, 1))).is_equal(Vector3i(1, 0, 0))
	assert_that(Villager.axis_direction(Vector3.ZERO, Vector3(-5, 3, 1))).is_equal(Vector3i(-1, 0, 0))
	assert_that(Villager.axis_direction(Vector3.ZERO, Vector3(1, 0, 4))).is_equal(Vector3i(0, 0, 1))
	assert_that(Villager.axis_direction(Vector3.ZERO, Vector3(1, 0, -4))).is_equal(Vector3i(0, 0, -1))
	assert_that(Villager.axis_direction(Vector3.ONE, Vector3(1, 7, 1))).is_equal(Vector3i(1, 0, 0))


func test_ordered_quarry_starts_at_clicked_block() -> void:
	var cell := Vector3i(4, -2, 7)
	for direction: Vector3i in Villager.QUARRY_DIRECTIONS:
		var origin: Vector3i = cell + Vector3i.UP - direction  # so legt order_work den Treppenanfang fest
		assert_that(Villager.quarry_step_blocks(origin, direction, 1)[2]).is_equal(cell)


func test_orders_set_state() -> void:
	var villager: Villager = _villager()
	villager.order_move(Vector3(3, 0, 3))
	assert_int(villager._state).is_equal(Villager.State.MOVE)
	var leader: Node3D = auto_free(Node3D.new())
	villager.order_follow(leader)
	assert_bool(villager.is_following()).is_true()
	villager.order_stop()
	assert_int(villager._state).is_equal(Villager.State.IDLE)
	assert_bool(villager.order_work("stone", Vector3i(5, 0, 0))).is_true()
	assert_str(villager.job).is_equal("stone")
	assert_int(villager._state).is_equal(Villager.State.FIND)
	villager.set_selected(true)
	assert_bool(villager.get_node("SelectionRing").visible).is_true()


func test_mined_obstacle_keeps_order() -> void:
	# Ein Befehl darf nicht verloren gehen, nur weil das abgebaute Hindernis zufällig das alte Arbeitsziel war.
	var villager: Villager = _villager()
	villager.order_move(Vector3(9, 0, 9))
	villager._target = Vector3i(1, 1, 1)
	villager._begin_mining(Vector3i(1, 1, 1), Villager.State.MOVE)
	villager._after_mining()
	assert_int(villager._state).is_equal(Villager.State.MOVE)


func test_build_order_and_no_delivery_to_site() -> void:
	var village := Village.new(5)
	var villager: Villager = auto_free(load("res://scenes/units/villager.tscn").instantiate())
	villager.setup(GameData.load_json(GameData.UNITS_PATH)["gatherer"], "wood", null, village)
	var site: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	site.setup("storehouse", GameData.load_json(GameData.BUILDINGS_PATH)["storehouse"], Vector3i.ZERO, true)
	village.buildings.append(site)
	assert_object(villager._nearest_dropoff()).is_null()  # an eine Baustelle wird nichts geliefert
	villager.order_build(site)
	assert_int(villager._state).is_equal(Villager.State.BUILD)
	site.add_work(site.build_time())
	assert_object(villager._nearest_dropoff()).is_same(site)


func test_follower_clearing_obstacle_still_follows() -> void:
	# Sonst hält ein F-Druck, während einer ein Hindernis wegräumt, die Gruppe nicht an.
	var villager: Villager = _villager()
	villager.order_follow(auto_free(Node3D.new()))
	villager._begin_mining(Vector3i(1, 1, 1), villager._state)
	assert_bool(villager.is_following()).is_true()
	villager._begin_mining(Vector3i(1, 1, 1), Villager.State.MOVE)
	assert_bool(villager.is_following()).is_false()


func test_stuck_builder_keeps_build_order() -> void:
	var village := Village.new(5)
	var villager: Villager = auto_free(load("res://scenes/units/villager.tscn").instantiate())
	villager.setup(GameData.load_json(GameData.UNITS_PATH)["gatherer"], "wood", null, village)
	var site: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	site.setup("storehouse", GameData.load_json(GameData.BUILDINGS_PATH)["storehouse"], Vector3i.ZERO, true)
	villager.order_build(site)
	villager._give_up()
	assert_int(villager._state).is_equal(Villager.State.BUILD)
	assert_object(villager._site).is_same(site)


func test_obstacles_on_orders_respect_capacity() -> void:
	for resume: Villager.State in [Villager.State.WALK, Villager.State.RETURN]:
		assert_bool(Villager.picks_up(resume, 30, 10)).is_true()  # Arbeit und Rückweg: wie bisher
	for resume: Villager.State in [Villager.State.MOVE, Villager.State.FOLLOW, Villager.State.BUILD]:
		assert_bool(Villager.picks_up(resume, 9, 10)).is_true()
		assert_bool(Villager.picks_up(resume, 10, 10)).is_false()


func test_path_target_depends_on_order() -> void:
	var villager: Villager = _villager()
	villager.order_move(Vector3(3, 1, 3))
	assert_that(villager._path_target()).is_equal([AABB(Vector3(3, 1, 3), Vector3.ZERO), 0.8])
	var site: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	site.setup("storehouse", GameData.load_json(GameData.BUILDINGS_PATH)["storehouse"], Vector3i(8, 0, 8), true)
	villager.order_build(site)
	assert_that(villager._path_target()).is_equal([site.get_aabb(), 1.0])  # bis an den Rand der Baustelle
	assert_bool(villager._path_complete).is_true()  # ohne geplanten Weg wird nicht gegraben
