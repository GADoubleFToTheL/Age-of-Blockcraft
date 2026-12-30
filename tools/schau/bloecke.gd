class Driver extends "res://_schau/helfer.gd":
	## Schaukasten für Block-Bilder: immer dieselben acht Blicke im echten Spiel.
	## 1 Landschaft, 2 Nahblick, 3 Musterwand (Reihenfolge wie blocks.json), 4 Grube, 5 Wald, 6 Karte, 7 große Flächen (Wiederholung), 8 Dorf.
	## Nur einzelne Blicke: BLICKE="2 3" tools/schauen.sh <name> tools/schau/bloecke.gd
	var _w: Node
	var _cam: Camera3D
	var _tool: VoxelTool
	func _wants(number: String) -> bool:
		var wanted: String = OS.get_environment("BLICKE")
		return wanted == "" or number in wanted.split(" ")
	func _view(name: String, from: Vector3, to: Vector3, fov: float = 70.0) -> void:
		_cam.fov = fov; _cam.look_at_from_position(from, to); _cam.current = true
		await _f(15); await _settled(600.0); await _f(2); await _shot(name)  # Auf einem belegten Rechner dauert der Umbau des Geländes viel länger als sonst
	func _height(x: int, z: int) -> int: return _w._world_access.generator.get_height(x, z)
	func _fill(from: Vector3i, to: Vector3i, block: String) -> void:
		_tool.value = 0 if block == "" else _w._world_access._library.get_model_index_from_resource_name(block)
		_tool.do_box(from, to); _dug(_w, from, to)
	func run() -> void:
		_w = await _start("Endlose Welt, friedlich", "Krieger"); GameSession.slot = 0; _w._autosave_seconds = 0.0
		for layer: Node in get_tree().root.find_children("*", "CanvasLayer", true, false): layer.visible = false
		_tool = _w._world_access._tool; _tool.channel = VoxelBuffer.CHANNEL_TYPE; _tool.mode = VoxelTool.MODE_SET
		_cam = Camera3D.new(); _w.add_child(_cam); _cam.far = 600.0
		_w._player._sway.visible = false; _w._player.set_physics_process(false)  # bleibt stehen, auch wenn der Boden verschwindet
		_w._player._interaction.process_mode = Node.PROCESS_MODE_DISABLED; _w._player._interaction._cursor.visible = false  # sonst liegt der Zielrahmen irgendwo im Bild
		var o := Vector3i(_w._player.global_position.floor())
		if _wants("1"): await _view("1_landschaft", Vector3(o) + Vector3(0, 2.6, 0), Vector3(o) + Vector3(20, 0, -14))
		if _wants("6"): await _view("6_karte", Vector3(o) + Vector3(20, 26, -2), Vector3(o) + Vector3(20, -4, -23), 60.0)
		if _wants("5"):  # Wald: am Boden neben dem nächsten Baum
			var cells: Array = []
			for x in range(-3, 4):
				for z in range(-3, 4): cells.append(Vector2i(x, z))
			cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.length_squared() < b.length_squared())
			for cell: Vector2i in cells:
				var tree: Dictionary = _w._world_access.generator.tree_in_cell(cell.x, cell.y)
				if tree.is_empty(): continue
				var foot := Vector3(tree["base"]); var eye := foot + Vector3(3.6, 0, 4.4); eye.y = _height(int(floor(eye.x)), int(floor(eye.z))) + 2.6
				await _view("5_wald", eye, foot + Vector3(0.0, 2.6, 0.0), 75.0); break
		# Freier Platz mit einer Geländestufe: Nahblick aus zwei Blöcken Entfernung
		await _settled(600.0)  # solange das Gelände noch lädt, verpufft der Umbau
		var at := Vector3i(o.x + 7, 0, o.z + 4); at.y = _height(at.x, at.z)
		_fill(at + Vector3i(-12, 1, -10), at + Vector3i(13, 14, 8), "")
		_fill(at + Vector3i(-12, 0, -10), at + Vector3i(13, 0, 8), "grass"); _fill(at + Vector3i(-12, -4, -10), at + Vector3i(13, -1, 8), "dirt")
		if _wants("2"):
			_fill(at + Vector3i(-3, 1, -3), at + Vector3i(4, 1, -2), "grass"); _fill(at + Vector3i(-1, 2, -4), at + Vector3i(4, 2, -3), "grass")
			_fill(at + Vector3i(2, 1, -1), at + Vector3i(2, 2, -1), "stone"); _fill(at + Vector3i(3, 1, -1), at + Vector3i(3, 1, -1), "stone")
			_fill(at + Vector3i(-3, 1, -1), at + Vector3i(-3, 1, -1), "dirt"); _fill(at + Vector3i(-4, 1, -2), at + Vector3i(-4, 2, -2), "clay")
			await _view("2_nah", Vector3(at) + Vector3(0.4, 3.0, 3.6), Vector3(at) + Vector3(0.3, 1.2, -2.0))
			_fill(at + Vector3i(-12, 1, -10), at + Vector3i(13, 14, 8), "")
		if _wants("3"):  # Musterwand: jeder Block als Feld aus 3 x 3, zur Sonne gedreht
			var index: int = 0
			for block: String in GameData.load_json(GameData.BLOCKS_PATH):
				var left: Vector3i = at + Vector3i(-11 + (index % 6) * 4, 5 if index < 6 else 1, -7); index += 1
				_fill(left, left + Vector3i(2, 2, 0), block)
			await _view("3_wand", Vector3(at) + Vector3(0.5, 4.4, 4.4), Vector3(at) + Vector3(0.5, 4.3, -7.0), 70.0)
			_fill(at + Vector3i(-12, 1, -10), at + Vector3i(13, 14, 8), "")
		if _wants("7"):  # große Flächen nebeneinander: fällt die Wiederholung auf?
			for i in 3:
				var strip: String = ["stone", "dirt", "leaves"][i]
				_fill(at + Vector3i(-12 + i * 9, 1, -9), at + Vector3i(-5 + i * 9, 8, -9), strip)
			await _view("7_flaechen", Vector3(at) + Vector3(0.5, 6.5, 6.0), Vector3(at) + Vector3(0.5, 3.6, -9.0), 75.0)
			_fill(at + Vector3i(-12, 1, -10), at + Vector3i(13, 14, 8), "")
		if _wants("8"):  # Dorf: passen Boden, Gebäude und Leute zusammen?
			var row: int = -9
			for id: String in ["hut", "storehouse"]:
				var data: Dictionary = _w._buildings_data[id].duplicate(); data.erase("cost"); data.erase("spawns")
				var house: Building = BuildMode.place(id, data, at + Vector3i(row, 1, -7), _w._village, null, _w._world_access, _w.get_node("Buildings"))
				if house != null: house.add_work(10000.0)
				row += Building.size_of(data).x + 3
			for i in 3: _put(_w, _w._village, ["gatherer", "swordsman", "archer"][i], Vector3(at) + Vector3(-4.0 + i * 2.2, 1.0, -0.5 + i * 0.6)).set_physics_process(false)
			_fill(at + Vector3i(5, 1, -4), at + Vector3i(7, 2, -4), "stone"); _fill(at + Vector3i(5, 1, -3), at + Vector3i(5, 1, -3), "log"); _fill(at + Vector3i(8, 1, -4), at + Vector3i(8, 4, -4), "log")
			await _view("8_dorf", Vector3(at) + Vector3(0.5, 3.2, 5.2), Vector3(at) + Vector3(-0.3, 1.6, -4.0), 75.0)
			for unit: Node in _w._village.units.duplicate(): unit.visible = false
			_w.get_node("Buildings").visible = false; _fill(at + Vector3i(-12, 1, -10), at + Vector3i(13, 14, 8), "")
		if _wants("4"):  # Grube: Schichten und Erze in der Wand
			_fill(at + Vector3i(-6, -10, -5), at + Vector3i(6, 0, 5), ""); _fill(at + Vector3i(-6, -10, -6), at + Vector3i(6, -4, -6), "stone")
			var names: Array = GameData.load_json(GameData.BLOCKS_PATH).keys().slice(6)
			for i in names.size():
				var low: int = -9 + (i * 3) % 5
				_fill(at + Vector3i(-5 + i * 2, low, -6), at + Vector3i(-5 + i * 2, low + 1, -6), names[i]); _fill(at + Vector3i(-4 + i * 2, low + 1, -6), at + Vector3i(-4 + i * 2, low + 1, -6), names[i])
			await _view("4_grube", Vector3(at) + Vector3(2.5, -5.6, 4.6), Vector3(at) + Vector3(-1.0, -6.0, -6.0), 80.0)
		get_tree().quit(0)
