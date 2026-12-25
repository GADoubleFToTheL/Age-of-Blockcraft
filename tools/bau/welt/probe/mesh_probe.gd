extends SceneTree
## Was macht der Voxel-Mesher aus Wasser, Glas und Pflanzen? Kleiner See: 3x3 Wasser in Sand, Pflanze am Ufer, Glas daneben.
func _cube(name: String, transparency: int, height: float, material: Material) -> VoxelBlockyModelCube:
	var cube := VoxelBlockyModelCube.new(); cube.resource_name = name; cube.transparency_index = transparency; cube.height = height
	cube.set_material_override(0, material); return cube
func _init() -> void:
	var solid := StandardMaterial3D.new(); var water := StandardMaterial3D.new(); var glass := StandardMaterial3D.new(); var green := StandardMaterial3D.new()
	var plant_mesh := ArrayMesh.new(); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v: Vector3 in [Vector3(0.4, 0, 0.5), Vector3(0.6, 0, 0.5), Vector3(0.5, 0.6, 0.6)]: st.set_normal(Vector3.UP); st.set_uv(Vector2(0.5, v.y)); st.add_vertex(v)
	st.commit(plant_mesh)
	for kind: String in ["cube", "fluid"]:
		var library := VoxelBlockyLibrary.new(); var air := VoxelBlockyModelEmpty.new()
		var plant := VoxelBlockyModelMesh.new(); plant.mesh = plant_mesh; plant.transparency_index = 3; plant.set_material_override(0, green); plant.set_mesh_collision_enabled(0, false); plant.culls_neighbors = false
		var wet: VoxelBlockyModel
		if kind == "cube":
			wet = _cube("water", 2, 0.85, water)
		else:
			var fluid := VoxelBlockyFluid.new(); fluid.material = water; fluid.dip_when_flowing_down = false
			wet = VoxelBlockyModelFluid.new(); wet.fluid = fluid; wet.level = 7; wet.transparency_index = 2
		wet.set_mesh_collision_enabled(0, false) if kind == "cube" else null
		var pane := _cube("glass", 1, 1.0, glass)
		var models: Array[VoxelBlockyModel] = [air, _cube("sand", 0, 1.0, solid), wet, plant, pane]
		if kind == "fluid":  # die Höhe folgt aus dem höchsten Stand in der Bibliothek
			for level: int in 8:
				if level != 7:
					var other := VoxelBlockyModelFluid.new(); other.fluid = wet.fluid; other.level = level; models.append(other)
		library.models = models; library.bake()
		var mesher := VoxelMesherBlocky.new(); mesher.library = library
		var pad: int = mesher.get_minimum_padding(); var buffer := VoxelBuffer.new(); buffer.create(16 + 2 * pad, 16 + 2 * pad, 16 + 2 * pad); buffer.set_channel_depth(0, VoxelBuffer.DEPTH_16_BIT)
		buffer.fill_area(1, Vector3i(0, 0, 0), Vector3i(18, 8, 18), 0)
		buffer.fill_area(2, Vector3i(5, 7, 5), Vector3i(8, 8, 8), 0)
		buffer.set_voxel(3, 9, 8, 6, 0); buffer.set_voxel(4, 11, 8, 6, 0); buffer.set_voxel(4, 12, 8, 6, 0)
		var mesh: Mesh = mesher.build_mesh(buffer, [])
		print("== ", kind, " Flächen: ", mesh.get_surface_count())
		for i: int in mesh.get_surface_count():
			var a: Array = mesh.surface_get_arrays(i); var top: float = -99.0
			for v: Vector3 in a[Mesh.ARRAY_VERTEX]: top = maxf(top, v.y)
			var who: String = {solid: "sand", water: "wasser", glass: "glas", green: "pflanze"}.get(mesh.surface_get_material(i), "?")
			print("  %s: %d Dreiecke, höchster Punkt %.3f, UV %s, Farbe %s" % [who, a[Mesh.ARRAY_INDEX].size() / 3, top, a[Mesh.ARRAY_TEX_UV] != null, a[Mesh.ARRAY_COLOR] != null])
			if who == "wasser": print("  ", (a[Mesh.ARRAY_TEX_UV] as PackedVector2Array).slice(0, 8))
	quit()
