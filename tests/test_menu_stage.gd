extends GdUnitTestSuite
## Das Dorf hinter dem Startbildschirm (MenuStage) und seine Zusammenstellung in data/menu.json. Gezeichnet wird hier nichts.

var _stage: MenuStage


func before_test() -> void:
	_stage = auto_free(MenuStage.new()) as MenuStage
	add_child(_stage)


func after_test() -> void:
	MenuStage._halted = false


func _build() -> void:
	for i: int in 2000:
		if _stage._steps.is_empty():
			break
		await get_tree().process_frame
	assert_array(_stage._steps).is_empty()


func test_the_data_names_only_what_exists() -> void:
	for entry: Dictionary in _stage._data["buildings"]:
		var id: String = entry["id"]
		assert_dict(_stage._buildings).contains_keys([id])
		for part: Dictionary in _stage._buildings[id]["model"]:
			assert_bool(ResourceLoader.exists(Building.PART_DIR + part["part"] + ".glb")).override_failure_message(id + " hat kein Modell").is_true()
	for entry: Dictionary in _stage._data["people"]:
		var id: String = entry["unit"]
		assert_dict(_stage._units).contains_keys([id])
		var figure := auto_free(Figure.create(_stage._units[id]["model"], 1.7, Color.WHITE)) as Figure
		assert_object(figure).override_failure_message(id + " hat kein Modell").is_not_null()
		assert_bool(entry.has("to") or figure._animations.has_animation(entry["show"])).override_failure_message(
			"%s kann „%s“ nicht" % [id, entry.get("show")]).is_true()


func test_the_village_stands_on_flat_ground() -> void:
	await _build()
	var ground: MeshInstance3D = _stage._stage.get_node("Ground")
	assert_int(ground.mesh.get_faces().size() / 3).is_greater(10000)
	var middle: Array = Array(ground.mesh.get_faces()).filter(func(point: Vector3) -> bool: return Vector2(point.x - 64.0, point.z - 64.0).length() < 12.0)
	assert_int(middle.size()).is_greater(100)
	for point: Vector3 in middle:
		assert_float(point.y + ground.position.y).is_equal(0.0)
	var models: Array = _stage._stage.get_children().filter(func(node: Node) -> bool: return node.get_class() == "Node3D")
	assert_int(models.size()).is_equal(_stage._data["buildings"].size() + _stage._data["people"].size())


func test_the_ground_around_the_houses_is_worn() -> void:
	await _build()
	var worn: Image = (BlockLibrary._material.get_shader_parameter("tracks") as Texture2D).get_image()
	for entry: Dictionary in _stage._data["buildings"]:
		assert_float(worn.get_pixel(floori(entry["at"][0]) + 32, floori(entry["at"][1]) + 32).r).override_failure_message(entry["id"]).is_equal(1.0)
	assert_float(worn.get_pixel(0, 0).r).is_equal(0.0)


## Rundum ist zwischen Kamera und Dorf nichts, auch kein Hügel und kein Baum.
func test_nothing_stands_in_front_of_the_camera() -> void:
	await _build()
	var trees: Dictionary[Vector3, float] = {}  # Mitte des Stamms, y = oberes Ende der Krone -> ihre halbe Breite
	for x: int in range(-8, 9):
		for z: int in range(-8, 9):
			var tree: Dictionary = _stage._ground.tree_in_cell(_stage._ground.center.x / 8 + x, _stage._ground.center.y / 8 + z)
			if not tree.is_empty():
				var reach: Vector2i = (tree["high"] as Vector2i).max(-(tree["low"] as Vector2i))
				trees[_here(tree["base"]) + Vector3(0.5, tree["top"] + 1.0, 0.5)] = maxi(reach.x, reach.y) + 0.5
	assert_int(trees.size()).is_greater(100)
	for degrees: int in range(0, 360, 3):
		_stage._time = degrees / 360.0 * float(_stage._data["camera"]["seconds"])
		_stage._move(0.0)
		var eye: Vector3 = _stage._camera.get_camera_transform().origin
		var spot: Vector3 = eye
		var village := Vector3(0.0, _stage._data["camera"]["look_up"], 0.0)
		while spot.distance_to(village) > 8.0:
			var there: Vector3i = Vector3i(spot.floor()) + Vector3i(_stage._ground.center.x, 0, _stage._ground.center.y)
			var top: float = _here(Vector3i(there.x, _stage._ground.get_height(there.x, there.z) + 1, there.z)).y
			for tree: Vector3 in trees:
				if maxf(absf(tree.x - spot.x), absf(tree.z - spot.z)) < trees[tree] + 0.5:
					top = maxf(top, tree.y)
			assert_float(spot.y).override_failure_message("Bei %d Grad verdeckt etwas das Dorf, %s" % [degrees, spot]).is_greater(top)
			spot = spot.move_toward(village, 0.5)


## Ein Ort im Gelände in den Maßen der Bühne.
func _here(place: Vector3i) -> Vector3:
	return Vector3(place) - Vector3(_stage._ground.center.x, float(_stage._data["level"]) + 1.0, _stage._ground.center.y)


func test_people_walk_to_and_fro() -> void:
	await _build()
	var walker: Figure = _stage._people.keys().filter(func(figure: Figure) -> bool: return _stage._people[figure].has("to"))[0]
	var from: Vector3 = MenuStage._spot(_stage._people[walker]["at"])
	var to: Vector3 = MenuStage._spot(_stage._people[walker]["to"])
	var lap: float = from.distance_to(to) / MenuStage.PACE + MenuStage.REST
	for case: Array in [[0.0, from, to], [lap - MenuStage.REST, to, to], [lap - 0.1, to, from], [lap, to, from], [2.0 * lap - MenuStage.REST, from, from]]:
		_stage._time = case[0] + 0.001
		_stage._move(0.0)
		assert_vector(walker.position).is_equal_approx(case[1], Vector3.ONE * 0.01)
		if case[1] != case[2]:
			assert_float((-walker.global_basis.z).dot((case[2] as Vector3).direction_to(case[1]))).is_less(-0.99)  # er schaut dorthin, wohin er geht


## Hält das Bild an, wenn der PC nicht mitkommt, aber nicht wegen eines einzigen Hängers.
func test_a_slow_pc_gets_a_still_picture() -> void:
	await _build()
	_stage._watch(9.0)
	for i: int in 200:
		_stage._watch(0.1)  # vor der zweiten Sekunde wird nicht gemessen
	assert_bool(_stage._moves()).is_true()
	_stage._time = MenuStage.WATCH_FROM
	for i: int in 200:
		_stage._watch(9.0 if i % 60 == 0 else 1.0 / 30.0)
	assert_bool(_stage._moves()).is_true()
	for i: int in 60:
		_stage._watch(0.05)
	assert_bool(_stage._moves()).is_false()
	assert_int(_stage._stage.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	_stage.running = true  # auch nicht mehr, wenn man auf die erste Seite zurückkommt
	assert_bool(_stage._moves()).is_false()
