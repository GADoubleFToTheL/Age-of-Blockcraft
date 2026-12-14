class_name BlockLibrary
extends RefCounted
## Baut die Voxel-Block-Bibliothek aus data/blocks.json.
## ID 0 = Luft, danach die Blöcke in der Reihenfolge der Datei.
## shortcut: IDs hängen von der Reihenfolge in blocks.json ab, bei Spielständen (Speichern) feste IDs einführen.

const AIR_ID: int = 0


static func build(blocks: Dictionary) -> VoxelBlockyLibrary:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true

	var air := VoxelBlockyModelEmpty.new()
	air.resource_name = "air"
	var models: Array[VoxelBlockyModel] = [air]
	for block_id: String in blocks:
		var cube := VoxelBlockyModelCube.new()
		cube.resource_name = block_id
		cube.color = Color(blocks[block_id].get("color", "#ff00ff"))
		cube.set_material_override(0, material)
		models.append(cube)

	var library := VoxelBlockyLibrary.new()
	library.models = models
	library.bake()
	return library
