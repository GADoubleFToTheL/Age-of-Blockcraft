extends SceneTree
## Viele Zahlen: Richtung wie im Auftrag (Zufall 'enemy', sonst fünf weiter), Weg frei?, Bäume, Stämme. WEGE=0 lässt den Weg aus (für die Rechenzeit)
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
func _init() -> void:
	var blocks: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/blocks.json")); var ids: Dictionary = {}
	for extra: String in ["torch", "sand", "forest_floor", "snow", "water", "needles", "snowy_needles", "dry_leaves", "light_leaves", "tall_grass", "flower_red", "flower_blue", "flower_white", "fern", "mushrooms", "dry_grass", "reeds", "pebbles"]: blocks[extra] = {}
	for name: String in blocks: ids[name] = ids.size() + 1
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/land.json"))
	var span: PackedStringArray = OS.get_environment("ZAHLEN").split(" "); var with_way: bool = OS.get_environment("WEGE") != "0"
	var all: Array = []; var tries: Dictionary = {}; var lengths: Array = []; var wet: int = 0
	for number in range(int(span[0]), int(span[1]) + 1):
		var way: Array = []; var at: Vector2i; var n: int = 0
		while n < 16:
			land = LandGenerator.new(); g = land; _trees = {}; land.configure(config, number, ids)
			var k: int = (land.seed_of("enemy") + n * 5) % 16; var a: float = TAU * k / 16.0; at = Vector2i(roundi(sin(a) * 160.0), roundi(-cos(a) * 160.0))
			land.sites = [Vector2i(0, 0), at]; n += 1
			if not with_way: break
			way = _walk(at, Vector2i(6, 0))
			if way[0]: break
		tries[n] = int(tries.get(n, 0)) + 1
		if with_way:
			lengths.append(way[1]); wet += int(way[2] > 0)
			for place: Vector2i in [Vector2i(6, 0), at]:
				var s: Dictionary = _site(place); s["zahl"] = number; all.append(s)
	print("Versuche ", tries)
	if with_way:
		lengths.sort(); print("Wege ", lengths[0], " bis ", lengths[-1], ", durch Wasser: ", wet)
		for key: String in ["trees", "logs", "wet", "steep", "range"]:
			all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a[key] < b[key])
			var sum: float = 0.0
			for s: Dictionary in all: sum += s[key]
			print("%s: %s (Zahl %d) bis %s (Zahl %d), Mittel %.1f, 5 %%: %s, 95 %%: %s" % [key, all[0][key], all[0]["zahl"], all[-1][key], all[-1]["zahl"], sum / all.size(), all[int(all.size() * 0.05)][key], all[int(all.size() * 0.95)][key]])
	quit()
