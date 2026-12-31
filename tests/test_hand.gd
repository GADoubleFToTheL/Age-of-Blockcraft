extends GdUnitTestSuite
## Die Hand der Ich-Sicht und die Haltung in der Luft.

const KINDS: Array[String] = ["", "stone", "torch", "iron_pickaxe", "iron_sword", "bow", "pistol"]


func _player_with(model: String, id: String) -> Player:
	var player: Player = auto_free((load("res://scenes/player.tscn") as PackedScene).instantiate())
	add_child(player)
	player._items = GameData.load_json(GameData.ITEMS_PATH)
	player._blocks = GameData.load_json(GameData.BLOCKS_PATH)
	player.inventory = Inventory.new(player._items, 3, 3)
	if id != "":
		player.inventory.add(id, 1)
	player._figure = Figure.create(model, Player.BODY_HEIGHT, Color.ORANGE)
	player._body.add_child(player._figure)
	player._update_held()
	return player


func _models() -> Array[String]:
	var models: Array[String] = [String(GameData.load_json(GameData.PLAYER_PATH)["model"])]
	for entry: Dictionary in GameData.load_json(GameData.CLASSES_PATH)["classes"].values():
		models.append(String(entry["model"]))
	return models


## Höchster Punkt des Arms oberhalb des Ellbogens, 1 = unterer Bildrand, größer = darunter.
func _shoulder(player: Player) -> float:
	var highest: float = 99.0
	for at: Vector3 in player._arm.mesh.get_faces():
		if at.y > 0.0:
			var eye: Vector3 = player._camera.to_local(player._arm.to_global(at))
			if eye.z < -0.001:
				highest = minf(highest, -eye.y / -eye.z / tan(deg_to_rad(player._camera.fov / 2.0)))
	return highest


func test_there_is_always_a_hand_and_never_a_shoulder() -> void:
	assert_int(_models().size()).is_equal(6)
	for model: String in _models():
		for id: String in KINDS:
			var player: Player = _player_with(model, id)
			assert_object(player._arm).is_not_null()
			var skin := player._arm.material_override as ShaderMaterial
			assert_str((skin.get_shader_parameter("picture") as Texture2D).resource_path).is_equal(Figure.ARM_DIR + model + ".png")  # nicht das grobe Blatt der Figur
			assert_that(skin.get_shader_parameter("cloth")).is_equal(Color.ORANGE)
			assert_str(skin.shader.code).contains("Z_CLIP_SCALE = 0.1;")  # sonst steckt sie in der Wand
			for part: float in [0.0, 1.0]:
				player._swing_to(part)
				var fist: Vector3 = player._arm.transform * Figure.FIST
				assert_vector(fist).is_equal_approx(player._hand.transform * player._fist, Vector3.ONE * 0.001)
				assert_float(_shoulder(player)).override_failure_message("%s mit '%s': Schulter im Bild" % [model, id]).is_greater(1.05)
			player.free()


## Das ruhende Schwert verdeckt nicht, was man ansieht: Es bleibt unter dem Fadenkreuz und weit rechts davon.
func test_a_sword_at_rest_leaves_the_view_free() -> void:
	for id: String in ["wood_sword", "stone_sword", "bronze_sword", "iron_sword"]:
		var player: Player = _player_with("knight", id)
		for part: MeshInstance3D in player._held.find_children("*", "MeshInstance3D", true, false):
			for at: Vector3 in part.mesh.get_faces():
				var eye: Vector3 = player._camera.to_local(part.to_global(at))
				assert_bool(eye.y / -eye.z < 0.0 and eye.x / -eye.z > 0.4).override_failure_message("%s ragt ins Blickfeld: %.2f, %.2f" % [id, eye.x / -eye.z, eye.y / -eye.z]).is_true()
		player.free()


## Eine neue Klasse kann jedes Modell nehmen, auch eins ohne eigens gemalten Arm: Dann zeigt die Ich-Sicht den der Figur.
func test_a_model_without_its_own_arm_shows_that_of_the_figure() -> void:
	var player: Player = _player_with("knight", "")
	assert_object(player._arm.mesh).is_same((player._figure.find_child("arm-right", true, false) as MeshInstance3D).mesh)


## Arm und Gegenstand bekommen nur das schwächere Licht der Lampe, sonst wären sie nachts heller als am Tag. Einen Schatten werfen sie nicht: Den der Figur sieht man hier auch nicht.
func test_only_the_hand_has_its_own_lamp() -> void:
	for id: String in KINDS + ["stick"]:
		var player: Player = _player_with("gatherer", id)
		var parts: Array[Node] = player._sway.find_children("*", "MeshInstance3D", true, false)
		assert_int(parts.size()).is_greater_equal(1 if id == "" else 2)
		for part: MeshInstance3D in parts:
			assert_int(part.layers).override_failure_message("'%s': %s" % [id, part.name]).is_equal(Daylight.HAND_LAYER)
			assert_int(part.cast_shadow).override_failure_message("'%s': %s" % [id, part.name]).is_equal(GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		for part: MeshInstance3D in player._body.find_children("*", "MeshInstance3D", true, false):
			assert_int(part.layers & Daylight.HAND_LAYER).is_equal(0)
		player.free()


func test_hand_shows_only_in_first_person() -> void:
	var player: Player = _player_with("gatherer", "stone")
	assert_bool(player._arm.is_visible_in_tree()).is_true()
	player._set_third_person(true)
	assert_bool(player._arm.is_visible_in_tree()).is_false()
	player._set_third_person(false)
	assert_bool(player._arm.is_visible_in_tree()).is_true()


func test_landing_and_shot_move_the_hand_but_not_the_camera() -> void:
	var player: Player = _player_with("gatherer", "pistol")
	var eye: Transform3D = player._camera.transform
	player._dip = 0.14
	for i: int in 6:
		player._sway_hand(1.0 / 60.0)
	assert_float(player._sway.position.y).is_less(-0.035)
	player.flash(0.0)  # auch der Bogen ruckt, nur ohne Feuer
	assert_float(player._sway.position.z).is_greater(0.04)
	for i: int in 36:
		player._sway_hand(1.0 / 60.0)
	assert_vector(player._sway.position).is_equal_approx(Vector3.ZERO, Vector3.ONE * 0.003)
	assert_that(player._camera.transform).is_equal(eye)


func test_a_step_down_is_no_fall() -> void:
	var figure: Figure = auto_free(Figure.create("gatherer", 1.8, Color.WHITE))
	add_child(figure)
	assert_int(figure.lift(true, 0.0)).is_equal(0)
	assert_int(figure.lift(false, -4.4)).is_equal(0)
	assert_int(figure.lift(false, -6.0)).is_equal(-1)
	assert_int(figure.lift(false, 4.8)).is_equal(1)
	figure.play(Figure.animation_for(true, true, false, false, 1))
	assert_str(figure._shown).is_equal("jump")
	assert_int(figure.lift(false, -2.0)).is_equal(-1)
	assert_int(figure.lift(true, -2.0)).is_equal(0)


func test_every_model_can_jump_and_stands_straight_again() -> void:
	var count: int = 0
	for file: String in ResourceLoader.list_directory(Figure.MODEL_DIR):
		if not file.ends_with(".glb"):
			continue
		count += 1
		var figure: Figure = auto_free(Figure.create(file.get_basename(), 1.8, Color.WHITE))
		add_child(figure)
		for pose: String in Figure.POSES:
			assert_int(Figure.POSES[pose].size()).is_equal(7 if pose in ["slump", "guard"] else 6)  # wer zusammensinkt oder in die Knie geht, kommt auch tiefer
			figure.play(pose)
			for i: int in 8:
				figure._animations.advance(0.05)
			for part: String in Figure.POSES[pose]:
				var limb := figure.find_child(part, true, false) as Node3D
				assert_vector(limb.position if part == "root" else limb.rotation_degrees).is_equal_approx(Figure.POSES[pose][part], Vector3.ONE * 0.5)
		figure.play("idle")
		for i: int in 8:
			figure._animations.advance(0.05)
		assert_float((figure.find_child("leg-left", true, false) as Node3D).rotation_degrees.length()).is_less(1.0)
	assert_int(count).is_equal(17)
