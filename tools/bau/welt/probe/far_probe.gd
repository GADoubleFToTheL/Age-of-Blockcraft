extends SceneTree
## Wie weit ist es vom Start zu See, Wald, Sand, Schnee? Wie steil sind die Berge? Anteile. Raster 4 über 1200x1200, Steilheit im Raster 1 an 200 Stellen
func _init() -> void:
	var blocks: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/blocks.json")); var ids: Dictionary = {}
	for extra: String in ["torch", "sand", "forest_floor", "snow", "water", "needles", "snowy_needles", "dry_leaves", "light_leaves", "tall_grass", "flower_red", "flower_blue", "flower_white", "fern", "mushrooms", "dry_grass", "reeds", "pebbles"]: blocks[extra] = {}
	for name: String in blocks: ids[name] = ids.size() + 1
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/land.json"))
	var span: PackedStringArray = OS.get_environment("ZAHLEN").split(" ")
	for number in range(int(span[0]), int(span[1]) + 1):
		var land := LandGenerator.new(); land.configure(config, number, ids)
		var k: int = land.seed_of("enemy") % 16; var a: float = TAU * k / 16.0
		land.sites = [Vector2i(0, 0), Vector2i(roundi(sin(a) * 160.0), roundi(-cos(a) * 160.0))]
		var near: Dictionary = {"see": 9999.0, "wald": 9999.0, "sand": 9999.0, "fels": 9999.0, "schnee": 9999.0}
		var share: Dictionary = {"wald": 0, "wiese": 0, "sand": 0, "fels": 0, "schnee": 0, "see": 0}; var all: int = 0; var grounds: Dictionary = {}
		var low: int = 99; var high: int = -99
		for x in range(-600, 600, 6): for z in range(-600, 600, 6):
			var part: LandGenerator.Part = land.part_at(x >> 4, z >> 4); var i: int = (z & 15) << 4 | (x & 15)
			var d: float = Vector2(x, z).length(); var name: String = ["wald", "wiese", "sand", "fels", "schnee"][part.lands[i]]
			if part.wet[i] == 1: name = "see"
			share[name] += 1; all += 1
			if near.has(name): near[name] = minf(near[name], d)
			low = mini(low, part.heights[i]); high = maxi(high, part.heights[i])
		var steps: Dictionary = {0: 0, 1: 0, 2: 0, 3: 0}; var most: int = 0; var rise: int = 0
		for x in range(-600, 600, 5): for z in range(-600, 600, 5):
			var h: int = land.get_height(x, z); var s: int = maxi(absi(land.get_height(x + 1, z) - h), absi(land.get_height(x, z + 1) - h))
			steps[mini(s, 3)] += 1; most = maxi(most, s); rise = maxi(rise, absi(land.get_height(x + 6, z) - h))
		print("%d: vom Start: %s | Anteile %% %s | Höhen %d..%d | Stufen %s %%, höchste %d, auf 6 Blöcke %d" % [number, near.keys().map(func(n: String) -> String: return "%s %d" % [n, near[n]]), share.keys().map(func(n: String) -> String: return "%s %.1f" % [n, share[n] * 100.0 / all]), low, high, steps.keys().map(func(n: int) -> String: return "%d:%.1f" % [n, steps[n] * 100.0 / 57600]), most, rise])
	quit()
