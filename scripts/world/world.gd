extends Node3D
## Baut beim Start Block-Bibliothek und Gelände aus den Daten und wendet die Grafik-Einstellungen an.

@onready var _terrain: VoxelTerrain = $VoxelTerrain
@onready var _sun: DirectionalLight3D = $Sun
@onready var _environment: Environment = $WorldEnvironment.environment
@onready var _viewer: VoxelViewer = $Player/VoxelViewer
@onready var _player: Player = $Player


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

	var village := Village.new(int(settings.get("unit_limit", 200)))
	var buildings_root := Node3D.new()
	buildings_root.name = "Buildings"
	add_child(buildings_root)
	_player.setup(_terrain, library, blocks, GameData.load_json(GameData.ITEMS_PATH), GameData.load_json(GameData.PLAYER_PATH),
		village, GameData.load_json(GameData.BUILDINGS_PATH), buildings_root)


## ID eines Blocks aus blocks.json; meldet einen Fehler, wenn der Block dort fehlt.
func _block_id(library: VoxelBlockyLibrary, block_name: String) -> int:
	var id: int = library.get_model_index_from_resource_name(block_name)
	if id < 0:
		push_error("Block '%s' fehlt in data/blocks.json" % block_name)
		return BlockLibrary.AIR_ID
	return id
