extends GdUnitTestSuite
## Block-Bibliothek, Gelände-Schichten und „kein Block in der Figur".


func test_library_matches_blocks_json() -> void:
	var blocks: Dictionary = GameData.load_json(GameData.BLOCKS_PATH)
	var library: VoxelBlockyLibrary = BlockLibrary.build(blocks)
	assert_int(library.models.size()).is_equal(blocks.size() + 1)
	assert_int(library.get_model_index_from_resource_name("air")).is_equal(BlockLibrary.AIR_ID)
	var expected_id: int = 1
	for block_id: String in blocks:
		assert_int(library.get_model_index_from_resource_name(block_id)).is_equal(expected_id)
		var model: VoxelBlockyModel = library.models[expected_id]
		assert_that(model.color).is_equal(Color(blocks[block_id]["color"]))
		expected_id += 1


func test_generator_layers() -> void:
	var generator := WorldGenerator.new()
	generator.grass_id = 3
	generator.dirt_id = 2
	generator.stone_id = 1
	var surface: int = generator.get_height(5, 7)
	var origin := Vector3i(0, surface - 8, 0)
	var buffer := VoxelBuffer.new()
	buffer.create(16, 16, 16)
	generator._generate_block(buffer, origin, 0)
	var y: int = surface - origin.y
	var c: int = VoxelBuffer.CHANNEL_TYPE
	assert_int(buffer.get_voxel(5, y + 1, 7, c)).is_equal(0)  # Luft über der Oberfläche
	assert_int(buffer.get_voxel(5, y, 7, c)).is_equal(3)  # Gras
	assert_int(buffer.get_voxel(5, y - 1, 7, c)).is_equal(2)  # Erde
	assert_int(buffer.get_voxel(5, y - WorldGenerator.DIRT_DEPTH - 1, 7, c)).is_equal(1)  # Stein


func test_block_overlaps_body() -> void:
	# Figur steht mit den Füßen auf (0.5, 10, 0.5), ist 0.7 breit und 1.8 hoch.
	var body := AABB(Vector3(0.15, 10.0, 0.15), Vector3(0.7, 1.8, 0.7))
	assert_bool(BlockInteraction.block_overlaps_body(Vector3i(0, 10, 0), body)).is_true()  # Fußhöhe
	assert_bool(BlockInteraction.block_overlaps_body(Vector3i(0, 11, 0), body)).is_true()  # Kopfhöhe
	assert_bool(BlockInteraction.block_overlaps_body(Vector3i(0, 9, 0), body)).is_false()  # unter den Füßen
	assert_bool(BlockInteraction.block_overlaps_body(Vector3i(1, 10, 0), body)).is_false()  # daneben
