extends GdUnitTestSuite
## Kartenansicht: Lage der Kamera und Begrenzung auf den geladenen Umkreis.


func test_camera_offset() -> void:
	assert_vector(MapView.camera_offset(90.0, 10.0)).is_equal_approx(Vector3(0, 10, 0), Vector3.ONE * 0.001)  # genau von oben
	assert_vector(MapView.camera_offset(0.0, 10.0)).is_equal_approx(Vector3(0, 0, 10), Vector3.ONE * 0.001)  # waagrecht dahinter
	var slanted: Vector3 = MapView.camera_offset(55.0, 40.0)
	assert_float(slanted.length()).is_equal_approx(40.0, 0.001)
	assert_float(slanted.y).is_equal_approx(32.766, 0.01)


func test_clamp_to_radius() -> void:
	var center := Vector2(10, 10)
	assert_vector(MapView.clamp_to_radius(center, Vector2(13, 14), 20.0)).is_equal(Vector2(13, 14))  # drinnen: bleibt
	var outside: Vector2 = MapView.clamp_to_radius(center, Vector2(10, 110), 20.0)
	assert_vector(outside).is_equal_approx(Vector2(10, 30), Vector2.ONE * 0.001)  # auf den Rand, gleiche Richtung
	# Sichtweite 32 oder kleiner ergibt Umkreis 0 oder weniger: Kamera bleibt über der Figur, springt nicht hin und her.
	assert_vector(MapView.clamp_to_radius(center, Vector2(13, 14), 0.0)).is_equal(center)
	assert_vector(MapView.clamp_to_radius(center, Vector2(13, 14), -8.0)).is_equal(center)


func test_drag_rect_any_direction_and_click() -> void:
	var expected := Rect2(10, 20, 30, 40).grow(MapView.CLICK_GROW)
	assert_that(MapView.drag_rect(Vector2(10, 20), Vector2(40, 60))).is_equal(expected)
	assert_that(MapView.drag_rect(Vector2(40, 60), Vector2(10, 20))).is_equal(expected)
	assert_that(MapView.drag_rect(Vector2(40, 20), Vector2(10, 60))).is_equal(expected)
	assert_that(MapView.drag_rect(Vector2(10, 60), Vector2(40, 20))).is_equal(expected)
	var click: Rect2 = MapView.drag_rect(Vector2(100, 100), Vector2(100, 100))  # einfacher Klick
	assert_that(click.size).is_equal(Vector2.ONE * MapView.CLICK_GROW * 2.0)
	assert_bool(click.has_point(Vector2(105, 96))).is_true()


func test_indices_in_rect() -> void:
	var points: Array[Vector2] = [Vector2(5, 5), Vector2(50, 50), Vector2(6, 6)]
	var visible: Array[bool] = [true, true, false]  # der dritte steht hinter der Kamera
	assert_array(MapView.indices_in_rect(points, visible, Rect2(0, 0, 20, 20))).is_equal([0])
	assert_array(MapView.indices_in_rect(points, visible, Rect2(100, 100, 5, 5))).is_empty()


func test_map_camera_sees_without_fog() -> void:
	var misty := Environment.new()
	misty.fog_enabled = true
	misty.ambient_light_energy = 0.55
	var clear: Environment = MapView.clear_view(misty)
	assert_bool(clear.fog_enabled).is_false()
	assert_float(clear.ambient_light_energy).is_equal_approx(0.55, 0.001)  # sonst dieselbe Stimmung
	assert_bool(misty.fog_enabled).is_true()  # die Figur-Ansicht behält ihren Dunst
	assert_object(MapView.clear_view(null)).is_null()
