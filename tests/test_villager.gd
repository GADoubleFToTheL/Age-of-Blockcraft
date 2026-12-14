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
