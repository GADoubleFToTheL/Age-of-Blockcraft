class Driver extends "res://_schau/helfer.gd":
	## Erkennt man die Gegner-Völker am Umriss? Alle drei Dörfer nebeneinander, die Leute davor. ZEITEN="Mittag Nacht", BLICKE (sonst alle): leute = die Reihe
	## nah, dorf = aus der Figur, karte = aus der Karte, schatten = schwarz auf hell, damit nur der Umriss zählt, bau = Baustellen, fall = Einsturz, kampf = Schlag, Schuss, Lauf und Tod, anzeige = ihr Zeichen im HUD.
	## OHNE=1 lässt die Teile und Zeichen weg: so sieht ein Volk ohne "people", "houses" und "icon" in data/ai.json aus. EXTRA="--fixed-fps 60" für den Einsturz.
	const HOUSES: Array = [["castle", -6, -12], ["barracks", 2, -11], ["hut", -9, -4], ["storehouse", 5, -4]]  # Haus, Ecke x, z: versetzt, von vorn verdeckt keines ein anderes
	const PEOPLE: Array = ["gatherer", "clubman", "slinger", "spearman", "swordsman", "archer", "knight", "crossbowman", "pistoleer", "leader"]
	const POSES: Array = [["interact-right", 0.2], ["attack-melee-right", 0.1], ["fall", 0.0], ["attack-melee-right", 0.25], ["attack-melee-right", 0.33], ["holding-right-shoot", 0.1], ["walk", 0.2], ["holding-right", 0.0], ["die", 9.0], ["slump", 9.0]]  # zu PEOPLE, mit Sekunde
	const APART: float = 20.0
	const VILLAGE_FROM := Vector3(0.5, 3.2, 13.6)
	const VILLAGE_TO := Vector3(0.5, 4.6, -6.0)
	const VILLAGE_FOV: float = 43.0
	var _w: Node
	var _cam: Camera3D
	var _ground: Vector3
	var _sides: Array[Village] = []
	func _wants(what: String) -> bool:
		var wanted: String = OS.get_environment("BLICKE"); return wanted == "" or what in wanted.split(" ")
	func _nation(id: String) -> Village:
		GameSession.nation = id; var data: Dictionary = GameData.load_game(GameData.AI_PATH)
		var village: Village = _w._new_village(GameData.load_game(GameData.SETTINGS_PATH), GameData.load_game(GameData.ITEMS_PATH))
		village.is_foe = true; village.name = data["name"]; village.unit_limit = 99; village.cloth = Color.html(data["cloth"]); village.tint = Color.html(data["color"])
		if OS.get_environment("OHNE") == "": village.nation = data; village.icon = ItemSlot.icon_of(data)
		return village
	func _pic(name: String, from: Vector3, to: Vector3, fov: float) -> void:
		_cam.fov = fov; _cam.look_at_from_position(from, to); _cam.current = true; get_tree().root.disable_3d = false; await _f(6)
		_photo(3).save_png("res://%s.png" % name); get_tree().root.disable_3d = true; print("* ", name)
	func _row(name: String) -> void:
		for i: int in _sides.size(): var x: float = APART * (i - 1); await _pic(name % _id(i), _ground + Vector3(x, 1.6, 13.8), _ground + Vector3(x, 2.0, 2.0), 34.0)
	func _village(name: String) -> void:
		for i: int in _sides.size():
			for house: Building in _ready_houses(): house.visible = house.village == _sides[i]
			var x: float = APART * (i - 1); await _pic(name % _id(i), _ground + VILLAGE_FROM + Vector3(x, 0, 0), _ground + VILLAGE_TO + Vector3(x, 0, 0), VILLAGE_FOV)
		for house: Building in _ready_houses(): house.visible = true
	func _map(name: String, zoom: float) -> void:
		var normal: Environment = _cam.environment
		if normal == null: _cam.environment = MapView.own_haze((_w.get_node("WorldEnvironment") as WorldEnvironment).environment)  # die Karte zeigt keinen Dunst
		var to: Vector3 = _ground + Vector3(0, 0, -7); await _pic(name % int(zoom), to + MapView.camera_offset(55.0, zoom), to, 75.0)
		_cam.environment = normal
	func _id(i: int) -> String: return ["boar", "falcon", "charcoal"][i]
	func _build(done: float) -> void:
		for i: int in _sides.size():
			for house: Array in HOUSES:
				var data: Dictionary = _w._buildings_data[house[0]].duplicate(); data.erase("cost"); data.erase("spawns")
				var site: Building = BuildMode.place(house[0], data, Vector3i(_ground) + Vector3i(int(APART) * (i - 1) + house[1], 0, house[2]), _sides[i], null, _w._world_access, _w.get_node("Buildings")); site.add_work(site.build_time() * done)
		await _settled(300.0)
	func _ready_houses() -> Array: return _sides.reduce(func(all: Array, village: Village) -> Array: return all + village.buildings, [])
	func _smoke() -> void:  # Teilchen kommen je Bild höchstens eine Zehntelsekunde voran, hier dauert ein Bild länger: Der Rauch bekommt Vorsprung
		await _f(3)
		for smoke: GPUParticles3D in get_tree().root.find_children("*", "GPUParticles3D", true, false): smoke.preprocess = 4.0; smoke.restart()
	func run() -> void:
		get_tree().root.disable_3d = true; _w = await _start("Endlose Welt, friedlich", "Krieger"); GameSession.slot = 0; _w._autosave_seconds = 0.0; _w._viewer.view_distance = 80
		var layers: Array = get_tree().root.find_children("*", "CanvasLayer", true, false).filter(func(layer: Node) -> bool: return layer.visible)
		for layer: Node in layers: layer.visible = false
		var player: Player = _w._player; player.set_physics_process(false); player.visible = false; player._sway.visible = false; player._interaction.process_mode = Node.PROCESS_MODE_DISABLED; player._interaction._cursor.visible = false
		_cam = Camera3D.new(); _w.add_child(_cam); _cam.far = 600.0
		var access: WorldAccess = _w._world_access; var tool: VoxelTool = access._tool; tool.mode = VoxelTool.MODE_SET
		var at := Vector3i(player.global_position.floor()); at.y = access.generator.get_height(at.x, at.z); _ground = Vector3(at) + Vector3.UP
		while not access.is_area_loaded(AABB(Vector3(at) - Vector3(34, 16, 24), Vector3(68, 40, 48))): await _f(5)
		await _settled(300.0)
		for layer: Array in [["", 1, 23], ["grass", 0, 0], ["dirt", -3, -1]]:
			tool.value = 0 if layer[0] == "" else access._library.get_model_index_from_resource_name(layer[0]); tool.do_box(at + Vector3i(-33, layer[1], -20), at + Vector3i(33, layer[2], 16))
		_dug(_w, at + Vector3i(-33, 0, -20), at + Vector3i(33, 0, 16))
		for x: int in range(at.x - 33, at.x + 34):  # sonst gilt der eingeebnete Hang als Grube und liegt im Schatten
			for z: int in range(at.z - 20, at.z + 17): _w.get_node("SkyMap")._changed[Vector2i(x, z)] = true
		await _settled(300.0)
		var people: Array[Node3D] = []
		for i: int in 3:
			_sides.append(_nation(_id(i)))
			for k: int in PEOPLE.size():
				var unit: Villager = _put(_w, _sides[i], PEOPLE[k], _ground + Vector3(APART * (i - 1) + (k - 4.5) * 1.15, 0, 2.0 + 0.5 * (k % 2))); unit.rotation.y = PI - 0.35; unit.process_mode = Node.PROCESS_MODE_DISABLED; people.append(unit)
		await _build(1.0); await _smoke(); await _sec(1.0)
		var times: PackedStringArray = (OS.get_environment("ZEITEN") if OS.get_environment("ZEITEN") != "" else "Mittag Nacht").split(" ")
		for time: Dictionary in _w._daylight._data["times"]:
			if time["name"] not in times: continue
			_w._daylight.hold(time["at"]); await _sec(1.0)
			if _wants("leute"): await _row("leute_%s_" + time["name"])
			if _wants("dorf"):
				for unit: Node3D in people: unit.visible = false  # sie stünden davor
				await _village("dorf_%s_" + time["name"])
				for unit: Node3D in people: unit.visible = true
			if _wants("karte"): await _map("karte_%d_" + time["name"], 30.0)
		_w._daylight.hold(0.35); await _sec(1.0)  # das übrige bei Tag
		if _wants("kampf"):
			for k: int in people.size(): var player_: AnimationPlayer = people[k]._figure._animations; player_.play(POSES[k % 10][0], 0.0); player_.seek(minf(POSES[k % 10][1], player_.current_animation_length), true)
			await _row("kampf_%s")
			for unit: Node3D in people: unit._figure._animations.play("idle", 0.0); unit._figure._animations.seek(0.0, true)
		if _wants("schatten"):
			var black := StandardMaterial3D.new(); black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; black.albedo_color = Color.BLACK; black.disable_fog = true
			var light := Environment.new(); light.background_mode = Environment.BG_COLOR; light.background_color = Color("#d8cda6"); _cam.environment = light; _w._terrain.visible = false
			var ground := MeshInstance3D.new(); var pale: StandardMaterial3D = black.duplicate(); pale.albedo_color = light.background_color; ground.mesh = PlaneMesh.new(); ground.mesh.size = Vector2(400, 400); ground.material_override = pale; _w.add_child(ground); ground.position = _ground  # verdeckt, was im Boden steckt
			var before: Dictionary = {}
			for thing: Node in people + _ready_houses():
				for mesh: MeshInstance3D in thing.find_children("*", "MeshInstance3D", true, false): before[mesh] = [mesh.material_override, mesh.visible]; mesh.material_override = black; mesh.visible = mesh.visible and not mesh.get_parent() == thing
				for smoke: Node3D in thing.find_children("*", "GPUParticles3D", true, false): smoke.visible = false
			for house: Node3D in _ready_houses(): house.visible = false
			for k: int in people.size():
				var unit: Node3D = people[k]; var place: int = [0, 6, 9].find(k % 10); unit.visible = place >= 0  # Sammler, Ritter und Anführer, mit Abstand: So überdeckt keiner den Umriss des anderen
				unit.position = _ground + Vector3((k / 10 * 3 + place - 4) * 1.9 + (k / 10 - 1) * 0.7, 0, 2.0); unit.reset_physics_interpolation()
			await _pic("schatten_leute", _ground + Vector3(0, 1.4, 62.0), _ground + Vector3(0, 1.3, 2.0), 10.0); await _map("schatten_karte_leute_%d", 22.0)
			for house: Node3D in _ready_houses(): house.visible = true
			for unit: Node3D in people: unit.visible = false
			await _village("schatten_dorf_%s")
			await _map("schatten_karte_dorf_%d", 30.0)
			for mesh: MeshInstance3D in before: mesh.material_override = before[mesh][0]; mesh.visible = before[mesh][1]
			_cam.environment = null; _w._terrain.visible = true; ground.queue_free()
		if _wants("anzeige"):
			for layer: Node in layers: layer.visible = true
			for k: int in people.size(): people[k].visible = true; people[k].position = _ground + Vector3(APART * (k / 10 - 1) + (k % 10 - 4.5) * 1.15, 0, 2.0 + 0.5 * (k % 2)); people[k].reset_physics_interpolation()
			player.visible = true; player.rotation.y = 0.0  # versteckt bliebe ihre Kamera am Start stehen
			for i: int in 3:
				for house: Building in _ready_houses(): house.visible = house.village == _sides[i]
				player._put_at(_ground + Vector3(APART * (i - 1), 0.1, 12.0))
				var enemies: Array[Village] = [_sides[i]]; _w._village.enemies = enemies; var raid: Array[Node3D] = [people[10 * i + 1], people[10 * i + 3]]; _sides[i].raid = raid
				player._hud.show_hint(GameData.load_json(GameData.AI_PATH)["nations"][_id(i)]["hello"], 60.0, _sides[i].icon); player._camera.current = true; get_tree().root.disable_3d = false; await _sec(2.0); await _f(6)
				_photo(3).save_png("res://anzeige_%s.png" % _id(i)); print("* anzeige ", _id(i))
			for layer: Node in layers: layer.visible = false
			get_tree().root.disable_3d = true; _w._village.enemies.clear()
		for unit: Node3D in people: unit.visible = false
		if _wants("bau") or _wants("fall"):
			for house: Building in _ready_houses(): house.village.remove_building(house); house.queue_free()
			await _f(3)
		if _wants("bau"):
			await _build(0.6); await _village("bau_%s")
			for house: Building in _ready_houses(): house.village.remove_building(house); house.queue_free()
			await _f(3)
		if _wants("fall"):
			await _build(1.0); get_tree().root.disable_3d = false; await _f(3); _blind()
			for i: int in 3:
				var x: float = APART * (i - 1); _cam.fov = VILLAGE_FOV; _cam.look_at_from_position(_ground + VILLAGE_FROM + Vector3(x, 0, 0), _ground + VILLAGE_TO + Vector3(x, 0, 0)); _cam.current = true; await _f(2); _photo(3)  # erst nach einem Schritt steht sie auch für den Zeichner dort
				var images: Array = await _film([0, 8, 16, 24, 32, 44], func() -> void:
					for house: Building in _sides[i].buildings.duplicate(): house.take_damage(99999.0))
				_sheet("fall_%s" % _id(i), images, 3, 0.5)
		get_tree().quit(0)
