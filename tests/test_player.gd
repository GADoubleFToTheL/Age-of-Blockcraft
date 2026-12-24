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
	player._put_at(Vector3(0, 200, 0))
	for i: int in 20:
		await get_tree().process_frame
		await get_tree().process_frame
		assert_float(camera.global_position.y).is_equal_approx(201.6, 0.01)
