class_name WorldAccess
extends RefCounted
## Gemeinsamer Zugriff auf die Blockwelt für Dorfbewohner: Block lesen, abbauen, prüfen ob geladen.

const SECTION: int = 16  ## Kantenlänge eines Gelände-Abschnitts (Vorgabe von VoxelTerrain)

signal removed(pos: Vector3i, block_name: String)  ## ein Block wurde abgebaut (für den Wald: Bäume wachsen nach)
signal placed(pos: Vector3i)  ## ein Block wurde von Hand gesetzt (für den Wald: dort wächst nichts nach)

var generator: WorldGenerator
var blocks: Dictionary
var growing_trees: Dictionary = {}  ## Fußpunkte nachwachsender Bäume (pflegt Forest); Sammler lassen sie stehen

## Abschnitte des Geländes (16 Blöcke Kantenlänge), in denen etwas abgebaut oder gesetzt wurde: nur sie kommen in den Spielstand.
var changed_sections: Dictionary = {}

var _tool: VoxelTool
var _terrain: VoxelTerrain
var _library: VoxelBlockyLibrary


func _init(terrain: VoxelTerrain, library: VoxelBlockyLibrary, block_data: Dictionary, world_generator: WorldGenerator) -> void:
	_terrain = terrain
	_tool = terrain.get_voxel_tool()
	_tool.channel = VoxelBuffer.CHANNEL_TYPE
	_library = library
	blocks = block_data
	generator = world_generator


## Name des Blocks an dieser Stelle ("" = Luft).
func block_at(pos: Vector3i) -> String:
	var id: int = _tool.get_voxel(pos)
	return _library.models[id].resource_name if id > 0 and id < _library.models.size() else ""


func is_solid(pos: Vector3i) -> bool:
	return _tool.get_voxel(pos) != BlockLibrary.AIR_ID


## Strahl durch die Blockwelt (z. B. von der Kartenkamera durch den Mauszeiger); null ohne Treffer.
func raycast(from: Vector3, direction: Vector3, max_distance: float) -> VoxelRaycastResult:
	return _tool.raycast(from, direction, max_distance)


func remove(pos: Vector3i) -> void:
	var block_name: String = block_at(pos)
	_tool.set_voxel(pos, BlockLibrary.AIR_ID)
	changed_sections[_terrain.voxel_to_data_block(Vector3(pos))] = true
	removed.emit(pos, block_name)


## Setzt einen Block aus blocks.json; unbekannter Name = nichts.
func set_block(pos: Vector3i, block_name: String) -> void:
	var id: int = _library.get_model_index_from_resource_name(block_name)
	if id > 0:
		_tool.set_voxel(pos, id)
		changed_sections[_terrain.voxel_to_data_block(Vector3(pos))] = true


## Von Hand gesetzter Block (Figur): wie set_block, und der Wald erfährt davon.
func place(pos: Vector3i, block_name: String) -> void:
	set_block(pos, block_name)
	placed.emit(pos)


## Namen der Blöcke in der Reihenfolge ihrer Nummern im Gelände (ohne Luft), für SaveGame.problem.
static func block_names(block_data: Dictionary) -> Array:
	return block_data.keys()


## Für den Spielstand: jeder geänderte Abschnitt als gepackte Bytes (Abschnitt -> PackedByteArray).
## Wartet (await), bis das Gelände seine Änderungen in den Zwischenspeicher (VoxelStreamMemory) geschrieben hat.
func save_terrain() -> Dictionary:
	var tracker: VoxelSaveCompletionTracker = _terrain.save_modified_blocks()
	while is_instance_valid(_terrain) and not tracker.is_complete():
		await _terrain.get_tree().process_frame
	var result: Dictionary = {}
	if not is_instance_valid(_terrain):  # die Welt wurde inzwischen verlassen
		return result
	for section: Vector3i in changed_sections:
		var buffer := VoxelBuffer.new()
		buffer.create(SECTION, SECTION, SECTION)
		if _terrain.stream.load_voxel_block(buffer, section, 0) == VoxelStream.RESULT_BLOCK_FOUND:
			result[section] = VoxelBlockSerializer.serialize_to_byte_array(buffer, VoxelBlockSerializer.COMPRESSION_LZ4)
	return result


## Zwischenspeicher fürs Gelände, in dem die Abschnitte aus dem Spielstand schon liegen.
## Muss dem Gelände zugewiesen werden, bevor es etwas lädt (ein späterer Wechsel verwirft alles Geladene).
static func stream_with(sections: Dictionary) -> VoxelStreamMemory:
	var stream := VoxelStreamMemory.new()
	for section: Vector3i in sections:
		var buffer := VoxelBuffer.new()
		VoxelBlockSerializer.deserialize_from_byte_array(sections[section], buffer, true)
		stream.save_voxel_block(buffer, section, 0)
	return stream


func is_area_loaded(area: AABB) -> bool:
	return _tool.is_area_editable(area)


## true, wenn das Gelände rund um diese Stelle geladen ist (sonst nicht bewegen, nicht abbauen).
func is_loaded(pos: Vector3i, radius: int = 2) -> bool:
	return is_area_loaded(AABB(Vector3(pos - Vector3i.ONE * radius), Vector3.ONE * (radius * 2 + 1)))


## Trägt der Boden hier schon? Geladene Daten allein reichen nicht: die Kollision entsteht erst etwas später
## und reicht einen Block-Abschnitt weniger weit. Ohne diese Prüfung fallen Einheiten dort durch den Boden.
func has_collision(pos: Vector3i) -> bool:
	return _terrain.is_area_meshed(AABB(Vector3(pos) - Vector3(1, 2, 1), Vector3(3, 4, 3)))


## Boden = fester Block, der keine Pflanze ist ("plant" in blocks.json, z. B. Stamm und Laub).
func is_ground(pos: Vector3i) -> bool:
	var block_name: String = block_at(pos)
	return not block_name.is_empty() and not bool(blocks.get(block_name, {}).get("plant", false))


## Höhe (y) des ersten Blocks über dem Boden, von oben gesucht; Bäume zählen nicht als Boden.
## -1000, wenn nichts gefunden oder schon from_y im Boden liegt (dann wäre die Stelle in einem Hügel).
func ground_y(x: int, z: int, from_y: int, depth: int = 64) -> int:
	if is_ground(Vector3i(x, from_y, z)):
		return -1000
	for y: int in range(from_y - 1, from_y - depth, -1):
		if is_ground(Vector3i(x, y, z)):
			return y + 1
	return -1000
