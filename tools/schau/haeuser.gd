class Driver extends "res://_schau/helfer.gd":
	## Die Häuser im echten Spiel. BLICKE (sonst alle): einzeln = jedes von vorn, schräg, hinten und aus der Karte, dorf = ein Dorf je Volksfarbe
	## aus der Figur und aus der Karte, reihe = alle nebeneinander, bau = jedes als Baustelle zu 5, 40 und 80 % und fertig, loch = sucht Rückseiten, die man von außen sieht (acht Richtungen, mehr als Schindelfugen darf nicht übrig bleiben).
	## HAEUSER="hut smithy" BLICKE="einzeln" tools/schauen.sh <name> tools/schau/haeuser.gd 300
	const VILLAGE: Array = [["barracks", -10, -12], ["powder_mill", -3, -13], ["bloomery", 2, -12], ["hut", 6, -12], ["study", -9, -6], ["storehouse", -3, -7],  # Haus, Ecke x, z
		["smithy", 4, -6], ["hut", -10, -1], ["smelter", 8, -2], ["rune_table", -5, -1], ["crystal_shrine", 3, -1], ["workbench", 1, 1]]
	const ROWS: Array = [["barracks", -12, -6], ["storehouse", -7, -6], ["powder_mill", -3, -6], ["bloomery", 1, -5], ["study", 4, -6], ["smithy", 8, -6],
		["hut", -10, 2], ["smelter", -5, 3], ["crystal_shrine", -1, 3], ["rune_table", 3, 3], ["workbench", 7, 4]]
	var _w: Node
	var _cam: Camera3D
	var _tool: VoxelTool
	func _wants(what: String) -> bool:
		var wanted: String = OS.get_environment("BLICKE")
		return wanted == "" or what in wanted.split(" ")
	func _fill(from: Vector3i, to: Vector3i, block: String) -> void:
		_tool.value = 0 if block == "" else _w._world_access._library.get_model_index_from_resource_name(block)
		_tool.do_box(from, to); _dug(_w, from, to)
	func _ready_ground() -> void:  # solange das Gelände lädt, verpufft jeder Umbau; ohne 3D-Bild rechnet der Prozessor nur daran
		get_tree().root.disable_3d = true; await _sec(1.0)
		while not _w._world_access.is_area_loaded(AABB(_w._player.global_position - Vector3(28, 16, 28), Vector3(56, 40, 56))): await _f(5)
		await _settled(300.0); await _f(5); get_tree().root.disable_3d = false
	func _view(name: String, from: Vector3, to: Vector3, fov: float) -> void:
		_cam.fov = fov; _cam.look_at_from_position(from, to); _cam.current = true
		await _f(4); await _shot(name)
	func _map(name: String, to: Vector3) -> void:  # so weit weg steht die Karte beim Öffnen
		var tilt: float = deg_to_rad(55.0); await _view(name, to + Vector3(0, sin(tilt), cos(tilt)) * 35.0, to, 60.0)
	func _house(id: String, at: Vector3i, village: Village, done: float = 1.0) -> Building:
		var data: Dictionary = _w._buildings_data[id].duplicate(); data.erase("cost"); data.erase("spawns")
		var house: Building = BuildMode.place(id, data, at, village, null, _w._world_access, _w.get_node("Buildings"))
		house.add_work(house.build_time() * done); return house
	func run() -> void:
		_w = await _start("Normal", "Krieger"); GameSession.slot = 0; _w._autosave_seconds = 0.0
		for layer: Node in get_tree().root.find_children("*", "CanvasLayer", true, false): layer.visible = false
		_tool = _w._world_access._tool; _tool.channel = VoxelBuffer.CHANNEL_TYPE; _tool.mode = VoxelTool.MODE_SET
		_cam = Camera3D.new(); _w.add_child(_cam); _cam.far = 600.0
		_w._player.visible = false; _w._player._sway.visible = false; _w._player.set_physics_process(false)
		_w._player._interaction.process_mode = Node.PROCESS_MODE_DISABLED; _w._player._interaction._cursor.visible = false
		var at := Vector3i(_w._player.global_position.floor()); at.y = _w._world_access.generator.get_height(at.x, at.z)
		await _ready_ground()
		_fill(at + Vector3i(-22, 1, -18), at + Vector3i(22, 16, 14), ""); _fill(at + Vector3i(-22, 0, -18), at + Vector3i(22, 0, 14), "grass"); _fill(at + Vector3i(-22, -4, -18), at + Vector3i(22, -1, 14), "dirt")
		await _ready_ground()
		var ground := Vector3(at) + Vector3.UP
		var own: Village = _w._village
		var ids: PackedStringArray = OS.get_environment("HAEUSER").split(" ", false)
		if ids.is_empty(): ids = PackedStringArray(_w._buildings_data.keys())
		if _wants("einzeln") or _wants("loch"):
			_fill(at + Vector3i(-5, 1, -1), at + Vector3i(-5, 1, -1), "stone"); _fill(at + Vector3i(-5, 1, 0), at + Vector3i(-5, 1, 0), "dirt"); _fill(at + Vector3i(-5, 2, -1), at + Vector3i(-5, 2, -1), "clay")
			var man: Villager = _put(_w, own, "gatherer", ground + Vector3(3.4, 0, -1.2)); man.process_mode = Node.PROCESS_MODE_DISABLED
			await _ready_ground()
			for id: String in ids:
				var size: Vector3i = Building.size_of(_w._buildings_data[id]); var house: Building = _house(id, at + Vector3i(-size.x / 2, 1, -size.z / 2), own)
				var foot: Vector3 = house.position - Vector3.UP * size.y / 2.0; var high: float = house._top; var middle: Vector3 = foot + Vector3.UP * high * 0.5; var far: float = 3.4 + high * 1.45 + size.x * 0.5
				if _wants("einzeln"):
					await _smoke()
					for look: Array in [["vorn", Vector3(0.04, 0.03, 1)], ["schraeg", Vector3(0.62, 0.22, 0.75)], ["hinten", Vector3(-0.6, 0.2, -0.78)]]: await _view(id + "_" + look[0], middle + (look[1] as Vector3).normalized() * far, middle, 40.0)
					await _map(id + "_karte", foot)
				if _wants("loch"): await _holes(house, middle, far)
				own.remove_building(house); house.queue_free(); await _f(2)
			man.visible = false; _fill(at + Vector3i(-6, 1, -2), at + Vector3i(-4, 3, 2), "")
		if _wants("dorf"):
			for side: int in 2:
				var village: Village = own if side == 0 else own.enemies[0]; var middle: Vector3i = at + Vector3i(-11 + side * 22, 0, 4)
				for z: int in range(-8, 10): _walked(middle + Vector3i(-1, 0, z))
				for x: int in range(-9, 8): _walked(middle + Vector3i(x, 0, -3))
				for item: String in ["copper_ore", "tin_ore", "iron_ore", "wood", "sulfur"]: village.add_stock(item, 500)  # Öfen und Mühle arbeiten
				for entry: Array in VILLAGE: _house(entry[0], middle + Vector3i(entry[1], 1, entry[2]), village)
				for i: int in 4: _put(_w, village, ["gatherer", "gatherer", "spearman", "gatherer"][i], Vector3(middle) + [Vector3(-5.7, 1, 1.6), Vector3(1.9, 1, -3.0), Vector3(-6.0, 1, -8.6), Vector3(6.4, 1, 1.5)][i]).process_mode = Node.PROCESS_MODE_DISABLED
			await _ready_ground(); await _smoke()
			for side: int in 2:
				var middle: Vector3 = ground + Vector3(-11 + side * 22, 0, 4); await _view("dorf_%s_figur" % ["eigen", "rot"][side], middle + Vector3(-0.6, 1.7, 9.0), middle + Vector3(-0.4, 1.6, -4.0), 80.0)
			await _map("dorf_karte", ground + Vector3(0, 0, -2))
			print("* Dorf aus der Karte: ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " Zeichenaufrufe, ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " Dreiecke")
			for village: Village in [own, own.enemies[0]]:
				for house: Building in village.buildings.duplicate(): village.remove_building(house); house.queue_free()
		if _wants("reihe"):
			_fill(at + Vector3i(-22, 1, 14), at + Vector3i(22, 16, 22), ""); _fill(at + Vector3i(-22, 0, 14), at + Vector3i(22, 0, 22), "grass")  # Platz für die Kamera
			for item: String in ["copper_ore", "tin_ore", "iron_ore", "wood", "sulfur"]: own.add_stock(item, 500)
			for entry: Array in ROWS: _house(entry[0], at + Vector3i(entry[1], 1, entry[2]), own)
			for spot: Vector3 in [Vector3(-5.9, 0, 4.6), Vector3(9.3, 0, 4.9)]: _put(_w, own, "gatherer", ground + spot).process_mode = Node.PROCESS_MODE_DISABLED
			await _ready_ground(); await _smoke(); await _view("reihe", ground + Vector3(-0.5, 9.0, 20.5), ground + Vector3(-0.5, 1.5, 0.0), 38.0)
			for house: Building in own.buildings.duplicate(): own.remove_building(house); house.queue_free()
		if _wants("bau"):
			for i: int in ids.size():
				for k: int in 4: _house(ids[i], at + Vector3i(-12 + 7 * k, 1, 6 - 7 * i), own if i % 2 == 0 else own.enemies[0], [0.05, 0.4, 0.8, 1.0][k])
			await _ready_ground(); await _view("bau_figur", ground + Vector3(-9.0, 1.7, 14.0), ground + Vector3(1.0, 0.5, 0.0), 80.0); await _map("bau_karte", ground + Vector3(0, 0, 1))
		get_tree().quit(0)
	func _walked(cell: Vector3i) -> void:  # ausgetreten wie von den Leuten eines Dorfes (WornGround)
		for beside: Vector3i in [Vector3i.ZERO, Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK]:
			_w._worn._tread(Vector2i(cell.x + beside.x, cell.z + beside.z), 0.6 if beside == Vector3i.ZERO else 0.6 * WornGround.BESIDE)
	func _smoke() -> void:  # Teilchen kommen je Bild höchstens eine Zehntelsekunde voran, hier dauert ein Bild länger: Der Rauch bekommt vier Sekunden Vorsprung
		await _f(3)
		for smoke: Node in get_tree().root.find_children("*", "GPUParticles3D", true, false): (smoke as GPUParticles3D).preprocess = 4.0; (smoke as GPUParticles3D).restart()
	func _holes(house: Building, middle: Vector3, far: float) -> void:
		var paint := ShaderMaterial.new(); paint.shader = Shader.new(); paint.shader.code = "shader_type spatial; render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled; void fragment() { ALBEDO = FRONT_FACING ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 1.0); DEPTH = FRAGCOORD.z * (FRONT_FACING ? 1.0005 : 1.0); }"
		var counts: PackedInt32Array = []
		for mesh: MeshInstance3D in house._model.find_children("*", "MeshInstance3D", true, false): mesh.material_override = paint
		for i: int in 8:
			var up: float = [0.62, 0.15, 0.62, 0.03, 0.62, 0.15, 0.62, 0.03][i]; _cam.fov = 40.0; _cam.look_at_from_position(middle + (Vector3(0, 0, 1).rotated(Vector3.UP, PI / 4.0 * i + 0.2) + Vector3.UP * up).normalized() * far, middle); _cam.current = true
			await _f(3); await RenderingServer.frame_post_draw; var image: Image = get_viewport().get_texture().get_image(); image.convert(Image.FORMAT_RGB8); var pixels: PackedByteArray = image.get_data(); var n: int = 0
			for p: int in range(0, pixels.size(), 3): n += int(pixels[p] > 200 and pixels[p + 1] < 60 and pixels[p + 2] > 200)
			counts.append(n)
			if n > 0: image.save_png("res://loch_%s_%d.png" % [house.building_id, i])
		print("* Löcher ", house.building_id, ": ", counts)
