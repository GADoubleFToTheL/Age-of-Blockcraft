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
