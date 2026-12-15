class_name BuildMode
extends Node
## Bau-Modus (Taste B): ein halb durchsichtiger Kasten zeigt den Bauplatz, grün = geht, rot = geht nicht.
## Linksklick baut, B oder Esc bricht ab. Der Boden unter dem Gebäude wird aufgefüllt, darüber freigeräumt.

signal building_placed(building: Building)
signal hint(text: String, seconds: float)

const BUILDING_ID: String = "storehouse"  # shortcut: nur das Lager; Gebäude-Auswahl kommt mit der Kartenansicht (Etappe 5)
const BUILDING_SCENE: PackedScene = preload("res://scenes/buildings/building.tscn")
const FILL_DEPTH: int = 3  ## so tief wird unter dem Gebäude aufgefüllt
const BUILD_REACH: float = 20.0
const COLOR_OK: Color = Color(0.2, 0.9, 0.3, 0.35)
const COLOR_BAD: Color = Color(0.9, 0.2, 0.2, 0.35)

var active: bool = false

var _tool: VoxelTool
var _library: VoxelBlockyLibrary
var _village: Village
var _buildings: Dictionary
var _items: Dictionary
var _inventory: Inventory
var _root: Node3D
var _ghost: MeshInstance3D
var _material: StandardMaterial3D
var _origin: Vector3i
var _problem: String = ""  ## warum hier nicht gebaut werden kann; leer = es geht
var _shown_hint: String = ""

@onready var _player: Player = get_parent()
@onready var _interaction: BlockInteraction = get_parent().get_node("BlockInteraction")


func setup(terrain: VoxelTerrain, library: VoxelBlockyLibrary, village: Village, buildings: Dictionary,
		items: Dictionary, inventory: Inventory, root: Node3D) -> void:
	_tool = terrain.get_voxel_tool()
	_tool.channel = VoxelBuffer.CHANNEL_TYPE
	_library = library
	_village = village
	_buildings = buildings
	_items = items
	_inventory = inventory
	_root = root
	_material = StandardMaterial3D.new()
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var box := BoxMesh.new()
	box.size = Vector3(Building.size_of(_buildings.get(BUILDING_ID, {})))
	box.material = _material
	_ghost = MeshInstance3D.new()
	_ghost.mesh = box
	_ghost.visible = false
	root.add_child(_ghost)


func set_active(enabled: bool) -> void:
	if _tool == null or enabled == active:
		return
	active = enabled
	_ghost.visible = enabled
	_problem = "Zeig auf den Boden"  # erst nach der ersten Prüfung in _process darf gebaut werden
	_shown_hint = ""
	if not enabled:
		hint.emit("", 0.0)


## Grundfläche: Gebäude steht mittig auf dem anvisierten Block (untere Ecke, kleinstes x/z).
static func footprint_origin(ground: Vector3i, size: Vector3i) -> Vector3i:
	return Vector3i(ground.x - floori(size.x / 2.0), ground.y + 1, ground.z - floori(size.z / 2.0))


## Blöcke, die frei werden: das Gebäude selbst und eine Lage Luft darüber.
static func cells_to_clear(origin: Vector3i, size: Vector3i) -> Array[Vector3i]:
	return _cells(origin, Vector3i(size.x, size.y + 1, size.z))


## Blöcke unter dem Gebäude, die aufgefüllt werden, falls dort Luft ist.
static func cells_to_fill(origin: Vector3i, size: Vector3i, depth: int) -> Array[Vector3i]:
	return _cells(origin - Vector3i(0, depth, 0), Vector3i(size.x, depth, size.z))


## Alles, was beim Bauen verändert wird: aufgefüllter Boden darunter, Gebäude, Luftlage darüber.
static func edit_area(origin: Vector3i, size: Vector3i) -> AABB:
	return AABB(Vector3(origin - Vector3i(0, FILL_DEPTH, 0)), Vector3(size + Vector3i(0, FILL_DEPTH + 1, 0)))


## Kosten als Text, z. B. „20 Holz, 5 Stein“.
static func cost_text(cost: Dictionary, items: Dictionary) -> String:
	var parts: PackedStringArray = []
	for item_id: String in cost:
		parts.append("%d %s" % [int(cost[item_id]), String(items.get(item_id, {}).get("name", item_id))])
	return ", ".join(parts)


func _process(_delta: float) -> void:
	if not active:
		return
	var data: Dictionary = _buildings.get(BUILDING_ID, {})
	var size: Vector3i = Building.size_of(data)
	var hit: VoxelRaycastResult = _interaction.pointed_voxel(BUILD_REACH)
	_ghost.visible = hit != null
	if hit == null:
		_problem = "Zeig auf den Boden"
	else:
		_origin = footprint_origin(hit.position, size)
		_ghost.position = Vector3(_origin) + Vector3(size) / 2.0
		_problem = _find_problem(data, size)
	_material.albedo_color = COLOR_OK if _problem.is_empty() else COLOR_BAD
	var text: String = "%s bauen (%s) – Linksklick: bauen, B: abbrechen" % [
		String(data.get("name", BUILDING_ID)), cost_text(data.get("cost", {}), _items)]
	if not _problem.is_empty():
		text += "\n" + _problem
	if text != _shown_hint:
		_shown_hint = text
		hint.emit(text, INF)


func _unhandled_input(event: InputEvent) -> void:
	if active and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and event.is_action_pressed("mine"):
		get_viewport().set_input_as_handled()
		if _problem.is_empty() and _ghost.visible:
			_place()


func _find_problem(data: Dictionary, size: Vector3i) -> String:
	var lacking: Dictionary = _village.missing(data.get("cost", {}), _inventory)
	if not lacking.is_empty():
		return "Es fehlen: " + cost_text(lacking, _items)
	var area: AABB = edit_area(_origin, size)
	if area.intersects(_player.get_body_aabb()):
		return "Du stehst im Weg"
	for unit: Node3D in _village.units:
		if area.intersects((unit as Villager).get_body_aabb()):
			return "Ein Dorfbewohner steht im Weg"
	for building: Node3D in _village.buildings:
		var other := building as Building
		if area.intersects(edit_area(other.origin, other.size)):
			return "Hier steht schon etwas"
	if not _tool.is_area_editable(area):
		return "Gelände lädt noch"
	return ""


func _place() -> void:
	var data: Dictionary = _buildings[BUILDING_ID]
	if not _village.pay(data.get("cost", {}), _inventory):
		return
	var size: Vector3i = Building.size_of(data)
	var foundation: int = _library.get_model_index_from_resource_name(String(data.get("foundation", "")))
	if foundation > 0:
		for cell: Vector3i in cells_to_fill(_origin, size, FILL_DEPTH):
			if _tool.get_voxel(cell) == BlockLibrary.AIR_ID:
				_tool.set_voxel(cell, foundation)
	for cell: Vector3i in cells_to_clear(_origin, size):
		_tool.set_voxel(cell, BlockLibrary.AIR_ID)
	var building: Building = BUILDING_SCENE.instantiate()
	_root.add_child(building)
	building.setup(BUILDING_ID, data, _origin, true)
	_village.buildings.append(building)
	set_active(false)
	building_placed.emit(building)
	if not building.is_finished():
		hint.emit("Baustelle gesetzt – linke Maustaste darauf halten zum Bauen", 4.0)


static func _cells(origin: Vector3i, size: Vector3i) -> Array[Vector3i]:
	var cells: Array[Vector3i] = []
	for x: int in size.x:
		for y: int in size.y:
			for z: int in size.z:
				cells.append(origin + Vector3i(x, y, z))
	return cells
