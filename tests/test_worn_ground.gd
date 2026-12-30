extends GdUnitTestSuite
## Festgetretene Erde: ein Ring um jedes fertige Haus, Trampelpfade, wo oft jemand geht. Nur Farbe, kein Block ändert sich.

const BLOCKS: Dictionary = {"grass": {"worn": "trodden"}, "planks": {}}

var _walkers: Array[Node3D] = []
var _houses: Array[Building] = []


## Wiese bis y = -1, ab x = 50 liegen Bretter.
class Meadow extends WorldAccess:
	func _init(terrain: VoxelTerrain) -> void:
		super(terrain, null, BLOCKS, null)

	func block_at(pos: Vector3i) -> String:
		return "" if pos.y >= 0 else "grass" if pos.x < 50 else "planks"


func before_test() -> void:
	_walkers = []
	_houses = []


func _ground(saved: PackedInt32Array = []) -> WornGround:
	if get_viewport().get_camera_3d() == null:
		var camera: Camera3D = auto_free(Camera3D.new())
		add_child(camera)
		camera.make_current()
	var ground: WornGround = auto_free(WornGround.new())
	ground.setup(Meadow.new(auto_free(VoxelTerrain.new())), func() -> Array[Node3D]: return _walkers, func() -> Array[Building]: return _houses, saved)
	add_child(ground)
	ground.set_process(false)  # die Tests lassen die Zeit selbst laufen
	return ground


func _walk(ground: WornGround, from: Vector3, to: Vector3, times: int) -> void:
	var walker: Node3D = auto_free(Node3D.new())
	add_child(walker)
	_walkers = [walker]
	for time: int in times:
		for step: int in roundi(from.distance_to(to)) + 1:
			walker.position = from.move_toward(to, step)
			_second(ground)


## Eine Sekunde: In ihr kommt jeder einmal dran.
func _second(ground: WornGround) -> void:
	for turn: int in WornGround.TURNS:
		ground._process(1.0 / WornGround.TURNS)


func _house(id: String, corner: Vector3i, turn: int = 0) -> Building:
	var house: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	house.setup(id, GameData.load_json(GameData.BUILDINGS_PATH)[id], corner, false, null, turn)
	_houses.append(house)
	return house


func test_where_many_walk_the_ground_goes_bare() -> void:
	var ground: WornGround = _ground()
	_walk(ground, Vector3(0.5, 0, 0.5), Vector3(9.5, 0, 0.5), 1)
	assert_float(ground.wear(Vector2i(5, 0))).is_between(0.03, 0.10)  # einmal: nichts zu sehen
	_walk(ground, Vector3(0.5, 0, 0.5), Vector3(9.5, 0, 0.5), 20)
	assert_float(ground.wear(Vector2i(5, 0))).is_greater(0.6)
	assert_float(ground.wear(Vector2i(5, 1))).is_between(0.2, 0.5)  # daneben liegt erst das Gras
	assert_float(ground.wear(Vector2i(5, 3))).is_equal(0.0)


func test_a_crowd_does_not_turn_everything_to_earth() -> void:
	var ground: WornGround = _ground()
	for i: int in 80:
		var walker: Node3D = auto_free(Node3D.new())
		walker.position = Vector3(i + 0.5, 50, 0.5)  # alle in der Luft …
		add_child(walker)
		_walkers.append(walker)
	_walkers[0].position = Vector3(0.5, 0, 0.5)  # … bis auf einen
	_second(ground)
	assert_float(ground.wear(Vector2i(0, 0))).is_equal_approx(WornGround.STEP / 4.0, 0.001)


func test_only_steps_on_natural_ground_count() -> void:
	var ground: WornGround = _ground()
	_walk(ground, Vector3(60.5, 0, 0.5), Vector3(65.5, 0, 0.5), 5)  # auf Brettern
	_walk(ground, Vector3(0.5, 7, 0.5), Vector3(5.5, 7, 0.5), 5)  # in der Luft
	_walk(ground, Vector3(9.5, 0, 9.5), Vector3(9.5, 0, 9.5), 50)  # wer steht, tritt nichts aus
	assert_float(ground.wear(Vector2i(63, 0))).is_equal(0.0)
	assert_float(ground.wear(Vector2i(3, 0))).is_equal(0.0)
	assert_float(ground.wear(Vector2i(9, 9))).is_less(0.05)


func test_a_path_nobody_uses_grows_over() -> void:
	var ground: WornGround = _ground([4, 4, 255, -3, 7, 51])
	assert_float(ground.wear(Vector2i(4, 4))).is_equal(1.0)
	for second: int in 720:
		ground._process(1.0)
	assert_float(ground.wear(Vector2i(4, 4))).is_between(0.4, 0.6)
	for second: int in 6000:
		ground._process(1.0)
	assert_float(ground.wear(Vector2i(4, 4))).is_equal(0.0)
	assert_array(ground.save_state()).is_empty()


func test_paths_come_back_from_the_save() -> void:
	var saved := PackedInt32Array([4, 4, 255, -3, 7, 51])
	assert_array(_ground(saved).save_state()).is_equal(saved)
	assert_array(_ground().save_state()).is_empty()  # Stände von früher haben keine
	assert_array(_ground([4, 4, 20]).save_state()).is_empty()  # so schwach sieht man es nicht


func test_every_finished_house_stands_on_worn_ground() -> void:
	var ground: WornGround = _ground()
	var hut: Building = _house("hut", Vector3i(10, 0, 20))  # 3×3
	hut.progress = 0.5
	_second(ground)
	assert_float(ground.wear(Vector2i(9, 21))).is_equal(0.0)  # eine Baustelle noch nicht
	hut.progress = 1.0
	_second(ground)
	for beside: Vector2i in [Vector2i(9, 21), Vector2i(13, 21), Vector2i(11, 19), Vector2i(11, 23), Vector2i(11, 21)]:
		assert_float(ground.wear(beside)).is_greater(0.9)
	assert_float(ground.wear(Vector2i(8, 21))).is_between(0.3, 0.7)
	assert_float(ground.wear(Vector2i(6, 21))).is_equal(0.0)
	assert_float(ground.wear(Vector2i(11, 24))).is_greater(ground.wear(Vector2i(11, 18)))  # vor der Tür mehr
	assert_array(ground.save_state()).is_empty()  # steht das Haus, ergibt sich der Ring von selbst
	_houses.clear()  # gefallen
	_second(ground)
	assert_float(ground.wear(Vector2i(9, 21))).is_greater(0.9)
	for second: int in 720:
		ground._process(1.0)
	assert_float(ground.wear(Vector2i(9, 21))).is_between(0.4, 0.6)


func test_the_door_turns_with_the_house() -> void:
	var ground: WornGround = _ground()
	_house("hut", Vector3i(10, 0, 20), 1)
	_second(ground)
	assert_float(ground.wear(Vector2i(14, 21))).is_greater(ground.wear(Vector2i(8, 21)))


## Der Shader liest das Bild: je Blocksäule ein Punkt, rundum leer, neu höchstens einmal je Sekunde.
func test_the_picture_shows_it() -> void:
	var ground: WornGround = _ground([4, 4, 255])
	ground._process(0.01)
	var at := func(column: Vector2i) -> float: return ground._image.get_pixelv(column - ground._corner).r
	assert_float(at.call(Vector2i(4, 4))).is_equal(1.0)
	assert_float(at.call(Vector2i(5, 4))).is_equal(0.0)
	_second(ground)
	_walk(ground, Vector3(0.5, 0, 0.5), Vector3(3.5, 0, 0.5), 1)
	assert_float(at.call(Vector2i(2, 0))).is_equal_approx(ground.wear(Vector2i(2, 0)), 0.01)
	var edge: Vector2i = ground._corner
	ground._tread(edge, 1.0)
	assert_float(at.call(edge)).is_equal(0.0)
	ground._show_around(edge - Vector2i(WornGround.TILE, 0))  # die Kamera zieht weiter
	assert_float(at.call(Vector2i(4, 4))).is_equal(1.0)
	assert_float(at.call(edge)).is_equal(0.0)
