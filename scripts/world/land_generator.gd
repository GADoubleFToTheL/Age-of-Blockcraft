class_name LandGenerator
extends WorldGenerator
## Die Welt neuer Spiele (Fassung 2), ganz aus einer Zahl: Wiese, Nadelwald, Sandland, Fels und Schnee mit flachen Seen, nach "land" in
## data/world.json. Rund um beide Dörfer ist das Land zahm und der Wald überall gleich dicht, und der Gegner wohnt, wo er alles findet. Darum
## taugt jede Zahl.
## Jeder Spielstand hat seine Kopie von "land", neue Werte dort gelten also nur für neue Spiele. Eine andere Rechnung hier verschöbe den Boden
## unter bestehenden Dörfern: Sie darf nur greifen, wenn ein neuer Wert in den Daten steht (so wie "clumps" statt "crown" bei den Bäumen).

enum {MEADOW, FOREST, SAND, ROCK, SNOW}  ## Platz in "lands"

const START := Vector3(0.5, 0.0, 0.5)  ## hier beginnt die Figur (scenes/world.tscn)
const PART: int = 16  ## so breite Säulen werden auf einmal gerechnet und gemerkt: Alle Abschnitte übereinander brauchen dieselben Höhen
const KEPT: int = 4096  ## so viele Säulen, dann beginnt das Merken von vorn
const CALM: float = 24.0  ## so weit um jedes Dorf gibt es keine Berge und Seen …
const WILD: float = 96.0  ## … und ab hier sind sie so hoch und tief wie überall
const GROVE: float = 50.0  ## so weit um jedes Dorf stehen Bäume so dicht wie "village_trees"
const TREE_LINE: int = 33  ## höher wächst kein Baum …
const CLAY_LINE: int = 7  ## … und liegt kein Lehm
const CROWNS: int = 8  ## so viele verschiedene Kronen hat eine Baumart je Stammhöhe, wenn sie aus "clumps" besteht
const CLAY_NEEDED: int = 20  ## so viele Säulen mit Lehm braucht der Gegner nah am Dorf (gezählt wird jede vierte): Ohne kommt er nie zur Schmelze


## Eine Säule von 16 × 16 Blöcken, Platz = z * 16 + x.
class Part:
	var heights := PackedInt32Array()
	var lands := PackedByteArray()
	var grounds := PackedInt32Array()  ## Nummer des obersten Blocks
	var wet := PackedByteArray()  ## 1 = darüber steht ein Block Wasser
	var lowest: int = 1 << 20
	var highest: int = -(1 << 20)


var world_seed: int
var sites: Array[Vector2i] = []  ## die Mitten der beiden Dörfer (settle)

var _land: Dictionary  ## "land" aus data/world.json
var _climate: FastNoiseLite
var _mountains: FastNoiseLite
var _lakes: FastNoiseLite
var _edge: FastNoiseLite
var _tree_seed: int
var _plant_seed: int
var _shore_id: int
var _water_id: int
# je Landschaft, Platz wie in "lands"
var _ground := PackedInt32Array()
var _under := PackedInt32Array()
var _depth := PackedInt32Array()
var _tree_share := PackedFloat64Array()
var _tree_kinds: Array[Array] = []  ## Namen der Baumarten, jeder so oft, wie sein Anteil zählt
var _plants: Array[Array] = []  ## [Nummer, Anteil der 8×8-Beete, Chance je Säule darin]
var _shore_plants: Array = []
var _kinds: Dictionary = {}  ## Baumart -> {"leaves", "number", "crowns" (je Stammhöhe eine Liste, siehe crowns_of)}
var _most_trees: float  ## dichter steht der Wald nirgends
var _tallest: int = 0  ## so hoch ragt ein Baum höchstens über den Boden
var _deepest: int  ## tiefer unter dem Boden ist alles Stein
var _parts: Dictionary[Vector2i, Part] = {}
var _lock := Mutex.new()  ## das Gelände rechnet auf mehreren Fäden zugleich


## Richtet die Welt ein, nach use_blocks. record ist ihr Eintrag in den Kopfdaten: {"seed", "land", "distance" (so weit weg wohnt der Gegner)}.
## Bei einem neuen Spiel kommen "enemy", die Richtung des Gegners in Grad, und "nation", sein Volk, dazu.
func configure(record: Dictionary, library: VoxelBlockyLibrary) -> void:
	world_seed = record["seed"]
	_land = record["land"]
	water = int(_land["water"])
	lowest = water - 3
	highest = int(_land["mountains"]["soft_from"] + _land["mountains"]["soft_room"])
	middle = 16
	_noise = _new_noise("hills")
	_climate = _new_noise("climate")
	_mountains = _new_noise("mountains")
	_lakes = _new_noise("lakes")
	_edge = _new_noise("edge")
	_clay_noise.seed = seed_of("clay")
	_flint_noise.seed = seed_of("flint")
	_tree_seed = seed_of("trees")
	_plant_seed = seed_of("plants")
	_shore_id = number_of(_land["shore"], library)
	_water_id = number_of("water", library)
	_most_trees = _land["village_trees"]
	_deepest = FLINT_DEPTH
	for ore: Dictionary in ores:
		(ore["noise"] as FastNoiseLite).seed = seed_of(str(ore["id"]))
		_deepest = maxi(_deepest, ore["max_depth"])
	for land: Dictionary in _land["lands"]:
		_ground.append(number_of(land["ground"], library))
		_under.append(number_of(land["under"], library))
		_depth.append(int(land["depth"]))
		_tree_share.append(land["trees"])
		_most_trees = maxf(_most_trees, land["trees"])
		var kinds: Array[String] = []
		for kind: String in land["kinds"]:
			for n: int in int(land["kinds"][kind]):
				kinds.append(kind)
		_tree_kinds.append(kinds)
		_plants.append(_plant_list(land.get("plants", {}), library))
	_deepest += Array(_depth).max() + 1
	_shore_plants = _plant_list(_land.get("shore_plants", {}), library)
	for kind: String in _land["tree_kinds"]:
		var look: Dictionary = _land["tree_kinds"][kind]
		var crowns: Array = range(TREE_MAX_HEIGHT + 1).map(func(height: int) -> Array: return crowns_of(look, height) if height >= TREE_MIN_HEIGHT else [])
		_kinds[kind] = {"leaves": look["leaves"], "number": number_of(look["leaves"], library), "crowns": crowns}
		for crown: Dictionary in crowns.reduce(func(all: Array, some: Array) -> Array: return all + some, []):
			_tallest = maxi(_tallest, crown["top"] + 1)
	if record.has("enemy"):
		settle(record["distance"], record["enemy"])
	else:
		record["enemy"] = find_enemy(record["distance"])
		record["nation"] = nation()


## Eigener Zufall je Bereich: So verschiebt ein neues Erz keinen Hügel.
func seed_of(part: String) -> int:
	return hash("%d %s" % [world_seed, part]) & 0x7fffffff


## Wer nebenan wohnt: eine id aus "nations" in data/ai.json, für dieselbe Zahl immer dieselbe.
func nation() -> String:
	var nations: Array = GameData.load_json(GameData.AI_PATH)["nations"].keys()
	return nations[seed_of("nation") % nations.size()]


func _new_noise(part: String) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = seed_of(part)
	noise.frequency = 1.0 / float(_land[part]["size"])
	noise.fractal_octaves = int(_land[part]["octaves"])
	return noise


static func _plant_list(plants: Dictionary, library: VoxelBlockyLibrary) -> Array:
	return plants.keys().map(func(plant: String) -> Array: return [number_of(plant, library), plants[plant][0], plants[plant][1]])


## Alle Kronen einer Baumart auf einem so hohen Stamm: {"cells" (vom Fußpunkt des Stamms aus), "low" und "high" (so weit reichen sie zur Seite),
## "top" (oberster Block)}. In Welten von früher gibt es je Höhe nur eine, aus festen Lagen ("crown").
static func crowns_of(look: Dictionary, height: int) -> Array[Dictionary]:
	if look.has("crown"):
		var layers: Array = look["crown"]
		var reach: int = layers.map(func(layer: Array) -> int: return int(layer[1])).max()
		return [{"cells": _crown(layers, height), "low": Vector2i(-reach, -reach), "high": Vector2i(reach, reach),
			"top": height - 1 + int(layers.map(func(layer: Array) -> int: return int(layer[0])).max())}]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(look["leaves"]) + height
	var result: Array[Dictionary] = []
	for n: int in CROWNS:
		var crown: Dictionary = {"cells": _clumps(look["clumps"], height, rng), "low": Vector2i.ZERO, "high": Vector2i.ZERO, "top": 0}
		for cell: Vector3i in crown["cells"]:
			crown["low"] = (crown["low"] as Vector2i).min(Vector2i(cell.x, cell.z))
			crown["high"] = (crown["high"] as Vector2i).max(Vector2i(cell.x, cell.z))
			crown["top"] = maxi(crown["top"], cell.y)
		result.append(crown)
	return result


## Eine Krone aus Ballen, jede ein wenig anders. Ein Ballen ist [Abstand vom Stamm, Höhe über dem obersten Stammblock, Radius, Höhe im
## Verhältnis zur Breite]. Die abseits vom Stamm stehen rundherum verteilt.
static func _clumps(clumps: Array, height: int, rng: RandomNumberGenerator) -> Array[Vector3i]:
	var cells: Dictionary[Vector3i, bool] = {Vector3i(0, height, 0): true}  # oben schaut nie der nackte Stamm heraus
	var aside: int = maxi(clumps.filter(func(clump: Array) -> bool: return clump[0] > 0.0).size(), 1)
	var way: float = rng.randf() * TAU
	for clump: Array in clumps:
		way += TAU / aside + rng.randf_range(-0.6, 0.6)
		var wide: float = clump[2] * rng.randf_range(0.94, 1.06)
		var middle: Vector3 = Vector3(0.0, height - 1 + clump[1] + (rng.randf_range(-0.35, 0.35) if clump[0] > 0.0 else 0.0), 0.0) \
			+ Vector3.RIGHT.rotated(Vector3.UP, way) * (clump[0] + rng.randf() * 0.12 * wide)
		var size := Vector3(wide, wide * clump[3], wide)
		for x: int in range(maxi(ceili(middle.x - wide), -3), mini(floori(middle.x + wide), 3) + 1):
			for z: int in range(maxi(ceili(middle.z - wide), -3), mini(floori(middle.z + wide), 3) + 1):
				for y: int in range(maxi(ceili(middle.y - size.y), 2), floori(middle.y + size.y) + 1):  # darunter gehen Leute durch
					if ((Vector3(x, y, z) - middle) / size).length_squared() <= 1.0:
						cells[Vector3i(x, y, z)] = true
	return cells.keys()


## Eine Krone aus Lagen: [Höhe über dem obersten Stammblock, Radius, so viel fehlt an den Ecken]
static func _crown(layers: Array, height: int) -> Array[Vector3i]:
	var cells: Array[Vector3i] = []
	for layer: Array in layers:
		var y: int = height - 1 + int(layer[0])
		if y < 2:
			continue  # darunter gehen Leute durch
		var radius: int = int(layer[1])
		for dz: int in range(-radius, radius + 1):
			for dx: int in range(-radius, radius + 1):
				if absi(dx) + absi(dz) <= 2 * radius - int(layer[2]):
					cells.append(Vector3i(dx, y, dz))
	return cells


## Legt fest, wo die Dörfer stehen: die Figur in der Mitte, der Gegner in dieser Entfernung und Himmelsrichtung. Höhen und Bäume hängen davon ab.
func settle(distance: float, degrees: float) -> void:
	sites = [Vector2i.ZERO, AiVillage.start_cell(START, distance, degrees)]
	_parts.clear()


## Sucht dem Gegner einen Platz: die erste von 16 Richtungen, in der er trocken steht, Lehm findet und zu Fuß zur Figur kommt. Meist ist es
## schon die erste.
func find_enemy(distance: float) -> float:
	var degrees: float
	for n: int in 17:  # die siebzehnte ist wieder die erste: Dann muss er sich durchgraben
		degrees = 22.5 * ((seed_of("enemy") + 5 * n) % 16)
		settle(distance, degrees)
		if _is_home_good() and _is_way_free():
			break
	return degrees


## Steht das Dorf des Gegners im Trockenen, und gibt es Lehm, so weit seine Sammler gehen? Im Tal kann ein See sein, oben am Berg fehlt der Lehm.
func _is_home_good() -> bool:
	var reach: int = int(CALM)
	var clay: int = 0
	for x: int in range(sites[1].x - reach, sites[1].x + reach + 1, 2):
		for z: int in range(sites[1].y - reach, sites[1].y + reach + 1, 2):
			if is_wet(x, z):
				return false
			clay += int(_has_clay(part_at(x >> 4, z >> 4), (z & 15) << 4 | (x & 15), x, z))
	return clay >= CLAY_NEEDED


## Kommt ein Soldat vom Dorf des Gegners bis zur Figur? Er geht wie im Spiel, ein Teilstück der Wegsuche nach dem anderen.
func _is_way_free() -> bool:
	var trees: Dictionary = {}  # Feld -> Baum. Die Wegsuche fragt tausendfach
	var is_solid: Callable = func(cell: Vector3i) -> bool:
		if cell.y <= get_height(cell.x, cell.z):
			return true
		var field := Vector2i(cell.x >> 3, cell.z >> 3)
		if not trees.has(field):
			trees[field] = tree_in_cell(field.x, field.y)
		var tree: Dictionary = trees[field]
		if tree.is_empty():
			return false
		var offset: Vector3i = cell - tree["base"]
		return offset.x == 0 and offset.z == 0 and offset.y < tree["height"] or offset in crown_of(tree)
	var at := Vector3i(sites[1].x, get_height(sites[1].x, sites[1].y) + 1, sites[1].y)
	while is_solid.call(at) or is_solid.call(at + Vector3i.UP):  # hier steht ein Baum
		at.x += 1
		at.y = get_height(at.x, at.z) + 1
	var goal := AABB(Vector3(4, get_height(6, 0) + 1, -2), Vector3(5, 4, 5))
	var seen: Dictionary = {}
	for i: int in 90:
		var path: Array[Vector3i] = Pathfinder.find_path(at, goal, 1.0, is_solid)
		if path.is_empty() or seen.has(path[-1]):
			return false
		at = path[-1]
		seen[at] = true
		if Pathfinder.is_arrived(at, goal, 1.0):
			return true
	return false


## Wohin man am Anfang schaut: von acht Richtungen die, in der das Land am wenigsten ansteigt und kein Stamm davorsteht. Sonst begänne das
## Spiel oft vor einer Wand aus Erde oder Rinde.
func open_view(from: Vector3) -> float:
	var trunks: Array[Vector2] = []
	for cell: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.UP, -Vector2i.ONE]:  # START liegt an der Ecke dieser vier Felder
		var tree: Dictionary = tree_in_cell(cell.x, cell.y)
		if not tree.is_empty():
			trunks.append(Vector2(tree["base"].x + 0.5 - from.x, tree["base"].z + 0.5 - from.z))
	var best: float = 0.0
	var lowest: float = INF
	for yaw: float in range(8).map(func(eighth: int) -> float: return eighth * TAU / 8.0):
		var ahead: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, yaw)
		var steepest: float = -INF
		for distance: int in range(3, 49, 3):
			var at: Vector3 = from + ahead * distance
			steepest = maxf(steepest, (get_height(floori(at.x), floori(at.z)) + 1.0 - from.y) / distance)
		if trunks.any(func(way: Vector2) -> bool: return absf(way.angle_to(Vector2(ahead.x, ahead.z))) < 0.4):
			steepest += 10.0
		if steepest < lowest:
			lowest = steepest
			best = yaw
	return best


## Die Säule mit diesem Platz im 16er-Raster.
func part_at(x: int, z: int) -> Part:
	var key := Vector2i(x, z)
	_lock.lock()
	var part: Part = _parts.get(key)
	_lock.unlock()
	if part != null:
		return part
	part = _make(x * PART, z * PART)
	_lock.lock()
	if _parts.size() >= KEPT:
		_parts.clear()
	_parts[key] = part
	_lock.unlock()
	return part


## Aus der Wärme werden drei Anteile (kalt, mild, warm, zusammen 1), nach denen sich Grundhöhe und Hügel der Landschaften mischen: So gibt es
## keine Kanten. Darauf kommen die Berge, und wo keine sind, die Seen.
func _make(from_x: int, from_z: int) -> Part:
	var lands: Array = _land["lands"]
	var base := PackedFloat64Array([lands[MEADOW]["base"], lands[FOREST]["base"], lands[SAND]["base"]])
	var hills := PackedFloat64Array([lands[MEADOW]["hills"], lands[FOREST]["hills"], lands[SAND]["hills"]])
	var cold_from: float = lands[FOREST]["below"][1]
	var cold_to: float = lands[FOREST]["below"][0]
	var warm_from: float = lands[SAND]["above"][0]
	var warm_to: float = lands[SAND]["above"][1]
	var rock_from: float = lands[ROCK]["from_height"]
	var snow_from: float = lands[SNOW]["from_height"]
	var mountain_from: float = _land["mountains"]["from"]
	var mountain_to: float = _land["mountains"]["to"]
	var peak: float = _land["mountains"]["height"]
	var chill: float = _land["mountains"]["chill"]
	var steep: float = _land["mountains"]["steep"]
	var ragged: float = _land["edge"]["slopes"]
	var soft: float = _land["mountains"]["soft_from"]
	var room: float = _land["mountains"]["soft_room"]
	var lake_from: float = _land["lakes"]["from"]
	var lake_to: float = _land["lakes"]["to"]
	var near: Array[Vector2i] = sites.filter(func(site: Vector2i) -> bool:
		return Vector2(site.x - from_x - PART / 2.0, site.y - from_z - PART / 2.0).length() < WILD + PART)
	var part := Part.new()
	part.heights.resize(PART * PART)
	part.lands.resize(PART * PART)
	part.grounds.resize(PART * PART)
	part.wet.resize(PART * PART)
	var ys := PackedFloat64Array()  # die Höhe, noch nicht auf ganze Blöcke gerundet
	var mountains := PackedFloat64Array()
	var edges := PackedFloat64Array()
	var frays := PackedFloat64Array()
	ys.resize(PART * PART)
	mountains.resize(PART * PART)
	edges.resize(PART * PART)
	frays.resize(PART * PART)
	for i: int in PART * PART:
		var x: int = from_x + (i & 15)
		var z: int = from_z + (i >> 4)
		var wild: float = 1.0
		for site: Vector2i in near:
			wild = minf(wild, smoothstep(CALM, WILD, Vector2(x - site.x, z - site.y).length()))
		var mountain: float = smoothstep(mountain_from, mountain_to, _mountains.get_noise_2d(x, z)) * wild
		var warmth: float = _climate.get_noise_2d(x, z) - chill * mountain
		var hill: float = _noise.get_noise_2d(x, z)
		var edge: float = _edge.get_noise_2d(x, z)
		var cold: float = 1.0 - smoothstep(cold_from, cold_to, warmth)
		var warm: float = smoothstep(warm_from, warm_to, warmth)
		var mild: float = 1.0 - cold - warm
		var y: float = cold * (base[FOREST] + hills[FOREST] * hill) + mild * (base[MEADOW] + hills[MEADOW] * hill) \
			+ warm * (base[SAND] + hills[SAND] * hill) + mountain * peak * (0.8 + 0.8 * hill)
		if mountain < 0.35:
			y = lerpf(y, water - 3.0, smoothstep(lake_from, lake_to, _lakes.get_noise_2d(x, z)) * wild * (1.0 - smoothstep(0.05, 0.35, mountain)))
		if y > soft:
			y = soft + room * (1.0 - exp((soft - y) / room))
		ys[i] = y
		mountains[i] = mountain
		edges[i] = edge
		frays[i] = edge * wild * ragged
		# Die Grenzen fransen aus: am Boden um bis zu vier Blöcke, an Fels und Schnee in der Höhe um drei.
		part.lands[i] = SAND if warm + edge * 0.12 > 0.5 else FOREST if cold + edge * 0.12 > 0.5 else MEADOW
	for i: int in PART * PART:
		var y: float = ys[i]
		var edge: float = edges[i]
		var x: int = i & 15
		var z: int = i >> 4
		# Am Rand der Säule reicht der Nachbar auf der einen Seite: So flach, wie die Hügel gekrümmt sind, sieht man den Unterschied nicht.
		var slope: float = Vector2((ys[i + int(x < 15)] - ys[i - int(x > 0)]) / (1.0 if x == 0 or x == 15 else 2.0),
			(ys[i + 16 * int(z < 15)] - ys[i - 16 * int(z > 0)]) / (1.0 if z == 0 or z == 15 else 2.0)).length()
		var land: int = part.lands[i]
		if y + edge * 3.0 > snow_from:
			land = SNOW
		elif y + edge * 3.0 > rock_from or mountains[i] > 0.05 and slope + edge * 0.2 > steep:
			land = ROCK  # auch am steilen Berg: Von der Seite sähe man sonst nur Erde, wie bei einem Acker
		var height: int = roundi(y + frays[i] * minf(slope, 1.0))  # Hänge sind ausgefranst statt gleichmäßig gestuft, Ebenen bleiben eben
		var top: int = _ground[land]
		if height < water:
			top = _shore_id if height == water - 1 else dirt_id
			height = water - 1  # jeder See ist einen Block tief
			part.wet[i] = 1
		elif height <= water + 1 and edge > -0.3:
			top = _shore_id
		part.heights[i] = height
		part.lands[i] = land
		part.grounds[i] = top
		part.lowest = mini(part.lowest, height)
		part.highest = maxi(part.highest, height)
	# Pfützen werden Ufer: So klein sähe man fast nur den Schaum am Rand. shortcut: Was in die nächste 16er-Säule reicht, bleibt, auch wenn es
	# klein ist, denn deren Höhen fehlen hier noch. Das ist rund eine Pfütze auf 1200 x 1200 Blöcke.
	var puddle: Array = range(PART * PART).filter(func(i: int) -> bool: return part.wet[i] == 1) if part.wet.has(1) else []
	if puddle.size() < int(_land["lakes"]["smallest"]) and puddle.all(func(i: int) -> bool: return (i & 15) in range(1, 15) and (i >> 4) in range(1, 15)):
		for i: int in puddle:
			part.wet[i] = 0
			part.heights[i] = water
			part.grounds[i] = _shore_id
	return part


func get_height(x: int, z: int) -> int:
	return part_at(x >> 4, z >> 4).heights[(z & 15) << 4 | (x & 15)]


func cover(x: int, z: int, top: bool) -> int:
	return part_at(x >> 4, z >> 4).grounds[(z & 15) << 4 | (x & 15)] if top else _under[land_at(x, z)]


## Steht hier Wasser über dem Boden?
func is_wet(x: int, z: int) -> bool:
	return part_at(x >> 4, z >> 4).wet[(z & 15) << 4 | (x & 15)] == 1


## MEADOW, FOREST, SAND, ROCK oder SNOW. Seen gehören zu der Landschaft, in der sie liegen.
func land_at(x: int, z: int) -> int:
	return part_at(x >> 4, z >> 4).lands[(z & 15) << 4 | (x & 15)]


## Dieselbe Landschaft mit ihrer Kennung aus data/world.json, z. B. "forest".
func land_name(x: int, z: int) -> String:
	return _land["lands"][land_at(x, z)]["id"]


## Liegt unter dem obersten Block Lehm? i ist der Platz der Säule in part.
func _has_clay(part: Part, i: int, x: int, z: int) -> bool:
	return part.lands[i] < ROCK and part.heights[i] <= CLAY_LINE and _clay_noise.get_noise_2d(x, z) > CLAY_THRESHOLD


func tree_in_cell(cell_x: int, cell_z: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(cell_x, cell_z, _tree_seed))
	var chance: float = rng.randf()
	if chance >= _most_trees:
		return {}
	var x: int = cell_x * TREE_CELL + rng.randi_range(LEAF_RADIUS, TREE_CELL - 1 - LEAF_RADIUS)
	var z: int = cell_z * TREE_CELL + rng.randi_range(LEAF_RADIUS, TREE_CELL - 1 - LEAF_RADIUS)
	var land: int = land_at(x, z)
	var in_grove: bool = sites.any(func(site: Vector2i) -> bool: return Vector2(x - site.x, z - site.y).length() <= GROVE)
	if chance >= (float(_land["village_trees"]) if in_grove else _tree_share[land]):
		return {}
	var kind: String = _tree_kinds[land][rng.randi() % _tree_kinds[land].size()]
	var height: int = rng.randi_range(TREE_MIN_HEIGHT, TREE_MAX_HEIGHT)
	var crowns: Array = _kinds[kind]["crowns"][height]
	var shape: int = hash(Vector3i(cell_x, cell_z, _tree_seed + 1)) % crowns.size()
	var low: Vector2i = crowns[shape]["low"]
	var high: Vector2i = crowns[shape]["high"]
	x = clampi(x, cell_x * TREE_CELL - low.x, cell_x * TREE_CELL + TREE_CELL - 1 - high.x)  # auch eine breite Krone bleibt in ihrem Feld
	z = clampi(z, cell_z * TREE_CELL - low.y, cell_z * TREE_CELL + TREE_CELL - 1 - high.y)
	var part: Part = part_at(x >> 4, z >> 4)
	var i: int = (z & 15) << 4 | (x & 15)
	if part.wet[i] == 1 or part.grounds[i] != _ground[land] or part.heights[i] > TREE_LINE:
		return {}
	return {"base": Vector3i(x, part.heights[i] + 1, z), "height": height, "kind": kind, "shape": shape, "leaves": _kinds[kind]["leaves"],
		"reach": maxi(maxi(-low.x, -low.y), maxi(high.x, high.y)), "top": crowns[shape]["top"]}


func _leaves_of(tree: Dictionary) -> int:
	return _kinds[tree["kind"]]["number"]


func crown_of(tree: Dictionary) -> Array[Vector3i]:
	return _kinds[tree["kind"]]["crowns"][tree["height"]][tree["shape"]]["cells"]


## buffer ist immer 16 × 16 × 16, so verlangt es VoxelTerrain.
func _generate_block(buffer: VoxelBuffer, origin: Vector3i, _lod: int) -> void:
	var part: Part = part_at(origin.x >> 4, origin.z >> 4)
	if origin.y > part.highest + _tallest:
		return  # ganz Luft
	if origin.y + PART <= part.lowest - _deepest:
		buffer.fill(stone_id, CHANNEL)
		return
	for i: int in PART * PART:
		var x: int = i & 15
		var z: int = i >> 4
		var land: int = part.lands[i]
		var surface: int = part.heights[i] - origin.y
		var stone_top: int = surface - _depth[land]
		var under: int = _under[land]
		if _has_clay(part, i, origin.x + x, origin.z + z):
			under = clay_id
		_fill(buffer, x, z, PART, 0, stone_top, stone_id)
		_fill(buffer, x, z, PART, stone_top, surface, under)
		_fill(buffer, x, z, PART, surface, surface + 1, part.grounds[i])
		if part.wet[i] == 1:
			_fill(buffer, x, z, PART, surface + 1, surface + 2, _water_id)
		_add_flint(buffer, origin, x, z, stone_top)
		_add_ores(buffer, origin, x, z, stone_top)
	_add_trees(buffer, origin)
	_add_plants(buffer, origin, part)


## Gras, Blumen, Steinchen: Je 8×8-Beet ist entschieden, was dort wächst, je Säule, ob.
func _add_plants(buffer: VoxelBuffer, origin: Vector3i, part: Part) -> void:
	for i: int in PART * PART:
		var y: int = part.heights[i] + 1 - origin.y
		if y < 0 or y >= PART or part.wet[i] == 1:
			continue
		var plants: Array = _plants[part.lands[i]]
		if part.grounds[i] != _ground[part.lands[i]]:  # Ufer: Schilf nur am Wasser
			plants = _shore_plants if part.heights[i] == water else []
		if plants.is_empty():
			continue
		var x: int = i & 15
		var z: int = i >> 4
		var share: float = (hash(Vector3i(origin.x + x, origin.z + z, _plant_seed)) & 0xffff) / 65536.0
		if share >= 0.4:
			continue  # höchstens zwei von fünf Säulen sind bewachsen: Das spart mehr als die Hälfte der Fragen
		var bed: int = hash(Vector3i((origin.x + x) >> 3, (origin.z + z) >> 3, _plant_seed + 1))
		for plant: Array in plants:
			bed = (bed * 1103515245 + 12345) & 0x7fffffff
			if (bed >> 8 & 0xffff) / 65536.0 >= plant[1]:
				continue
			share -= plant[2]
			if share < 0.0:
				_set_if_inside(buffer, Vector3i(x, y, z), plant[0], true)
				break
