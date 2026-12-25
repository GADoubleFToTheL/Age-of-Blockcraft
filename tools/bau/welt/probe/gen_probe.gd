extends SceneTree
## Rechenzeit je Abschnitt: WAS=alt|neu|leer, LAGEN="von bis" (Abschnitte in y)
func _init() -> void:
	var was: String = OS.get_environment("WAS")
	var blocks: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/blocks.json"))
	for extra: String in ["torch", "sand", "forest_floor", "snow", "water", "needles", "snowy_needles", "dry_leaves", "light_leaves", "tall_grass", "flower_red", "flower_blue", "flower_white", "fern", "mushrooms", "dry_grass", "reeds", "pebbles"]: blocks[extra] = {}
	var ids: Dictionary = {}
	for name: String in blocks: ids[name] = ids.size() + 1
	var generator: WorldGenerator = WorldGenerator.new() if was != "neu" else LandGenerator.new()
	for part: String in ["grass", "dirt", "stone", "log", "leaves", "clay", "flint"]: generator.set(part + "_id", ids[part])
	generator.tree_chance = 0.6
	generator.ores = WorldGenerator.ores_from_blocks(blocks, func(n: String) -> int: return ids[n])
	if was == "neu": (generator as LandGenerator).configure(JSON.parse_string(FileAccess.get_file_as_string("res://data/land.json")), 1, ids)
	var span: PackedStringArray = OS.get_environment("LAGEN").split(" ")
	var start: int = Time.get_ticks_usec(); var count: int = 0; var sum: int = 0
	if was != "leer":
		for y in range(int(span[0]), int(span[1])):
			for x in range(-4, 4):
				for z in range(-4, 4):
					var buffer := VoxelBuffer.new(); buffer.create(16, 16, 16); buffer.set_channel_depth(0, VoxelBuffer.DEPTH_16_BIT)
					generator._generate_block(buffer, Vector3i(x, y, z) * 16, 0); count += 1
					sum = hash([sum, buffer.get_channel_as_byte_array(0)]) if not buffer.is_uniform(0) else hash([sum, buffer.get_voxel(0, 0, 0, 0)])
	print("%s %s: %d Abschnitte, %.1f ms Uhrzeit, Prüfsumme %d" % [was, span, count, (Time.get_ticks_usec() - start) / 1000.0, sum])
	quit()
