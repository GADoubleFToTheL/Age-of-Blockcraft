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
	assert_float(Figure.bounds_of(model).size.y * model.scale.y).is_equal_approx(1.7, 0.01)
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
