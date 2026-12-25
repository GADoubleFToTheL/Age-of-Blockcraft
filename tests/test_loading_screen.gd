extends GdUnitTestSuite
## Ladebild: Hinter ihm steht die Welt still und baut nur Gelände, dann öffnet es sich von selbst.

const WORLD: PackedScene = preload("res://scenes/world.tscn")


func after() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Welt hinter einem Ladebild, das schon mit dem Land in der Nähe zufrieden ist (sonst dauert der Test zu lange).
func _load_world() -> Node:
	LoadingScreen.open(self, "Ziel")
	LoadingScreen._node._config["seconds"] = 0.0
	LoadingScreen._node._config["give_up"] = 90.0
	var world: Node = WORLD.instantiate()
	add_child(world)
	return world


func _wait_until_open() -> void:
	while LoadingScreen.is_open():
		await get_tree().process_frame


func test_world_stands_still_until_the_land_is_there() -> void:
	var world: Node = _load_world()
	var player: Player = world._player
	assert_bool(get_tree().paused).is_true()
	assert_bool(get_viewport().disable_3d).is_true()
	Input.parse_input_event(_key("release_mouse"))
	await get_tree().process_frame
	assert_object(player._window).is_null()  # Esc wirkt noch nicht
	var figure: Figure = world.get_node("Effects")._fallen[0].figure  # einmal blitzen und verblassen, solange es keiner sieht
	assert_object(figure.get_parent()).is_same(get_viewport().get_camera_3d())
	assert_object(figure._weapon).is_not_null()
	await _wait_until_open()
	assert_bool(get_tree().paused).is_false()
	assert_bool(get_viewport().disable_3d).is_false()
	assert_float(world._play_time).is_less(0.1)
	assert_float(player._hud._hint_time_left).is_greater(19.9)  # das Ziel des Modus steht die volle Zeit da
	assert_bool(world._terrain.is_area_meshed(AABB(player.global_position - Vector3.ONE * 30.0, Vector3.ONE * 60.0))).is_true()
	var height: float = player.global_position.y
	for i: int in 30:
		await get_tree().physics_frame
	assert_bool(player.is_on_floor()).is_true()
	assert_float(player.global_position.y).is_equal_approx(height, 0.1)  # sie fällt nicht vom Himmel
	assert_bool(is_instance_valid(figure)).is_false()
	remove_child(world)
	world.free()


func test_game_waits_in_the_menu_when_another_program_is_in_front() -> void:
	var world: Node = _load_world()
	world._player.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _wait_until_open()
	await get_tree().create_timer(0.5).timeout
	assert_object(world._player._window).is_same(world._player._hud.pause_menu)
	get_tree().paused = false
	remove_child(world)
	world.free()


## Ein Fehler beim Aufbauen der Welt darf niemanden vor dem Ladebild festhalten.
func test_it_opens_even_without_a_world() -> void:
	LoadingScreen.open(self, "Ziel")
	LoadingScreen._node._config["give_up"] = 0.0
	await get_tree().create_timer(0.5).timeout
	assert_bool(LoadingScreen.is_open()).is_false()
	assert_bool(get_tree().paused).is_false()


func _key(action: String) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	return event
