extends SceneTree
## Selbsttests. Starten mit:  godot --headless --path . --script res://tests/run_tests.gd
## Beendet sich mit Code 0 (alles ok) oder 1 (Fehler).
## shortcut: einfache eigene Prüfungen, ab Etappe 3 auf gdUnit4 umstellen.

var _failures: int = 0


func _init() -> void:
	_test_block_library()
	_test_world_generator()
	_test_block_overlap()
	print("FERTIG: %s" % ("alle Tests bestanden" if _failures == 0 else "%d Fehler" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FEHLER: ", what)


func _test_block_library() -> void:
	var blocks: Dictionary = GameData.load_json(GameData.BLOCKS_PATH)
	var library: VoxelBlockyLibrary = BlockLibrary.build(blocks)
	_check(library.models.size() == blocks.size() + 1, "Bibliothek hat Luft + alle Blöcke aus blocks.json")
	_check(library.get_model_index_from_resource_name("air") == BlockLibrary.AIR_ID, "Luft hat ID 0")
	var expected_id: int = 1
	for block_id: String in blocks:
		_check(library.get_model_index_from_resource_name(block_id) == expected_id, "Block '%s' hat ID %d" % [block_id, expected_id])
		var model: VoxelBlockyModel = library.models[expected_id]
		_check(model.color == Color(blocks[block_id]["color"]), "Block '%s' hat die Farbe aus blocks.json" % block_id)
		expected_id += 1


func _test_world_generator() -> void:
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
	_check(buffer.get_voxel(5, y + 1, 7, c) == 0, "über der Oberfläche ist Luft")
	_check(buffer.get_voxel(5, y, 7, c) == 3, "Oberfläche ist Gras")
	_check(buffer.get_voxel(5, y - 1, 7, c) == 2, "unter dem Gras ist Erde")
	_check(buffer.get_voxel(5, y - WorldGenerator.DIRT_DEPTH - 1, 7, c) == 1, "tiefer ist Stein")


func _test_block_overlap() -> void:
	# Figur steht mit den Füßen auf (0.5, 10, 0.5), ist 0.7 breit und 1.8 hoch.
	var body := AABB(Vector3(0.15, 10.0, 0.15), Vector3(0.7, 1.8, 0.7))
	_check(BlockInteraction.block_overlaps_body(Vector3i(0, 10, 0), body), "Block auf Fußhöhe überlappt die Figur")
	_check(BlockInteraction.block_overlaps_body(Vector3i(0, 11, 0), body), "Block auf Kopfhöhe überlappt die Figur")
	_check(not BlockInteraction.block_overlaps_body(Vector3i(0, 9, 0), body), "Block unter den Füßen ist erlaubt")
	_check(not BlockInteraction.block_overlaps_body(Vector3i(1, 10, 0), body), "Block daneben ist erlaubt")
