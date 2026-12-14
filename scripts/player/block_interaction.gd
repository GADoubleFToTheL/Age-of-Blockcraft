class_name BlockInteraction
extends Node
## Abbauen (Linksklick) und Platzieren (Rechtsklick) per Zielstrahl durch das Fadenkreuz.
## Angepasst aus Zylann/voxelgame (MIT), siehe CREDITS.md.

const REACH: float = 10.0  ## Reichweite ab dem Kopf der Figur

var _terrain_tool: VoxelTool
var _place_block_id: int = 0
var _cursor: MeshInstance3D

@onready var _player: Player = get_parent()
@onready var _head: Node3D = get_parent().get_node("Head")
@onready var _camera: Camera3D = get_parent().get_node("Head/ShoulderArm/SpringArm3D/Camera3D")


func setup(terrain: VoxelTerrain, place_block_id: int) -> void:
	_terrain_tool = terrain.get_voxel_tool()
	_terrain_tool.channel = VoxelBuffer.CHANNEL_TYPE
	_place_block_id = place_block_id
	_cursor = MeshInstance3D.new()
	_cursor.mesh = _create_wirecube_mesh()
	_cursor.visible = false
	terrain.add_child(_cursor)


## true, wenn ein Block an dieser Stelle den Körper der Figur überlappen würde.
static func block_overlaps_body(block_position: Vector3i, body: AABB) -> bool:
	return AABB(Vector3(block_position), Vector3.ONE).intersects(body)


func _process(_delta: float) -> void:
	if _terrain_tool == null:
		return
	var hit: VoxelRaycastResult = _pointed_voxel()
	_cursor.visible = hit != null
	if hit != null:
		_cursor.position = Vector3(hit.position)


func _unhandled_input(event: InputEvent) -> void:
	if _terrain_tool == null or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event.is_action_pressed("mine"):
		var hit: VoxelRaycastResult = _pointed_voxel()
		if hit != null:
			_terrain_tool.set_voxel(hit.position, BlockLibrary.AIR_ID)
	elif event.is_action_pressed("place"):
		var hit: VoxelRaycastResult = _pointed_voxel()
		if hit != null and not block_overlaps_body(hit.previous_position, _player.get_body_aabb()):
			_terrain_tool.set_voxel(hit.previous_position, _place_block_id)


## Strahl von der Kamera aus, damit er in 1st und 3rd Person genau durchs Fadenkreuz geht.
func _pointed_voxel() -> VoxelRaycastResult:
	var camera_distance: float = _camera.global_position.distance_to(_head.global_position)
	return _terrain_tool.raycast(_camera.global_position, -_camera.global_basis.z, REACH + camera_distance)


## Drahtwürfel als Markierung für den anvisierten Block.
static func _create_wirecube_mesh() -> ArrayMesh:
	var corners := PackedVector3Array([
		Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 0, 1), Vector3(0, 0, 1),
		Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(1, 1, 1), Vector3(0, 1, 1)])
	for i: int in corners.size():
		corners[i] = corners[i] * 1.01 - Vector3.ONE * 0.005  # rundum minimal größer, sonst verschwinden Kanten in der Blockfläche
	var edges := PackedInt32Array([0, 1, 1, 2, 2, 3, 3, 0, 4, 5, 5, 6, 6, 7, 7, 4, 0, 4, 1, 5, 2, 6, 3, 7])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = corners
	arrays[Mesh.ARRAY_INDEX] = edges
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color.BLACK
	mesh.surface_set_material(0, material)
	return mesh
