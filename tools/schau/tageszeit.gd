class Driver extends "res://_schau/helfer.gd":
	## Der Tag in Bildern: ein Dorf je Zeile aus data/daylight.json, einmal aus der Figur (Blick nach Norden) und einmal aus der Karte, dazu von oben
	## der Blick zur Sonne. Ohne Oberfläche. Druckt, wie weit Morgen, Mittag und Abend auseinanderliegen (mittlerer Farbabstand aller Bildpunkte, 0 bis 1).
	## Nur einzelne Zeiten: ZEITEN="Morgen Abend" tools/schauen.sh <name> tools/schau/tageszeit.gd 900
	const VILLAGE: Array = [["storehouse", -3, -9], ["hut", -9, -6], ["smithy", 4, -7], ["barracks", 9, -12], ["hut", -11, 0], ["workbench", 3, -1]]  # Haus, Ecke x, z
	const PEOPLE: Array = [["gatherer", 1.6, 1.2], ["gatherer", -4.6, -2.4], ["spearman", 4.4, 1.8]]
	var _w: Node
	func _shoot(name: String) -> Image:
		get_viewport().disable_3d = false; await _f(6); await RenderingServer.frame_post_draw
		var image: Image = get_viewport().get_texture().get_image(); image.save_png("res://%s.png" % name); get_viewport().disable_3d = true
		return image
	func _apart(a: Image, b: Image) -> float:
		a.convert(Image.FORMAT_RGB8); b.convert(Image.FORMAT_RGB8); var x: PackedByteArray = a.get_data(); var y: PackedByteArray = b.get_data(); var sum: int = 0
		for i: int in x.size(): sum += absi(x[i] - y[i])
		return sum / 255.0 / x.size()
	func run() -> void:
		get_viewport().disable_3d = true
		_w = await _start("Endlose Welt, friedlich", "Krieger"); GameSession.slot = 0; _w._autosave_seconds = 0.0; _w._viewer.view_distance = 128
		var rows: Array = _w._daylight._data["times"]; var wanted: PackedStringArray = OS.get_environment("ZEITEN").split(" ", false)
		if not wanted.is_empty(): rows = rows.filter(func(row: Dictionary) -> bool: return row["name"] in wanted)
		for layer: Node in get_tree().root.find_children("*", "CanvasLayer", true, false): layer.visible = false
		var player: Player = _w._player; var world: WorldAccess = _w._world_access; var tool: VoxelTool = world._tool
		var at := Vector3i(player.global_position.floor()); at.y = world.generator.get_height(at.x, at.z); await _settled(300.0)
		tool.mode = VoxelTool.MODE_SET
		for layer: Array in [["", 1, 16], ["grass", 0, 0], ["dirt", -3, -1]]:
			tool.value = 0 if layer[0] == "" else world._library.get_model_index_from_resource_name(layer[0]); tool.do_box(at + Vector3i(-15, layer[1], -16), at + Vector3i(15, layer[2], 10))
		for entry: Array in VILLAGE:
			var data: Dictionary = _w._buildings_data[entry[0]].duplicate(); data.erase("cost"); data.erase("spawns")
			BuildMode.place(entry[0], data, at + Vector3i(entry[1], 1, entry[2]), _w._village, null, world, _w.get_node("Buildings"), false)
		for entry: Array in PEOPLE: _put(_w, _w._village, entry[0], Vector3(at) + Vector3(entry[1], 1, entry[2])).process_mode = Node.PROCESS_MODE_DISABLED
		player.set_physics_process(false); player.visible = false; player._sway.visible = false
		player._interaction.process_mode = Node.PROCESS_MODE_DISABLED; player._interaction._cursor.visible = false
		player.global_position = Vector3(at) + Vector3(0.5, 1.0, 8.0); player.reset_physics_interpolation()
		var camera := Camera3D.new(); _w.add_child(camera); camera.far = 600.0; var eye: Vector3 = Vector3(at) + Vector3(0.5, 3.4, 9.0)
		await _sec(1.0); await _settled(300.0)
		var shown: Dictionary = {}
		for row: Dictionary in rows:
			_w._daylight.hold(row["at"]); camera.current = true; camera.fov = 72.0
			camera.look_at_from_position(eye, eye + Vector3(-0.1, 0.02, -1.0)); shown[row["name"]] = await _shoot("figur_" + row["name"])
			if float(row["energy"]) > 0.0:
				var sun: Vector3 = Daylight.direction(Daylight.angles(row["sun"])); sun.y = 0.0; camera.look_at_from_position(eye + Vector3.UP * 14.0, eye + sun.normalized() + Vector3.UP * 14.25); await _shoot("sonne_" + row["name"])
		player._set_map_view(true); await _sec(2.0); await _settled(300.0)
		for row: Dictionary in rows:
			_w._daylight.hold(row["at"]); await _shoot("karte_" + row["name"])
		for pair: Array in [["Morgen", "Mittag"], ["Mittag", "Abend"], ["Morgen", "Abend"], ["Abend", "Dämmerung"]]:
			if shown.has(pair[0]) and shown.has(pair[1]): print("* %s gegen %s: %.3f" % [pair[0], pair[1], _apart(shown[pair[0]], shown[pair[1]])])
		get_tree().quit(0)
