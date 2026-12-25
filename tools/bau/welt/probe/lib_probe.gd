extends SceneTree
## Prozessorzeit von BlockLibrary.build: ANZAHL mal bauen (0 = nur laden)
func _init() -> void:
	var blocks: Dictionary = GameData.load_game(GameData.BLOCKS_PATH)
	for i: int in int(OS.get_environment("ANZAHL")):
		var library: VoxelBlockyLibrary = BlockLibrary.build(blocks)
		print("Fassungen ", BlockLibrary._material.get_shader_parameter("layers"), " Modelle ", library.models.size())
	quit()
