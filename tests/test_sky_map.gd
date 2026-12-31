extends GdUnitTestSuite
## Dunkel unter der Erde: Wie hell ist es wo? Nachgestellte Welt, flach, oberster Block bei y = -1. Tief unten bleiben 17 % (mittags).

const CAVE: float = 0.17
const BLOCKS: Dictionary = {"stone": {}, "log": {"plant": true}, "glass": {"material": "glass"}}


class FlatLand extends WorldGenerator:
	func get_height(_x: int, _z: int) -> int:
		return -1


class DugWorld extends WorldAccess:
	var cells: Dictionary = {}  ## Ort -> Block, "" = weggegraben. Alles andere ist gewachsen: unten Stein, oben Luft
	var loaded: bool = true

	func _init(terrain: VoxelTerrain) -> void:
		super(terrain, null, BLOCKS, FlatLand.new())

	func block_at(pos: Vector3i) -> String:
		return cells.get(pos, "stone" if pos.y < 0 else "") if loaded else ""

	func is_area_loaded(_area: AABB) -> bool:
		return loaded

	func put(pos: Vector3i, block: String) -> void:
		cells[pos] = block
		saved_sections[Vector3i((Vector3(pos) / SECTION).floor())] = true
		changed.emit(pos)

	func dig(from: Vector3i, to: Vector3i) -> void:
		for x: int in range(from.x, to.x + 1):
			for y: int in range(from.y, to.y + 1):
				for z: int in range(from.z, to.z + 1):
					put(Vector3i(x, y, z), "")


func _world() -> DugWorld:
	return DugWorld.new(auto_free(VoxelTerrain.new()))


## Das Bild von oben, fertig gerechnet, mit der Kamera bei (0, 0).
func _map(world: WorldAccess) -> SkyMap:
	if get_viewport().get_camera_3d() == null:
		var camera: Camera3D = auto_free(Camera3D.new())
		add_child(camera)
		camera.make_current()
	var map: SkyMap = auto_free(SkyMap.new())
	map.setup(world)
	add_child(map)
	_settle(map)
	return map


func _settle(map: SkyMap) -> void:
	for i: int in 200:
		map._process(1.0)
	assert_bool(map._stale.is_empty() and map._changed.is_empty()).is_true()


func _light(map: SkyMap, x: float, y: float, z: float) -> float:
	return lerpf(CAVE, 1.0, map.openness(Vector3(x, y, z)))


## Der größte Unterschied zwischen zwei Punkten, die 1/50 Block auseinander liegen.
func _jump(map: SkyMap, from: Vector3, to: Vector3) -> float:
	var steps: int = ceili(from.distance_to(to) * 50.0)
	var result: float = 0.0
	for i: int in steps:
		result = maxf(result, absf(map.openness(from.lerp(to, float(i) / steps)) - map.openness(from.lerp(to, float(i + 1) / steps))) * (1.0 - CAVE))
	return result


## So graben die Leute: jede Stufe drei Blöcke hoch, ab der vierten bleibt der Boden darüber zu.
func test_stairs_get_dark_behind_the_entrance() -> void:
	var world: DugWorld = _world()
	for step: int in range(1, 17):
		world.dig(Vector3i(step - 1, -step, 0), Vector3i(step - 1, -step + 2, 0))
	var map: SkyMap = _map(world)
	for lit: Array in [[1, 1.0], [3, 1.0], [4, 1.0], [6, 0.67], [9, CAVE], [12, CAVE], [16, CAVE]]:
		assert_float(_light(map, lit[0] - 0.5, -lit[0] + 0.01, 0.5)).override_failure_message("Stufe %d" % lit[0]).is_equal_approx(lit[1], 0.01)
	assert_float(_light(map, 40.5, -5.0, 0.5)).is_equal(1.0)  # wo niemand gegraben hat, sieht auch niemand hin


## Die Lampe der Figur geht schon im engen Einstieg an, wo über ihr noch Himmel ist. In eine weite Grube scheint er hinein.
func test_it_is_gloomy_from_the_second_step_on() -> void:
	var world: DugWorld = _world()
	for step: int in range(1, 17):
		world.dig(Vector3i(step - 1, -step, 0), Vector3i(step - 1, -step + 2, 0))
	world.dig(Vector3i(-20, -6, -20), Vector3i(-12, -1, -12))
	world.dig(Vector3i(-30, -1, 20), Vector3i(-30, -1, 20))
	var map: SkyMap = _map(world)
	for step: int in range(0, 17):
		assert_float(map.gloom(Vector3(step - 0.5, -step + 1.6, 0.5))).override_failure_message("Stufe %d" % step).is_equal_approx(1.0 if step > 1 else 0.0, 0.05)
	assert_float(map.gloom(Vector3(-15.5, -4.4, -15.5))).is_equal(0.0)  # mitten in der Grube
	assert_float(map.gloom(Vector3(-29.5, 0.6, 20.5))).is_equal(0.0)  # nur bis zu den Knien im Boden


func test_an_open_pit_is_outside_and_a_tunnel_from_it_is_not() -> void:
	var world: DugWorld = _world()
	world.dig(Vector3i(0, -8, 0), Vector3i(4, -1, 4))
	world.dig(Vector3i(5, -8, 2), Vector3i(14, -7, 2))
	world.dig(Vector3i(-3, -20, 2), Vector3i(8, -19, 2))
	var map: SkyMap = _map(world)
	assert_float(_light(map, 2.5, -7.99, 2.5)).is_equal(1.0)
	assert_float(_light(map, 0.05, -7.99, 2.5)).is_equal(1.0)
	assert_float(_light(map, 0.01, -4.0, 2.5)).is_equal(1.0)
	for lit: Array in [[1, 1.0], [3, 0.67], [6, CAVE], [9, CAVE]]:
		assert_float(_light(map, 4.5 + lit[0], -7.99, 2.5)).override_failure_message("Block %d im Gang" % lit[0]).is_equal_approx(lit[1], 0.01)
	for x: int in range(-3, 9):  # der Gang zwölf Blöcke tiefer hat nichts von der Grube über ihm
		assert_float(_light(map, x + 0.5, -20.0, 2.5)).is_equal_approx(CAVE, 0.01)


func test_a_room_has_no_hard_edges() -> void:
	var world: DugWorld = _world()
	world.dig(Vector3i(0, -4, 0), Vector3i(0, -1, 0))
	world.dig(Vector3i(-7, -4, -7), Vector3i(7, -2, 7))
	var map: SkyMap = _map(world)
	assert_float(_light(map, 0.5, -3.99, 0.5)).is_equal(1.0)
	assert_float(_light(map, 6.6, -3.99, 0.5)).is_equal_approx(CAVE, 0.01)
	assert_float(_jump(map, Vector3(-6.0, -3.99, 2.3), Vector3(6.0, -3.99, 2.3))).is_less(0.02)
	assert_float(_jump(map, Vector3(-5.0, -3.99, -4.0), Vector3(5.0, -3.99, 3.0))).is_less(0.02)
	# Kacheln rechnen einzeln: Auch wo zwei aneinanderstoßen (x = 0 und z = 0), passt es
	assert_float(_jump(map, Vector3(-1.5, -3.99, -1.5), Vector3(1.5, -3.99, 1.6))).is_less(0.02)


func test_a_block_on_top_closes_the_hole_and_a_roof_does_not() -> void:
	var world: DugWorld = _world()
	world.dig(Vector3i(8, -5, 8), Vector3i(8, -1, 8))
	var map: SkyMap = _map(world)
	assert_float(_light(map, 8.5, -4.9, 8.5)).is_equal(1.0)
	world.put(Vector3i(8, 2, 8), "stone")  # Hüttendach
	world.put(Vector3i(8, 0, 9), "log")
	_settle(map)
	assert_float(_light(map, 8.5, -4.9, 8.5)).is_equal(1.0)
	assert_float(_light(map, 8.5, 0.5, 9.5)).is_equal(1.0)
	world.put(Vector3i(8, -1, 8), "stone")
	_settle(map)
	assert_float(_light(map, 8.5, -4.9, 8.5)).is_equal_approx(CAVE, 0.001)
	world.put(Vector3i(8, -1, 8), "glass")  # durch ein Fenster im Boden fällt Licht
	_settle(map)
	assert_float(_light(map, 8.5, -4.9, 8.5)).is_equal(1.0)
	world.put(Vector3i(8, -1, 8), "")
	_settle(map)
	assert_float(_light(map, 8.5, -4.9, 8.5)).is_equal(1.0)


## Eine neue Öffnung in der Ecke einer Kachel leuchtet auch in die Kacheln daneben.
func test_a_new_opening_lights_the_tiles_around_it() -> void:
	var world: DugWorld = _world()
	world.dig(Vector3i(8, -5, 8), Vector3i(24, -4, 24))
	var map: SkyMap = _map(world)
	assert_float(_light(map, 16.5, -4.9, 16.5)).is_equal_approx(CAVE, 0.001)
	world.dig(Vector3i(15, -3, 15), Vector3i(15, -1, 15))
	_settle(map)
	for place: Vector2 in [Vector2(15.5, 16.5), Vector2(16.5, 15.5), Vector2(16.5, 16.5)]:
		assert_float(_light(map, place.x, -4.9, place.y)).is_greater(0.9)


func test_a_loaded_world_gets_the_same_picture() -> void:
	var world: DugWorld = _world()
	world.dig(Vector3i(-20, -8, 3), Vector3i(-16, -1, 7))
	world.dig(Vector3i(-15, -8, 5), Vector3i(20, -7, 5))
	var dug: SkyMap = _map(world)
	world.loaded = false
	var loaded: SkyMap = _map(world)
	assert_dict(loaded._tiles).is_empty()  # erst muss das Gelände da sein, sonst sähe alles aus wie aufgegraben
	world.loaded = true
	_settle(loaded)
	assert_bool(loaded._unread.is_empty()).is_true()
	assert_bool(loaded._image.get_data() == dug._image.get_data()).is_true()
	assert_float(_light(loaded, -17.5, -7.9, 5.5)).is_equal(1.0)
	assert_float(_light(loaded, 0.5, -7.9, 5.5)).is_equal_approx(CAVE, 0.001)


## So tief unten, dass das Land darüber nach dem Laden nicht da ist, bleibt es trotzdem dunkel.
func test_deep_down_it_is_dark_before_the_land_above_is_there() -> void:
	var world: DugWorld = _world()
	world.dig(Vector3i(0, -60, 0), Vector3i(5, -58, 5))
	world.loaded = false
	var map: SkyMap = _map(world)
	var deep := Vector3(2.5, -58.5, 2.5)
	assert_array([map.openness(deep), map.openness(Vector3(2.5, 3.0, 2.5))]).is_equal([0.0, 1.0])
	assert_array([map.depth(deep), map.depth(Vector3(2.5, 3.0, 2.5))]).is_equal([58.5, 0.0])


## Steht auf dem obersten gewachsenen Block noch einer, ist der Boden dort aufgeschüttet: Die Karte darf da keine Geländestufe mehr zeichnen. Bäume
## zählen nicht, und was in der Luft hängt, auch nicht.
func test_it_knows_where_someone_filled_up_the_ground() -> void:
	var world: DugWorld = _world()
	var map: SkyMap = _map(world)
	var heights := func(picture: SkyMap) -> Array: return [3, 4, 5].map(func(x: int) -> float: return picture._image.get_pixelv(Vector2i(x, 3) - picture._corner).a)
	world.put(Vector3i(3, 1, 3), "stone")
	world.put(Vector3i(5, 0, 3), "log")
	_settle(map)
	assert_array(heights.call(map)).is_equal([SkyMap.NOT_RAISED, SkyMap.NOT_RAISED, SkyMap.NOT_RAISED])
	world.put(Vector3i(3, 0, 3), "stone")
	_settle(map)
	assert_array(heights.call(map)).is_equal([2.0, SkyMap.NOT_RAISED, SkyMap.NOT_RAISED])
	assert_array(heights.call(_map(world))).is_equal([2.0, SkyMap.NOT_RAISED, SkyMap.NOT_RAISED])  # ebenso nach dem Laden
	world.put(Vector3i(3, 1, 3), "")
	_settle(map)
	assert_array(heights.call(map)).is_equal([1.0, SkyMap.NOT_RAISED, SkyMap.NOT_RAISED])
	world.put(Vector3i(3, 0, 3), "")
	_settle(map)
	assert_array(heights.call(map)).is_equal([SkyMap.NOT_RAISED, SkyMap.NOT_RAISED, SkyMap.NOT_RAISED])


## Das Bild folgt der Kamera, was außerhalb liegt, kommt beim Zurückkehren wieder.
func test_the_picture_follows_the_camera() -> void:
	var world: DugWorld = _world()
	world.dig(Vector3i(0, -5, 0), Vector3i(9, -4, 0))
	var map: SkyMap = _map(world)
	var camera: Camera3D = get_viewport().get_camera_3d()
	assert_float(_light(map, 5.5, -4.9, 0.5)).is_equal_approx(CAVE, 0.001)
	camera.global_position.x = 1000.0
	_settle(map)
	assert_float(_light(map, 5.5, -4.9, 0.5)).is_equal(1.0)
	world.dig(Vector3i(1000, -5, 0), Vector3i(1009, -4, 0))
	_settle(map)
	assert_float(_light(map, 1005.5, -4.9, 0.5)).is_equal_approx(CAVE, 0.001)
	camera.global_position.x = 0.0
	_settle(map)
	assert_float(_light(map, 5.5, -4.9, 0.5)).is_equal_approx(CAVE, 0.001)


## Wer weit weg gräbt, kostet keine Rechenzeit: Seine Kachel kommt erst dran, wenn das Bild dorthin gezogen ist.
func test_far_away_nothing_is_drawn() -> void:
	var world: DugWorld = _world()
	var map: SkyMap = _map(world)
	world.dig(Vector3i(400, -5, 0), Vector3i(409, -4, 0))
	for i: int in 20:
		map._process(1.0)
	assert_array([map._tiles.is_empty(), map._stale.has(Vector2i(25, 0))]).is_equal([true, true])
	get_viewport().get_camera_3d().global_position.x = 400.0
	_settle(map)
	assert_float(_light(map, 405.5, -4.9, 0.5)).is_equal_approx(CAVE, 0.001)
