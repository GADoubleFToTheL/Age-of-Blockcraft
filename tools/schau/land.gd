class Driver extends "res://_schau/helfer.gd":
	## Landschaft ohne Spiel: nur Gelände, Himmel und Licht, darum viel schneller geladen als eine Partie.
	## ORTE = "name,x,z,winkel,neigung[,hoch] …" (Winkel 0 = Osten, 90 = Süden; hoch = Augenhöhe über dem Boden, Vorgabe 1.65, über 8 ist es der Blick der Karte)
	## ZEITEN = "0.35 0.67 0.86" (Mittag, Abend, Nacht), ZAHL = Welt (Vorgabe 1, 0 = die Welt von früher), SICHT = Sichtweite (Vorgabe 96), FOV = Blickfeld
	func _env(name: String, otherwise: String) -> String:
		return OS.get_environment(name) if OS.get_environment(name) != "" else otherwise
	func run() -> void:
		get_tree().root.disable_3d = true
		await _f(5); get_tree().current_scene.queue_free(); await _f(2)
		var t0: int = Time.get_ticks_msec()
		var blocks: Dictionary = GameData.load_json(GameData.BLOCKS_PATH); var library: VoxelBlockyLibrary = BlockLibrary.build(blocks)
		var g: WorldGenerator = LandGenerator.new() if _env("ZAHL", "1") != "0" else WorldGenerator.new()
		g.use_blocks(blocks, library)
		if g is LandGenerator: g.configure({"seed": int(_env("ZAHL", "1")), "distance": 160.0, "land": GameData.load_json(GameData.WORLD_PATH)["land"]}, library)
		g.tree_chance = 0.6
		var mesher := VoxelMesherBlocky.new(); mesher.library = library
		var terrain := VoxelTerrain.new(); terrain.mesher = mesher; terrain.generator = g; terrain.max_view_distance = 512; add_child(terrain)
		var see: int = int(_env("SICHT", "96"))
		var viewer := VoxelViewer.new(); viewer.view_distance = see; viewer.requires_collisions = false; terrain.add_child(viewer)
		var we := WorldEnvironment.new(); we.environment = load("res://assets/sky/environment.tres").duplicate(true); add_child(we)
		we.environment.fog_enabled = true; we.environment.fog_depth_begin = see * 0.55; we.environment.fog_depth_end = see * 0.95
		var sun := DirectionalLight3D.new(); sun.shadow_enabled = true; sun.shadow_blur = 1.5; sun.directional_shadow_max_distance = 140.0; add_child(sun)
		RenderingServer.directional_shadow_atlas_set_size(4096, true)
		var daylight := Daylight.new(); add_child(daylight); daylight.setup(GameData.load_json(GameData.DAYLIGHT_PATH), sun, we.environment, 0.35)
		RenderingServer.global_shader_parameter_set("sky_map_corner", Vector2(1e6, 1e6))
		var cam := Camera3D.new(); cam.fov = 80.0 if _env("FOV", "") == "" else float(_env("FOV", "")); cam.far = 600.0; add_child(cam); cam.current = true
		print("* bereit nach %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
		for entry: String in _env("ORTE", "wiese,-144,-160,120,-8").split(" "):
			var part: PackedStringArray = entry.split(","); var x: int = int(part[1]); var z: int = int(part[2])
			var high: float = float(part[5]) if part.size() > 5 else 1.65
			for step: int in 40:  # nicht in einem Baum stehen
				var tree: Dictionary = g.tree_in_cell(x >> 3, z >> 3)
				if tree.is_empty() or maxi(absi(tree["base"].x - x), absi(tree["base"].z - z)) > int(tree["reach"]) + 1: break
				x += 1
			var at := Vector3(x + 0.5, maxf(g.get_height(x, z), g.water) + 1.0 + high, z + 0.5)
			viewer.position = Vector3(at.x, at.y - high, at.z); cam.global_position = at
			cam.rotation = Vector3(deg_to_rad(float(part[4])), deg_to_rad(-90.0 - float(part[3])), 0.0)
			if high > 8.0:  # Kartenblick: der Ort in der Mitte, Kamera schräg darüber
				cam.global_position = Vector3(at.x, at.y - high, at.z) + cam.basis.z * high
			BlockLibrary.set_map_view(high > 8.0)
			cam.environment = MapView.own_haze(we.environment) if high > 8.0 else null  # die Karte hat nachts mehr Licht und ihren eigenen Dunst
			await _f(30); await _settled(900.0); await _f(5)
			print("* %s bei %s, Boden %d, geladen nach %.1f s" % [part[0], at, g.get_height(x, z), (Time.get_ticks_msec() - t0) / 1000.0])
			for time: String in _env("ZEITEN", "0.35").split(" "):
				daylight.hold(float(time))
				get_tree().root.disable_3d = false; await _shot("%s_%s" % [part[0], time], 3); get_tree().root.disable_3d = true
		print("* fertig nach %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
		get_tree().quit(0)
