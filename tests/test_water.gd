extends GdUnitTestSuite
## Der See: waten, graben am Ufer und unter dem Grund, Damm, Krater, Bauplatz, Fackel, und wo Sammler nicht graben.

const WORLD: PackedScene = preload("res://scenes/world.tscn")
const LAKE: Rect2i = Rect2i(-3, -7, 7, 4)  ## x und z ab der Figur, dahinter ist das Ufer

var _world: Node  ## eine ganze Welt mit Figur und einem kleinen See vor ihr
var _access: WorldAccess
var _feet: Vector3i  ## hier steht die Figur und schaut nach -z zum See, dazwischen sind drei Reihen Ufer


## In der Welt von früher gibt es keine Seen. Hier bekommt sie einen, so hoch wie der Boden, auf dem die Figur steht.
func before() -> void:
	SaveGame.dir = "user://test_water"
	GameSession.slot = 1
	GameSession.mode_id = "endless_peaceful"
	GameSession.load_save = false
	_world = WORLD.instantiate()
	add_child(_world)
	_world._player.set_physics_process(false)
	_access = _world._world_access
	_feet = Vector3i(_world._player.global_position.floor())
	for i: int in 600:  # das Gelände lädt im Hintergrund
		await get_tree().process_frame
		if _access.is_loaded(_feet, 12) and _access.is_visible_around(Vector3(_feet), 20.0):  # Treppen beginnen nur, wo der Boden schon trägt
			break
	_access.generator.water = _feet.y - 1


func after() -> void:
	_world.free()
	SaveGame.dir = "user://saves"
	GameSession.slot = 0
	GameSession.mode_id = "normal"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Jeder Test beginnt mit dem unberührten See: Wasser auf einem Grund aus Sand, ringsum drei Lagen Erde.
func before_test() -> void:
	for x: int in range(-7, 8):
		for z: int in range(-10, 7):
			for y: int in range(-4, 5):
				var block: String = "" if y >= 0 else "dirt"
				if y >= -2 and LAKE.has_point(Vector2i(x, z)):
					block = "" if y >= 0 else "water" if y == -1 else "sand"
				if not block.is_empty():
					_access.set_block(_feet + Vector3i(x, y, z), block)
				elif not _access.block_at(_feet + Vector3i(x, y, z)).is_empty():
					_access.remove(_feet + Vector3i(x, y, z))
	_stand(Vector3i.ZERO)


## Eine Zelle, gezählt ab den Füßen der Figur.
func _at(x: int, y: int, z: int) -> Vector3i:
	return _feet + Vector3i(x, y, z)


func _stand(offset: Vector3i, down: float = 0.0) -> void:
	var player: Player = _world._player
	player.global_position = Vector3(_feet + offset) + Vector3(0.5, 0.0, 0.5)
	player._place_head(player.global_position)
	player._head.rotation_degrees.x = -down


## Was beim Ausführen auf dem Bildschirm steht.
func _hint_of(action: Callable) -> String:
	var hints: Array[String] = [""]
	var note := func(text: String) -> void: hints.append(text)
	_world._player._interaction.hint.connect(note)
	action.call()
	_world._player._interaction.hint.disconnect(note)
	return hints[-1]


## Eine Wand aus Wasser oder Wasser über einem Loch darf nirgends stehen bleiben.
func _check_water_has_hold() -> void:
	for x: int in range(-7, 8):
		for z: int in range(-10, 7):
			var cell: Vector3i = _at(x, -1, z)
			if LAKE.has_point(Vector2i(x, z)):
				assert_bool(_access.is_water(cell)).override_failure_message("Wasser fehlt bei %s" % Vector2i(x, z)).is_true()
			if not _access.is_water(cell):
				continue
			assert_bool(_access.is_solid(cell + Vector3i.DOWN)).override_failure_message("Loch unter dem Wasser bei %s" % Vector2i(x, z)).is_true()
			for side: Vector3i in WorldAccess.SIDES:
				assert_bool(_access.block_at(cell + side).is_empty()).override_failure_message("Offene Seite bei %s" % Vector2i(x, z)).is_false()


func test_what_the_water_would_do() -> void:
	assert_array(_access.flood_of(_at(0, -1, -2))).is_empty()  # weiter weg vom Ufer
	assert_array(_access.flood_of(_at(0, -1, -3))).is_equal([_at(0, -1, -3)])
	assert_array(_access.flood_of(_at(0, 0, -3))).is_empty()  # über dem See
	assert_that(_access.flood_of(_at(0, -2, -5))).is_null()  # der Grund
	assert_array(_access.flood_of(_at(0, -3, -5))).is_empty()  # darunter bleibt der Grund als Decke
	_access.remove(_at(0, -1, -2))
	_access.remove(_at(1, -1, -2))
	assert_array(_access.flood_of(_at(0, -1, -3))).contains_exactly_in_any_order([_at(0, -1, -3), _at(0, -1, -2), _at(1, -1, -2)])
	_access.remove(_at(1, -2, -2))  # dort geht es tief hinunter
	assert_that(_access.flood_of(_at(0, -1, -3))).is_null()
	for case: Array in [[_at(0, -1, -2), false], [_at(0, -1, -3), true], [_at(0, -2, -5), true]]:
		assert_bool(_access.holds_water(case[0])).is_equal(case[1])


func test_a_big_pit_stays_dry() -> void:
	for x: int in range(-4, 5):
		for z: int in range(-2, 6):
			_access.remove(_at(x, -1, z))
	assert_that(_access.flood_of(_at(0, -1, -3))).is_null()  # 73 Zellen
	assert_str(_hint_of(_world._player._interaction._mine_step.bind(_at(0, -1, -3), 9.0))).is_equal("Hier würde Wasser einbrechen: Die Grube ist zu groß oder zu tief")


func test_water_follows_the_spade() -> void:
	_access.remove(_at(0, -1, -2))
	_access.place(_at(0, -1, -2), "torch")
	assert_dict(_world._lights.torches).contains_keys([_at(0, -1, -2)])
	_access.remove(_at(0, -1, -3))
	assert_bool(_access.is_water(_at(0, -1, -3)) and _access.is_water(_at(0, -1, -2))).is_true()
	assert_dict(_world._lights.torches).is_empty()  # ausgegangen
	_check_water_has_hold()


func test_a_dam_holds_until_it_is_gone() -> void:
	var cell: Vector3i = _at(0, -1, -4)
	_access.place(cell, "stone")
	assert_bool(_access.is_solid(cell)).is_true()
	_access.remove(_at(0, -1, -3))  # dahinter ist es jetzt trocken
	assert_str(_access.block_at(_at(0, -1, -3))).is_empty()
	_access.remove(cell)
	assert_bool(_access.is_water(cell) and _access.is_water(_at(0, -1, -3))).is_true()


## Man zielt durch das Wasser hindurch auf den Grund, aber der bleibt, von Hand und mit einer Fähigkeit.
func test_nobody_digs_through_the_bottom() -> void:
	var mining: BlockInteraction = _world._player._interaction
	_stand(Vector3i(0, 0, -3), 50.0)
	var bottom: Vector3i = mining.pointed_voxel().position
	assert_str(_access.block_at(bottom)).is_equal("sand")
	assert_str(_hint_of(mining._mine_step.bind(bottom, 9.0))).is_equal("Hier würde Wasser einbrechen")
	assert_str(mining.harvest_problem(bottom)).is_equal("Hier würde Wasser einbrechen")
	assert_str(_access.block_at(bottom)).is_equal("sand")
	assert_str(_hint_of(mining._mine_step.bind(_at(0, -1, -3), 9.0))).is_empty()  # am Ufer gräbt man, und das Wasser kommt
	assert_bool(_access.is_water(_at(0, -1, -3))).is_true()
	bottom = _at(0, -2, -3)  # darauf zeigt man jetzt, und die Maustaste ist noch gedrückt
	assert_str(_hint_of(mining._mine_step.bind(bottom, 0.1))).is_empty()
	mining._process(BlockInteraction.QUIET)
	assert_str(_hint_of(mining._mine_step.bind(bottom, 0.1))).is_equal("Hier würde Wasser einbrechen")


## Von unten sieht man das Wasser nicht, der See sähe leer aus. In einer trockenen Grube darf die Kamera so tief wie immer.
func test_the_outside_camera_stays_above_the_lake() -> void:
	var player: Player = _world._player
	player._set_third_person(true)
	for up: float in [0.0, 12.0, 20.0, 50.0, 85.0]:
		_stand(Vector3i(3, -1, -5), -up)
		player.rotation.y = -PI / 2.0  # vor ihr das Ufer, hinter ihr der ganze See
		player._put_at(player.global_position)
		var above: float = player._camera.global_position.y - _at(0, -1, -5).y - float(_access.blocks["water"]["height"])
		assert_float(above).override_failure_message("%d Grad: %.2f über dem Wasser" % [up, above]).is_greater(0.1)
	assert_float(player._spring_arm.spring_length).is_less(1.0)
	_access.remove(_at(0, -1, 1))
	_stand(Vector3i(0, 0, 0), -50.0)
	player.rotation.y = 0.0
	player._put_at(player.global_position)
	assert_float(player._spring_arm.spring_length).is_equal(Player.THIRD_PERSON_DISTANCE)
	player._set_third_person(false)


func test_a_crater_at_the_shore() -> void:
	for at: Vector3 in [Vector3(0.5, -0.5, -2.5), Vector3(0.5, -1.0, -5.5), Vector3(-3.5, -1.5, -4.5)]:
		Explosion.blast(Vector3(_feet) + at, 0.0, {"crater": 2.6}, null, _access, _world._village)
	assert_int(range(-7, 8).filter(func(x: int) -> bool: return _access.is_water(_at(x, -1, -3))).size()).is_greater(0)  # er läuft voll
	_check_water_has_hold()
	for x: int in range(-7, 8):
		for z: int in range(-9, -1):
			for deep: int in [-3, -4]:
				if _access.is_water(_at(x, -1, z)):
					assert_bool(_access.is_solid(_at(x, deep, z))).override_failure_message("Hohl unter dem See bei %d, %d" % [x, z]).is_true()


func test_no_house_and_no_torch_in_the_lake() -> void:
	var size := Vector3i(3, 3, 3)
	for case: Array in [[_at(-1, -1, -6), "im See"], [_at(-1, 0, -6), "darauf"], [_at(-1, 0, -3), "gleich daneben"]]:
		assert_str(BuildMode.site_problem(case[0], size, _world._village, _access)).override_failure_message(case[1]).is_equal("Im Wasser kann man nicht bauen")
	assert_str(BuildMode.site_problem(_at(-1, 0, -2), size, _world._village, _access)).is_empty()
	assert_str(BuildMode.site_problem(_at(-1, 6, -6), size, _world._village, _access)).is_empty()  # hoch darüber
	var player: Player = _world._player
	player.inventory.add("torch", 1)
	player.inventory.select(range(player.inventory.size()).filter(func(i: int) -> bool: return player.inventory.get_slot(i).get("item", "") == "torch")[0])
	_stand(Vector3i(0, 0, -3), 50.0)
	assert_str(_hint_of(player._interaction._place_selected)).is_equal("Im Wasser geht das Licht aus")
	assert_dict(_world._lights.torches).is_empty()
	assert_int(player.inventory.count("torch")).is_equal(1)
	player.inventory.remove_item("torch", 1)


## Figur und Leute, auch im Sprung. Auf einem Damm geht es wieder im vollen Tempo.
func test_everyone_wades() -> void:
	var slow: float = _access.blocks["water"]["speed"]
	assert_float(slow).is_between(0.5, 0.9)
	var unit: Villager = _world._add_unit(_world._village, "gatherer", "", Vector3(_at(0, 0, 0)))
	unit.set_physics_process(false)
	var full: float = unit._walk_speed()
	for case: Array in [[Vector3(0, -1, -5), slow], [Vector3(0, 0.2, -5), slow], [Vector3(0, 0, -3), 1.0], [Vector3(0, 1.2, -5), 1.0]]:
		var at: Vector3 = Vector3(_feet) + case[0] + Vector3(0.5, 0.0, 0.5)
		assert_float(_access.wading(at)).override_failure_message(str(case)).is_equal(case[1])
		unit.global_position = at
		assert_float(unit._walk_speed()).is_equal_approx(full * case[1], 0.001)
	_access.place(_at(0, -1, -5), "dirt")
	assert_float(_access.wading(Vector3(_at(0, 0, -5)))).is_equal(1.0)
	_world._village.units.erase(unit)
	unit.free()


## Weder an einem Vorkommen noch mit einer Treppe. Was er schon anfing, gibt er auf.
func test_gatherers_keep_away_from_the_lake() -> void:
	var unit: Villager = _world._add_unit(_world._village, "gatherer", "", Vector3(_at(0, 0, 0)) + Vector3(0.5, 0.0, 0.5))
	unit.set_physics_process(false)
	for case: Array in [[_at(0, -1, -3), true], [_at(0, -2, -5), true], [_at(0, -4, -5), true], [_at(0, -1, -1), false]]:
		assert_bool(unit._deposit_blocked(case[0])).override_failure_message(str(case[0] - _feet)).is_equal(case[1])
	unit._work_center = Vector3(_at(0, 0, 2))
	unit._has_work_center = true
	var directions: Array[Vector3i] = []
	for i: int in 3:
		assert_bool(unit._start_quarry()).is_true()
		directions.append(unit._quarry_direction)
		unit._quarry_step = 0
	assert_array(directions).not_contains([Vector3i(0, 0, -1)])  # dort liegt der See
	assert_array(directions).is_not_empty()
	unit._target = _at(0, -2, -5)
	unit._method = "quarry"
	unit._quarry_step = 2
	unit._begin_mining(unit._target, Villager.State.WALK)
	unit._mine(9.0)
	assert_str(_access.block_at(unit._target)).is_equal("sand")
	assert_int(unit._quarry_step).is_equal(0)  # neue Treppe
	_world._village.units.erase(unit)
	unit.free()
