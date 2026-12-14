extends Node3D
## Baut beim Start Block-Bibliothek und Gelände aus den Daten und wendet die Grafik-Einstellungen an.

const PLACE_BLOCK: String = "dirt"  # shortcut: fester Block zum Platzieren, Auswahl kommt mit dem Inventar (Etappe 3)

@onready var _terrain: VoxelTerrain = $VoxelTerrain
@onready var _sun: DirectionalLight3D = $Sun
@onready var _environment: Environment = $WorldEnvironment.environment
@onready var _viewer: VoxelViewer = $Player/VoxelViewer
@onready var _interaction: BlockInteraction = $Player/BlockInteraction


func _ready() -> void:
	var library: VoxelBlockyLibrary = BlockLibrary.build(GameData.load_json(GameData.BLOCKS_PATH))
	var mesher := VoxelMesherBlocky.new()
	mesher.library = library

	var generator := WorldGenerator.new()
	generator.grass_id = _block_id(library, "grass")
	generator.dirt_id = _block_id(library, "dirt")
	generator.stone_id = _block_id(library, "stone")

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

	_interaction.setup(_terrain, _block_id(library, PLACE_BLOCK))


## ID eines Blocks aus blocks.json; meldet einen Fehler, wenn der Block dort fehlt.
func _block_id(library: VoxelBlockyLibrary, block_name: String) -> int:
	var id: int = library.get_model_index_from_resource_name(block_name)
	if id < 0:
		push_error("Block '%s' fehlt in data/blocks.json" % block_name)
		return BlockLibrary.AIR_ID
	return id
