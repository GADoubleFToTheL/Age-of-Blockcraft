extends GdUnitTestSuite
## Wegsuche: um Hindernisse herum, Stufen, Abstiege, Teilweg bei versperrtem Ziel.

var _solid: Dictionary  ## feste Blöcke der Test-Welt


func before_test() -> void:
	_solid = {}
	for x: int in range(-12, 13):
		for z: int in range(-12, 13):
			_solid[Vector3i(x, 0, z)] = true  # ebener Boden auf Höhe 0; man steht auf y = 1


func _is_solid(cell: Vector3i) -> bool:
	return _solid.has(cell)


func _wall(x: int, z_from: int, z_to: int, height: int = 3) -> void:
	for z: int in range(z_from, z_to + 1):
		for y: int in range(1, 1 + height):
			_solid[Vector3i(x, y, z)] = true


func _point(x: float, y: float, z: float) -> AABB:
	return AABB(Vector3(x, y, z), Vector3.ZERO)


func _path(from: Vector3i, goal: AABB, arrive: float = 0.6, blocked: Dictionary = {}, max_nodes: int = Pathfinder.MAX_NODES) -> Array[Vector3i]:
	var path: Array[Vector3i] = Pathfinder.find_path(from, goal, arrive, _is_solid, blocked, max_nodes)
	var at: Vector3i = from
	for cell: Vector3i in path:  # jeder Schritt führt in eine Nachbarspalte, höchstens 1 hinauf und MAX_DROP hinunter
		assert_int(maxi(absi(cell.x - at.x), absi(cell.z - at.z))).is_equal(1)
		assert_int(cell.y - at.y).is_between(-Pathfinder.MAX_DROP, 1)
		assert_bool(_solid.has(cell) or _solid.has(cell + Vector3i.UP)).is_false()  # nie durch feste Blöcke
		assert_bool(_solid.has(cell + Vector3i.DOWN) or blocked.has(Vector2i(cell.x, cell.z))).is_true()  # immer Boden unter den Füßen
		at = cell
	return path


func test_straight_and_diagonal_on_flat_ground() -> void:
	assert_array(_path(Vector3i(0, 1, 0), _point(4.5, 1, 0.5))).contains_exactly(
		[Vector3i(1, 1, 0), Vector3i(2, 1, 0), Vector3i(3, 1, 0), Vector3i(4, 1, 0)])
	assert_array(_path(Vector3i(0, 1, 0), _point(3.5, 1, 3.5))).contains_exactly(
		[Vector3i(1, 1, 1), Vector3i(2, 1, 2), Vector3i(3, 1, 3)])
	assert_array(_path(Vector3i(0, 1, 0), _point(0.5, 1, 0.5))).is_empty()  # schon da


func test_walks_around_a_wall() -> void:
	_wall(3, -4, 4)
	var path: Array[Vector3i] = _path(Vector3i(0, 1, 0), _point(6.5, 1, 0.5))
	assert_that(path[-1]).is_equal(Vector3i(6, 1, 0))
	assert_bool(path.any(func(cell: Vector3i) -> bool: return absi(cell.z) == 5)).is_true()  # außen um das Mauerende herum
	assert_bool(path.any(func(cell: Vector3i) -> bool: return cell.x == 3 and absi(cell.z) <= 4)).is_false()


func test_does_not_cut_corners() -> void:
	_wall(1, 1, 1)  # ein Pfeiler schräg vor dem Start
	var path: Array[Vector3i] = _path(Vector3i(0, 1, 0), _point(2.5, 1, 2.5))
	assert_that(path[0]).is_not_equal(Vector3i(1, 1, 1))
	assert_that(path[-1]).is_equal(Vector3i(2, 1, 2))
	# von (0, 1) nach (1, 2): der Schrägschritt würde die Ecke des Pfeilers schneiden, also erst vor, dann zur Seite
	assert_array(_path(Vector3i(0, 1, 1), _point(1.5, 1, 2.5))).contains_exactly([Vector3i(0, 1, 2), Vector3i(1, 1, 2)])


func test_steps_up_one_block_but_not_two() -> void:
	_wall(2, -12, 12, 1)  # 1 hoch: Stufe
	var over: Array[Vector3i] = _path(Vector3i(0, 1, 0), _point(4.5, 1, 0.5))
	assert_array(over).contains_exactly([Vector3i(1, 1, 0), Vector3i(2, 2, 0), Vector3i(3, 1, 0), Vector3i(4, 1, 0)])
	_wall(2, -12, 12, 2)  # 2 hoch über die ganze Breite: kein Weg hinüber, nur bis davor
	var stopped: Array[Vector3i] = _path(Vector3i(0, 1, 0), _point(4.5, 1, 0.5))
	assert_that(stopped[-1]).is_equal(Vector3i(1, 1, 0))


func test_low_ceiling_blocks_jump_and_passage() -> void:
	_wall(2, -12, 12, 1)
	_solid[Vector3i(1, 3, 0)] = true  # Decke über dem Absprung
	assert_bool(_path(Vector3i(0, 1, 0), _point(4.5, 1, 0.5)).has(Vector3i(2, 2, 0))).is_false()  # springt woanders hinauf
	before_test()
	for z: int in range(-12, 13):
		_solid[Vector3i(2, 2, z)] = true  # nur 1 Block Luft: kein Durchgang
	assert_that(_path(Vector3i(0, 1, 0), _point(4.5, 1, 0.5))[-1]).is_equal(Vector3i(1, 1, 0))


func test_drops_three_blocks_but_not_four() -> void:
	for x: int in range(3, 13):
		for z: int in range(-12, 13):
			_solid.erase(Vector3i(x, 0, z))
			_solid[Vector3i(x, -3, z)] = true  # Boden 3 tiefer
	var down: Array[Vector3i] = _path(Vector3i(0, 1, 0), _point(5.5, -2, 0.5))
	assert_that(down[-1]).is_equal(Vector3i(5, -2, 0))
	assert_bool(down.has(Vector3i(3, -2, 0))).is_true()
	assert_that(_path(Vector3i(5, -2, 0), _point(0.5, 1, 0.5))[-1]).is_equal(Vector3i(3, -2, 0))  # hinauf geht es nicht: bis an die Wand
	for x: int in range(3, 13):
		for z: int in range(-12, 13):
			_solid.erase(Vector3i(x, -3, z))
			_solid[Vector3i(x, -4, z)] = true  # 4 tiefer: zu tief
	assert_that(_path(Vector3i(0, 1, 0), _point(5.5, -3, 0.5))[-1]).is_equal(Vector3i(2, 1, 0))  # bleibt an der Kante


func test_enclosed_goal_gives_path_to_nearest_point() -> void:
	for x: int in range(4, 9):  # Ring aus Mauern um (6, 0)
		for z: int in range(-2, 3):
			if x == 4 or x == 8 or absi(z) == 2:
				_wall(x, z, z)
	var path: Array[Vector3i] = _path(Vector3i(0, 1, 0), _point(6.5, 1, 0.5))
	assert_that(path[-1]).is_equal(Vector3i(3, 1, 0))  # direkt vor der Mauer
	assert_bool(Pathfinder.is_arrived(path[-1], _point(6.5, 1, 0.5), 0.6)).is_false()
	assert_array(_path(Vector3i(3, 1, 0), _point(6.5, 1, 0.5))).is_empty()  # von dort gibt es nichts Näheres: jetzt graben


func test_buildings_are_obstacles_and_goal_is_their_edge() -> void:
	var building: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	building.setup("storehouse", {"size": [3, 2, 3]}, Vector3i(3, 1, -1))
	var buildings: Array[Node3D] = [building]
	var blocked: Dictionary = Building.blocked_columns(buildings)
	assert_int(blocked.size()).is_equal(9)
	assert_that(blocked[Vector2i(4, 0)]).is_equal(Vector2i(1, 3))
	var to_building: Array[Vector3i] = _path(Vector3i(0, 1, 0), building.get_aabb(), 1.0, blocked)
	assert_that(to_building[-1]).is_equal(Vector3i(2, 1, 0))  # stellt sich daneben
	var past: Array[Vector3i] = _path(Vector3i(0, 1, 0), _point(8.5, 1, 0.5), 0.6, blocked)
	assert_that(past[-1]).is_equal(Vector3i(8, 1, 0))
	assert_bool(past.any(func(cell: Vector3i) -> bool: return blocked.has(Vector2i(cell.x, cell.z)))).is_false()  # außen herum


## Quer gestellt ist die Kaserne drei breit und vier tief: Der Weg führt um das herum, was dort wirklich steht.
func test_people_walk_around_a_turned_building() -> void:
	var barracks: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	barracks.setup("barracks", {"size": [4, 2, 3]}, Vector3i(3, 1, -2), false, null, 1)
	var blocked: Dictionary = Building.blocked_columns([barracks])
	assert_int(blocked.size()).is_equal(12)
	var past: Array[Vector3i] = _path(Vector3i(0, 1, 0), _point(8.5, 1, 0.5), 0.6, blocked)
	assert_that(past[-1]).is_equal(Vector3i(8, 1, 0))
	for cell: Vector3i in past:
		assert_bool(barracks.get_aabb().has_point(Vector3(cell) + Vector3.ONE * 0.5)).is_false()
	assert_that(_path(Vector3i(9, 1, 0), barracks.get_aabb(), 1.0, blocked)[-1]).is_equal(Vector3i(6, 1, 0))  # so nah heran, wie sie jetzt steht


func test_search_limit_gives_partial_path() -> void:
	var path: Array[Vector3i] = _path(Vector3i(-10, 1, 0), _point(10.5, 1, 0.5), 0.6, {}, 5)
	assert_int(path.size()).is_between(1, 5)
	assert_int(path[-1].x).is_greater(-10)  # ein Stück näher, den Rest plant er später


func test_start_in_the_air_uses_ground_below() -> void:
	assert_that(_path(Vector3i(0, 2, 0), _point(2.5, 1, 0.5))[-1]).is_equal(Vector3i(2, 1, 0))
	assert_array(_path(Vector3i(0, 9, 0), _point(2.5, 1, 0.5))).is_empty()  # kein Boden in Reichweite


func test_arrive_distance_and_height() -> void:
	assert_bool(Pathfinder.is_arrived(Vector3i(2, 1, 0), AABB(Vector3(3, 1, -1), Vector3(3, 2, 3)), 1.0)).is_true()
	assert_bool(Pathfinder.is_arrived(Vector3i(0, 1, 0), AABB(Vector3(3, 1, -1), Vector3(3, 2, 3)), 1.0)).is_false()
	assert_bool(Pathfinder.is_arrived(Vector3i(2, 6, 0), AABB(Vector3(3, 1, -1), Vector3(3, 2, 3)), 1.0)).is_false()  # zu hoch darüber
