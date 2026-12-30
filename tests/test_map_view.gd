extends GdUnitTestSuite
## Kartenansicht: Lage der Kamera, wie weit sie sich schieben lässt, und der Boden, den ihr „Auge“ nur zum Ansehen lädt.


func test_camera_offset() -> void:
	assert_vector(MapView.camera_offset(90.0, 10.0)).is_equal_approx(Vector3(0, 10, 0), Vector3.ONE * 0.001)  # genau von oben
	assert_vector(MapView.camera_offset(0.0, 10.0)).is_equal_approx(Vector3(0, 0, 10), Vector3.ONE * 0.001)  # waagrecht dahinter
	var slanted: Vector3 = MapView.camera_offset(55.0, 40.0)
	assert_float(slanted.length()).is_equal_approx(40.0, 0.001)
	assert_float(slanted.y).is_equal_approx(32.766, 0.01)


func test_clamp_to_radius() -> void:
	var center := Vector2(10, 10)
	assert_vector(MapView.clamp_to_radius(center, Vector2(13, 14), 20.0)).is_equal(Vector2(13, 14))  # drinnen: bleibt
	var outside: Vector2 = MapView.clamp_to_radius(center, Vector2(10, 110), 20.0)
	assert_vector(outside).is_equal_approx(Vector2(10, 30), Vector2.ONE * 0.001)  # auf den Rand, gleiche Richtung
	# Sichtweite 32 oder kleiner ergibt Umkreis 0 oder weniger: Kamera bleibt über der Figur, springt nicht hin und her.
	assert_vector(MapView.clamp_to_radius(center, Vector2(13, 14), 0.0)).is_equal(center)
	assert_vector(MapView.clamp_to_radius(center, Vector2(13, 14), -8.0)).is_equal(center)


func test_drag_rect_any_direction_and_click() -> void:
	var expected := Rect2(10, 20, 30, 40).grow(MapView.CLICK_GROW)
	assert_that(MapView.drag_rect(Vector2(10, 20), Vector2(40, 60))).is_equal(expected)
	assert_that(MapView.drag_rect(Vector2(40, 60), Vector2(10, 20))).is_equal(expected)
	assert_that(MapView.drag_rect(Vector2(40, 20), Vector2(10, 60))).is_equal(expected)
	assert_that(MapView.drag_rect(Vector2(10, 60), Vector2(40, 20))).is_equal(expected)
	var click: Rect2 = MapView.drag_rect(Vector2(100, 100), Vector2(100, 100))  # einfacher Klick
	assert_that(click.size).is_equal(Vector2.ONE * MapView.CLICK_GROW * 2.0)
	assert_bool(click.has_point(Vector2(105, 96))).is_true()


func test_indices_in_rect() -> void:
	var points: Array[Vector2] = [Vector2(5, 5), Vector2(50, 50), Vector2(6, 6)]
	var visible: Array[bool] = [true, true, false]  # der dritte steht hinter der Kamera
	assert_array(MapView.indices_in_rect(points, visible, Rect2(0, 0, 20, 20))).is_equal([0])
	assert_array(MapView.indices_in_rect(points, visible, Rect2(100, 100, 5, 5))).is_empty()


## Der Dunst der Karte gehört ihr allein und ist immer an, auch wenn der Spieler ihn für die Figur-Ansicht abgeschaltet hat.
func test_map_has_its_own_haze() -> void:
	var clear := Environment.new()
	clear.fog_enabled = false
	clear.fog_sky_affect = 0.0
	clear.ambient_light_energy = 0.55
	var own: Environment = MapView.own_haze(clear)
	assert_bool(own.fog_enabled).is_true()
	assert_float(own.ambient_light_energy).is_equal_approx(0.55, 0.001)  # sonst dieselbe Stimmung
	assert_float(own.fog_sky_affect).is_equal(1.0)  # sonst höbe sich der letzte Boden vom Himmel ab
	assert_bool(clear.fog_enabled).is_false()
	assert_object(MapView.own_haze(null)).is_null()


## Sichtlinien durch das ganze Bild, auf ebenen Boden und in ein Tal: Wo keiner mehr geladen ist, muss der Dunst dicht sein, in jedem
## Fenster, in jede Richtung gedreht und auch, solange erst wenig geladen ist. Worauf man blickt, liegt klar davor.
func test_haze_hides_where_the_ground_ends() -> void:
	var gaps: int = 0
	for reach: float in [32.0, 64.0, 80.0, 112.0, 192.0, 256.0]:
		for distance: float in [10.0, 35.0, 80.0]:
			for aspect: float in [4.0 / 3.0, 16.0 / 9.0, 21.0 / 9.0, 32.0 / 9.0]:
				var from: Vector3 = MapView.camera_offset(55.0, distance)
				var haze: Vector2 = MapView.haze_range(reach, from, [_ray(-1.0, 1.0, aspect), _ray(-1.0, -1.0, aspect)] as Array[Vector3])
				for step: int in 21 * 21:
					var ray: Vector3 = _ray((step % 21) / 10.0 - 1.0, (step / 21) / 10.0 - 1.0, aspect)
					for drop: float in [0.0, 20.0]:
						var ground: Vector3 = from - ray * (from.y + drop) / ray.y
						for turn: float in [0.0, 30.0, 45.0]:
							var flat: Vector3 = ground.rotated(Vector3.UP, deg_to_rad(turn))
							if maxf(absf(flat.x), absf(flat.z)) > reach:
								gaps += 1
								if smoothstep(haze.x, haze.y, from.distance_to(ground)) < 0.99:
									fail("Boden bis %.0f, Kamera %.0f, Fenster %.2f: Lücke bei %s ist zu sehen" % [reach, distance, aspect, ground])
									return
	assert_int(gaps).is_greater(0)
	# Klar bis in die Ecken: Anfangs-Zoom mit dem Boden der Figur und größter Zoom mit dem des Auges.
	var settings: Dictionary = GameData.load_json(GameData.SETTINGS_PATH)
	var cam: Dictionary = settings["map_camera"]
	var figure: float = float(settings["graphics"]["view_distance"]) - WorldAccess.SECTION
	for look: Array in [[figure, float(cam["zoom_start"])], [figure + float(cam["view_extra"]), float(cam["zoom_max"])]]:
		var from: Vector3 = MapView.camera_offset(55.0, look[1])
		var top: Vector3 = _ray(-1.0, 1.0, 16.0 / 9.0)
		var haze: Vector2 = MapView.haze_range(look[0], from, [top, _ray(-1.0, -1.0, 16.0 / 9.0)] as Array[Vector3])
		assert_float(smoothstep(haze.x, haze.y, from.y / -top.y)).is_less(0.1)


## Sichtlinie der Kartenkamera durch einen Bildpunkt, x und y von -1 bis 1 (links, unten bis rechts, oben).
func _ray(x: float, y: float, aspect: float) -> Vector3:
	return Vector3(x * aspect * tan(PI / 6.0), y * tan(PI / 6.0), -1.0).normalized().rotated(Vector3.RIGHT, deg_to_rad(-55.0))


## Die Kamera zeichnet genau bis zum tiefsten Tal am oberen Bildrand: Näher, und dort klafft ein Loch. Weiter, und unsichtbarer Boden
## wirft Schatten, die nur Rechenzeit kosten.
func test_camera_draws_down_to_the_deepest_valley() -> void:
	for drop: float in [20.0, 52.0, 90.0]:
		var far: float = MapView.depth_at_top(55.0, 60.0, drop)
		for x: float in [-1.8, 0.0, 1.8]:  # an der ganzen Oberkante gleich
			var ray: Vector3 = _ray(x, 1.0, 1.0)
			var forward: Vector3 = _ray(0.0, 0.0, 1.0)
			assert_float((ray * drop / -ray.y).dot(forward)).is_equal_approx(far, 0.01)


## Was Dörfer und Einheiten über die Welt erfahren, bleibt Wort für Wort gleich, wenn das Auge der Karte daneben Boden lädt:
## sonst liefen sie los, nur weil der Spieler hinsieht, und fielen dort durch den Boden (das Auge lädt keine Kollision).
func test_only_the_map_sees_through_its_eye() -> void:
	var blocks: Dictionary = GameData.load_json(GameData.BLOCKS_PATH)
	var library: VoxelBlockyLibrary = BlockLibrary.build(blocks)
	for figure_y: float in [0.0, -76.0]:  # auf dem Boden und tief im Schacht: Von dort reicht ihr Gelände nicht mehr bis zur Oberfläche.
		var mesher := VoxelMesherBlocky.new()
		mesher.library = library
		var generator := VoxelGeneratorFlat.new()
		generator.channel = VoxelBuffer.CHANNEL_TYPE
		generator.voxel_type = library.get_model_index_from_resource_name("dirt")
		generator.height = 2.0
		var terrain := VoxelTerrain.new()
		terrain.mesher = mesher
		terrain.generator = generator
		add_child(terrain)
		var figure := VoxelViewer.new()
		figure.view_distance = 48
		figure.position.y = figure_y
		terrain.add_child(figure)
		var world := WorldAccess.new(terrain, library, blocks, WorldGenerator.new())
		await _until(func() -> bool: return terrain.is_area_meshed(AABB(Vector3(-48, floorf(figure_y / 16.0) * 16.0 - 48.0, -48), Vector3.ONE * 96.0)))
		var alone: Array = _answers(world)
		var eye := VoxelViewer.new()
		eye.requires_collisions = false
		eye.view_distance = 48
		eye.view_distance_vertical_ratio = float(WorldAccess.EYE_HEIGHT) / 48.0
		eye.position = Vector3(40, 0, 8)
		terrain.add_child(eye)
		await _until(func() -> bool: return world.is_visible_around(eye.position, 40.0))
		assert_str(_difference(alone, _answers(world))).is_not_empty()  # der Boden ist wirklich da …
		world.map_eye = true
		assert_str(_difference(alone, _answers(world))).is_empty()  # … aber nur zum Ansehen
		assert_bool(world.is_visible_around(eye.position, 40.0)).is_true()
		world.map_eye = false
		terrain.get_voxel_tool().set_voxel(Vector3i(0, 5, 0), library.get_model_index_from_resource_name("leaves"))  # ein Klick trifft durch Laub hindurch das Gebäude dahinter
		if figure_y == 0.0:
			assert_int(world.raycast(Vector3(0.5, 20.0, 0.5), Vector3.DOWN, 30.0).position.y).is_equal(5)
			assert_int(world.raycast(Vector3(0.5, 20.0, 0.5), Vector3.DOWN, 30.0, true).position.y).is_equal(1)
		terrain.free()  # samt Betrachtern: Sie gelten für jedes Gelände, auch für das im nächsten Durchgang


## Bäume vor Gebäuden fehlen in der Karte. Der Shader erfährt je Blocksäule, von wo bis wo dort ein Gebäude reicht.
func test_roof_image_marks_every_building_and_its_surroundings() -> void:
	var boxes: Array[AABB] = [AABB(Vector3(10, 5, 20), Vector3(3, 4.5, 2)), AABB(Vector3(13, 7, 20), Vector3(2, 2, 2))]
	var image: Image = BlockLibrary.roof_image(boxes, Vector2i(-6, 4), 64)
	var at := func(x: int, z: int) -> Vector2: return Vector2(image.get_pixel(x + 6, z - 4).r, image.get_pixel(x + 6, z - 4).g)
	for column: Vector2i in [Vector2i(10, 20), Vector2i(12, 21), Vector2i(9, 19), Vector2i(10, 22)]:
		assert_vector(at.call(column.x, column.y)).is_equal_approx(Vector2(5.0, 9.5), Vector2.ONE * 0.001)
	assert_vector(at.call(13, 20)).is_equal_approx(Vector2(7.0, 9.0), Vector2.ONE * 0.001)  # Wand an Wand: Der Rand des einen überdeckt das andere nicht
	for column: Vector2i in [Vector2i(8, 20), Vector2i(10, 18), Vector2i(10, 23), Vector2i(16, 20)]:
		assert_vector(at.call(column.x, column.y)).is_equal(Vector2.ZERO)


## Damit ein Baum ganz verschwindet und nicht in Fetzen, muss der Shader zu jedem Stück Laub den Baum kennen, auch über Null und bei jedem Gebäude.
## Auch bei den breiten und hohen Kronen der neuen Welt.
func test_tree_image_knows_every_tree_near_a_building() -> void:
	var blocks: Dictionary = GameData.load_json(GameData.BLOCKS_PATH)
	var library := VoxelBlockyLibrary.new()
	for block_name: String in ["air"] + WorldAccess.block_names(blocks):
		var model := VoxelBlockyModelEmpty.new()
		model.resource_name = block_name
		library.add_model(model)
	var land := LandGenerator.new()
	land.use_blocks(blocks, library)
	var data: Dictionary = GameData.load_json(GameData.WORLD_PATH)["land"].duplicate(true)
	for entry: Dictionary in data["lands"]:
		entry["trees"] = 0.7
		entry["kinds"] = {"round": 1, "slim": 1, "fir": 1, "umbrella": 1, "snow_fir": 1}
	data["village_trees"] = 0.7
	land.configure({"seed": 1, "distance": 160.0, "enemy": 0.0, "land": data}, library)
	var old := WorldGenerator.new()
	old.tree_chance = 0.7
	for generator: WorldGenerator in [old, land]:
		_check_tree_image(generator)


func _check_tree_image(generator: WorldGenerator) -> void:
	var corner := Vector2i(-64, -96)
	var image: Image = BlockLibrary.tree_image(generator, [AABB(Vector3(-3, 5, -20), Vector3(3, 4.5, 3)), AABB(Vector3(9, 5, -20), Vector3(3, 4.5, 3))], corner, 128)
	assert_vector(image.get_size()).is_equal(Vector2i(16, 16))
	var trees: int = 0
	for x: int in 16:
		for z: int in 16:
			var pixel: Color = image.get_pixel(x, z)
			var tree: Dictionary = generator.tree_in_cell(x - 8, z - 12)
			if tree.is_empty() or pixel == BlockLibrary.NO_TREE:
				assert_float(pixel.b).is_less(-900.0)
				continue
			trees += 1
			var top := Vector3(pixel.r, pixel.b, pixel.g)
			for offset: Vector3i in generator.crown_of(tree) + [Vector3i.ZERO]:
				var block: Vector3i = tree["base"] + offset
				assert_vector(Vector2i(floori(block.x / 8.0), floori(block.z / 8.0)) + Vector2i(8, 12)).is_equal(Vector2i(x, z))  # so findet der Shader seinen Baum
				var away: Vector3 = (Vector3(block) + Vector3.ONE * 0.5 - top).abs()
				assert_bool(maxf(away.x, away.z) < pixel.a and block.y + 0.5 < top.y).is_true()
	assert_int(trees).is_greater(20)
	for cell: Vector2i in [Vector2i(0, 9), Vector2i(8, 1), Vector2i(8, 15), Vector2i(15, 9)]:
		assert_bool(image.get_pixelv(cell) == BlockLibrary.NO_TREE).override_failure_message("Feld %s liegt zu weit weg" % cell).is_true()


func test_only_the_map_uses_the_shader_that_leaves_trees_out() -> void:
	BlockLibrary.build(GameData.load_json(GameData.BLOCKS_PATH))
	var names := func(material: ShaderMaterial) -> Array: return material.shader.get_shader_uniform_list().map(func(entry: Dictionary) -> String: return entry["name"])
	var materials: Dictionary = {BlockLibrary._material: ["pictures", "variants"], BlockLibrary._meshes: ["painting", "bare"]}  # auch die Blattballen, sonst blieben sie in der Luft
	for material: ShaderMaterial in materials:
		assert_array(names.call(material)).contains(materials[material]).not_contains(["roofs"])
	BlockLibrary.set_map_view(true)
	var picture := Image.create_empty(8, 8, false, Image.FORMAT_RGBAF)
	BlockLibrary.show_roofs(picture, picture, Vector2i(3, 4))
	for material: ShaderMaterial in materials:
		assert_array(names.call(material)).contains(materials[material] + ["roofs", "trees", "roofs_corner"])
		assert_vector(material.get_shader_parameter("roofs_corner")).is_equal(Vector2(3, 4))
	BlockLibrary.set_map_view(false)
	for material: ShaderMaterial in materials:
		assert_array(names.call(material)).not_contains(["roofs"])


## Fällt ein Baum weg, sieht man den Boden darunter und kein Loch: Die Engine lässt Flächen nur weg, wenn der Nachbar nicht durchsichtiger ist.
func test_ground_has_a_face_under_trees() -> void:
	var blocks: Dictionary = GameData.load_json(GameData.BLOCKS_PATH)
	var library: VoxelBlockyLibrary = BlockLibrary.build(blocks)
	for block_id: String in blocks:
		var model: VoxelBlockyModel = library.get_model(library.get_model_index_from_resource_name(block_id))
		var clear: int = 4 if blocks[block_id].has("mesh") else {"water": 2, "glass": 3}[block_id] if blocks[block_id].has("material") else int(blocks[block_id].get("plant", false))
		assert_int(model.transparency_index).override_failure_message(block_id).is_equal(clear)


## Alle Fragen, die Dörfer und Einheiten an die Welt stellen, entlang einer Linie quer durch beide Bereiche.
func _answers(world: WorldAccess) -> Array:
	var result: Array = []
	for x: int in range(-80, 120):
		var pos := Vector3i(x, 1, 5)
		result.append([x, world.block_at(pos), world.is_solid(pos), world.is_loaded(pos), world.has_collision(pos), world.ground_y(x, 5, 20, 30),
			world.raycast(Vector3(x + 0.5, 20.0, 5.5), Vector3.DOWN, 30.0) != null])
	return result


func _difference(expected: Array, found: Array) -> String:
	for i: int in expected.size():
		if expected[i] != found[i]:
			return "vorher %s, jetzt %s" % [expected[i], found[i]]
	return ""


func _until(done: Callable) -> void:
	for frame: int in 900:
		if done.call():
			return
		await get_tree().process_frame
	fail("Das Gelände lädt nicht")
