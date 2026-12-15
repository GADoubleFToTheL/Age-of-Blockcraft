extends Node3D
## Baut beim Start Block-Bibliothek und Gelände aus den Daten und wendet die Grafik-Einstellungen an.

@onready var _terrain: VoxelTerrain = $VoxelTerrain
@onready var _sun: DirectionalLight3D = $Sun
@onready var _environment: Environment = $WorldEnvironment.environment
@onready var _viewer: VoxelViewer = $Player/VoxelViewer
@onready var _player: Player = $Player

const VILLAGER_SCENE: PackedScene = preload("res://scenes/units/villager.tscn")

var _village: Village
var _world_access: WorldAccess
var _units_data: Dictionary
var _units_root: Node3D


func _ready() -> void:
	var blocks: Dictionary = GameData.load_json(GameData.BLOCKS_PATH)
	var library: VoxelBlockyLibrary = BlockLibrary.build(blocks)
	var mesher := VoxelMesherBlocky.new()
	mesher.library = library

	var generator := WorldGenerator.new()
	generator.grass_id = _block_id(library, "grass")
	generator.dirt_id = _block_id(library, "dirt")
	generator.stone_id = _block_id(library, "stone")
	generator.log_id = _block_id(library, "log")
	generator.leaves_id = _block_id(library, "leaves")
	generator.clay_id = _block_id(library, "clay")
	generator.flint_id = _block_id(library, "flint")
	generator.ores = WorldGenerator.ores_from_blocks(blocks, func(block_name: String) -> int: return _block_id(library, block_name))

	_terrain.mesher = mesher
	_terrain.generator = generator

	var settings: Dictionary = GameData.load_json(GameData.SETTINGS_PATH)
	var view_distance: int = int(settings.get("view_distance", 128))
	_terrain.max_view_distance = view_distance
	_viewer.view_distance = view_distance
	var effects: Dictionary = settings.get("effects", {})
	_sun.shadow_enabled = bool(effects.get("shadows", true))
	_environment.ssao_enabled = bool(effects.get("ssao", false))
	_environment.glow_enabled = bool(effects.get("glow", false))

	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	_village = Village.new(int(settings.get("unit_limit", 200)))
	_village.research = Research.new(GameData.load_json(GameData.TECHS_PATH), GameData.load_json(GameData.AGES_PATH), items,
		GameData.load_json(GameData.MILESTONES_PATH))
	_world_access = WorldAccess.new(_terrain, library, blocks, generator)
	_units_data = GameData.load_json(GameData.UNITS_PATH)
	var buildings_root := Node3D.new()
	buildings_root.name = "Buildings"
	add_child(buildings_root)
	_units_root = Node3D.new()
	_units_root.name = "Units"
	add_child(_units_root)
	_player.setup(_terrain, library, blocks, items, GameData.load_json(GameData.PLAYER_PATH),
		_village, GameData.load_json(GameData.BUILDINGS_PATH), buildings_root,
		_world_access, settings.get("map_camera", {}), float(view_distance - 32),
		GameData.load_json(GameData.ENCHANTMENTS_PATH))
	_player.get_node("BuildMode").building_placed.connect(_on_building_placed)


func _process(delta: float) -> void:
	if _village != null:
		_village.research.add_points(_village.research_per_second() * delta)
		for building: Node3D in _village.buildings:
			(building as Building).tick_recipe(delta, _village, _player.inventory)


## Neues Gebäude: sobald es fertig gebaut ist, erscheinen daneben die Dorfbewohner aus "spawns".
func _on_building_placed(building: Building) -> void:
	if building.is_finished():
		_on_building_finished(building)
	else:
		building.finished.connect(_on_building_finished.bind(building), CONNECT_ONE_SHOT)


func _on_building_finished(building: Building) -> void:
	_village.research.notice("building", building.building_id)
	_spawn_units(building)


## Dorfbewohner aus "spawns" neben das Gebäude stellen (solange im Dorf Platz ist).
## shortcut: jedes Lager bringt Dorfbewohner mit; ersetzen, sobald die Hütte Einheiten ausbildet.
func _spawn_units(building: Building) -> void:
	var spawns: Array = building.data.get("spawns", [])
	var free: Array[Vector3] = _spawn_positions(building)
	for i: int in spawns.size():
		if not _village.has_room_for_unit():
			return
		var spawn: Dictionary = spawns[i]
		var villager: Villager = VILLAGER_SCENE.instantiate()
		_units_root.add_child(villager)
		# kein freier Platz rundherum: aufs Dach, von dort läuft er herunter
		var roof := Vector3(building.get_aabb().get_center().x, building.origin.y + building.size.y, building.get_aabb().get_center().z)
		villager.global_position = free[i] if i < free.size() else roof
		villager.setup(_units_data.get(String(spawn.get("unit", "")), {}), String(spawn.get("job", "")), _world_access, _village)
		_village.units.append(villager)


## Freie Stehplätze rund ums Gebäude: Boden darunter, 2 Blöcke Luft, in keinem anderen Gebäude.
func _spawn_positions(building: Building) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for cell: Vector2i in Building.ring_cells(building.origin, building.size):
		var y: int = _world_access.ground_y(cell.x, cell.y, building.origin.y + 8, 24)
		if y < -999 or _world_access.is_solid(Vector3i(cell.x, y, cell.y)) or _world_access.is_solid(Vector3i(cell.x, y + 1, cell.y)):
			continue
		var space := AABB(Vector3(cell.x, y, cell.y), Vector3(1, 2, 1))
		if _village.buildings.any(func(other: Building) -> bool: return other.get_aabb().intersects(space)):
			continue
		result.append(Vector3(cell.x + 0.5, y, cell.y + 0.5))
	return result


## ID eines Blocks aus blocks.json; meldet einen Fehler, wenn der Block dort fehlt.
func _block_id(library: VoxelBlockyLibrary, block_name: String) -> int:
	var id: int = library.get_model_index_from_resource_name(block_name)
	if id < 0:
		push_error("Block '%s' fehlt in data/blocks.json" % block_name)
		return BlockLibrary.AIR_ID
	return id
