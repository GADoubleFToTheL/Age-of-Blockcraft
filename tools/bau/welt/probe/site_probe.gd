extends SceneTree
## 20 Zahlen: Ist der Startplatz gut, wie viele der 16 Richtungen taugen für den Gegner, kommt er zu Fuß an?
var g: WorldGenerator
var land: LandGenerator
var _trees: Dictionary = {}
func _tree(cell: Vector2i) -> Dictionary:
	if not _trees.has(cell): _trees[cell] = g.tree_in_cell(cell.x, cell.y)
	return _trees[cell]
func _solid(c: Vector3i) -> bool:
	if c.y <= g.get_height(c.x, c.z): return true
	var t: Dictionary = _tree(Vector2i(c.x >> 3, c.z >> 3))
	if t.is_empty(): return false
	var o: Vector3i = c - (t["base"] as Vector3i)
	if o.x == 0 and o.z == 0 and o.y >= 0 and o.y < int(t["height"]): return true
	return o in (land.crown_of(t) if land != null else WorldGenerator.crown_offsets(t["height"]))
func _site(at: Vector2i) -> Dictionary:
	var trees: int = 0; var logs: int = 0
	for cx in range((at.x - 48) >> 3, ((at.x + 48) >> 3) + 1):
		for cz in range((at.y - 48) >> 3, ((at.y + 48) >> 3) + 1):
			var t: Dictionary = _tree(Vector2i(cx, cz))
			if not t.is_empty() and Vector2(t["base"].x - at.x, t["base"].z - at.y).length() <= 48.0: trees += 1; logs += int(t["height"])
	var wet: int = 0; var steep: int = 0; var low: int = 999; var high: int = -999; var lands: Array = [0, 0, 0, 0, 0]
	for dx in range(-24, 25, 3):
		for dz in range(-24, 25, 3):
			var h: int = g.get_height(at.x + dx, at.y + dz)
			if land != null: wet += int(land.is_wet(at.x + dx, at.y + dz)); lands[land.land_at(at.x + dx, at.y + dz)] += 1
			steep += int(absi(h - g.get_height(at.x + dx + 1, at.y + dz)) > 1) + int(absi(h - g.get_height(at.x + dx, at.y + dz + 1)) > 1)
			if maxi(absi(dx), absi(dz)) <= 12: low = mini(low, h); high = maxi(high, h)
	return {"trees": trees, "logs": logs, "wet": wet, "steep": steep, "range": high - low, "lands": lands}
func _walk(from: Vector2i, to: Vector2i) -> Array:
	var at := Vector3i(from.x, g.get_height(from.x, from.y) + 1, from.y); var goal := AABB(Vector3(to.x - 2, g.get_height(to.x, to.y) + 1, to.y - 2), Vector3(5, 4, 5)); var steps: int = 0; var seen: Dictionary = {}; var wet: int = 0
	while _solid(at) or _solid(at + Vector3i.UP): at += Vector3i(1, 0, 0); at.y = g.get_height(at.x, at.z) + 1
	for i in 90:
		var path: Array[Vector3i] = Pathfinder.find_path(at, goal, 1.0, _solid)
		if path.is_empty() or seen.has(path[-1]): return [Pathfinder.is_arrived(at, goal, 1.0), steps, wet, at]
		steps += path.size(); at = path[-1]; seen[at] = true
		for c: Vector3i in path: wet += int(land != null and land.is_wet(c.x, c.z))
		if Pathfinder.is_arrived(at, goal, 1.0): return [true, steps, wet, at]
	return [false, steps, wet, at]
func _ore_count(at: Vector2i, ids: Dictionary) -> Dictionary:
	var found: Dictionary = {}; var names: Dictionary = {}
	for n: String in ["clay", "flint", "copper_ore", "tin_ore", "iron_ore", "crystal_ore", "sulfur_ore"]: names[ids[n]] = n; found[n] = 0
	for bx in range((at.x - 24) >> 4, ((at.x + 24) >> 4) + 1):
		for bz in range((at.y - 24) >> 4, ((at.y + 24) >> 4) + 1):
			for by in range(-3, 2):
				var b := VoxelBuffer.new(); b.create(16, 16, 16); b.set_channel_depth(0, VoxelBuffer.DEPTH_16_BIT); g._generate_block(b, Vector3i(bx, by, bz) * 16, 0)
				if b.is_uniform(0): continue
				var bytes: PackedByteArray = b.get_channel_as_byte_array(0)
				for i in 4096:
					var id: int = bytes[i * 2]
					if names.has(id):
						var x: int = (i / 16) % 16; var z: int = i / 256
						if Vector2(bx * 16 + x - at.x, bz * 16 + z - at.y).length() <= 24.0: found[names[id]] += 1
	return found
func _init() -> void:
	var blocks: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/blocks.json")); var ids: Dictionary = {}
	for extra: String in ["torch", "sand", "forest_floor", "snow", "water", "needles", "snowy_needles", "dry_leaves", "light_leaves", "tall_grass", "flower_red", "flower_blue", "flower_white", "fern", "mushrooms", "dry_grass", "reeds", "pebbles"]: blocks[extra] = {}
	for name: String in blocks: ids[name] = ids.size() + 1
	var ores: Array[Dictionary] = WorldGenerator.ores_from_blocks(blocks, func(n: String) -> int: return ids[n])
	g = WorldGenerator.new(); g.tree_chance = 0.6; g.ores = ores
	for part: String in ["grass", "dirt", "stone", "log", "leaves", "clay", "flint"]: g.set(part + "_id", ids[part])
	print("HEUTE Figur ", _site(Vector2i(6, 0)), _ore_count(Vector2i(6, 0), ids)); print("HEUTE Gegner ", _site(Vector2i(160, 0)), _ore_count(Vector2i(160, 0), ids), " Weg ", _walk(Vector2i(160, 0), Vector2i(6, 0)))
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/land.json"))
	var span: PackedStringArray = OS.get_environment("ZAHLEN").split(" "); var tries: int = int(OS.get_environment("RICHTUNGEN"))
	for number in range(int(span[0]), int(span[1]) + 1):
		var ok: int = 0; var lengths: Array = []; var bad: Array = []; var first: int = -1; var texts: Array = []
		for n in tries:
			land = LandGenerator.new(); g = land; _trees = {}
			for part: String in ["grass", "dirt", "stone", "log", "leaves", "clay", "flint"]: g.set(part + "_id", ids[part])
			land.configure(config, number, ids); g.ores = ores
			for ore: Dictionary in ores: (ore["noise"] as FastNoiseLite).seed = land.seed_of(str(ore["id"]))
			var k: int = (number * 7 + n * 5) % 16; var a: float = TAU * k / 16.0; var at := Vector2i(roundi(sin(a) * 160.0), roundi(-cos(a) * 160.0))
			land.sites = [Vector2i(0, 0), at]
			var way: Array = _walk(at, Vector2i(6, 0)); ok += int(way[0]); lengths.append(way[1]); if not way[0]: bad.append([k, way])
			if first < 0 and way[0]: first = k; texts = [" Figur ", _site(Vector2i(6, 0)), _ore_count(Vector2i(6, 0), ids), "\n    Gegner ", _site(at), _ore_count(at, ids)]
		print("%d: Weg frei %d von %d, Längen %s, nicht: %s, gewählt %d" % [number, ok, tries, lengths, bad, first]); print("   ", "".join(texts.map(func(t: Variant) -> String: return str(t))))
	quit()
