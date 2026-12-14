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

	_village = Village.new(int(settings.get("unit_limit", 200)))
	_world_access = WorldAccess.new(_terrain, library, blocks, generator)
	_units_data = GameData.load_json(GameData.UNITS_PATH)
	var buildings_root := Node3D.new()
	buildings_root.name = "Buildings"
	add_child(buildings_root)
	_units_root = Node3D.new()
	_units_root.name = "Units"
	add_child(_units_root)
	_player.setup(_terrain, library, blocks, GameData.load_json(GameData.ITEMS_PATH), GameData.load_json(GameData.PLAYER_PATH),
		_village, GameData.load_json(GameData.BUILDINGS_PATH), buildings_root)
	_player.get_node("BuildMode").building_placed.connect(_on_building_placed)


## Neues Gebäude: die Dorfbewohner aus "spawns" erscheinen daneben (solange unit_limit nicht erreicht ist).
## shortcut: jedes Lager bringt Dorfbewohner mit; ersetzen, sobald die Hütte Einheiten ausbildet.
func _on_building_placed(building: Building) -> void:
	var spawns: Array = building.data.get("spawns", [])
	for i: int in spawns.size():
		if not _village.has_room_for_unit():
			return
		var spawn: Dictionary = spawns[i]
		var cell := Vector2i(building.origin.x + building.size.x, building.origin.z + i)  # in einer Reihe an der Seite
		var y: int = _world_access.ground_y(cell.x, cell.y, building.origin.y + 8, 24)
		if y < -999:
			y = building.origin.y
		var villager: Villager = VILLAGER_SCENE.instantiate()
		_units_root.add_child(villager)
		villager.global_position = Vector3(cell.x + 0.5, y, cell.y + 0.5)
		villager.setup(_units_data.get(String(spawn.get("unit", "")), {}), String(spawn.get("job", "")), _world_access, _village)
		_village.units.append(villager)


## ID eines Blocks aus blocks.json; meldet einen Fehler, wenn der Block dort fehlt.
func _block_id(library: VoxelBlockyLibrary, block_name: String) -> int:
	var id: int = library.get_model_index_from_resource_name(block_name)
	if id < 0:
		push_error("Block '%s' fehlt in data/blocks.json" % block_name)
		return BlockLibrary.AIR_ID
	return id
