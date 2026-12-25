class Driver extends "res://_schau/helfer.gd":
	## Ein Lager hinter einer Ringmauer mit einem Tor: Bringen die Sammler ihre Sachen herein, ohne die Mauer anzugraben? Wer daran gräbt, steht im Protokoll.
	## RADIUS der Mauer (Vorgabe 12), SEITE des Tors (0 = +z, 1 = +x, 2 = -z, 3 = -x), LEUTE (8), DAUER in Spielsekunden (180), OFFEN=1 = ohne Mauer.
	## Aufruf: LEUTE=40 RADIUS=15 EXTRA="--headless --fixed-fps 60 --disable-render-loop" tools/schauen.sh mauer tools/messen/mauer.gd 900
	func _env(name: String, otherwise: int) -> int:
		return int(OS.get_environment(name)) if OS.get_environment(name) != "" else otherwise
	func run() -> void:
		var w: Node = await _start("Normal", "Krieger"); await _settled(6.0)
		get_viewport().disable_3d = true; GameSession.slot = 0; w._autosave_seconds = 0.0; w._ai.set_process(false)
		var data: Dictionary = w._buildings_data["storehouse"]; var wa: WorldAccess = w._world_access; var p: Player = w._player; var v: Village = w._village; var o: Vector3i
		for r in range(4, 40):
			o = AiVillage.flattest_origin(wa.generator.get_height, Vector2i(int(p.global_position.x) + r, int(p.global_position.z)), Building.size_of(data), 3)
			if BuildMode.site_problem(o, Building.size_of(data), v, wa).is_empty(): break
		for id: String in ["wood", "stone"]: v.add_stock(id, 100)
		var store: Building = BuildMode.place("storehouse", data, o, v, p.inventory, wa, w.get_node("Buildings")); w._on_building_placed(store); store.add_work(1000.0)
		var m := Vector3i(o.x + 1, o.y, o.z + 1); var radius: int = _env("RADIUS", 12); var wall: Dictionary = {}; var gate: Building
		for i in 300:
			if wa.is_area_loaded(AABB(Vector3(m - Vector3i(radius + 4, 12, radius + 4)), Vector3(2 * radius + 8, 30, 2 * radius + 8))): break
			await _f(5)
		var ground := func(x: int, z: int) -> int:  # erster freier Block über dem Boden, Bäume zählen nicht
			var y: int = o.y + 14
			while y > o.y - 20 and not wa.is_ground(Vector3i(x, y, z)): y -= 1
			return y + 1
		if OS.get_environment("OFFEN") == "":
			for i in range(-radius, radius + 1):
				for c: Vector2i in [Vector2i(i, radius), Vector2i(radius, i), Vector2i(i, -radius), Vector2i(-radius, i)]:
					var foot := Vector3i(m.x + c.x, ground.call(m.x + c.x, m.z + c.y), m.z + c.y)
					for h in 3 if not wall.has(foot + Vector3i.DOWN) else 0: wa.set_block(foot + Vector3i.UP * h, "stone"); wall[foot + Vector3i.UP * h] = true
			var side: int = _env("SEITE", 0); var along: Vector3i = [Vector3i.RIGHT, Vector3i.BACK][side % 2]; var out: Vector3i = [Vector3i.BACK, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.LEFT][side]
			var plan: Dictionary = w._buildings_data["gate"].duplicate(); plan.erase("cost"); var at: Vector3i = m + out * radius - along * 2; at.y = -999
			for k in 4: at.y = maxi(at.y, ground.call(at.x + along.x * k, at.z + along.z * k) - 3)
			gate = BuildMode.place("gate", plan, at, v, null, wa, w.get_node("Buildings"), true, side); gate.add_work(1000.0)
			for c: Vector3i in wall.keys():
				if wa.block_at(c) != "stone": wall.erase(c)  # hier steht jetzt das Tor
			for k in 4:
				for d: int in [-3, -2, -1, 1, 2, 3]:  # davor und dahinter eben
					var c: Vector3i = at + along * k + out * d; wa.set_block(c + Vector3i.DOWN, "dirt")
					for h in 4: wa.remove(c + Vector3i.UP * h)
			var tops: Array = wall.keys().map(func(c: Vector3i) -> int: return c.y - at.y); print("* Tor %s, die Mauer steht %d bis %d Blöcke höher als sein Fuß" % [gate.get_aabb(), tops.min(), tops.max() - 2])
		for i in _env("LEUTE", 8): _put(w, v, "gatherer", Vector3(m.x + 3.5 + i % 7, m.y + 1.0, m.z + 3.5 + i / 7)); await _f(1)
		p.global_position = Vector3(o) + Vector3(1.5, 8.0, 1.5); await _f(30)
		var start: float = w._play_time; var next: float = 60.0; var maps: Dictionary = {}; var age: float = 0.0; var inside: Dictionary = {}; var passed: int = 0; var told: Dictionary = {}
		var gone := func() -> Array: return wall.keys().filter(func(c: Vector3i) -> bool: return wa.block_at(c) != "stone")
		while w._play_time - start < _env("DAUER", 180):
			await get_tree().physics_frame
			var t: float = w._play_time - start
			if gate != null and gate._map != null:
				if not maps.has(gate._map): maps[gate._map] = true; print("~ %3.0f s: neue Karte, die alte war %.0f s alt" % [t, age])
				age = gate._map_age
			for u: Villager in v.units:
				if gate == null or not Vector2i(floori(u.global_position.x), floori(u.global_position.z)) in gate._lane: inside.erase(u)
				elif not inside.has(u): inside[u] = true; passed += 1
				if u._state == Villager.State.MINE and wall.has(u._mine_cell) and told.get(u) != u._mine_cell:
					told[u] = u._mine_cell; print("~ %3.0f s: gräbt an der Mauer %s, %s (%s) nach %s, Treppe ab %s Stufe %d" % [t, u._mine_cell - m, Villager.State.keys()[u._resume], u._wanted_item, Vector3i(u._goal) - m, u._quarry_origin - m, u._quarry_step])
			if t >= next: next += 60.0; print("~ %3.0f s: %d-mal durchs Tor, %d Karten, aus der Mauer fehlen %d, Vorrat %s" % [t, passed, maps.size(), gone.call().size(), v.stock])
		print("= Ende: %d-mal durchs Tor, %d Karten, aus der Mauer fehlen %s, Vorrat %s" % [passed, maps.size(), gone.call().map(func(c: Vector3i) -> Vector3i: return c - m), v.stock])
		get_tree().quit(0)
