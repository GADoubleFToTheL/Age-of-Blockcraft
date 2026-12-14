class_name WorldAccess
extends RefCounted
## Gemeinsamer Zugriff auf die Blockwelt für Dorfbewohner: Block lesen, abbauen, prüfen ob geladen.

var generator: WorldGenerator
var blocks: Dictionary

var _tool: VoxelTool
var _library: VoxelBlockyLibrary


func _init(terrain: VoxelTerrain, library: VoxelBlockyLibrary, block_data: Dictionary, world_generator: WorldGenerator) -> void:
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


func remove(pos: Vector3i) -> void:
	_tool.set_voxel(pos, BlockLibrary.AIR_ID)


## true, wenn das Gelände rund um diese Stelle geladen ist (sonst nicht bewegen, nicht abbauen).
func is_loaded(pos: Vector3i, radius: int = 2) -> bool:
	return _tool.is_area_editable(AABB(Vector3(pos - Vector3i.ONE * radius), Vector3.ONE * (radius * 2 + 1)))


## Höhe (y) des ersten freien Blocks über dem Boden, von oben gesucht. -1000, wenn nichts gefunden.
func ground_y(x: int, z: int, from_y: int, depth: int = 64) -> int:
	for y: int in range(from_y, from_y - depth, -1):
		if is_solid(Vector3i(x, y, z)):
			return y + 1
	return -1000
