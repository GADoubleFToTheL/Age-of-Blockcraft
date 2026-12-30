extends GdUnitTestSuite
## Tor: Das eigene Volk geht hindurch, alle anderen stehen davor. Niemand klemmt fest, und eine Mauer mit Tor sperrt die eigenen Leute nicht aus.

const FRAME: float = 1.0 / 60.0
const SOLDIER: Dictionary = {"health": 40.0, "speed": 4.0, "damage": 4.0, "sight": 12.0}
const CARRIER: Dictionary = {"health": 25.0, "speed": 4.0, "jobs": {"stone": {}}}


class FlatLand extends WorldGenerator:
	var hills: Dictionary = {}  # Spalte -> oberster gewachsener Block

	func get_height(x: int, z: int) -> int:
		return hills.get(Vector2i(x, z), -1)


## Flaches Gelände: fester Boden unter y = 0, dazu Mauern (Spalte -> Höhe). Merkt sich, was jemand abbaut.
class FlatWorld extends WorldAccess:
	var walls: Dictionary = {}
	var dug: Array[Vector3i] = []

	func _init(terrain: VoxelTerrain) -> void:
		super(terrain, null, {}, FlatLand.new())

	func is_solid(pos: Vector3i) -> bool:
		return pos.y < int(walls.get(Vector2i(pos.x, pos.z), 0)) and pos not in dug

	func block_at(pos: Vector3i) -> String:
		return "stone" if is_solid(pos) else ""

	func raycast(_from: Vector3, _direction: Vector3, _max_distance: float, _through_trees: bool = false) -> VoxelRaycastResult:
		return null

	func is_loaded(_pos: Vector3i, _radius: int = 2) -> bool:
		return true

	func has_collision(_pos: Vector3i) -> bool:
		return true

	func is_torch(_pos: Vector3i) -> bool:
		return false

	func is_water(_pos: Vector3i) -> bool:
		return false

	func wading(_feet: Vector3) -> float:
		return 1.0

	func remove(pos: Vector3i) -> void:
		dug.append(pos)


var _world: FlatWorld
var _village: Village
var _enemy: Village
var _gate_data: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)["gate"]


func before_test() -> void:
	_world = FlatWorld.new(auto_free(VoxelTerrain.new()))
	_village = Village.new(50)
	_village.planner = WorkPlanner.new(GameData.load_json(GameData.WORK_PATH))
	_enemy = Village.new(50)
	_enemy.is_foe = true
	_village.enemies = [_enemy]
	_enemy.enemies = [_village]
	var ground: StaticBody3D = auto_free(StaticBody3D.new())
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	ground.add_child(shape)
	ground.position.y = -0.5
	add_child(ground)


## Tor mit dem Durchgang über dem Ursprung: ungedreht (oder halb herum) läuft man in z hindurch, sonst in x. foot: so hoch steht es.
func _gate(turn: int = 0, as_site: bool = false, village: Village = _village, foot: int = 0) -> Building:
	var gate: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	add_child(gate)
	gate.setup("gate", _gate_data, Vector3i(-2, foot, 0) if turn % 2 == 0 else Vector3i(0, foot, -2), as_site, village, turn)
	village.buildings.append(gate)
	return gate


func _unit(village: Village, at: Vector3, data: Dictionary = SOLDIER) -> Villager:
	var unit: Villager = auto_free(load("res://scenes/units/villager.tscn").instantiate())
	add_child(unit)
	unit.set_physics_process(false)  # die Zeit läuft nur in _run
	unit.global_position = at
	unit.setup(data, "", _world, village)
	village.units.append(unit)
	return unit


## Lässt die Zeit laufen, alle Schritte in einem Bild.
func _run(seconds: float) -> void:
	await get_tree().physics_frame
	for i: int in roundi(seconds / FRAME):
		Pathfinder._frame = -1  # in jedem Schritt darf wieder einer einen Weg suchen
		for village: Village in [_village, _enemy]:
			for unit: Villager in village.units:
				unit._physics_process(FRAME)
			for building: Building in village.buildings:
				building.tick_gate(FRAME)


## Schiebt den Körper geradeaus gegen das, was dort ist. Gibt zurück, wie weit er in diese Richtung gekommen ist (0 = Mitte des Tors).
func _push(body: CharacterBody3D, way: Vector3) -> float:
	await get_tree().physics_frame
	for i: int in 90:
		body.velocity = way * 4.0
		body.move_and_slide()
	return body.global_position.dot(way)


## Mauerring um den Hof hinter dem Tor, 31 Blöcke im Quadrat und 3 hoch.
func _ring() -> void:
	for i: int in range(-15, 16):
		for column: Vector2i in [Vector2i(i, 0), Vector2i(i, 30), Vector2i(-15, i + 15), Vector2i(15, i + 15)]:
			_world.walls[column] = 3
	for x: int in range(-2, 2):
		_world.walls.erase(Vector2i(x, 0))


func test_only_the_own_people_walk_through_however_it_is_turned() -> void:
	var third := Village.new(5)  # Räuber: ein drittes Volk, der Figur feindlich
	third.is_foe = true
	for turn: int in 4:
		var gate: Building = _gate(turn)
		for way: Vector3 in [Vector3.BACK, Vector3.FORWARD] if turn % 2 == 0 else [Vector3.RIGHT, Vector3.LEFT]:
			var start: Vector3 = way * -3.0 + way.cross(Vector3.UP) * 0.5
			var told: String = "%d-mal gedreht, Richtung %s" % [turn, way]
			assert_float(await _push(_unit(_village, start), way)).override_failure_message(told + ": eigene Leute kommen nicht durch").is_greater(2.0)
			assert_float(await _push(_unit(_enemy, start), way)).override_failure_message(told + ": der Gegner ist durch").is_less(0.5)
			assert_float(await _push(_unit(third, start), way)).override_failure_message(told + ": der Räuber ist durch").is_less(0.5)
			assert_float(await _push(_unit(_village, start + way.cross(Vector3.UP)), way)).override_failure_message(told + ": durch den Pfeiler").is_less(0.5)
		gate.free()


func test_a_gate_of_the_enemy_is_closed_for_the_player() -> void:
	_gate(0, false, _enemy)
	assert_float(await _push(_unit(_enemy, Vector3(0.5, 0, -3)), Vector3.BACK)).is_greater(2.0)
	assert_float(await _push(_unit(_village, Vector3(0.5, 0, -3)), Vector3.BACK)).is_less(0.0)


func test_a_site_is_closed_for_everyone_until_it_is_finished() -> void:
	var gate: Building = _gate(0, true)
	var own: Villager = _unit(_village, Vector3(0.5, 0, -3))
	assert_float(await _push(own, Vector3.BACK)).is_less(0.0)
	assert_bool(Building.blocked_columns([gate], _village).values().all(func(heights: Vector2i) -> bool: return heights.x == 0)).is_true()
	gate.add_work(15.0)  # fertig, während er davorsteht
	assert_float(await _push(own, Vector3.BACK)).is_greater(2.0)
	gate.load_state({"progress": 0.5})  # ein Spielstand von mitten im Bau
	assert_float(await _push(own, Vector3.FORWARD)).is_less(-1.0)


## Fällt es, wird es abgerissen oder geladen, während jemand darin steht: Er geht einfach weiter, und danach steht dort nichts Unsichtbares.
func test_nobody_gets_stuck_inside() -> void:
	for event: String in ["fällt", "abgerissen", "geladen"]:
		var gate: Building = _gate()
		var own: Villager = _unit(_village, Vector3(0.5, 0, 0.5))
		match event:
			"fällt":
				gate.take_damage(9999.0)
			"abgerissen":
				gate.demolish()
			"geladen":
				gate.load_state(gate.save_state())
		await get_tree().physics_frame
		assert_float(await _push(own, Vector3.BACK)).override_failure_message(event).is_greater(2.0)
		var foe_gets_through: bool = await _push(_unit(_enemy, Vector3(0.5, 0, -3)), Vector3.BACK) > 2.0
		assert_bool(foe_gets_through).override_failure_message(event).is_equal(event != "geladen")


func test_two_with_a_load_pass_each_other_in_the_passage() -> void:
	_gate()
	var out: Villager = _unit(_village, Vector3(0.5, 0, 7), CARRIER)
	var home: Villager = _unit(_village, Vector3(0.5, 0, -6), CARRIER)
	for unit: Villager in [out, home]:
		unit.carried = {"stone": 10}
	out.order_move(Vector3(0.5, 0, -6))
	home.order_move(Vector3(0.5, 0, 7))
	await _run(5.0)
	assert_float(out.global_position.z).is_less(-5.0)
	assert_float(home.global_position.z).is_greater(6.0)


func test_the_path_leads_through_the_own_gate_only() -> void:
	for turn: int in 4:
		_world.walls.clear()
		var gate: Building = _gate(turn)
		for i: int in range(-30, 31):  # Mauer quer durchs Land, das Tor darin
			if i < -2 or i > 1:
				_world.walls[Vector2i(i, 0) if turn % 2 == 0 else Vector2i(0, i)] = 3
		assert_array(gate._lane).contains_exactly_in_any_order([Vector2i(-1, 0) if turn % 2 == 0 else Vector2i(0, -1), Vector2i(0, 0)])
		var goal := AABB(Vector3(5.5, 0, 5.5), Vector3.ZERO)
		var path: Array[Vector3i] = Pathfinder.find_path(Vector3i(-5, 0, -5), goal, 0.8, _world.is_solid, Building.blocked_columns([gate], _village))
		assert_that(path[-1]).is_equal(Vector3i(5, 0, 5))
		assert_bool(path.any(func(cell: Vector3i) -> bool: return Vector2i(cell.x, cell.z) in gate._lane)).is_true()
		for people: Village in [_enemy, null]:
			path = Pathfinder.find_path(Vector3i(-5, 0, -5), goal, 0.8, _world.is_solid, Building.blocked_columns([gate], people))
			assert_bool(Pathfinder.is_arrived(path[-1], goal, 0.8)).is_false()
		gate.free()


## Die Mauer läuft über einen Hügel, das Tor steht oben darin: Die eigenen Leute steigen hinauf und hindurch, auch nach der Karte des Tors.
## Angreifer schlagen schon vom Fuß des Hügels aus darauf ein.
func test_a_gate_on_a_hill() -> void:
	for x: int in range(-30, 31):
		for z: int in range(-2, 3):
			_world.walls[Vector2i(x, z)] = 3 - absi(z) + (3 if z == 0 and (x < -2 or x > 1) else 0)
	_world.walls[Vector2i(5, 9)] = -2
	var gate: Building = _gate(0, false, _village, 3)
	var goal := AABB(Vector3(0.5, 0, 7.5), Vector3.ZERO)
	var houses: Dictionary = Building.blocked_columns([gate], _village)
	var map: Pathfinder = Pathfinder.map_around(Vector3i(0, 3, 0), _world.is_solid, houses)
	map.grow(2000)
	for path: Array[Vector3i] in [Pathfinder.find_path(Vector3i(0, 0, -7), goal, 0.8, _world.is_solid, houses), map.way_between(Vector3i(0, 0, -7), goal, 0.8, houses)]:
		assert_that(path[-1]).is_equal(Vector3i(0, 0, 7))
		assert_bool(path.any(func(cell: Vector3i) -> bool: return cell.y == 3 and Vector2i(cell.x, cell.z) in gate._lane)).is_true()
	assert_array(map.way_between(Vector3i(5, -2, 9), goal, 0.8, houses)).is_empty()  # hinunter käme man, aber nicht wieder heraus
	var foe: Villager = _unit(_enemy, Vector3(0.5, 0, -1.2))
	foe.order_attack(gate)
	await _run(2.0)
	assert_float(gate.health).is_less(600.0)
	assert_float(foe.global_position.z).is_equal_approx(-1.2, 0.1)  # er steht schon richtig


## Das Tor liegt auf der abgewandten Seite: weiter, als eine einzelne Suche reicht. Trotzdem gräbt sich keiner durch die eigene Mauer.
func test_behind_a_wall_people_walk_around_to_the_gate() -> void:
	_ring()
	var gate: Building = _gate()
	var home: Villager = _unit(_village, Vector3(0.5, 0, 36.5), CARRIER)
	var out: Villager = _unit(_village, Vector3(0.5, 0, 25.5), CARRIER)
	home.order_move(Vector3(3.5, 0, 26.5))
	out.order_move(Vector3(3.5, 0, 36.5))
	await _run(35.0)
	assert_vector(home.global_position).is_equal_approx(Vector3(3.5, 0, 26.5), Vector3(1, 0.1, 1))
	assert_vector(out.global_position).is_equal_approx(Vector3(3.5, 0, 36.5), Vector3(1, 0.1, 1))
	assert_array(_world.dug).is_empty()
	assert_float(gate._map_age).is_greater(30.0)  # gerechnet hat es nur einmal, für beide
	_village.units.clear()  # sonst kämpft er mit ihnen
	var foe: Villager = _unit(_enemy, Vector3(0.5, 0, 33.5))
	foe.order_move(Vector3(0.5, 0, 27.5))
	await _run(15.0)
	assert_array(_world.dug).is_not_empty()  # Fremde graben sich weiter durch
	assert_float(foe.global_position.z).is_less(29.0)


## Beim Sammeln hat er sich dicht an der Mauer eingegraben: Er gräbt sich zur Seite heraus, nicht unter der Mauer hindurch, obwohl das kürzer
## wäre. Nur wenn das nichts hilft, tut er es doch, und wer bloß irgendwohin gehen soll, nie. Fremde hält sie nicht auf.
func test_nobody_digs_through_the_own_wall_out_of_a_hole() -> void:
	_ring()
	_world.walls[Vector2i(0, 31)] = -2
	var hole := Vector3i(0, -2, 31)
	var digs_through := func(village: Village, state: Walker.State, tries: int) -> bool:
		var man: Villager = _unit(village, Vector3(0.5, -2, 31.5), CARRIER)
		man._goal = Vector3(0.5, 0, 26.5)
		man._state = state
		return range(tries).any(func(_i: int) -> bool:
			return Walker.dig_cell(hole, AABB(man._goal, Vector3.ZERO), _world.is_solid, man._spared_columns(hole), man._dig_seen).z == 30)
	assert_bool(digs_through.call(_village, Walker.State.WALK, 3)).is_false()
	assert_bool(digs_through.call(_village, Walker.State.WALK, 15)).is_true()
	assert_bool(digs_through.call(_village, Walker.State.MOVE, 100)).is_false()
	assert_bool(digs_through.call(_enemy, Walker.State.MOVE, 1)).is_true()


## Ohne Tor kommt nicht hinein, wen man hineinschickt: Er bleibt davor stehen, statt die Mauer einzureißen.
func test_without_a_gate_the_own_wall_stays_whole() -> void:
	_ring()
	for x: int in range(-2, 2):
		_world.walls[Vector2i(x, 0)] = 3
	var man: Villager = _unit(_village, Vector3(0.5, 0, 34.5))
	man.order_move(Vector3(0.5, 0, 26.5))
	await _run(12.0)
	assert_array(_world.dug).is_empty()
	assert_bool(man.is_idle()).is_true()
	assert_float(man.global_position.z).is_between(31.0, 36.0)


func test_the_gate_draws_a_new_map_when_the_wall_has_changed() -> void:
	_ring()
	var gate: Building = _gate()
	assert_bool(gate.tick_gate(FRAME)).is_false()  # nichts zu rechnen
	var ask := func() -> Variant: return gate.way(Vector3i(0, 0, 36), AABB(Vector3(0.5, 0, 25.5), Vector3.ZERO), 0.8, _world.is_solid,
		Building.blocked_columns([gate], _village))
	var grow := func() -> void:
		while not gate._map.is_grown():
			gate.tick_gate(FRAME)
	assert_that(ask.call()).is_null()  # fängt erst an
	assert_bool(gate.tick_gate(FRAME, true)).is_false()  # ein anderes Tor ist dran
	assert_int(gate._map._done.size()).is_equal(0)
	assert_bool(gate.tick_gate(FRAME)).is_true()
	assert_int(gate._map._done.size()).is_equal(Building.MAP_STEP)
	assert_that(ask.call()).is_null()  # noch nicht fertig: kein Weg bekannt heißt nicht, dass es keinen gibt
	grow.call()
	var path: Array[Vector3i] = ask.call()
	assert_that(path[-1]).is_equal(Vector3i(0, 0, 25))
	for i: int in range(1, path.size()):
		var step: Vector3i = path[i] - path[i - 1]
		assert_int(maxi(absi(step.x), absi(step.z))).is_equal(1)
		assert_bool(_world.is_solid(path[i])).is_false()
	_world.walls[Vector2i(path[40].x, path[40].z)] = 3  # auf dem Weg steht jetzt etwas
	assert_that(ask.call()).is_null()
	grow.call()
	assert_bool(path[40] in ask.call()).is_false()
	for x: int in range(-2, 2):  # direkt hinter dem Tor zugemauert
		_world.walls[Vector2i(x, 1)] = 3
	assert_that(ask.call()).is_null()
	grow.call()
	path = ask.call()  # frisch gerechnet: Da führt kein Weg hin, nur bis vor die Mauer
	assert_int(path[-1].z).is_equal(31)
	gate._map_age = Building.MAP_SECONDS
	assert_that(ask.call()).is_null()  # später sieht es noch einmal nach


## Vor der Mauer ist eine Grube entstanden, seit das Tor seine Karte hat. Hin führt der Weg bis an ihren Rand, und wer von unten nach Hause will,
## läuft erst hinauf und fragt dann noch einmal, statt sich durch die Mauer zu graben.
func test_people_reach_a_pit_the_map_does_not_know_yet() -> void:
	_ring()
	var gate: Building = _gate()
	var miner: Villager = _unit(_village, Vector3(0.5, 0, 25.5), CARRIER)
	miner.order_move(Vector3(0.5, 0, 36.5))
	miner._plan_path()
	assert_bool(miner._map_grows).is_true()
	while not gate._map.is_grown():
		gate.tick_gate(FRAME)
	for step: int in range(1, 5):
		for y: int in range(-step, 0):
			_world.dug.append(Vector3i(0, y, 34 + step))
	var bottom := Vector3(0.5, -4, 38.5)
	miner._goal = bottom
	miner._plan_path()
	var rim: Vector3i = miner._path[-1]
	assert_int(rim.y).is_equal(0)
	assert_bool(miner._path.any(func(cell: Vector3i) -> bool: return Vector2i(cell.x, cell.z) in gate._lane)).is_true()
	assert_float(Pathfinder.goal_distance(rim, AABB(bottom, Vector3.ZERO))).is_less(6.0)
	miner.global_position = Vector3(rim) + Vector3(0.5, 0, 0.5)
	miner._plan_path()
	assert_that(miner._path[-1]).is_equal(Vector3i(0, -4, 38))

	miner.global_position = bottom
	miner._goal = Vector3(0.5, 0, 26.5)  # gerade durch die Mauer
	miner._plan_path()
	var wall: Vector3i = miner._path[-1]
	assert_that(Vector2i(wall.y, wall.z)).is_equal(Vector2i(0, 31))  # so weit reicht die kurze Suche
	miner.global_position = Vector3(wall) + Vector3(0.5, 0, 0.5)
	miner._path.clear()  # am Ende dieses Wegs
	miner._replan_left = 1.0
	miner._walk(FRAME)
	assert_int(miner._state).is_equal(Villager.State.MOVE)
	miner._plan_path()
	assert_that(miner._path[-1]).is_equal(Vector3i(0, 0, 26))
	assert_bool(miner._path_complete).is_true()


## Zu einem Ziel, das man nur grabend erreicht (Baum auf einem steilen Hang), geht er durchs Tor und gräbt erst dort.
func test_people_do_not_dig_through_the_wall_towards_a_steep_hill() -> void:
	_ring()
	_gate()
	for x: int in range(-2, 3):
		for z: int in range(38, 43):
			_world.walls[Vector2i(x, z)] = 5
			(_world.generator as FlatLand).hills[Vector2i(x, z)] = 4
	var man: Villager = _unit(_village, Vector3(0.5, 0, 25.5), CARRIER)
	man.order_move(Vector3(0.5, 5, 40.5))
	await _run(60.0)
	assert_array(_world.dug).is_not_empty()
	assert_bool(_world.dug.all(func(cell: Vector3i) -> bool: return cell.z >= 38)).override_failure_message(str(_world.dug)).is_true()


## In den Hang hat inzwischen jemand Stufen gegraben, die noch nicht auf der Karte sind: Er steigt sie gleich hinauf.
func test_people_use_stairs_the_map_does_not_know_yet() -> void:
	var gate: Building = _gate()
	for x: int in range(-2, 3):
		for z: int in range(38, 43):
			_world.walls[Vector2i(x, z)] = 5
	var man: Villager = _unit(_village, Vector3(0.5, 0, 30.5), CARRIER)
	man._goal = Vector3(0.5, 5, 40.5)
	man._plan_path()
	while not gate._map.is_grown():
		gate.tick_gate(FRAME)
	_world.walls[Vector2i(0, 38)] = 1
	_world.walls[Vector2i(0, 39)] = 2
	man._plan_path()
	assert_that(man._path[-1]).is_equal(Vector3i(0, 2, 39))


## Wer angreift, schlägt auf das Tor ein, das ihm im Weg steht, und kommt nicht hinein, solange es steht.
func test_attackers_beat_down_the_gate() -> void:
	var gate: Building = _gate()
	var foe: Villager = _unit(_enemy, Vector3(0.5, 0, -8))
	foe.order_advance(Vector3(0.5, 0, 9))
	await _run(6.0)
	assert_float(gate.health).is_less(600.0)
	assert_float(foe.global_position.z).is_less(0.0)
	gate.take_damage(gate.health - 1.0)
	await _run(1.5)
	assert_bool(gate.is_queued_for_deletion()).is_true()
	await _run(5.0)
	assert_float(foe.global_position.z).is_greater(7.0)


func _wings(gate: Building) -> Array:
	return gate._leaves.map(func(leaf: Node3D) -> float: return snappedf(leaf.rotation_degrees.y, 0.1))


func test_the_wings_open_for_the_own_people_and_close_behind_them() -> void:
	var gate: Building = _gate()
	var watch := func(seconds: float) -> void:
		for i: int in roundi(seconds / FRAME):
			gate.tick_gate(FRAME)
	var foe: Villager = _unit(_enemy, Vector3(0.5, 0, -2))
	watch.call(1.0)
	assert_array(_wings(gate)).is_equal([0.0, 0.0])  # für Fremde nicht
	var own: Villager = _unit(_village, Vector3(0.5, 0, 2.5))
	watch.call(1.0)
	assert_array(_wings(gate)).is_equal([0.0, 0.0])  # nicht, solange einer davorsteht
	own.global_position.z = 1.2
	watch.call(1.0)
	assert_array(_wings(gate)).is_equal([95.0, -95.0])  # er geht schon hindurch
	foe.global_position.z = -20.0
	own.global_position.z = 2.5
	watch.call(3.0)
	assert_array(_wings(gate)).is_equal([95.0, -95.0])
	own.global_position.z = 6.0
	watch.call(0.5)
	assert_array(_wings(gate)).is_equal([95.0, -95.0])
	watch.call(1.5)
	assert_array(_wings(gate)).is_equal([0.0, 0.0])
	var site: Building = _gate(0, true)
	own.global_position.z = 1.2
	for i: int in 60:
		site.tick_gate(FRAME)
	assert_array(_wings(site)).is_equal([0.0, 0.0])


## Durch ein offenes Tor kann man schießen, hacken und zeigen, durch ein geschlossenes nicht: Sonst bliebe der eigene Pfeil in der Luft stecken.
func test_shots_pass_an_open_gate() -> void:
	for turn: int in 4:
		var targets: Array[Node3D] = [_gate(turn)]
		var way: Vector3 = Vector3.BACK if turn % 2 == 0 else Vector3.RIGHT
		var side: Vector3 = way.cross(Vector3.UP)
		var hit := func(from: Vector3) -> bool: return Combat.pick(targets, from, way, 10.0) != null
		var before: Vector3 = way * -3.0 + side * 0.5 + Vector3.UP * 1.5
		assert_bool(hit.call(before)).is_true()
		var own: Villager = _unit(_village, way * 1.2)
		for i: int in 60:
			targets[0].tick_gate(FRAME)
		assert_bool(hit.call(before)).is_false()
		assert_bool(hit.call(before + way * 3.5)).is_false()  # von drinnen
		for beside: Vector3 in [side, side * -2.0, Vector3.UP * 2.0, Vector3.UP * 2.8]:  # Pfeiler, Sturz und das Dach darüber
			assert_bool(hit.call(before + beside)).override_failure_message("%d-mal gedreht, %s daneben" % [turn, beside]).is_true()
		_village.units.erase(own)
		targets[0].free()


## Zeigt man auf eine Mauer, kommt das Tor hinein, auch wenn der Boden auf einer Seite höher liegt. Quer zu ihr und auf freiem Feld steht es auf
## dem Block, auf den man zeigt, wie jedes Haus.
func test_a_gate_goes_into_the_wall_one_points_at() -> void:
	for x: int in range(-5, 6):
		_world.walls[Vector2i(x, 0)] = 3
	for height: int in 3:
		assert_vector(BuildMode.wall_foot(Vector3i(0, height, 0), 0, _world)).is_equal(Vector3i(0, -1, 0))
		assert_vector(BuildMode.wall_foot(Vector3i(0, height, 0), 1, _world)).is_equal(Vector3i(0, height, 0))
	assert_vector(BuildMode.wall_foot(Vector3i(0, -1, 5), 0, _world)).is_equal(Vector3i(0, -1, 5))
	_world.walls[Vector2i(0, 1)] = 1
	assert_vector(BuildMode.wall_foot(Vector3i(0, 2, 0), 2, _world)).is_equal(Vector3i(0, 0, 0))


## Quer zur Mauer stünde es obenauf: Dann dreht es sich von selbst. Sonst bleibt es, wie der Spieler es gedreht hat.
func test_a_gate_turns_into_the_wall_by_itself() -> void:
	for x: int in range(-5, 6):
		_world.walls[Vector2i(x, 0)] = 3
	for turn: int in 4:
		assert_int(BuildMode.turn_into_wall(Vector3i(0, 1, 0), turn, _world)).is_equal([0, 2, 2, 0][turn])
		assert_int(BuildMode.turn_into_wall(Vector3i(0, -1, 9), turn, _world)).is_equal(turn)


## Gebaut wird nur, wo wirklich jemand hindurchkommt: nicht oben auf einer Mauer, nicht in einer Ecke oder dicken Mauer, nicht vor einem Haus. Eine Stufe geht.
func test_a_gate_needs_room_in_front_and_behind() -> void:
	var size: Vector3i = Building.size_of(_gate_data)
	var leads: Callable = func(foot: int, houses: Dictionary = {}) -> bool:
		return BuildMode.leads_through(Vector3i(-2, foot, 0), size, _gate_data["passage"], _world, houses)
	assert_bool(leads.call(0)).is_true()  # freies Feld
	for x: int in range(-8, 9):
		_world.walls[Vector2i(x, 0)] = 3
	assert_bool(leads.call(0)).is_true()
	assert_bool(leads.call(3)).is_false()  # obenauf
	_world.walls[Vector2i(0, 1)] = 1
	assert_bool(leads.call(0)).is_true()  # eine Stufe hoch
	_world.walls[Vector2i(0, 1)] = 2
	assert_bool(leads.call(0)).is_false()
	_world.walls.erase(Vector2i(0, 1))
	for x: int in range(-8, 9):
		_world.walls[Vector2i(x, -1)] = 3  # zwei Blöcke dick
	assert_bool(leads.call(0)).is_false()
	for x: int in range(-8, 9):
		_world.walls.erase(Vector2i(x, -1))
	assert_bool(leads.call(0, {Vector2i(-1, 1): Vector2i(0, 4)})).is_false()  # ein Haus vor dem Durchgang
	assert_bool(leads.call(0, {Vector2i(-2, 1): Vector2i(0, 4)})).is_true()  # vor dem Pfosten stört es nicht
	assert_bool(BuildMode.leads_through(Vector3i(0, 3, -2), Building.size_of(_gate_data, 1), _gate_data["passage"], _world, {})).is_false()  # quer obenauf


## In einer echten Welt: Die Figur zeigt auf eine Mauer und das Tor kommt hinein. Sie geht durch ihr Tor und mauert den Durchgang nicht zu. Der Gegner baut eins, wenn es in seinem Plan steht,
## und durch das kommt sie nicht.
func test_the_figure_and_the_enemy_with_real_ground() -> void:
	SaveGame.dir = "user://test_gate"
	GameSession.slot = 1
	GameSession.mode_id = "endless_peaceful"
	GameSession.load_save = false
	var world: Node = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	var player: Player = world._player
	player.set_physics_process(false)
	var access: WorldAccess = world._world_access
	var feet := Vector3i(player.global_position.floor())
	for i: int in 600:  # das Gelände lädt im Hintergrund
		await get_tree().process_frame
		if access.is_loaded(feet, 9):
			break
	for x: int in range(-4, 4):
		for z: int in range(-7, 4):
			access.set_block(feet + Vector3i(x, -1, z), "dirt")
			for y: int in 5:
				access.remove(feet + Vector3i(x, y, z))
		for y: int in 3:
			access.set_block(feet + Vector3i(x, y, -4), "stone")
	player.global_position = Vector3(feet) + Vector3(0.5, 0.0, 0.5)
	player._place_head(player.global_position)
	player._build_mode.set_active(true, "gate")
	player._build_mode._process(0.0)
	player._build_mode.set_active(false)
	assert_vector(player._build_mode._origin).is_equal(feet + Vector3i(-2, 0, -4))
	var data: Dictionary = _gate_data.duplicate()
	data.erase("cost")
	var own: Building = BuildMode.place("gate", data, player._build_mode._origin, world._village, null, access, world.get_node("Buildings"), false)
	player.global_position = Vector3(feet) + Vector3(0.5, 0.05, 0.5)
	for i: int in 600:  # die Mauer verschwindet im Hintergrund, auf einem vollen Rechner dauert das
		await get_tree().physics_frame
		if not player.test_move(player.global_transform, Vector3.FORWARD * 5.5):
			break
	assert_float(await _push(player, Vector3.FORWARD) + feet.z).is_greater(4.5)

	player._interaction.world = access
	player.inventory.add("stone", 2)
	player.inventory.select(range(player.inventory.size()).filter(func(i: int) -> bool: return player.inventory.get_slot(i).get("item", "") == "stone")[0])
	var hints: Array[String] = []
	player._interaction.hint.connect(func(text: String) -> void: hints.append(text))
	player.rotation.y = -PI / 2.0  # steht links im Durchgang und sieht rechts neben sich auf den Boden
	player._head.rotation_degrees.x = -55.0
	for z: float in [-3.5, 0.5]:
		player.global_position = Vector3(feet) + Vector3(-0.5, 0.0, z)
		player._place_head(player.global_position)
		for i: int in 60:
			own.tick_gate(FRAME)
		player._interaction._place_selected()
	assert_array(hints).is_equal(["Hier steht schon etwas"])
	assert_bool(access.is_solid(feet + Vector3i(0, 0, -4))).is_false()
	assert_bool(access.is_solid(feet)).is_true()  # vor dem Tor geht es

	var enemy := Village.new(5)
	enemy.is_foe = true
	enemy.main_building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	enemy.research = Research.new(GameData.load_json(GameData.TECHS_PATH), GameData.load_json(GameData.AGES_PATH), items)
	enemy.research.age = 2
	enemy.research.researched["masonry"] = true
	enemy.add_stock("wood", 30)
	enemy.add_stock("stone", 40)
	var ai: AiVillage = auto_free(AiVillage.new())
	ai.configure(enemy, {"plan": [{"build": "gate"}], "think_seconds": 2.0}, world._buildings_data, {}, items)
	ai._world = access
	ai._root = world.get_node("Buildings")
	ai.center = Vector3(feet)
	ai.think()
	assert_int(enemy.buildings.size()).is_equal(1)
	var gate: Building = enemy.buildings[0]
	assert_str(gate.building_id).is_equal("gate")
	gate.add_work(15.0)
	assert_int(player.collision_mask & gate._passage.collision_layer).is_greater(0)
	assert_int(Building.mask_of(enemy) & gate._passage.collision_layer).is_equal(0)
	world.free()


func after() -> void:
	for file: String in DirAccess.get_files_at(SaveGame.dir) if SaveGame.dir != "user://saves" else PackedStringArray():
		DirAccess.remove_absolute(SaveGame.dir.path_join(file))
	SaveGame.dir = "user://saves"
	GameSession.slot = 0
	GameSession.mode_id = "normal"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
