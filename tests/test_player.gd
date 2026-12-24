extends GdUnitTestSuite
## Figur: Kamera und Blick zwischen den Rechenschritten.

const PLAYER: PackedScene = preload("res://scenes/player.tscn")


## Gezeichnet wird auf schnellen Bildschirmen öfter als gerechnet. Die Kamera gleitet dazwischen mit, der Blick wartet nicht,
## und an einen anderen Ort gestellt gleitet sie nicht quer durchs Bild dorthin.
func test_camera_glides_between_steps_but_looks_at_once() -> void:
	var player: Player = auto_free(PLAYER.instantiate())
	add_child(player)
	player.set_physics_process(false)  # hier bewegt der Test sie: jeden Rechenschritt einen Block weiter
	var walk := func() -> void: player.global_position.x += 1.0
	get_tree().physics_frame.connect(walk)
	var camera: Camera3D = player.get_node("Head/ShoulderArm/SpringArm3D/Camera3D")
	var between: int = 0
	for i: int in 200:
		await get_tree().process_frame
		await get_tree().process_frame  # das Signal kommt, bevor die Figur ihren Kopf hinstellt
		between += int(absf(camera.global_position.x - roundf(camera.global_position.x)) > 0.02)
	assert_int(between).is_greater(100)
	player.rotation.y = 1.0
	player._process(0.0)
	assert_float(camera.global_rotation.y).is_equal_approx(1.0, 0.001)
	get_tree().physics_frame.disconnect(walk)
	player.rotation.y = 2.0
	player._put_at(Vector3(0, 200, 0))
	assert_vector(camera.global_position).is_equal_approx(Vector3(0, 201.6, 0), Vector3.ONE * 0.01)  # schon im ersten Bild nach dem Laden
	assert_float(camera.global_rotation.y).is_equal_approx(2.0, 0.001)
	for i: int in 20:
		await get_tree().process_frame
		await get_tree().process_frame
		assert_float(camera.global_position.y).is_equal_approx(201.6, 0.01)


## Außensicht mit einer Wand im Rücken: Die Kamera klebt an ihr. Geht die Figur weiter, darf sie nicht vor und zurück springen.
func test_camera_does_not_shake_at_a_wall() -> void:
	var player: Player = auto_free(PLAYER.instantiate())
	add_child(player)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE  # die Figur fängt die Maus ein; andere Tests brauchen sie frei
	player.village = Village.new(5)
	player.hero = Hero.new(GameData.load_json(GameData.CLASSES_PATH), "", {})
	player.abilities.setup(player)
	player._ground_loaded = true
	for box: Array in [[Vector3(0, -0.5, 0), Vector3(20, 1, 20)], [Vector3(0, 2, 3), Vector3(20, 4, 1)]]:  # Boden und Wand
		var body: StaticBody3D = auto_free(StaticBody3D.new())
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		(shape.shape as BoxShape3D).size = box[1]
		body.add_child(shape)
		body.position = box[0]
		add_child(body)
	var head: Node3D = player.get_node("Head")
	var camera: Camera3D = head.get_node("ShoulderArm/SpringArm3D/Camera3D")
	assert_bool(camera.is_physics_interpolated() and camera.get_parent().is_physics_interpolated()).is_true()  # sie gleitet wie die Figur
	var behind := func() -> float: return player.global_position.z + camera.global_position.z - head.global_position.z
	for i: int in 5:
		await get_tree().physics_frame
	player._set_third_person(true)
	player._put_at(player.global_position)  # wie nach dem Laden: Die Kamera hängt sofort an der Wand, nicht erst im nächsten Bild
	var wall: float = behind.call()
	Input.action_press("move_forward")
	for i: int in 15:
		await get_tree().physics_frame
		assert_float(behind.call()).is_equal_approx(wall, 0.02)
	Input.action_release("move_forward")
	assert_float(wall).is_between(1.5, 2.5)
	assert_float(player.global_position.z).is_less(-0.5)


func test_mouse_wheel_leaves_the_map_behind_a_window_alone() -> void:
	var player: Player = auto_free(PLAYER.instantiate())
	add_child(player)
	var map: MapView = player.get_node("MapView")
	map.active = true
	var wheel := InputEventAction.new()
	wheel.action = "map_zoom_out"
	wheel.pressed = true
	var before: float = map._distance
	player._window = auto_free(Control.new())
	map._unhandled_input(wheel)
	assert_float(map._distance).is_equal(before)
	player._window = null
	map._unhandled_input(wheel)
	assert_float(map._distance).is_greater(before)
