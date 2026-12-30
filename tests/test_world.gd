extends GdUnitTestSuite
## Block-Bibliothek, Gelände-Schichten und „kein Block in der Figur".


func test_library_matches_blocks_json() -> void:
	var blocks: Dictionary = GameData.load_json(GameData.BLOCKS_PATH)
	var library: VoxelBlockyLibrary = BlockLibrary.build(blocks)
	assert_int(library.models.size()).is_equal(blocks.size() + 1)
	assert_int(library.get_model_index_from_resource_name("air")).is_equal(BlockLibrary.AIR_ID)
	var expected_id: int = 1
	for block_id: String in blocks:
		assert_int(library.get_model_index_from_resource_name(block_id)).is_equal(expected_id)
		var model: VoxelBlockyModel = library.models[expected_id]
		var textured: bool = BlockLibrary.is_textured(blocks[block_id])
		assert_that(model.color).is_equal(Color.WHITE if textured else Color(blocks[block_id]["color"]))
		expected_id += 1


func test_block_without_picture_keeps_its_colour() -> void:
	var blocks: Dictionary = {
		"plain": {"color": "#ff0000"},
		"typo": {"color": "#00ff00", "texture": "gibt_es_nicht"},  # Bild fehlt: nicht weiß, sondern die Farbe
		"half": {"color": "#0000ff", "texture": {"top": "gibt_es_nicht", "side": "stone"}},
		"none": {"color": "#ffff00", "texture": null},
		"stone": {"color": "#888888", "texture": "stone"},
	}
	var library: VoxelBlockyLibrary = BlockLibrary.build(blocks)
	for id: String in ["plain", "typo", "half", "none"]:
		var cube := library.models[library.get_model_index_from_resource_name(id)] as VoxelBlockyModelCube
		assert_that(cube.color).override_failure_message("%s hat nicht seine Farbe" % id).is_equal(Color(blocks[id]["color"]))
		assert_that(cube.get_tile(VoxelBlockyModel.SIDE_POSITIVE_Y)).is_equal(Vector2i.ZERO)  # das weiße Feld
		assert_int(BlockLibrary.any_side(blocks[id])).is_equal(0)  # ebenso seine Splitter
	var stone := library.models[library.get_model_index_from_resource_name("stone")] as VoxelBlockyModelCube
	assert_that(stone.color).is_equal(Color.WHITE)
	assert_that(stone.get_tile(VoxelBlockyModel.SIDE_POSITIVE_Y)).is_not_equal(Vector2i.ZERO)
	assert_int(BlockLibrary.any_side(blocks["stone"])).is_equal(stone.get_tile(VoxelBlockyModel.SIDE_POSITIVE_Y).x)
	assert_int(BlockLibrary.picture_stack().get_layers()).is_greater(1)


## Der Shader weiß, was Laub ist (dort scheint der Himmel durch) und was hervorschaut, wo der Boden ausgetreten ist: oben blanke Erde, an der Seite auch.
func test_the_shader_knows_leaves_and_worn_ground() -> void:
	var blocks: Dictionary = GameData.load_json(GameData.BLOCKS_PATH)
	var library: VoxelBlockyLibrary = BlockLibrary.build(blocks)
	var grass := library.models[library.get_model_index_from_resource_name("grass")] as VoxelBlockyModelCube
	var side: int = grass.get_tile(VoxelBlockyModel.SIDE_POSITIVE_X).x
	var top: int = grass.get_tile(VoxelBlockyModel.SIDE_POSITIVE_Y).x
	var plants: PackedInt32Array = grass.get_material_override(0).get_shader_parameter("plants")
	assert_array([plants[BlockLibrary.any_side(blocks["leaves"])], plants[BlockLibrary.any_side(blocks["log"])], plants[side]]).is_equal([2, 1, 0])
	var worn: PackedInt32Array = grass.get_material_override(0).get_shader_parameter("worn")
	assert_int(worn[top]).is_not_equal(0)
	assert_int(worn[side]).is_equal(BlockLibrary.any_side(blocks["dirt"]))
	assert_int(worn[BlockLibrary.any_side(blocks["stone"])]).is_equal(0)


## Durch ein Fenster sieht man, gehen und schießen kann niemand hindurch. Jede Seite zeigt das ganze Bild, und gezeichnet wird es nach dem Wasser dahinter.
func test_glass_is_a_clear_wall() -> void:
	var library: VoxelBlockyLibrary = BlockLibrary.build(GameData.load_json(GameData.BLOCKS_PATH))
	var glass := library.models[library.get_model_index_from_resource_name("glass")] as VoxelBlockyModelCube
	var water: VoxelBlockyModel = library.models[library.get_model_index_from_resource_name("water")]
	assert_int(glass.collision_mask).is_equal(1)
	assert_bool(glass.is_mesh_collision_enabled(0)).is_true()
	assert_that(glass.atlas_size_in_tiles).is_equal(Vector2i.ONE)
	assert_int(glass.get_material_override(0).render_priority).is_greater(water.get_material_override(0).render_priority)


## Auch unter einem Block direkt über dem See bleibt die Oberfläche, sonst läge unter jeder Brücke ein trockenes Loch. Zwischen zwei
## Wasserblöcken steht keine Wand.
func test_the_lake_goes_on_under_a_bridge() -> void:
	var library: VoxelBlockyLibrary = BlockLibrary.build(GameData.load_json(GameData.BLOCKS_PATH))
	var mesher := VoxelMesherBlocky.new()
	mesher.library = library
	var voxels := VoxelBuffer.new()
	voxels.create(5, 5, 5)
	var cells: Dictionary[Vector3i, String] = {Vector3i(1, 1, 1): "water", Vector3i(2, 1, 1): "water", Vector3i(1, 2, 1): "planks"}  # gezeichnet wird ab (1, 1, 1)
	for cell: Vector3i in cells:
		voxels.set_voxel_v(library.get_model_index_from_resource_name(cells[cell]), cell, VoxelBuffer.CHANNEL_TYPE)
	var mesh: Mesh = mesher.build_mesh(voxels, [])
	var water: Material = library.models[library.get_model_index_from_resource_name("water")].get_material_override(0)
	var faces: Array[int] = [0, 0, 0]  # oben links, oben rechts, dazwischen
	for i: int in mesh.get_surface_count():
		if mesh.surface_get_material(i) != water:
			continue
		var arrays: Array = mesh.surface_get_arrays(i)
		for k: int in (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3:
			var middle := Vector3.ZERO
			for corner: int in 3:
				middle += arrays[Mesh.ARRAY_VERTEX][arrays[Mesh.ARRAY_INDEX][k * 3 + corner]] / 3.0
			if is_equal_approx(middle.y, 0.85):
				faces[int(middle.x > 1.0)] += 1
			elif is_equal_approx(middle.x, 1.0):
				faces[2] += 1
	assert_array(faces).is_equal([2, 2, 0])


func test_block_faces_come_from_the_data() -> void:
	assert_array(BlockLibrary.faces_of({"texture": "stone"})).is_equal(["stone", "stone", "stone"])
	assert_array(BlockLibrary.faces_of({"texture": {"top": "a", "side": "b", "bottom": "c"}})).is_equal(["a", "b", "c"])
	assert_array(BlockLibrary.faces_of({"texture": {"side": "b"}})).is_equal(["b", "b", "b"])
	assert_array(BlockLibrary.faces_of({"color": "#ff0000"})).is_equal(["", "", ""])
	assert_array(BlockLibrary.faces_of({"texture": null})).is_equal(["", "", ""])
	assert_array(BlockLibrary.faces_of({"texture": 5})).is_equal(["", "", ""])


func test_every_picture_is_stacked_once() -> void:
	var blocks: Dictionary = {
		"plain": {"color": "#ff0000"},
		"grass": {"texture": {"top": "grass_top", "side": "grass_side", "bottom": "dirt"}},
		"dirt": {"texture": "dirt"},
	}
	# Platz 0 bleibt weiß für einfarbige Blöcke, jedes Bild kommt nur einmal vor.
	assert_array(BlockLibrary.tile_names(blocks)).is_equal(["", "grass_top", "grass_side", "dirt"])


func test_grass_shows_three_different_pictures() -> void:
	var blocks: Dictionary = GameData.load_json(GameData.BLOCKS_PATH)
	var library: VoxelBlockyLibrary = BlockLibrary.build(blocks)
	var grass := library.models[library.get_model_index_from_resource_name("grass")] as VoxelBlockyModelCube
	var top: Vector2i = grass.get_tile(VoxelBlockyModel.SIDE_POSITIVE_Y)
	var side: Vector2i = grass.get_tile(VoxelBlockyModel.SIDE_POSITIVE_X)
	var bottom: Vector2i = grass.get_tile(VoxelBlockyModel.SIDE_NEGATIVE_Y)
	assert_that(top).is_not_equal(side)
	assert_that(side).is_not_equal(bottom)
	assert_that(grass.get_tile(VoxelBlockyModel.SIDE_NEGATIVE_Z)).is_equal(side)
	var dirt := library.models[library.get_model_index_from_resource_name("dirt")] as VoxelBlockyModelCube
	assert_that(dirt.get_tile(VoxelBlockyModel.SIDE_POSITIVE_Y)).is_equal(bottom)


## Jeder Block muss im Stapel genau bei der ersten Fassung seines Bildes landen, sonst zeigt Stein zum Beispiel Gras.
func test_blocks_point_at_their_own_picture() -> void:
	var blocks: Dictionary = GameData.load_json(GameData.BLOCKS_PATH)
	var library: VoxelBlockyLibrary = BlockLibrary.build(blocks)
	var stone := library.models[library.get_model_index_from_resource_name("stone")] as VoxelBlockyModelCube
	var material := stone.get_material_override(0) as ShaderMaterial
	var pictures := material.get_shader_parameter("pictures") as Texture2DArray
	var reliefs := material.get_shader_parameter("reliefs") as Texture2DArray
	var variants: PackedInt32Array = material.get_shader_parameter("variants")
	assert_int(pictures.get_layers()).is_equal(variants.size())
	assert_int(reliefs.get_layers()).is_equal(variants.size())
	assert_int(material.get_shader_parameter("layers")).is_equal(variants.size())
	assert_int(variants.size()).override_failure_message("mehr Bilder, als der Shader fassen kann (variants[256] in blocks.gdshader)").is_less_equal(256)
	assert_int(stone.atlas_size_in_tiles.x).is_equal(variants.size())
	var expected: int = 1  # Platz 0 ist das weiße Feld
	for tile_name: String in BlockLibrary.tile_names(blocks).slice(1):
		var sheet := load(BlockLibrary.TILE_DIR + tile_name + ".png") as Texture2D
		assert_int(sheet.get_height() % sheet.get_width()).override_failure_message(tile_name + ": die Fassungen sind nicht quadratisch").is_equal(0)
		var count: int = sheet.get_height() / sheet.get_width()
		for block_id: String in blocks:
			var faces: Array[String] = BlockLibrary.faces_of(blocks[block_id])
			var model: VoxelBlockyModel = library.models[library.get_model_index_from_resource_name(block_id)]
			for face: Array in [[0, VoxelBlockyModel.SIDE_POSITIVE_Y, Vector3.UP], [1, VoxelBlockyModel.SIDE_POSITIVE_X, Vector3.RIGHT], [2, VoxelBlockyModel.SIDE_NEGATIVE_Y, Vector3.DOWN]]:
				if faces[face[0]] == tile_name:
					var place: int = (model as VoxelBlockyModelCube).get_tile(face[1]).x if model is VoxelBlockyModelCube else _place_in_mesh(model, face[2], variants.size())
					assert_int(place).override_failure_message("%s zeigt nicht %s" % [block_id, tile_name]).is_equal(expected)
		for index: int in count:
			assert_int(variants[expected + index]).is_equal(count)
		expected += count
	assert_int(expected).is_equal(variants.size())


## Platz im Stapel, den ein Laub-Block auf dieser Seite zeigt: Er ist kein Würfel, sondern ein Netz (BlockLibrary._leafy).
func _place_in_mesh(model: VoxelBlockyModelMesh, way: Vector3, count: int) -> int:
	var cube: Array = model.mesh.surface_get_arrays(0)
	var middle: float = 0.0
	for corner: int in cube[Mesh.ARRAY_VERTEX].size():
		if way.dot(cube[Mesh.ARRAY_NORMAL][corner]) > 0.99:
			middle += cube[Mesh.ARRAY_TEX_UV][corner].x / 4.0
	return int(middle * count)


## Ein Blattballen steht nur vor den freien Seiten des Laubs. Im Inneren der Krone sieht ihn niemand, dort kostete er nur Zeit.
func test_leaves_hang_out_only_where_the_crown_ends() -> void:
	var library: VoxelBlockyLibrary = BlockLibrary.build(GameData.load_json(GameData.BLOCKS_PATH))
	var leaves: int = library.get_model_index_from_resource_name("leaves")
	var mesher := VoxelMesherBlocky.new()
	mesher.library = library
	var voxels := VoxelBuffer.new()
	voxels.create(5, 5, 5)
	for x: int in [1, 2]:
		voxels.set_voxel(leaves, x, 1, 1, VoxelBuffer.CHANNEL_TYPE)
	var mesh: Mesh = mesher.build_mesh(voxels, [])
	assert_int(mesh.get_surface_count()).is_equal(2)  # die Würfel und die Ballen davor
	for i: int in 2:
		assert_int((mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3).is_equal(2 * 10)


func test_generator_layers() -> void:
	var generator := WorldGenerator.new()
	generator.grass_id = 3
	generator.dirt_id = 2
	generator.stone_id = 1
	var surface: int = generator.get_height(5, 7)
	var origin := Vector3i(0, surface - 8, 0)
	var buffer := VoxelBuffer.new()
	buffer.create(16, 16, 16)
	generator._generate_block(buffer, origin, 0)
	var y: int = surface - origin.y
	var c: int = VoxelBuffer.CHANNEL_TYPE
	assert_int(buffer.get_voxel(5, y + 1, 7, c)).is_equal(0)  # Luft über der Oberfläche
	assert_int(buffer.get_voxel(5, y, 7, c)).is_equal(3)  # Gras
	assert_int(buffer.get_voxel(5, y - 1, 7, c)).is_equal(2)  # Erde
	assert_int(buffer.get_voxel(5, y - WorldGenerator.DIRT_DEPTH - 1, 7, c)).is_equal(1)  # Stein


func test_block_overlaps_body() -> void:
	# Figur steht mit den Füßen auf (0.5, 10, 0.5), ist 0.7 breit und 1.8 hoch.
	var body := AABB(Vector3(0.15, 10.0, 0.15), Vector3(0.7, 1.8, 0.7))
	assert_bool(BlockInteraction.block_overlaps_body(Vector3i(0, 10, 0), body)).is_true()  # Fußhöhe
	assert_bool(BlockInteraction.block_overlaps_body(Vector3i(0, 11, 0), body)).is_true()  # Kopfhöhe
	assert_bool(BlockInteraction.block_overlaps_body(Vector3i(0, 9, 0), body)).is_false()  # unter den Füßen
	assert_bool(BlockInteraction.block_overlaps_body(Vector3i(1, 10, 0), body)).is_false()  # daneben


const IDS: Dictionary = {"stone": 1, "dirt": 2, "grass": 3, "log": 4, "leaves": 5, "clay": 6, "flint": 7,
	"copper_ore": 8, "tin_ore": 9, "iron_ore": 10, "crystal_ore": 11, "sulfur_ore": 12}


func _generator() -> WorldGenerator:
	var g := WorldGenerator.new()
	g.stone_id = IDS["stone"]
	g.dirt_id = IDS["dirt"]
	g.grass_id = IDS["grass"]
	g.log_id = IDS["log"]
	g.leaves_id = IDS["leaves"]
	g.clay_id = IDS["clay"]
	g.flint_id = IDS["flint"]
	g.ores = WorldGenerator.ores_from_blocks(GameData.load_json(GameData.BLOCKS_PATH), func(block_name: String) -> int: return IDS[block_name])
	return g


func _generate(g: WorldGenerator, origin: Vector3i, size: int) -> VoxelBuffer:
	var buffer := VoxelBuffer.new()
	buffer.create(size, size, size)
	g._generate_block(buffer, origin, 0)
	return buffer


func _first_tree(g: WorldGenerator) -> Dictionary:
	for cell: int in 100:
		var tree: Dictionary = g.tree_in_cell(cell, 0)
		if not tree.is_empty():
			return tree
	return {}


## Mehr Bäume (data/world.json): die bisherigen bleiben, wo sie sind, es kommen nur welche dazu.
func test_denser_forest_keeps_the_old_trees() -> void:
	var sparse := _generator()
	var dense := _generator()
	dense.tree_chance = 0.6
	var counts: Array[int] = [0, 0]
	for cell_x: int in 30:
		for cell_z: int in 30:
			var old: Dictionary = sparse.tree_in_cell(cell_x, cell_z)
			var new: Dictionary = dense.tree_in_cell(cell_x, cell_z)
			counts[0] += int(not old.is_empty())
			counts[1] += int(not new.is_empty())
			if not old.is_empty():
				assert_dict(new).is_equal(old)
	assert_int(counts[1]).is_between(int(counts[0] * 1.7), int(counts[0] * 2.3))  # etwa doppelt so viele


## Ein Baum muss gleich aussehen, egal wie das Gelände in Blöcke zerschnitten wird.
func test_trees_match_across_block_borders() -> void:
	var g := _generator()
	var tree: Dictionary = _first_tree(g)
	assert_dict(tree).is_not_empty()
	var origin: Vector3i = tree["base"] - Vector3i(8, 8, 8)
	var whole := _generate(g, origin, 32)
	var logs: int = 0
	for offset: Vector3i in [Vector3i(0, 0, 0), Vector3i(16, 0, 0), Vector3i(8, 8, 8), Vector3i(5, 3, 11), Vector3i(13, 16, 2)]:
		var part := _generate(g, origin + offset, 16)
		for x: int in 16:
			for y: int in 16:
				for z: int in 16:
					var expected: int = whole.get_voxel(x + offset.x, y + offset.y, z + offset.z, 0)
					var actual: int = part.get_voxel(x, y, z, 0)
					if actual != expected:
						fail("Unterschied bei %s: %d statt %d" % [origin + offset + Vector3i(x, y, z), actual, expected])
						return
					if actual == IDS["log"]:
						logs += 1
	assert_int(logs).is_greater(0)  # sonst wäre der Test wertlos


func test_tree_has_trunk_and_leaves() -> void:
	var g := _generator()
	var tree: Dictionary = _first_tree(g)
	var base: Vector3i = tree["base"]
	var height: int = tree["height"]
	assert_int(height).is_between(WorldGenerator.TREE_MIN_HEIGHT, WorldGenerator.TREE_MAX_HEIGHT)
	var origin: Vector3i = base - Vector3i(8, 4, 8)
	var buffer := _generate(g, origin, 16)
	var local: Vector3i = base - origin
	assert_int(buffer.get_voxel(local.x, local.y - 1, local.z, 0)).is_equal(IDS["grass"])  # steht auf Gras
	assert_int(buffer.get_voxel(local.x, local.y, local.z, 0)).is_equal(IDS["log"])
	assert_int(buffer.get_voxel(local.x, local.y + height - 1, local.z, 0)).is_equal(IDS["log"])
	assert_int(buffer.get_voxel(local.x, local.y + height, local.z, 0)).is_equal(IDS["leaves"])  # Krone oben drauf


## Feuerstein nur im Stein, Lehm nur in der Erdschicht direkt unter dem Gras.
func test_flint_and_clay_layers() -> void:
	var g := _generator()
	var found: Dictionary = {IDS["flint"]: 0, IDS["clay"]: 0}
	for bx: int in range(-4, 4):
		for bz: int in range(-4, 4):
			for by: int in range(-3, 2):
				var origin := Vector3i(bx * 16, by * 16, bz * 16)
				var buffer := _generate(g, origin, 16)
				for x: int in 16:
					for z: int in 16:
						var height: int = g.get_height(origin.x + x, origin.z + z)
						for y: int in 16:
							var id: int = buffer.get_voxel(x, y, z, 0)
							if not found.has(id):
								continue
							found[id] += 1
							var depth: int = height - (origin.y + y)  # 1 = direkt unter dem Gras
							if id == IDS["flint"] and depth <= WorldGenerator.DIRT_DEPTH:
								fail("Feuerstein außerhalb des Steins bei %s" % (origin + Vector3i(x, y, z)))
								return
							if id == IDS["clay"] and (depth < 1 or depth > WorldGenerator.DIRT_DEPTH):
								fail("Lehm außerhalb der Erdschicht bei %s" % (origin + Vector3i(x, y, z)))
								return
	assert_int(found[IDS["flint"]]).is_greater(0)
	assert_int(found[IDS["clay"]]).is_greater(0)


## Erz liegt nur dort, wo sonst Stein wäre, und nur im Tiefenbereich aus blocks.json (alle Erze); Zinn ist seltener als Kupfer.
func test_ores_replace_stone_in_their_depth() -> void:
	var with_ores := _generator()
	var without := _generator()
	without.ores = []
	var blocks: Dictionary = GameData.load_json(GameData.BLOCKS_PATH)
	var name_of: Dictionary = {}  # Nummer -> Name, nur Erze
	var found: Dictionary = {}
	var shallow: Dictionary = {}  # bis 6 tief: so weit gräbt ein Steinhauer
	for block_id: String in blocks:
		if blocks[block_id].has("ore"):
			name_of[IDS[block_id]] = block_id
			found[block_id] = 0
			shallow[block_id] = 0
	for bx: int in range(-3, 3):
		for bz: int in range(-3, 3):
			for by: int in range(-4, 2):  # bis 64 tief, damit auch Kristall dabei ist
				var origin := Vector3i(bx * 16, by * 16, bz * 16)
				var a := _generate(with_ores, origin, 16)
				var b := _generate(without, origin, 16)
				for x: int in 16:
					for z: int in 16:
						var stone_top: int = with_ores.get_height(origin.x + x, origin.z + z) - WorldGenerator.DIRT_DEPTH
						for y: int in 16:
							var id: int = a.get_voxel(x, y, z, 0)
							if id == b.get_voxel(x, y, z, 0):
								continue
							var ore: String = name_of.get(id, "")
							var depth: int = stone_top - (origin.y + y)  # 1 = oberste Steinschicht
							var where := origin + Vector3i(x, y, z)
							if ore.is_empty() or b.get_voxel(x, y, z, 0) != IDS["stone"]:
								fail("Erz hat bei %s etwas anderes als Stein ersetzt" % where)
								return
							var range_data: Dictionary = blocks[ore]["ore"]
							if depth < int(range_data["min_depth"]) or depth > int(range_data["max_depth"]):
								fail("%s in Tiefe %d bei %s" % [ore, depth, where])
								return
							found[ore] += 1
							if depth <= 6:
								shallow[ore] += 1
	assert_int(shallow["copper_ore"]).is_greater(0)
	assert_int(shallow["tin_ore"]).is_greater(0)
	assert_int(found["tin_ore"]).is_less(found["copper_ore"])
	for ore: String in found:
		assert_int(found[ore]).override_failure_message("%s kommt nie vor" % ore).is_greater(0)


func test_fog_hides_the_edge_of_the_loaded_world() -> void:
	var fog: Vector2 = preload("res://scripts/world/world.gd").fog_range(128)
	assert_float(fog.x).is_greater(128 * 0.4)  # in der Nähe klare Sicht
	assert_float(fog.y).is_less(128.0)  # dicht, bevor das geladene Gelände endet
	assert_float(fog.x).is_less(fog.y)
	var settings: Dictionary = GameData.load_json(GameData.SETTINGS_PATH)
	assert_bool(settings["graphics"].has("fog")).is_true()


func test_edges_are_smoothed_without_bright_lines() -> void:
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	if is_instance_valid(Options._node):
		Options._node.free()  # wie beim Start des Spiels
	var world: Node = (load("res://scenes/world.tscn") as PackedScene).instantiate()
	add_child(world)
	world.free()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	assert_int(get_viewport().screen_space_aa).is_equal(Viewport.SCREEN_SPACE_AA_SMAA)
	assert_int(get_viewport().msaa_3d).is_equal(Viewport.MSAA_DISABLED)  # zeichnet helle Linien an jede Blockkante
