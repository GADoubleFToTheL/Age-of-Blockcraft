class Driver extends "res://_schau/helfer.gd":
	## Die Hand der Ich-Sicht und die Haltung in der Luft. Aufruf mit EXTRA="--fixed-fps 60": Dann ist ein Bild genau 1/60 s, egal wie voll der
	## Rechner ist. Tafeln (RES=640x360): tafel = sechs Ärmel mal leere Hand, Block, Fackel, Spitzhacke, Schwert, Bogen, Pistole, darunter der Höhepunkt des
	## Hiebs; gross = leere Hand, Spitzhacke, Schwert und Bogen in voller Größe (RES=1920x1080); hoehle = wie tafel, unter Tage; weit = Blickfeld 60 bis 90; gehen, sprung, tief, schuss, wechsel = Bildfolgen; werkzeuge = jedes neben seinem Bild aus der Leiste;
	## nacht = derselbe Block in der Welt und in der Hand, dazu Werkzeug und Waffen: Tag, Nacht, unter Tage; bilder = alles, was kein Modell hat; aussen = Sprung und Fall von vorn und
	## seitlich; treppe = ein Sammler geht hinauf und hinab. Einzelne Bilder mit Anzeige: figur, wand, schulter, karte.
	## Nur einzelne: BLICKE="tafel sprung" EXTRA="--fixed-fps 60" tools/schauen.sh <name> tools/schau/hand.gd 1500
	const HELD: Array[String] = ["", "stone", "torch", "iron_pickaxe", "iron_sword", "bow", "pistol"]
	var _w: Node
	var _p: Player
	var _at: Vector3i  ## Boden unter der Figur
	func _wants(name: String) -> bool:
		var wanted: String = OS.get_environment("BLICKE")
		return wanted == "" or name in wanted.split(" ")
	func _fill(from: Vector3i, to: Vector3i, block: String) -> void:
		var tool: VoxelTool = _w._world_access._tool; tool.mode = VoxelTool.MODE_SET
		tool.value = 0 if block == "" else _w._world_access._library.get_model_index_from_resource_name(block); tool.do_box(from, to); _dug(_w, from, to)
	func _take(id: String) -> void:
		_p.inventory._slots[0] = {} if id == "" else {"item": id, "count": 1}; _p.inventory.select(0); await _f(2)
	func _wear(model: String) -> void:
		_p._figure.free(); _p._figure = Figure.create(model, Player.BODY_HEIGHT, Color.html(String(GameData.load_json(GameData.PLAYER_PATH)["cloth"]))); _p._body.add_child(_p._figure)
		_p._figure.position.y = -_p._body.position.y; _p._hand.free(); _p._arm.free(); _p._hand = null; _p._held = null; _p._held_id = "?"; _p._update_held()
	func _models() -> Array[String]:
		var models: Array[String] = [String(GameData.load_json(GameData.PLAYER_PATH)["model"])]
		for entry: Dictionary in GameData.load_json(GameData.CLASSES_PATH)["classes"].values(): models.append(String(entry["model"]))
		return models
	func _stand(at: Vector3, yaw: float = 0.0, pitch: float = 0.0) -> void:
		_p.rotation.y = yaw; _p._head.rotation.x = pitch; _p.velocity = Vector3.ZERO; _p._put_at(at); await _f(3)
		while not _p.is_on_floor(): await _f(1)
		await _f(40)
	func _table(name: String) -> void:
		var images: Array = []
		for model: String in _models() + ([""] as Array[String]):  # am Ende noch einmal der letzte Ärmel, mitten im Hieb
			if model != "": _p.inventory.load_state({}); await _f(2); _wear(model)
			for id: String in HELD: await _take(id); _p._swing_to(1.0 if model == "" else 0.0); await _f(1); images.append(_photo())
		_sheet(name, images, HELD.size(), 0.63)
	func run() -> void:
		_blind()
		_w = await _start("Endlose Welt, friedlich", "Krieger"); GameSession.slot = 0; _w._autosave_seconds = 0.0; _w._viewer.view_distance = 80
		_p = _w._player; await _settled(600.0)
		while not _p._ground_loaded or not _p.is_on_floor(): await _f(1)
		_at = Vector3i(_p.global_position.floor()); _at.y = _w._world_access.generator.get_height(_at.x, _at.z)
		_fill(_at + Vector3i(-14, 1, -24), _at + Vector3i(14, 24, 10), ""); _fill(_at + Vector3i(-14, 0, -24), _at + Vector3i(14, 0, 10), "grass"); _fill(_at + Vector3i(-14, -3, -24), _at + Vector3i(14, -1, 10), "dirt")
		_fill(_at + Vector3i(-3, -20, -5), _at + Vector3i(3, -16, 3), ""); _fill(_at + Vector3i(6, 1, 2), _at + Vector3i(9, 4, 2), "stone")
		for step: int in 4: _fill(_at + Vector3i(-8 + step, 1, -8), _at + Vector3i(-2 - step, 1 + step, -7), "stone")  # Treppe hinauf und hinab
		await _f(30); await _settled(600.0); _p.inventory.load_state({}); _p._set_window(null)
		var here: Vector3 = Vector3(_at) + Vector3(0.5, 1.05, 0.5); await _stand(here); _photo(20)
		for name: String in ["figur", "wand", "schulter", "karte"]:  # mit Anzeige
			if not _wants(name): continue
			for id: String in ["iron_pickaxe", ""]:
				await _take(id)
				match name:
					"wand": await _stand(Vector3(_at) + Vector3(7.5, 1.05, 3.4))
					"schulter": _p._set_third_person(true); await _f(30)  # so lange fährt die Kamera nach hinten
					"karte": _p._set_map_view(true); await _f(60); await _settled(300.0)
				_photo().save_png("res://%s_%s.png" % [name, "leer" if id == "" else "werkzeug"]); print("* ", name)
				_p._set_third_person(false); if name == "karte": _p._set_map_view(false)
				await _stand(here)
		for layer: Node in get_tree().root.find_children("*", "CanvasLayer", true, false): layer.visible = false
		if _wants("tafel"): await _table("tafel")
		if _wants("gross"):  # RES=1920x1080: jeder Ärmel in voller Größe, zum Beurteilen von Naht, Falte und Finger
			var images: Array = []; var part := Rect2(0.5, 0.4, 0.5, 0.6)
			for model: String in _models():
				_p.inventory.load_state({}); await _f(2); _wear(model)
				for id: String in ["", "iron_pickaxe", "iron_sword", "bow"]:
					await _take(id); var image: Image = _photo(); images.append(image)
					image.get_region(Rect2i(Rect2(Vector2(image.get_size()) * part.position, Vector2(image.get_size()) * part.size))).save_png("res://gross_%s_%s.png" % [model, "leer" if id == "" else id])
			_sheet("gross", images, 4, 0.5, part)
		if _wants("hoehle"): await _stand(Vector3(_at) + Vector3(0.5, -19.95, 1.5)); await _table("hoehle"); await _stand(here)
		if _wants("nacht"):
			_w._world_access.set_block(_at + Vector3i(-1, 1, -3), "dirt"); _w._world_access.set_block(_at + Vector3i(0, 1, -3), "log"); await _f(5); await _settled(60.0); var images: Array = []; _p._swing_to(0.0)
			for hour: float in [0.35, 0.86, 0.36]:
				_w._daylight.hold(hour); await _stand(here if hour != 0.36 else Vector3(_at) + Vector3(0.5, -19.95, 1.5)); await _f(20)
				for id: String in ["", "dirt", "wood", "stone", "torch", "stick", "iron_pickaxe", "bow", "machine_gun"]: await _take(id); images.append(_photo())
			_sheet("nacht", images, 9, 0.75, Rect2(0.25, 0.25, 0.75, 0.75)); _w._daylight.hold(0.35); await _stand(here); _fill(_at + Vector3i(-1, 1, -3), _at + Vector3i(0, 1, -3), "")
		if _wants("bilder"):
			var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH); var images: Array = []
			for id: String in items:
				if not items[id].has("places_block") and not items[id].get("equipment", {}).has("model"): await _take(id); images.append(_photo())
			_sheet("bilder", images, 7, 1.0, Rect2(0.5, 0.25, 0.5, 0.75))
		_wear("gatherer")
		if _wants("weit"):
			var images: Array = []
			for fov: float in [60.0, 70.0, 80.0, 90.0]:
				Options.set_value("display", "fov", fov); await _f(2)
				for id: String in HELD: await _take(id); images.append(_photo())
			Options.set_value("display", "fov", 70.0); _sheet("weit", images, HELD.size(), 0.42)
		if _wants("gehen"):
			await _take("iron_pickaxe"); var images: Array = await _film(range(40, 112, 6), func() -> void: Input.action_press("move_forward"))
			Input.action_release("move_forward"); _sheet("gehen", images, 4); await _stand(here)
		if _wants("sprung"):
			var steps: Array = [0, 4, 12, 24, 36, 48, 54, 58, 60, 62, 64, 66, 68, 72, 76, 82, 90]
			for id: String in ["", "iron_pickaxe"]:
				await _take(id); var images: Array = await _film(steps, func() -> void: Input.action_press("jump"); get_tree().create_timer(0.1, true, true).timeout.connect(Input.action_release.bind("jump")))
				_sheet("sprung_" + ("leer" if id == "" else "werkzeug"), images, 6); await _stand(here)
		if _wants("tief"):
			await _take("iron_pickaxe"); var images: Array = await _film(range(0, 100, 5), func() -> void: _p._put_at(here + Vector3.UP * 7.0))
			_sheet("tief", images, 5); await _stand(here)
		if _wants("schuss"):
			await _take("pistol"); _sheet("schuss", await _film([0, 1, 2, 3, 5, 8, 12, 18], func() -> void: _p.flash(0.4)), 4)
		if _wants("wechsel"):  # Mausrad: Spitzhacke, zweimal im selben Bild weiter zum Schwert, dann leer
			await _take("iron_pickaxe"); _p.inventory._slots[1] = {"item": "bow", "count": 1}; _p.inventory._slots[2] = {"item": "iron_sword", "count": 1}
			var images: Array = await _film([0, 1, 2, 4], func() -> void: _p.inventory.select(1); _p.inventory.select(2))
			_sheet("wechsel", images + await _film([1, 2], func() -> void: _p.inventory.select(3)), 3); _p.inventory.load_state({})
		if _wants("werkzeuge"): await _tools()
		if _wants("aussen"): await _outside(here)
		if _wants("treppe"): await _stairs()
		get_tree().quit(0)
	## Jedes Werkzeug und Schwert in der Hand, in der Ecke sein Bild aus der Leiste; dazu alle an der Figur von außen.
	func _tools() -> void:
		var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH); var ids: Array = items.keys().filter(func(id: String) -> bool: return items[id].get("equipment", {}).has("model") and not items[id]["equipment"].has("ranged"))
		var images: Array = []; var camera := Camera3D.new(); _w.add_child(camera); camera.fov = 34.0; var shown: Array[Node3D] = []
		for i: int in ids.size():
			await _take(ids[i]); var image: Image = _photo(); image.convert(Image.FORMAT_RGBA8)
			var icon: Image = (load("%s%s.png" % [ItemSlot.ICON_DIR, items[ids[i]]["icon"]]) as Texture2D).get_image(); icon.convert(Image.FORMAT_RGBA8); var size: int = image.get_height() / 4; icon.resize(size, size, Image.INTERPOLATE_LANCZOS)
			image.blend_rect(icon, Rect2i(0, 0, size, size), Vector2i(image.get_width() - size, image.get_height() / 4)); image.convert(Image.FORMAT_RGB8); images.append(image)
			var figure: Figure = Figure.create("gatherer", 1.8, _w._village.cloth); _w.add_child(figure); shown.append(figure); figure.global_position = Vector3(_at) + Vector3(-4.7 + i % 8 * 1.5, 1.0, -14.0 + i / 8 * 5.0)
			figure.rotation.y = PI + 0.9; figure.hold(ids[i]); figure.play("attack-melee-right"); figure._animations.advance(0.12); figure._animations.pause(); figure.set_process(false)
		_sheet("werkzeuge", images, 4, 0.8, Rect2(0.5, 0.25, 0.5, 0.75)); images = []
		for row: int in 2: camera.look_at_from_position(Vector3(_at) + Vector3(0.5, 3.0, -4.0 + row * 5.0), Vector3(_at) + Vector3(0.5, 2.0, -14.0 + row * 5.0)); camera.current = true; shown.map(func(figure: Node3D) -> void: figure.visible = (shown.find(figure) >= 8) == (row == 1)); await _f(5); images.append(_photo())
		_sheet("werkzeuge_aussen", images, 1, 1.0, Rect2(0, 0.2, 1, 0.6)); for figure: Node3D in shown: figure.queue_free()
		camera.queue_free(); _p._camera.current = true; await _f(3)
	## Stehen, Sprung, Fall mit leerer Hand, Werkzeug und Pistole, von vorn und von der Seite; dazu ein echter Sprung in der Schulter-Sicht.
	func _outside(here: Vector3) -> void:
		var camera := Camera3D.new(); _w.add_child(camera); var shown: Array[Node3D] = []
		for i: int in 9:
			var figure: Figure = Figure.create(["gatherer", "warrior", "archer"][i / 3], 1.8, _w._village.cloth); _w.add_child(figure); shown.append(figure)
			figure.global_position = Vector3(_at) + Vector3(-5.5 + i * 1.5, 1.0 if i % 3 == 0 else 1.9, -14.0)
			figure.hold(["", "iron_axe", "pistol"][i / 3], i / 3 == 2); figure.play(Figure.animation_for(false, false, false, figure.is_armed(), [0, 1, -1][i % 3]))
		for view: Array in [["vorn", PI], ["seite", PI - 1.35], ["hinten", 0.0]]:
			for figure: Node3D in shown: figure.rotation.y = view[1]
			camera.fov = 34.0; camera.look_at_from_position(Vector3(_at) + Vector3(0.5, 3.6, -1.0), Vector3(_at) + Vector3(0.5, 2.0, -14.0)); camera.current = true; await _f(30)
			var image: Image = _photo(); _sheet("aussen_" + String(view[0]), [image], 1, 1.0, Rect2(0, 0.25, 1, 0.5))
		for figure: Node3D in shown: figure.queue_free()
		camera.queue_free(); _p._camera.current = true; _p._set_third_person(true)
		for id: String in ["iron_pickaxe", "pistol"]:
			await _take(id); _sheet("aussen_sprung_" + id, await _film([0, 6, 12, 20, 28, 36, 44, 52, 58, 62, 68, 76], func() -> void: Input.action_press("move_forward"); Input.action_press("jump"); get_tree().create_timer(0.1, true, true).timeout.connect(Input.action_release.bind("jump"))), 4)
			Input.action_release("move_forward"); await _stand(here)
		_p._set_third_person(false)
	func _stairs() -> void:
		for step: int in 4: _fill(_at + Vector3i(-8 + step, 1, -24), _at + Vector3i(-2 - step, 1 + step, 10), "stone")  # quer durch alles, sonst geht er außen herum
		await _f(30); await _settled(600.0)
		var camera := Camera3D.new(); _w.add_child(camera); camera.fov = 40.0; camera.look_at_from_position(Vector3(_at) + Vector3(-4.5, 3.5, 5.0), Vector3(_at) + Vector3(-4.5, 2.6, -7.5)); camera.current = true
		var unit: Villager = _put(_w, _w._village, "gatherer", Vector3(_at) + Vector3(-10.5, 1.05, -7.0)); await _f(30); unit.order_move(Vector3(_at) + Vector3(1.5, 1.0, -7.0))
		var poses: Array[String] = []; var images: Array = []
		for i: int in 300:
			await get_tree().physics_frame
			if poses.is_empty() or poses[-1] != unit._figure._shown: poses.append(unit._figure._shown)
			if i % 12 == 0: images.append(_photo())
		print("* Haltungen auf der Treppe: ", poses); _sheet("treppe", images, 5)
