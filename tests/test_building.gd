extends GdUnitTestSuite
## Bauplatz: Grundfläche, Einebnen, Kosten-Text.


func test_footprint_is_centered_on_aimed_block() -> void:
	# Lager 3×2×3 auf Block (10, 4, -3): Ecke einen Block versetzt, eine Lage höher.
	assert_that(BuildMode.footprint_origin(Vector3i(10, 4, -3), Vector3i(3, 2, 3))).is_equal(Vector3i(9, 5, -4))
	assert_that(BuildMode.footprint_origin(Vector3i(0, 0, 0), Vector3i(1, 1, 1))).is_equal(Vector3i(0, 1, 0))


func test_cells_to_clear_cover_building_plus_one_layer() -> void:
	var cells: Array[Vector3i] = BuildMode.cells_to_clear(Vector3i(9, 5, -4), Vector3i(3, 2, 3))
	assert_int(cells.size()).is_equal(3 * 3 * 3)
	assert_bool(cells.has(Vector3i(9, 5, -4))).is_true()  # Ecke unten
	assert_bool(cells.has(Vector3i(11, 7, -2))).is_true()  # Luftlage über dem Dach
	assert_bool(cells.has(Vector3i(9, 4, -4))).is_false()  # Boden bleibt


func test_cells_to_fill_lie_under_building() -> void:
	var cells: Array[Vector3i] = BuildMode.cells_to_fill(Vector3i(9, 5, -4), Vector3i(3, 2, 3), 3)
	assert_int(cells.size()).is_equal(3 * 3 * 3)
	for cell: Vector3i in cells:
		assert_int(cell.y).is_between(2, 4)


func test_building_aabb_matches_data() -> void:
	var data: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)["storehouse"]
	var building: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	building.setup("storehouse", data, Vector3i(9, 5, -4))
	assert_that(building.get_aabb()).is_equal(AABB(Vector3(9, 5, -4), Vector3(3, 2, 3)))
	assert_bool(building.is_dropoff()).is_true()
	# Figur direkt daneben überlappt nicht, Figur mitten drin schon.
	var beside := AABB(Vector3(12.0, 5.0, -3.5), Vector3(0.7, 1.8, 0.7))
	var inside := AABB(Vector3(10.0, 5.0, -3.5), Vector3(0.7, 1.8, 0.7))
	assert_bool(building.get_aabb().intersects(beside)).is_false()
	assert_bool(building.get_aabb().intersects(inside)).is_true()


func test_cost_text() -> void:
	assert_str(BuildMode.cost_text({"wood": 20, "stone": 5}, {"wood": {"name": "Holz"}, "stone": {"name": "Stein"}})) \
		.is_equal("20 Holz, 5 Stein")
