class_name LandGenerator
extends WorldGenerator
## Die Welt neuer Spiele (Fassung 2): Landschaften, Berge, flache Seen und Pflanzen nach "land" in data/world.json.
## Alles folgt aus einer Zahl. Spielstände ohne Zahl behalten WorldGenerator (Fassung 1).

const PART: int = 16  ## so breite Säulen werden auf einmal gerechnet und gemerkt: Alle Abschnitte übereinander brauchen dieselben Höhen
const KEPT: int = 4096
const HIGHEST_TREE: int = 10
const DEEPEST_ORE: int = 20
enum {COLD, MILD, WARM, ROCK, SNOW}

class Part:
	var heights := PackedInt32Array()
	var lands := PackedByteArray()
	var grounds := PackedInt32Array()  ## Nummer des obersten Blocks
	var wet := PackedByteArray()
	var lowest: int = 1 << 20
	var highest: int = -(1 << 20)

var water: int
var world_seed: int
var ids: Dictionary = {}  ## Blockname -> Nummer
var lands: Array
var kinds: Dictionary
var noise_calls: int = 0

var _mountains: FastNoiseLite
var _climate: FastNoiseLite
var _lakes: FastNoiseLite
var _edge: FastNoiseLite
var _m: Dictionary
var _l: Dictionary
var _base: PackedFloat64Array = [0, 0, 0]
var _hills: PackedFloat64Array = [0, 0, 0]
var _cold: Array
var _warm: Array
var _tree_seed: int
var _plant_seed: int
var sites: Array[Vector2i] = []  ## die Mitten der beiden Dörfer
var _clay: FastNoiseLite
var _parts: Dictionary[Vector2i, Part] = {}
var _lock := Mutex.new()
var _order: Array = [1, 0, 2, 3, 4]  ## Platz in lands für COLD, MILD …
var _under := PackedInt32Array()
var _depth := PackedInt32Array()
var _ground := PackedInt32Array()
var _tree_share := PackedFloat64Array()
var _tree_kinds: Array = []
var _most_trees: float = 0.0
var _crowns: Dictionary = {}
var _plants: Array = []
var _shore_plants: Array = []
const TREE_LINE: int = 33
const CLAY_TOP: int = 7
const NEAR_TREES: float = 0.565


func seed_of(part: String) -> int:
	return hash("%d %s" % [world_seed, part]) & 0x7fffffff


func _new_noise(part: String, entry: Dictionary) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = seed_of(part)
	noise.frequency = 1.0 / float(entry["size"])
	noise.fractal_octaves = int(entry["octaves"])
	if int(entry["octaves"]) == 1:
		noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	return noise


func configure(config: Dictionary, number: int, block_ids: Dictionary) -> void:
	world_seed = number
	ids = block_ids
	water = int(config["water"])
	lands = config["lands"]
	kinds = config["tree_kinds"]
	_noise = _new_noise("hills", config["hills"])
	_climate = _new_noise("climate", config["climate"])
	_mountains = _new_noise("mountains", config["mountains"])
	_lakes = _new_noise("lakes", config["lakes"])
	_edge = _new_noise("edge", config["edge"])
	_clay = _new_noise("clay", {"size": 24, "octaves": 5})
	_flint_noise.seed = seed_of("flint")
	_m = config["mountains"]
	_l = config["lakes"]
	for i: int in 3:
		_base[i] = lands[_order[i]]["base"]
		_hills[i] = lands[_order[i]]["hills"]
	_cold = lands[1]["below"]
	_warm = lands[2]["above"]
	_tree_seed = seed_of("trees")
	_plant_seed = seed_of("plants")
	for i: int in 5:
		_under.append(int(ids[lands[_order[i]]["under"]]))
		_depth.append(int(lands[_order[i]]["depth"]))
		_ground.append(int(ids[lands[_order[i]]["ground"]]))
		_tree_share.append(float(lands[_order[i]]["trees"]))
		_most_trees = maxf(_most_trees, _tree_share[i])
		var list: Array[String] = []
		for kind: String in lands[_order[i]]["kinds"]:
			for n: int in int(lands[_order[i]]["kinds"][kind]):
				list.append(kind)
		_tree_kinds.append(list)
		_plants.append(_plant_list(lands[_order[i]]["plants"]))
	_shore_plants = _plant_list(config["shore_plants"])
	for kind: String in kinds:
		for height: int in range(kinds[kind]["trunk"][0], kinds[kind]["trunk"][1] + 1):
			_crowns["%s %d" % [kind, height]] = crown_of({"kind": kind, "height": height})


func _plant_list(entries: Dictionary) -> Array:
	return entries.keys().map(func(id: String) -> Array: return [int(ids[id]), float(entries[id][0]), float(entries[id][1])])


func part_at(x: int, z: int) -> Part:
	var key := Vector2i(x, z)
	_lock.lock()
	var known: Part = _parts.get(key)
	_lock.unlock()
	if known != null:
		return known
	known = _make(x * PART, z * PART)
	_lock.lock()
	if _parts.size() >= KEPT:
		_parts.clear()
	_parts[key] = known
	_lock.unlock()
	return known


func _make(from_x: int, from_z: int) -> Part:
	var part := Part.new()
	part.heights.resize(PART * PART)
	part.lands.resize(PART * PART)
	part.grounds.resize(PART * PART)
	part.wet.resize(PART * PART)
	var m_from: float = _m["from"]
	var m_to: float = _m["to"]
	var m_height: float = _m["height"]
	var chill: float = _m["chill"]
	var soft: float = _m["soft_from"]
	var room: float = _m["soft_room"]
	var l_from: float = _l["from"]
	var l_to: float = _l["to"]
	var c0: float = _cold[1]
	var c1: float = _cold[0]
	var w0: float = _warm[0]
	var w1: float = _warm[1]
	var rock_from: float = lands[3]["from_height"]
	var snow_from: float = lands[4]["from_height"]
	var ground := PackedInt32Array()
	for i: int in 5:
		ground.append(int(ids[lands[_order[i]]["ground"]]))
	var shore: int = ids["sand"]
	var mud: int = ids["dirt"]
	var near: Array[Vector2i] = sites.filter(func(site: Vector2i) -> bool: return Vector2(site - Vector2i(from_x + 8, from_z + 8)).length() < 110.0)
	for i: int in PART * PART:
		var x: int = from_x + (i & 15)
		var z: int = from_z + (i >> 4)
		var away: float = 1.0
		for site: Vector2i in near:
			away = minf(away, smoothstep(24.0, 96.0, Vector2(x - site.x, z - site.y).length()))
		var mountain: float = smoothstep(m_from, m_to, _mountains.get_noise_2d(x, z)) * away
		var warmth: float = _climate.get_noise_2d(x, z) - chill * mountain
		var hill: float = _noise.get_noise_2d(x, z)
		var edge: float = _edge.get_noise_2d(x, z)
		var cold: float = 1.0 - smoothstep(c0, c1, warmth)
		var warm: float = smoothstep(w0, w1, warmth)
		var mild: float = 1.0 - cold - warm
		var y: float = cold * (_base[0] + _hills[0] * hill) + mild * (_base[1] + _hills[1] * hill) + warm * (_base[2] + _hills[2] * hill) \
			+ mountain * m_height * (0.8 + 0.8 * hill)
		if mountain < 0.35:
			y = lerpf(y, water - 3.0, smoothstep(l_from, l_to, _lakes.get_noise_2d(x, z)) * away * (1.0 - smoothstep(0.05, 0.35, mountain)))
		if y > soft:
			y = soft + room * (1.0 - exp((soft - y) / room))
		var height: int = roundi(y)
		var land: int = WARM if warm + edge * 0.12 > 0.5 else COLD if cold + edge * 0.12 > 0.5 else MILD
		if y + edge * 3.0 > snow_from:
			land = SNOW
		elif y + edge * 3.0 > rock_from:
			land = ROCK
		var top: int = ground[land]
		if height < water:
			top = shore if height == water - 1 else mud
			height = water - 1
			part.wet[i] = 1
		elif height <= water + 1 and edge > -0.3:
			top = shore
		part.heights[i] = height
		part.lands[i] = land
		part.grounds[i] = top
		part.lowest = mini(part.lowest, height)
		part.highest = maxi(part.highest, height)
	return part


func get_height(x: int, z: int) -> int:
	return part_at(x >> 4, z >> 4).heights[(z & 15) << 4 | (x & 15)]


func has_clay(x: int, z: int, part: Part, i: int) -> bool:
	return part.lands[i] < ROCK and part.heights[i] <= CLAY_TOP and _clay.get_noise_2d(x, z) > 0.2


func is_wet(x: int, z: int) -> bool:
	return part_at(x >> 4, z >> 4).wet[(z & 15) << 4 | (x & 15)] == 1


func land_at(x: int, z: int) -> int:
	return part_at(x >> 4, z >> 4).lands[(z & 15) << 4 | (x & 15)]


func tree_in_cell(cell_x: int, cell_z: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(cell_x, cell_z, _tree_seed))
	var chance: float = rng.randf()
	if chance >= maxf(_most_trees, NEAR_TREES):
		return {}
	var x: int = cell_x * TREE_CELL + rng.randi_range(LEAF_RADIUS, TREE_CELL - 1 - LEAF_RADIUS)
	var z: int = cell_z * TREE_CELL + rng.randi_range(LEAF_RADIUS, TREE_CELL - 1 - LEAF_RADIUS)
	var i: int = (z & 15) << 4 | (x & 15)
	var part: Part = part_at(x >> 4, z >> 4)
	var land: int = part.lands[i]
	var share: float = _tree_share[land]
	for site: Vector2i in sites:
		if Vector2(x - site.x, z - site.y).length() <= 50.0:
			share = NEAR_TREES
	if chance >= share or part.wet[i] == 1 or part.grounds[i] != _ground[land] or part.heights[i] > TREE_LINE:
		return {}
	var kind: String = _tree_kinds[land][rng.randi() % _tree_kinds[land].size()]
	var trunk: Array = kinds[kind]["trunk"]
	return {"base": Vector3i(x, part.heights[i] + 1, z), "height": rng.randi_range(trunk[0], trunk[1]), "kind": kind}


## Kronen-Zellen eines Baums vom Fußpunkt aus. Lagen: [Höhe über dem obersten Stammblock, Radius, so viel fehlt an den Ecken]
func crown_of(tree: Dictionary) -> Array[Vector3i]:
	var key: String = "%s %d" % [tree["kind"], tree["height"]]
	if _crowns.has(key):
		return _crowns[key]
	var cells: Array[Vector3i] = []
	for layer: Array in kinds[tree["kind"]]["crown"]:
		var radius: int = layer[1]
		var y: int = int(tree["height"]) - 1 + int(layer[0])
		if y < 2:
			continue  # darunter gehen Leute durch
		for dz: int in range(-radius, radius + 1):
			for dx: int in range(-radius, radius + 1):
				if absi(dx) + absi(dz) <= 2 * radius - int(layer[2]):
					cells.append(Vector3i(dx, y, dz))
	return cells


func _add_trees(buffer: VoxelBuffer, origin: Vector3i) -> void:
	for cell_z: int in [origin.z >> 3, (origin.z >> 3) + 1]:
		for cell_x: int in [origin.x >> 3, (origin.x >> 3) + 1]:
			var tree: Dictionary = tree_in_cell(cell_x, cell_z)
			if tree.is_empty():
				continue
			var base: Vector3i = tree["base"] - origin
			if base.y > 15 or base.y + HIGHEST_TREE < 0:
				continue
			for y: int in int(tree["height"]):
				_set_if_inside(buffer, base + Vector3i(0, y, 0), log_id, false)
			var leaf: int = ids[kinds[tree["kind"]]["leaves"]]
			for offset: Vector3i in crown_of(tree):
				_set_if_inside(buffer, base + offset, leaf, true)


## Gras, Blumen, Steinchen: je 8×8-Beet ist entschieden, was dort wächst, je Säule, ob
func _add_plants(buffer: VoxelBuffer, origin: Vector3i, part: Part) -> void:
	for i: int in PART * PART:
		var y: int = part.heights[i] + 1 - origin.y
		if y < 0 or y > 15 or part.wet[i] == 1:
			continue
		var x: int = i & 15
		var z: int = i >> 4
		var land: int = part.lands[i]
		var list: Array = _plants[land]
		if part.grounds[i] != _ground[land]:
			if part.heights[i] != water:
				continue
			list = _shore_plants
		var number: int = hash(Vector3i(origin.x + x, origin.z + z, _plant_seed))
		var share: float = (number & 0xffff) / 65536.0
		if share >= 0.4:
			continue  # so dicht wächst nichts: spart fast die Hälfte der Fragen
		var bed: int = hash(Vector3i((origin.x + x) >> 3, (origin.z + z) >> 3, _plant_seed + 1))
		for plant: Array in list:
			bed = (bed * 1103515245 + 12345) & 0x7fffffff
			if (bed >> 8 & 0xffff) / 65536.0 < plant[1]:
				share -= plant[2]
				if share < 0.0:
					if buffer.get_voxel(x, y, z, CHANNEL) == BlockLibrary.AIR_ID:
						buffer.set_voxel(plant[0], x, y, z, CHANNEL)
					break


func _generate_block(buffer: VoxelBuffer, origin: Vector3i, _lod: int) -> void:
	var part: Part = part_at(origin.x >> 4, origin.z >> 4)
	if origin.y > part.highest + HIGHEST_TREE:
		return
	if origin.y + 16 <= part.lowest - DEEPEST_ORE:
		buffer.fill(stone_id, CHANNEL)
		return
	for i: int in PART * PART:
		var x: int = i & 15
		var z: int = i >> 4
		var surface: int = part.heights[i] - origin.y
		var land: int = part.lands[i]
		var stone_top: int = surface - _depth[land]
		_fill(buffer, x, z, 16, 0, stone_top, stone_id)
		_fill(buffer, x, z, 16, stone_top, surface, clay_id if has_clay(origin.x + x, origin.z + z, part, i) else _under[land])
		_fill(buffer, x, z, 16, surface, surface + 1, part.grounds[i])
		if part.wet[i] == 1:
			_fill(buffer, x, z, 16, surface + 1, surface + 2, int(ids["water"]))
		_add_flint(buffer, origin, x, z, stone_top)
		_add_ores(buffer, origin, x, z, stone_top)
	_add_trees(buffer, origin)
	_add_plants(buffer, origin, part)
