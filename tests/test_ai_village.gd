extends GdUnitTestSuite
## Gegner-Volk: Lage des Dorfes und Wahl eines ebenen Bauplatzes.


func test_start_cell_uses_compass_directions() -> void:
	var from := Vector3(0.5, 40.0, 0.5)
	assert_that(AiVillage.start_cell(from, 160.0, 90.0)).is_equal(Vector2i(160, 0))  # Osten = +x
	assert_that(AiVillage.start_cell(from, 160.0, 0.0)).is_equal(Vector2i(0, -160))  # Norden = −z
	assert_that(AiVillage.start_cell(from, 100.0, 180.0)).is_equal(Vector2i(0, 100))
	assert_that(AiVillage.start_cell(from, 100.0, 270.0)).is_equal(Vector2i(-100, 0))


func test_flattest_origin_prefers_level_ground_then_nearest() -> void:
	var size := Vector3i(3, 2, 3)
	# überall eben auf Höhe 5: der Wunschort selbst, Gebäude mittig darauf, eine Lage über dem Boden
	assert_that(AiVillage.flattest_origin(func(_x: int, _z: int) -> int: return 5, Vector2i(10, 20), size, 4)) \
		.is_equal(Vector3i(9, 6, 19))
	# Hang (steigt mit x), nur der Streifen x 20..22 ist eben: dorthin ausweichen
	var slope := func(x: int, _z: int) -> int: return 7 if x >= 20 and x <= 22 else x
	assert_that(AiVillage.flattest_origin(slope, Vector2i(16, 0), size, 6)).is_equal(Vector3i(20, 8, -1))
	# nichts Ebenes in Reichweite: der Platz mit dem kleinsten Höhenunterschied, Gebäude auf dem höchsten Block
	var origin: Vector3i = AiVillage.flattest_origin(func(x: int, _z: int) -> int: return x * 2, Vector2i(0, 0), size, 1)
	assert_int(origin.y).is_equal((origin.x + 2) * 2 + 1)
