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


func test_edit_area_includes_fill_and_clear_layer() -> void:
	var area: AABB = BuildMode.edit_area(Vector3i(9, 5, -4), Vector3i(3, 2, 3))
	for cell: Vector3i in BuildMode.cells_to_fill(Vector3i(9, 5, -4), Vector3i(3, 2, 3), BuildMode.FILL_DEPTH) \
			+ BuildMode.cells_to_clear(Vector3i(9, 5, -4), Vector3i(3, 2, 3)):
		assert_bool(area.has_point(Vector3(cell) + Vector3.ONE * 0.5)).override_failure_message("%s fehlt" % cell).is_true()
	# Figur neben dem Bauplatz, aber in einer Spalte, die aufgefüllt würde: steht im Weg.
	assert_bool(area.intersects(AABB(Vector3(10.0, 3.0, -3.5), Vector3(0.7, 1.8, 0.7)))).is_true()
	assert_bool(area.intersects(AABB(Vector3(12.0, 3.0, -3.5), Vector3(0.7, 1.8, 0.7)))).is_false()


func test_stacked_buildings_overlap() -> void:
	# Lager direkt auf einem anderen Lager: die Kästen berühren sich nur, das Auffüllen träfe aber das untere.
	var lower: AABB = BuildMode.edit_area(Vector3i(0, 0, 0), Vector3i(3, 2, 3))
	assert_bool(lower.intersects(BuildMode.edit_area(Vector3i(0, 2, 0), Vector3i(3, 2, 3)))).is_true()
	assert_bool(lower.intersects(BuildMode.edit_area(Vector3i(3, 0, 0), Vector3i(3, 2, 3)))).is_false()  # daneben geht


func test_ring_cells_surround_footprint() -> void:
	var cells: Array[Vector2i] = Building.ring_cells(Vector3i(0, 0, 0), Vector3i(3, 2, 3))
	assert_int(cells.size()).is_equal(12)
	assert_that(cells[0]).is_equal(Vector2i(3, 0))
	assert_that(cells[1]).is_equal(Vector2i(3, 1))  # zweiter Platz auf derselben Seite
	for cell: Vector2i in cells:
		var inside: bool = cell.x >= 0 and cell.x < 3 and cell.y >= 0 and cell.y < 3
		assert_bool(inside).is_false()
