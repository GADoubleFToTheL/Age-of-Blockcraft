extends Node3D
## Baut beim Start Block-Bibliothek und Gelände aus den Daten und wendet die Grafik-Einstellungen an.

const PLACE_BLOCK: String = "dirt"  # shortcut: fester Block zum Platzieren, Auswahl kommt mit dem Inventar (Etappe 3)

@onready var _terrain: VoxelTerrain = $VoxelTerrain
@onready var _sun: DirectionalLight3D = $Sun
@onready var _viewer: VoxelViewer = $Player/VoxelViewer
@onready var _interaction: BlockInteraction = $Player/BlockInteraction


func _ready() -> void:
	var library: VoxelBlockyLibrary = BlockLibrary.build(GameData.load_json(GameData.BLOCKS_PATH))
	var mesher := VoxelMesherBlocky.new()
	mesher.library = library

	var generator := WorldGenerator.new()
	generator.grass_id = library.get_model_index_from_resource_name("grass")
	generator.dirt_id = library.get_model_index_from_resource_name("dirt")
	generator.stone_id = library.get_model_index_from_resource_name("stone")

	_terrain.mesher = mesher
	_terrain.generator = generator

	var settings: Dictionary = GameData.load_json(GameData.SETTINGS_PATH)
	var view_distance: int = int(settings.get("view_distance", 128))
	_terrain.max_view_distance = view_distance
	_viewer.view_distance = view_distance
	_sun.shadow_enabled = bool(settings.get("effects", {}).get("shadows", true))

	_interaction.setup(_terrain, library.get_model_index_from_resource_name(PLACE_BLOCK))
