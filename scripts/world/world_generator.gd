class_name WorldGenerator
extends VoxelGeneratorScript
## Hügelgelände: oben Gras, darunter Erde (in Tälern stellenweise Lehm), tiefer Stein mit Feuerstein-Adern.
## Dazu Bäume. Angepasst aus Zylann/voxelgame (MIT), siehe CREDITS.md.
## Das ist die Welt aller Spielstände von früher (Fassung 1). Sie bleibt Block für Block, wie sie ist (tests/test_land.gd). Fassung 2: LandGenerator.

const CHANNEL: int = VoxelBuffer.CHANNEL_TYPE
const BLOCKS: Array[String] = ["grass", "dirt", "stone", "log", "leaves", "clay", "flint"]  ## daraus besteht es, dazu kommen die Erze
const HEIGHT_AMPLITUDE: float = 24.0
const DIRT_DEPTH: int = 3

const TREE_CELL: int = 8  ## höchstens ein Baum pro 8×8-Feld
const TREE_MIN_HEIGHT: int = 4
const TREE_MAX_HEIGHT: int = 6
const LEAF_RADIUS: int = 2  ## Stamm steht 2–5 im Feld, so bleibt das Laub im eigenen Feld

const CLAY_MAX_HEIGHT: int = -2  ## Lehm nur in Tälern
const CLAY_THRESHOLD: float = 0.2
const FLINT_DEPTH: int = 12  ## Feuerstein nur in den obersten Steinschichten
const FLINT_THRESHOLD: float = 0.65

var highest: int = 24  ## höher liegt der Boden nirgends …
var lowest: int = -24  ## … und tiefer auch nicht
var middle: int = 0  ## auf dieser Höhe sitzt das Auge der Karte
var water: int = -1000000  ## auf dieser Höhe steht das Wasser der Seen: Hier gibt es keine
var tree_chance: float = 0.3  ## Anteil der Felder mit Baum (data/world.json)
var grass_id: int = 0
var dirt_id: int = 0
var stone_id: int = 0
var log_id: int = 0
var leaves_id: int = 0
var clay_id: int = 0
var flint_id: int = 0
## Erze aus blocks.json ("ore"), siehe ores_from_blocks: {id, min_depth, max_depth, threshold, noise}
var ores: Array[Dictionary] = []

var _noise := FastNoiseLite.new()
var _clay_noise := FastNoiseLite.new()
var _flint_noise := FastNoiseLite.new()


func _init() -> void:
	_noise.frequency = 1.0 / 128.0
	_noise.fractal_octaves = 4
	_clay_noise.seed = 1
	_clay_noise.frequency = 1.0 / 24.0
	_flint_noise.seed = 2
	_flint_noise.frequency = 1.0 / 6.0
	_flint_noise.fractal_type = FastNoiseLite.FRACTAL_NONE


func _get_used_channels_mask() -> int:
	return 1 << CHANNEL


## Unter welchen Nummern die Blöcke im Gelände stehen, und welche davon Erze sind (blocks: data/blocks.json).
func use_blocks(blocks: Dictionary, library: VoxelBlockyLibrary) -> void:
	for block_name: String in BLOCKS:
		set(block_name + "_id", number_of(block_name, library))
	ores = ores_from_blocks(blocks, number_of.bind(library))


## Nummer dieses Blocks im Gelände. Fehlt er in den Daten, bleibt dort Luft.
static func number_of(block_name: String, library: VoxelBlockyLibrary) -> int:
	var id: int = library.get_model_index_from_resource_name(block_name)
	if id < 0:
		push_error("Block '%s' fehlt in data/blocks.json" % block_name)
	return maxi(id, BlockLibrary.AIR_ID)


## Höhe (y) des obersten Grasblocks an dieser Stelle.
func get_height(x: int, z: int) -> int:
	return roundi(_noise.get_noise_2d(x, z) * HEIGHT_AMPLITUDE)


## Nummer des Blocks, der hier ganz oben wächst (top) oder gleich darunter liegt. Lehm zählt nicht mit.
func cover(_x: int, _z: int, top: bool) -> int:
	return grass_id if top else dirt_id


## Baum in einem 8×8-Feld: {} oder {"base": Fußpunkt des Stamms, "height": Stammhöhe, "leaves": Block der Krone, "reach": so weit ragt sie zur
## Seite, "top": so hoch über dem Fußpunkt liegt ihr oberster Block}.
## Fester Zufall aus den Feld-Koordinaten, damit jeder Start und jeder Block denselben Baum sieht.
func tree_in_cell(cell_x: int, cell_z: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(cell_x, cell_z))
	if rng.randf() >= tree_chance:
		return {}
	var x: int = cell_x * TREE_CELL + rng.randi_range(LEAF_RADIUS, TREE_CELL - 1 - LEAF_RADIUS)
	var z: int = cell_z * TREE_CELL + rng.randi_range(LEAF_RADIUS, TREE_CELL - 1 - LEAF_RADIUS)
	var height: int = rng.randi_range(TREE_MIN_HEIGHT, TREE_MAX_HEIGHT)
	return {"base": Vector3i(x, get_height(x, z) + 1, z), "height": height, "leaves": "leaves", "reach": LEAF_RADIUS, "top": height}


func _generate_block(buffer: VoxelBuffer, origin: Vector3i, _lod: int) -> void:
	var size: Vector3i = buffer.get_size()
	if origin.y > HEIGHT_AMPLITUDE + TREE_MAX_HEIGHT + 2:
		return  # ganz Luft
	for z: int in size.z:
		for x: int in size.x:
			var height: int = get_height(origin.x + x, origin.z + z)
			var surface: int = height - origin.y
			var under_grass: int = dirt_id
			if height <= CLAY_MAX_HEIGHT and _clay_noise.get_noise_2d(origin.x + x, origin.z + z) > CLAY_THRESHOLD:
				under_grass = clay_id
			_fill(buffer, x, z, size.y, -size.y, surface - DIRT_DEPTH, stone_id)
			_fill(buffer, x, z, size.y, surface - DIRT_DEPTH, surface, under_grass)
			_fill(buffer, x, z, size.y, surface, surface + 1, grass_id)
			_add_flint(buffer, origin, x, z, surface - DIRT_DEPTH)
			_add_ores(buffer, origin, x, z, surface - DIRT_DEPTH)
	_add_trees(buffer, origin)


## Füllt eine Säule von from_y bis (ohne) to_y, beschnitten auf den Block.
func _fill(buffer: VoxelBuffer, x: int, z: int, size: int, from_y: int, to_y: int, block: int) -> void:
	from_y = maxi(from_y, 0)
	to_y = mini(to_y, size)
	if from_y < to_y:
		buffer.fill_area(block, Vector3i(x, from_y, z), Vector3i(x + 1, to_y, z + 1), CHANNEL)


## Feuerstein-Adern im Stein direkt unter der Erdschicht (stone_top = erste Höhe ohne Stein, im Block gezählt).
func _add_flint(buffer: VoxelBuffer, origin: Vector3i, x: int, z: int, stone_top: int) -> void:
	for y: int in range(maxi(stone_top - FLINT_DEPTH, 0), mini(stone_top, buffer.get_size().y)):
		if _flint_noise.get_noise_3d(origin.x + x, origin.y + y, origin.z + z) > FLINT_THRESHOLD:
			buffer.set_voxel(flint_id, x, y, z, CHANNEL)


## Erze aus den Block-Daten: "ore": {min_depth, max_depth (Blöcke unter der Steinoberkante), size (Adergröße), threshold
## (höher = seltener)}. id_of wandelt den Blocknamen in die Nummer im Gelände um.
static func ores_from_blocks(blocks: Dictionary, id_of: Callable) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for block_id: String in blocks:
		var ore: Dictionary = blocks[block_id].get("ore", {})
		if ore.is_empty():
			continue
		var noise := FastNoiseLite.new()
		noise.seed = hash(block_id)  # jedes Erz eigene Adern, bei jedem Start gleich
		noise.frequency = 1.0 / float(ore.get("size", 5.0))
		noise.fractal_type = FastNoiseLite.FRACTAL_NONE
		result.append({"id": int(id_of.call(block_id)), "min_depth": int(ore.get("min_depth", 1)),
			"max_depth": int(ore.get("max_depth", 8)), "threshold": float(ore.get("threshold", 0.7)), "noise": noise})
	return result


## Erz ersetzt nur Stein (Feuerstein bleibt), im eigenen Tiefenbereich unter der Steinoberkante.
func _add_ores(buffer: VoxelBuffer, origin: Vector3i, x: int, z: int, stone_top: int) -> void:
	for ore: Dictionary in ores:
		var noise: FastNoiseLite = ore["noise"]
		for y: int in range(maxi(stone_top - int(ore["max_depth"]), 0), mini(stone_top - int(ore["min_depth"]) + 1, buffer.get_size().y)):
			if buffer.get_voxel(x, y, z, CHANNEL) == stone_id \
					and noise.get_noise_3d(origin.x + x, origin.y + y, origin.z + z) > float(ore["threshold"]):
				buffer.set_voxel(int(ore["id"]), x, y, z, CHANNEL)


## Setzt alle Bäume, die diesen Block berühren. Laub nur in Luft, damit Hänge nicht überschrieben werden.
func _add_trees(buffer: VoxelBuffer, origin: Vector3i) -> void:
	var size: Vector3i = buffer.get_size()
	for cell_z: int in range(floori(origin.z / float(TREE_CELL)), floori((origin.z + size.z - 1) / float(TREE_CELL)) + 1):
		for cell_x: int in range(floori(origin.x / float(TREE_CELL)), floori((origin.x + size.x - 1) / float(TREE_CELL)) + 1):
			var tree: Dictionary = tree_in_cell(cell_x, cell_z)
			if tree.is_empty():
				continue
			var base: Vector3i = tree["base"] - origin
			if base.y >= size.y or base.y + int(tree["top"]) < 0:
				continue  # liegt ganz darüber oder darunter
			for y: int in int(tree["height"]):
				_set_if_inside(buffer, base + Vector3i(0, y, 0), log_id, false)
			for offset: Vector3i in crown_of(tree):
				_set_if_inside(buffer, base + offset, _leaves_of(tree), true)


## Nummer des Laubs an diesem Baum.
func _leaves_of(_tree: Dictionary) -> int:
	return leaves_id


## Laub-Zellen an diesem Baum aus tree_in_cell, gemessen vom Fußpunkt des Stamms.
func crown_of(tree: Dictionary) -> Array[Vector3i]:
	return crown_offsets(tree["height"])


## Laub-Zellen einer Krone, gemessen vom Fußpunkt des Stamms (auch für nachwachsende Bäume, siehe Forest).
static func crown_offsets(height: int) -> Array[Vector3i]:
	var result: Array[Vector3i] = []
	var top: int = height - 1
	for dy: int in range(-2, 2):
		var radius: int = LEAF_RADIUS if dy < 0 else 1
		for dz: int in range(-radius, radius + 1):
			for dx: int in range(-radius, radius + 1):
				if absi(dx) == radius and absi(dz) == radius and radius > 1:
					continue  # Ecken weglassen, damit die Krone rund wirkt
				result.append(Vector3i(dx, top + dy, dz))
	return result


func _set_if_inside(buffer: VoxelBuffer, pos: Vector3i, block: int, only_air: bool) -> void:
	var size: Vector3i = buffer.get_size()
	if pos.x < 0 or pos.y < 0 or pos.z < 0 or pos.x >= size.x or pos.y >= size.y or pos.z >= size.z:
		return
	if only_air and buffer.get_voxel(pos.x, pos.y, pos.z, CHANNEL) != BlockLibrary.AIR_ID:
		return
	buffer.set_voxel(block, pos.x, pos.y, pos.z, CHANNEL)
