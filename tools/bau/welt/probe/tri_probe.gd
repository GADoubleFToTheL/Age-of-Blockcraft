extends SceneTree
## Zeichenflächen heute gegen neu: 128x128 Blöcke, WAS=alt|neu, ZAHL, ORT="x z" in Abschnitten, PFLANZEN=0|1, NETZ=0|1 (0 = nur Blöcke erzeugen)
const EXTRA: Array = ["torch", "sand", "forest_floor", "snow", "water", "needles", "snowy_needles", "dry_leaves", "light_leaves", "tall_grass", "flower_red", "flower_blue", "flower_white", "fern", "mushrooms", "dry_grass", "reeds", "pebbles"]
const LEAVES: Array = ["log", "leaves", "needles", "snowy_needles", "dry_leaves", "light_leaves"]
const PLANTS: Array = ["tall_grass", "flower_red", "flower_blue", "flower_white", "fern", "mushrooms", "dry_grass", "reeds", "pebbles"]
func _init() -> void:
	var was: String = OS.get_environment("WAS")
	var blocks: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/blocks.json"))
	for extra: String in EXTRA: blocks[extra] = {}
	var ids: Dictionary = {}
	for name: String in blocks: ids[name] = ids.size() + 1
	var g: WorldGenerator = WorldGenerator.new() if was == "alt" else LandGenerator.new()
	for part: String in ["grass", "dirt", "stone", "log", "leaves", "clay", "flint"]: g.set(part + "_id", ids[part])
	g.tree_chance = 0.6
	if was == "neu":
		var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/land.json"))
		if OS.get_environment("PFLANZEN") == "0":
			config["shore_plants"] = {}
			for land: Dictionary in config["lands"]: land["plants"] = {}
		(g as LandGenerator).configure(config, int(OS.get_environment("ZAHL")), ids)
	var solid := StandardMaterial3D.new(); var water := StandardMaterial3D.new(); var green := StandardMaterial3D.new()
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in 14:
		for v: Vector3 in [Vector3(0.4, 0, 0.1 + k * 0.05), Vector3(0.6, 0, 0.1 + k * 0.05), Vector3(0.6, 0.6, 0.1 + k * 0.05), Vector3(0.4, 0, 0.1 + k * 0.05), Vector3(0.6, 0.6, 0.1 + k * 0.05), Vector3(0.4, 0.6, 0.1 + k * 0.05)]:
			st.set_normal(Vector3.UP); st.set_uv(Vector2(0.5, v.y)); st.add_vertex(v)
	st.index(); var plant_mesh: ArrayMesh = st.commit()
	var library := VoxelBlockyLibrary.new(); var models: Array[VoxelBlockyModel] = [VoxelBlockyModelEmpty.new()]
	for name: String in blocks:
		if name in PLANTS:
			var plant := VoxelBlockyModelMesh.new(); plant.mesh = plant_mesh; plant.transparency_index = 4; plant.culls_neighbors = false; plant.set_material_override(0, green); plant.set_mesh_collision_enabled(0, false); models.append(plant)
		else:
			var cube := VoxelBlockyModelCube.new(); cube.transparency_index = 2 if name == "water" else int(name in LEAVES); cube.height = 0.85 if name == "water" else 1.0
			cube.set_material_override(0, water if name == "water" else solid); models.append(cube)
	library.models = models; library.bake()
	var mesher := VoxelMesherBlocky.new(); mesher.library = library
	var at: PackedStringArray = OS.get_environment("ORT").split(" "); var from := Vector3i(int(at[0]), -3, int(at[1]))
	var whole := VoxelBuffer.new(); whole.create(160, 112, 160); whole.set_channel_depth(0, VoxelBuffer.DEPTH_16_BIT)
	for x: int in 10: for z: int in 10: for y: int in 7:
		var b := VoxelBuffer.new(); b.create(16, 16, 16); b.set_channel_depth(0, VoxelBuffer.DEPTH_16_BIT)
		g._generate_block(b, (from + Vector3i(x - 1, y, z - 1)) * 16, 0)
		whole.copy_channel_from_area(b, Vector3i.ZERO, Vector3i(16, 16, 16), Vector3i(x, y, z) * 16, 0)
	var tris: Dictionary = {"boden": 0, "wasser": 0, "pflanzen": 0}; var parts: int = 0
	if OS.get_environment("NETZ") != "0":
		for x: int in 8: for z: int in 8: for y: int in 5:
			var b := VoxelBuffer.new(); b.create(18, 18, 18); b.set_channel_depth(0, VoxelBuffer.DEPTH_16_BIT)
			var o := Vector3i(x + 1, y + 1, z + 1) * 16 - Vector3i.ONE
			b.copy_channel_from_area(whole, o, o + Vector3i(18, 18, 18), Vector3i.ZERO, 0)
			var mesh: Mesh = mesher.build_mesh(b, [])
			if mesh == null: continue
			for i: int in mesh.get_surface_count():
				parts += 1
				tris[{solid: "boden", water: "wasser", green: "pflanzen"}[mesh.surface_get_material(i)]] += mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX].size() / 3
	var hash_of: int = hash(whole.get_channel_as_byte_array(0))
	print("%s Zahl %s Ort %s Pflanzen %s: %s, Netz-Teile %d, Prüfsumme %d" % [was, OS.get_environment("ZAHL"), at, OS.get_environment("PFLANZEN"), tris, parts, hash_of])
	quit()
