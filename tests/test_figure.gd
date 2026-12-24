extends GdUnitTestSuite
## Modelle für Einheiten und Spielfigur: Auswahl der Bewegung, Größe, Farbe, Daten.


func test_walking_wins_over_working_and_fighting() -> void:
	assert_str(Figure.animation_for(false, false, false)).is_equal("idle")
	assert_str(Figure.animation_for(true, false, false)).is_equal("walk")
	assert_str(Figure.animation_for(true, true, true)).is_equal("walk")
	assert_str(Figure.animation_for(false, true, false)).is_equal("interact-right")
	assert_str(Figure.animation_for(false, true, true)).is_equal("attack-melee-right")


func test_missing_model_keeps_the_plain_shape() -> void:
	assert_object(Figure.create("", 1.7, Color.WHITE)).is_null()
	assert_object(Figure.create("gibt-es-nicht", 1.7, Color.WHITE)).is_null()


func test_model_is_scaled_to_body_height_and_knows_its_moves() -> void:
	var figure: Figure = auto_free(Figure.create("character-a", 1.7, Color.WHITE))
	assert_object(figure).is_not_null()
	var model := figure.get_child(0) as Node3D
	assert_float(Models.bounds_of(model).size.y * model.scale.y).is_equal_approx(1.7, 0.01)
	for move: String in ["idle", "walk", "interact-right", "attack-melee-right"]:
		assert_bool(figure._animations.has_animation(move)).override_failure_message("Bewegung '%s' fehlt" % move).is_true()


func test_tint_colours_only_this_figure() -> void:
	var red: Figure = auto_free(Figure.create("character-a", 1.7, Color.RED))
	var plain: Figure = auto_free(Figure.create("character-a", 1.7, Color.WHITE))
	var red_mesh := red.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var plain_mesh := plain.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	assert_that((red_mesh.get_active_material(0) as BaseMaterial3D).albedo_color).is_equal(Color.RED)
	assert_that((plain_mesh.get_active_material(0) as BaseMaterial3D).albedo_color).is_equal(Color.WHITE)


func test_every_model_in_the_data_exists() -> void:
	var units: Dictionary = GameData.load_json(GameData.UNITS_PATH)
	var wanted: Dictionary = {"Figur": GameData.load_json(GameData.PLAYER_PATH)}
	wanted.merge(units)
	for id: String in wanted:
		var model := String(wanted[id].get("model", ""))
		if model != "":
			assert_bool(ResourceLoader.exists(Figure.MODEL_DIR + model + ".glb")).override_failure_message(
				"Modell '%s' von '%s' fehlt in assets/units/" % [model, id]).is_true()


## Groß im Bild bewegt sich jede Figur in jedem Bild; wo man es nicht sieht, wird gespart.
func test_only_figures_big_in_the_picture_move_in_every_frame() -> void:
	var camera: Camera3D = auto_free(Camera3D.new())
	add_child(camera)
	var figure: Node3D = auto_free(Node3D.new())
	add_child(figure)
	for case: Array in [[-5.0, false, 0], [-5.0, true, 1], [-45.0, false, 2], [5.0, false, 2], [-500.0, true, Figure.MOST_PAUSES]]:
		figure.position = Vector3(0.0, -1.0, case[0])  # -Z: vor der Kamera
		assert_int(Figure.pauses(figure, camera, case[1])).override_failure_message(str(case)).is_equal(case[2])


func test_figure_stands_straight_again_after_walking() -> void:
	# Jede Bewegung muss alle Körperteile führen, sonst bleiben z. B. die Beine im Schritt stehen.
	var figure: Figure = auto_free(Figure.create("character-a", 1.7, Color.WHITE))
	add_child(figure)
	figure._animations.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var leg := figure.find_child("leg-left", true, false) as Node3D
	var straight: Quaternion = leg.quaternion
	figure.play("walk")
	for frame: int in 3:
		figure._animations.advance(0.05)
	assert_float(rad_to_deg(leg.quaternion.angle_to(straight))).is_greater(20.0)  # mitten im Schritt
	figure.play("idle")
	for frame: int in 8:
		figure._animations.advance(0.05)
	assert_float(rad_to_deg(leg.quaternion.angle_to(straight))).is_less(1.0)
