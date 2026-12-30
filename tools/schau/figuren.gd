class Driver extends "res://_schau/helfer.gd":
	## Schaukasten für Figuren: alle Einheiten (blau und rot) und alle Klassen im echten Spiel, immer dieselben Blicke.
	## 1 Einheiten nah, 2 Gegner nah, 3 Klassen nah, 4 von hinten, 5 im Schatten, 6 Spielentfernung, 7 Karte, 8 Dorf.
	## Nur einzelne Blicke: BLICKE="1 7" tools/schauen.sh <name> tools/schau/figuren.gd. Misst dazu, wie viel dunkler eine Figur im Schatten ist.
	## ATELIER="gatherer mage*": nur Licht und Himmel der Welt, kein Gelände, in Sekunden fertig (zum Nachbessern). Jede genannte Figur groß aus vier
	## Richtungen, dazu alle blau und rot in einer Reihe. Klassen haben überall ein * hinter dem Namen, weil „archer“ Einheit und Klasse ist.
	## Dazu VOLK=charcoal: dieselben Leute mit Farbe und Zeichen dieses Volks, bei mehreren (VOLK="boar falcon charcoal") alle nacheinander, der Name steht
	## dann vor dem Bild. Von hinten, von oben und im Getümmel (e, f, g) sieht man, was durch was sticht.
	## NAH=0 lässt die großen Einzelbilder weg.
	const SUN_SIDE := Vector3(0.32, 0.0, 0.56)
	var _w: Node
	var _cam: Camera3D
	var _tool: VoxelTool
	var _at: Vector3i
	func _wants(number: String) -> bool:
		var wanted: String = OS.get_environment("BLICKE")
		return wanted == "" or number in wanted.split(" ")
	func _view(name: String, from: Vector3, to: Vector3, fov: float) -> void:
		_cam.fov = fov; _cam.look_at_from_position(from, to); _cam.current = true
		get_viewport().disable_3d = true; await _f(15); await _settled(300.0)  # ohne Zeichnen ist das Gelände viel schneller fertig
		get_viewport().disable_3d = false; await _f(2)
		if name != "": await _shot(name)
	func _fill(from: Vector3i, to: Vector3i, block: String) -> void:
		_tool.value = 0 if block == "" else _w._world_access._library.get_model_index_from_resource_name(block)
		_tool.do_box(from, to); _dug(_w, from, to)
	## Eine Figur so hinstellen, wie das Spiel sie zeigt: Einheiten über das Dorf, Klassen als Figur des Spielers.
	func _stand(id: String, village: Village, at: Vector3, turn: float, move: String = "") -> Node3D:
		var classes: Dictionary = GameData.load_json(GameData.CLASSES_PATH)["classes"]
		var holder: Node3D
		var figure: Figure
		if _w._units_data.has(id) and not id.ends_with("*"):
			var before: Node3D = village.leader  # der gezeigte Anführer darf den echten nicht ablösen
			var unit: Villager = _put(_w, village, id, at)
			village.leader = before; unit.set_physics_process(false); holder = unit; figure = unit._figure
		else:
			holder = Node3D.new(); _w.add_child(holder); holder.global_position = at
			figure = Figure.create(String(classes[id.trim_suffix("*")]["model"]), Player.BODY_HEIGHT, village.cloth)
			holder.add_child(figure)
		holder.rotation.y = turn
		figure.play(move if move != "" else Figure.animation_for(false, false, false, figure.is_armed()))
		return holder
	func _clear(list: Array[Node3D]) -> void:
		for node: Node3D in list:
			if node is Villager:
				for village: Village in [_w._village] + _w._village.enemies: village.units.erase(node)
			node.queue_free()
		list.clear(); await _f(3)
	func _row(ids: Array, village: Village, z: float, turn: float, gap: float = 1.15) -> Array[Node3D]:
		var out: Array[Node3D] = []
		for i in ids.size(): out.append(_stand(ids[i], village, Vector3(_at) + Vector3(0.5 + (i - (ids.size() - 1) / 2.0) * gap, 1.0, z), turn))
		return out
	## Mittlere Helligkeit (0..1, wie das Auge sie sieht) der Figuren im Bild: Punkte, die sich ändern, wenn man sie versteckt.
	func _brightness(list: Array[Node3D]) -> float:
		await _f(3); await RenderingServer.frame_post_draw; var with: Image = get_viewport().get_texture().get_image()
		for node: Node3D in list: node.visible = false
		await _f(3); await RenderingServer.frame_post_draw; var without: Image = get_viewport().get_texture().get_image()
		for node: Node3D in list: node.visible = true
		var sum: float = 0.0; var count: int = 0
		for y in range(0, with.get_height(), 2):
			for x in range(0, with.get_width(), 2):
				var a: Color = with.get_pixel(x, y); var b: Color = without.get_pixel(x, y)
				if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.12: sum += a.get_luminance(); count += 1
		return sum / maxf(1.0, count)
	func _atelier(ids: PackedStringArray) -> void:
		var world: Node = (load("res://scenes/world.tscn") as PackedScene).instantiate(); get_tree().current_scene.queue_free()
		for part: String in ["Sun", "WorldEnvironment"]: var node: Node = world.get_node(part); node.owner = null; world.remove_child(node); add_child(node)
		($Sun as DirectionalLight3D).shadow_enabled = true; world.free(); var daylight := Daylight.new(); add_child(daylight); daylight.setup(GameData.load_json(GameData.DAYLIGHT_PATH), $Sun, ($WorldEnvironment as WorldEnvironment).environment, 0.0); daylight.hold(0.35); get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
		var ground := CSGBox3D.new(); ground.size = Vector3(200, 1, 200); ground.position.y = -0.5; var grass := StandardMaterial3D.new(); grass.albedo_color = Color("#5c9440"); ground.material = grass; add_child(ground)
		_cam = Camera3D.new(); add_child(_cam); _cam.current = true
		var folks: PackedStringArray = OS.get_environment("VOLK").split(" ")
		for folk: String in folks: await _parade(ids, folk, folk + "_" if folks.size() > 1 else "")
		get_tree().quit(0)
	## Eine Truppe aus allen Blicken. folk: Volk aus ai.json, leer = wir. file: steht vor den Namen der Bilder.
	func _parade(ids: PackedStringArray, folk: String, file: String) -> void:
		var units: Dictionary = GameData.load_json(GameData.UNITS_PATH); var classes: Dictionary = GameData.load_json(GameData.CLASSES_PATH)["classes"]
		var colors: Array[Color] = [Color.html(String(GameData.load_json(GameData.PLAYER_PATH)["cloth"])), Color.html(String(GameData.load_game(GameData.AI_PATH)["cloth"]))]
		var nation: Dictionary = GameData.load_json(GameData.AI_PATH)["nations"].get(folk, {}); var people: Dictionary = nation.get("people", {})
		if not nation.is_empty(): colors = [Color.html(String(nation["cloth"])), colors[0]]; ids = PackedStringArray(Array(ids).filter(func(id: String) -> bool: return not id.ends_with("*")))  # Klassen gibt es nur bei uns
		var shown: Array[Node3D] = []; var stand := func(id: String, color: Color, at: Vector3, turn: float, move: String, second: float) -> void:
			var data: Dictionary = classes[id.trim_suffix("*")] if id.ends_with("*") else units[id]
			var figure: Figure = Figure.create(String(data["model"]), float(data.get("height", 1.7 if units.has(id) else Player.BODY_HEIGHT)), color, people.get(id, people.get("default", "")) if color == colors[0] else ""); add_child(figure); shown.append(figure)
			figure.hold(String(data.get("weapon", "")), data.has("ranged") or id.ends_with("*")); figure.position = at; figure.rotation.y = turn
			figure.play(move if move != "" else Figure.animation_for(false, false, false, figure.is_armed())); figure._animations.seek(second, true); figure._animations.pause()
		_cam.fov = 26.0
		for id: String in ids if OS.get_environment("NAH") != "0" else PackedStringArray():
			for pose: Array in [[-1.95, PI - 0.5, "", 0.0], [-0.65, PI, "", 0.0], [0.65, 0.55, "walk", 0.12], [1.95, PI - 0.5, "holding-right-shoot" if units.get(id, {}).has("ranged") else "attack-melee-right", 0.20]]: stand.call(id, colors[0], Vector3(pose[0], 0, 0), pose[1], pose[2], pose[3])
			_cam.look_at_from_position(Vector3(0, 1.25, 6.6), Vector3(0, 1.12, 0)); await _f(4); await _shot(file + "a_" + id.replace("*", "_klasse"))
			for node: Node3D in shown: node.queue_free()
			shown.clear(); await _f(2)
		var back: float = maxf(6.5, (ids.size() * 1.25 + 1.0) * 2.17 * get_viewport().size.y / get_viewport().size.x)  # so weit weg passt die Reihe bei 26 Grad gerade ins Bild
		for row: int in 2:
			for i: int in ids.size(): stand.call(ids[i], colors[row], Vector3((i - (ids.size() - 1) / 2.0) * 1.25 + row * 0.5, 0, -row * 2.4), PI - 0.35, "", 0.0)
		_cam.look_at_from_position(Vector3(0, 2.2, back + 0.6), Vector3(0, 0.95, -0.6)); await _f(4); await _shot(file + "b_reihe")
		_cam.fov = 75.0; _cam.look_at_from_position(Vector3(0, 2.4, 8.0), Vector3(0, 1.0, -1.0)); await _f(4); await _shot(file + "c_spiel")
		_cam.look_at_from_position(Vector3(0, 0, -1.0) + MapView.camera_offset(55.0, 18.0), Vector3(0, 0, -1.0)); await _f(4); await _shot(file + "d_karte")
		for node: Node3D in shown: node.queue_free()
		shown.clear(); await _f(2); _cam.fov = 26.0
		for i: int in ids.size(): stand.call(ids[i], colors[0], Vector3((i - (ids.size() - 1) / 2.0) * 1.25, 0, 0), 0.35, "", 0.0)
		_cam.look_at_from_position(Vector3(0, 2.2, back), Vector3(0, 0.95, 0)); await _f(4); await _shot(file + "e_hinten")
		_cam.look_at_from_position(Vector3(0, back * 0.95, back * 0.32), Vector3(0, 0.95, 0)); await _f(4); await _shot(file + "f_oben")
		for node: Node3D in shown: node.queue_free()
		shown.clear(); await _f(2)
		for i: int in ids.size():  # im Getümmel: die vorderen gehen, die hinteren schlagen oder schießen, gegenüber stehen unsere
			var rank: int = i / 4; var hits: String = "holding-right-shoot" if units.get(ids[i], {}).has("ranged") else "attack-melee-right"
			stand.call(ids[i], colors[0], Vector3((i % 4 - 1.5) * 1.15 + rank * 0.35, 0, -rank * 1.5), 0.15 - 0.1 * (i % 4), "walk" if (i + rank) % 2 == 0 else hits, 0.08 + 0.13 * (i % 4))
			stand.call(ids[ids.size() - 1 - i], colors[1], Vector3((i % 4 - 1.5) * 1.3, 0, -6.2 - rank * 1.4), PI, "walk" if i % 3 == 0 else hits, 0.16)
		_cam.fov = 75.0; _cam.look_at_from_position(Vector3(0.1, 1.75, 2.3), Vector3(0, 1.15, -3.0)); await _f(4); await _shot(file + "g_kampf")
		_cam.look_at_from_position(Vector3(0.3, 6.0, 3.2), Vector3(0.2, 0.6, -2.6)); await _f(4); await _shot(file + "h_kampf_oben")
		for node: Node3D in shown: node.queue_free()
		await _f(2)
	func run() -> void:
		if OS.get_environment("ATELIER") != "":
			await _f(3); await _atelier(OS.get_environment("ATELIER").split(" ")); return
		get_viewport().disable_3d = true
		_w = await _start("Normal", "Krieger"); GameSession.slot = 0; _w._autosave_seconds = 0.0
		for layer: Node in get_tree().root.find_children("*", "CanvasLayer", true, false): layer.visible = false
		_tool = _w._world_access._tool; _tool.channel = VoxelBuffer.CHANNEL_TYPE; _tool.mode = VoxelTool.MODE_SET
		_cam = Camera3D.new(); _w.add_child(_cam); _cam.far = 600.0
		_w._player._sway.visible = false; _w._player.set_physics_process(false); _w._player.set_process(false)
		var o := Vector3i(_w._player.global_position.floor()); var generator: WorldGenerator = _w._world_access.generator
		_at = Vector3i(o.x + 7, 0, o.z + 4); _at.y = generator.get_height(_at.x, _at.z)
		_fill(_at + Vector3i(-14, 1, -12), _at + Vector3i(15, 14, 14), "")
		_fill(_at + Vector3i(-14, 0, -12), _at + Vector3i(15, 0, 14), "grass"); _fill(_at + Vector3i(-14, -4, -12), _at + Vector3i(15, -1, 14), "dirt")
		await _sec(1.0); await _settled(300.0)
		var units: Array = _w._units_data.keys(); var classes: Array = GameData.load_json(GameData.CLASSES_PATH)["classes"].keys().map(func(id: String) -> String: return id + "*")
		var blue: Village = _w._village; var red: Village = blue.enemies[0]; var middle := Vector3(_at) + Vector3(0.5, 1.9, 0.0); var shown: Array[Node3D] = []
		if _wants("1"):
			shown = _row(units, blue, 0.0, PI - 0.35); await _view("1_einheiten", middle + Vector3(0, 0.6, 11.5), middle + Vector3(0, -0.05, 0), 30.0); await _clear(shown)
		if _wants("2"):
			shown = _row(units, red, 0.0, PI - 0.35); await _view("2_gegner", middle + Vector3(0, 0.6, 11.5), middle + Vector3(0, -0.05, 0), 30.0); await _clear(shown)
		if _wants("3"):
			shown = _row(classes, blue, 0.0, PI - 0.35, 1.3); await _view("3_klassen", middle + Vector3(0, 0.6, 7.5), middle + Vector3(0, -0.05, 0), 30.0); await _clear(shown)
		if _wants("4"):
			shown = _row(units + classes, blue, 0.0, 0.45, 0.95); await _view("4_hinten", middle + Vector3(0, 0.8, 14.5), middle + Vector3(0, -0.05, 0), 30.0); await _clear(shown)
		if _wants("5"):  # dieselbe Reihe in der Sonne und im Schatten eines Daches, Kamera und Blick gleich
			shown = _row(units + classes, blue, -4.0, PI - 0.35, 0.95)
			await _view("5_sonne", middle + Vector3(0, 0.8, 10.0), middle + Vector3(0, -0.05, -4.0), 30.0); var sunny: float = await _brightness(shown)
			var roof := CSGBox3D.new(); roof.size = Vector3(30, 1, 5); _w.add_child(roof); roof.global_position = Vector3(_at) + Vector3(1.0, 6.5, -0.5)  # keine Blöcke: Die kämen unter Last zu spät ins Bild
			await _view("5_schatten", middle + Vector3(0, 0.8, 10.0), middle + Vector3(0, -0.05, -4.0), 30.0); var shaded: float = await _brightness(shown)
			print("* Helligkeit der Figuren: Sonne %.3f, Schatten %.3f, im Schatten %.0f %% dunkler" % [sunny, shaded, 100.0 * (1.0 - shaded / sunny)])
			roof.queue_free(); await _clear(shown)
		if _wants("6") or _wants("7"):  # zwei Trupps stehen sich gegenüber
			for i in units.size():
				shown.append(_stand(units[i], blue, Vector3(_at) + Vector3(-4.2 + (i % 5) * 1.5, 1.0, 1.6 + (i / 5) * 1.5), 0.2, "walk" if i % 3 == 1 else ""))
				shown.append(_stand(units[i], red, Vector3(_at) + Vector3(-3.0 + (i % 5) * 1.6, 1.0, -3.6 - (i / 5) * 1.6), PI + 0.3, "walk" if i % 3 == 2 else ""))
			if _wants("6"): await _view("6_spiel", Vector3(_at) + Vector3(0.6, 3.1, 7.6), Vector3(_at) + Vector3(0.3, 1.5, -3.0), 75.0)
			if _wants("7"):
				_cam.environment = MapView.own_haze((_w.get_node("WorldEnvironment") as WorldEnvironment).environment)  # die Karte zeigt keinen Dunst
				var map: Dictionary = GameData.load_json(GameData.SETTINGS_PATH)["map_camera"]  # ganz nah, wie beim Öffnen, ganz fern
				for zoom: float in [map["zoom_min"], map["zoom_start"], map["zoom_max"]]: await _view("7_karte_%d" % int(zoom), Vector3(_at) + Vector3(0.5, 1.0, -1.0) + MapView.camera_offset(55.0, zoom), Vector3(_at) + Vector3(0.5, 1.0, -1.0), 75.0)
				_cam.environment = null
			await _clear(shown)
		if _wants("8"):  # Dorf: passen Figuren, Häuser und Boden zusammen?
			var row: int = -9
			for id: String in ["hut", "storehouse", "barracks"]:
				var data: Dictionary = _w._buildings_data[id].duplicate(); data.erase("cost"); data.erase("spawns")
				var house: Building = BuildMode.place(id, data, _at + Vector3i(row, 1, -8), blue, null, _w._world_access, _w.get_node("Buildings"))
				if house != null: house.add_work(10000.0)
				row += Building.size_of(data).x + 2
			var people: Array = [["gatherer", -3.4, 0.4, 2.6, ""], ["gatherer", -1.9, -1.6, 0.6, "interact-right"], ["clubman", -0.4, 0.9, 3.4, ""], ["spearman", 1.0, -0.6, 2.9, "walk"], ["swordsman", 2.5, 0.6, 3.6, ""], ["archer", 4.0, -1.2, 3.9, ""], ["pistoleer", 5.4, 0.2, 3.7, ""]]
			for entry: Array in people: shown.append(_stand(entry[0], blue, Vector3(_at) + Vector3(entry[1], 1.0, entry[2]), entry[3], entry[4]))
			shown.append(_stand("mage*", blue, Vector3(_at) + Vector3(0.6, 1.0, 3.0), 0.5))
			await _view("8_dorf", Vector3(_at) + Vector3(0.9, 3.2, 6.6), Vector3(_at) + Vector3(0.6, 1.7, -3.0), 75.0)
		get_tree().quit(0)
