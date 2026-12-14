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
