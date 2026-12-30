class Driver extends "res://_schau/helfer.gd":
	## Der Tag in Bildern: ein Dorf je Zeile aus data/daylight.json, einmal aus der Figur (Blick nach Norden) und einmal aus der Karte, dazu von oben
	## der Blick zu Sonne oder Mond. Ohne Oberfläche. Druckt je Bild, wie viel ausgefressen (heller als 0,98) und zugelaufen (dunkler als 0,03) ist und
	## wie weit das 5. und das 95. Hundertstel der Helligkeit auseinanderliegen, dazu den mittleren Farbabstand zwischen den Zeiten (0 bis 1).
	## Bei „Nacht“ auch ohne Lampe: wie hell der Weg vor den Füßen ist und wie weit sich Leute davon abheben. Nur einzelne Zeiten:
	## ZEITEN="Morgen Abend Nacht" tools/schauen.sh <name> tools/schau/tageszeit.gd 900
	const VILLAGE: Array = [["storehouse", -3, -9], ["hut", -9, -6], ["smithy", 4, -7], ["barracks", 9, -12], ["hut", -11, 0], ["workbench", 3, -1]]  # Haus, Ecke x, z
	const PEOPLE: Array = [["gatherer", 1.6, 1.2], ["gatherer", -4.6, -2.4], ["spearman", 4.4, 1.8]]
	const FOES: Array = [["clubman", -0.6, 4.5], ["archer", 6.4, 3.4], ["swordsman", -7.0, 3.0]]  # der erste steht drei Blöcke vor der Figur
	var _w: Node
	func _picture() -> Image:
		get_viewport().disable_3d = false; await _f(6); await RenderingServer.frame_post_draw
		var image: Image = get_viewport().get_texture().get_image(); get_viewport().disable_3d = true; image.convert(Image.FORMAT_RGB8)
		return image
	func _shoot(name: String) -> Image:
		var image: Image = await _picture(); image.save_png("res://%s.png" % name)
		var data: PackedByteArray = image.get_data(); var light: PackedFloat32Array = []
		for i: int in range(0, data.size() - 2, 15): light.append((0.2126 * data[i] + 0.7152 * data[i + 1] + 0.0722 * data[i + 2]) / 255.0)
		light.sort(); var count: float = light.size()
		print("* %s: ausgefressen %.1f %%, zugelaufen %.1f %%, Abstand %.2f, Mitte %.2f" % [name, 100.0 - 100.0 * light.bsearch(0.98, false) / count,
			100.0 * light.bsearch(0.03) / count, light[int(count * 0.95)] - light[int(count * 0.05)], light[int(count * 0.5)]])
		return image
	func _apart(a: Image, b: Image) -> float:
		var x: PackedByteArray = a.get_data(); var y: PackedByteArray = b.get_data(); var sum: int = 0
		for i: int in x.size(): sum += absi(x[i] - y[i])
		return sum / 255.0 / x.size()
	## Dasselbe Bild mit und ohne diese Leute (ihr Schatten bleibt), nur die Punkte, die sich ändern: Helligkeit der Leute, des Bodens dahinter
	func _stands_out(people: Array, name: String = "") -> void:
		var with: PackedByteArray = (await _picture()).get_data()
		for person: Node in people:
			for mesh: MeshInstance3D in person.find_children("*", "MeshInstance3D", true, false): mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		var without: PackedByteArray = (await _picture()).get_data()
		for person: Node in people:
			for mesh: MeshInstance3D in person.find_children("*", "MeshInstance3D", true, false): mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var sum := Vector2.ZERO; var count: int = 0; var apart: PackedFloat32Array = [1.0]
		for i: int in range(0, with.size() - 2, 3):
			if maxi(absi(with[i] - without[i]), maxi(absi(with[i + 1] - without[i + 1]), absi(with[i + 2] - without[i + 2]))) > 7:
				var light := Vector2(0.2126 * with[i] + 0.7152 * with[i + 1] + 0.0722 * with[i + 2], 0.2126 * without[i] + 0.7152 * without[i + 1] + 0.0722 * without[i + 2])
				sum += light; count += 1; apart.append(maxf(light.x, light.y) / maxf(1.0, minf(light.x, light.y)))
		sum /= maxf(1.0, count); apart.sort(); print("* %s: im Mittel %.0f von 255, dahinter %.0f. Je Punkt %.2f-mal heller oder dunkler (die Hälfte der %d Punkte mehr)" % [name, sum.x, sum.y, apart[apart.size() / 2], count])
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
		_dug(_w, at + Vector3i(-15, 0, -16), at + Vector3i(15, 0, 10))
		for entry: Array in VILLAGE:
			var data: Dictionary = _w._buildings_data[entry[0]].duplicate(); data.erase("cost"); data.erase("spawns")
			BuildMode.place(entry[0], data, at + Vector3i(entry[1], 1, entry[2]), _w._village, null, world, _w.get_node("Buildings"), false)
		seed(4)
		for i: int in 60:  # Bewuchs wie auf jeder Wiese, nur nicht im Haus
			var cell := Vector3i(randi_range(-15, 15), 1, randi_range(-15, 7))
			if VILLAGE.all(func(entry: Array) -> bool: return Vector2(cell.x - entry[1] - 1.5, cell.z - entry[2] - 1.5).length() > 4.2): world.set_block(at + cell, ["tall_grass", "tall_grass", "tall_grass", "flower_white", "flower_red", "bush", "pebbles"][i % 7])
		var settings: Dictionary = GameData.load_game(GameData.SETTINGS_PATH); var enemy: Village = _w._new_village(settings, GameData.load_game(GameData.ITEMS_PATH))
		enemy.is_foe = true; enemy.cloth = Color.html(GameData.load_game(GameData.AI_PATH)["cloth"]); var own: Array = []; var foes: Array = []
		for entry: Array in PEOPLE: own.append(_put(_w, _w._village, entry[0], Vector3(at) + Vector3(entry[1], 1, entry[2])))
		for entry: Array in FOES: foes.append(_put(_w, enemy, entry[0], Vector3(at) + Vector3(entry[1], 1, entry[2]))); foes.back().hide()
		for person: Node in own + foes: person.process_mode = Node.PROCESS_MODE_DISABLED
		player.set_physics_process(false); player._sway.visible = false
		for part: VisualInstance3D in player.find_children("*", "VisualInstance3D", true, false):
			if not part is Light3D: part.layers = 0  # nur die Lampe bleibt
		player._interaction.process_mode = Node.PROCESS_MODE_DISABLED; player._interaction._cursor.visible = false
		player.global_position = Vector3(at) + Vector3(0.5, 1.0, 8.0); player.reset_physics_interpolation()
		var camera := Camera3D.new(); _w.add_child(camera); camera.far = 600.0; var eye: Vector3 = Vector3(at) + Vector3(0.5, 3.4, 9.0)
		await _sec(1.0); await _settled(300.0)
		var shown: Dictionary = {}
		for row: Dictionary in rows:
			_w._daylight.hold(row["at"]); camera.current = true; camera.fov = 72.0; await _sec(1.0)  # so lange blendet die Lampe auf
			camera.look_at_from_position(eye, eye + Vector3(-0.1, 0.02, -1.0)); shown["figur_" + row["name"]] = await _shoot("figur_" + row["name"])
			if float(row["energy"]) > 0.0 and row["name"] != "Nachtende":
				var sun: Vector3 = Daylight.direction(Daylight.angles(row["sun"] if row["night"] < 0.5 else _w._daylight._data["moon"])); var up: float = maxf(sun.y - 0.2, 0.25)
				sun.y = 0.0; camera.look_at_from_position(eye + Vector3.UP * 14.0, eye + sun.normalized() + Vector3.UP * (14.0 + up)); await _shoot("sonne_" + row["name"])
			if row["name"] == "Nacht":
				_w._daylight._lamp.light_cull_mask = 0; foes[0].show(); var head: Vector3 = Vector3(at) + Vector3(0.5, 2.6, 8.0)
				camera.look_at_from_position(head, head + Vector3(-0.1, -0.25, -1.0)); await _shoot("feind_ohne_lampe"); await _stands_out([foes[0]], "Feind in 3 Blöcken, Lampe aus")
				_w._daylight._lamp.light_cull_mask = -1; await _shoot("feind_mit_lampe"); foes[0].hide()
				camera.look_at_from_position(head, head + Vector3(0.0, -1.7, -3.2)); _w._daylight._lamp.light_cull_mask = 0; var ground: Image = await _picture(); _w._daylight._lamp.light_cull_mask = -1
				ground = ground.get_region(Rect2i(ground.get_size() * 2 / 5, ground.get_size() / 5)); ground.resize(1, 1, Image.INTERPOLATE_TRILINEAR); print("* Weg vor den Füßen, Lampe aus: %.0f von 255" % (255.0 * (0.2126 * ground.get_pixel(0, 0).r + 0.7152 * ground.get_pixel(0, 0).g + 0.0722 * ground.get_pixel(0, 0).b)))
		player.global_position = Vector3(at) + Vector3(-1.5, 1.0, -5.5); player.reset_physics_interpolation()  # vors Lager, sonst leuchtet ihre Lampe ohne sie unter einem Baum
		player._set_map_view(true); await _sec(2.0); await _settled(300.0)
		for row: Dictionary in rows:
			_w._daylight.hold(row["at"]); shown["karte_" + row["name"]] = await _shoot("karte_" + row["name"])
			if row["name"] == "Nacht":
				for person: Node3D in foes: person.show()
				await _shoot("karte_Angriff"); await _stands_out(own, "Karte: eigene Leute"); await _stands_out(foes, "Karte: Angreifer")
				for person: Node3D in foes: person.hide()
		for pair: Array in [["Morgen", "Mittag"], ["Mittag", "Abend"], ["Morgen", "Abend"], ["Abend", "Dämmerung"], ["Abend", "Nacht"], ["Nacht", "Morgen"]]:
			for view: String in ["figur_", "karte_"]:
				if shown.has(view + pair[0]) and shown.has(view + pair[1]): print("* %s%s gegen %s: %.3f" % [view, pair[0], pair[1], _apart(shown[view + pair[0]], shown[view + pair[1]])])
		get_tree().quit(0)
