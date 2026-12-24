class Driver extends "res://_schau/helfer.gd":
	## Belastungsprobe: wild durcheinander befehlen, töten, sprengen, bauen, Fenster öffnen, speichern. Gibt es einen Fehler?
	## Umgebung: SAAT (andere Zahl = anderer Ablauf), SEK (Dauer, Vorgabe 40). Aufruf mit EXTRA="--headless --fixed-fps 60 --disable-render-loop".
	## Eigenes Dorf vergrößern: Gebäude ohne Kosten rund um at, dazu Einheiten daneben
	func _haus(w: Node, id: String, wo: Vector2i) -> bool:
		var data: Dictionary = w._buildings_data[id].duplicate(); data.erase("cost"); data.erase("spawns")
		var size: Vector3i = Building.size_of(data)
		var origin: Vector3i = AiVillage.flattest_origin(w._world_access.generator.get_height, wo, size, 1)
		if not BuildMode.site_problem(origin - Vector3i(1, 0, 1), size + Vector3i(2, 0, 2), w._village, w._world_access).is_empty(): return false
		var b: Building = BuildMode.place(id, data, origin, w._village, null, w._world_access, w.get_node("Buildings"))
		if b == null: return false
		w._on_building_placed(b); b.add_work(10000.0); return true
	func _dorf(w: Node, mitte: Vector2i, lager: int, huetten: int, radius: int = 40) -> void:
		var l: int = 0; var h: int = 0
		for wo: Vector2i in AiVillage.site_wishes(mitte, radius, 5):
			if l < lager and (l * 3 <= h or h >= huetten): l += int(_haus(w, "storehouse", wo))
			elif h < huetten: h += int(_haus(w, "hut", wo))
			else: break
		print("* gebaut: Lager %d Hütten %d" % [l, h])
	func _leute(w: Node, id: String, anzahl: int, job: String = "") -> void:
		var haeuser: Array = w._village.buildings.duplicate()
		for i in anzahl: w._spawn_unit(haeuser[i % haeuser.size()], id, job)
	func _wer(a: Array) -> Variant:
		var b: Array = a.filter(func(x): return is_instance_valid(x) and not x.is_queued_for_deletion())
		return null if b.is_empty() else b[randi() % b.size()]
	func run() -> void:
		seed(int(OS.get_environment("SAAT")) if OS.get_environment("SAAT") != "" else 1)
		OS.set_environment("STUFE", "Schwer"); var w: Node = await _start("Normal", "Krieger"); GameSession.slot = 0; w._autosave_seconds = 0.0; var pl: Player = w._player; var p := Vector3i(pl.global_position.floor())
		var own: Village = w._village; var en: Village = w._ai.village; en.unit_limit = 400; own.unit_limit = 400
		_dorf(w, Vector2i(p.x, p.z), 4, 8); await _settled()
		for it: String in ["bow", "arrow", "pistol", "bullet", "rocket_launcher", "rocket", "stone_pickaxe", "wood", "stone", "planks"]:
			if w._player._items.has(it): pl.inventory.add(it, 200)
		_leute(w, "gatherer", 12, "wood"); _leute(w, "archer", 6); _leute(w, "rocketeer", 4)
		var arten: Array = ["clubman", "spearman", "swordsman", "archer", "pistoleer", "machine_gunner", "rocketeer", "gatherer"]
		var start: int = Time.get_ticks_msec(); var n: Dictionary = {}; var sek: float = float(OS.get_environment("SEK")) if OS.get_environment("SEK") != "" else 40.0; var bilder: int = 0; var gespeichert: int = 0
		var alte: Array = []  # Verweise auf Einheiten und Gebäude, die inzwischen weg sein können
		while Time.get_ticks_msec() - start < sek * 1000.0:
			await _f(1 + randi() % 4); bilder += 1
			var was: int = randi() % 26; n[was] = int(n.get(was, 0)) + 1
			var vil: Village = own if randi() % 2 == 0 else en; var geg: Village = en if vil == own else own
			var u: Variant = _wer(vil.people()); var z: Variant = _wer(geg.people() if randi() % 3 > 0 else geg.buildings)
			match was:
				0, 1, 2:
					if own.units.size() + en.units.size() < 130:
						var x: int = p.x + randi_range(-22, 22); var zz: int = p.z + randi_range(-22, 22)
						var y: int = w._world_access.ground_y(x, zz, w._world_access.generator.get_height(x, zz) + 6, 24)
						if y > -999: var neu: Villager = w._add_unit(vil, arten[randi() % arten.size()], "wood", Vector3(x + 0.5, y, zz + 0.5)); alte.append(neu)
				3, 4: if u != null: u.take_damage(1000.0, z)
				5: if z != null and z is Building and geg.buildings.size() > 2: z.take_damage(100000.0, u)
				6, 7, 8: if u != null and z != null: u.order_attack(z)
				9: if u != null: u.order_move(Vector3(p) + Vector3(randi_range(-30, 30), 0, randi_range(-30, 30)))
				10: if u != null: u.order_follow(pl if randi() % 2 == 0 else _wer(vil.units))
				11: if u != null: u.release() if randi() % 2 == 0 else u.order_stop()
				12:  # Baustelle setzen, hinschicken, manchmal gleich zerstören
					var id: String = w._buildings_data.keys()[randi() % w._buildings_data.size()]; var d: Dictionary = w._buildings_data[id].duplicate(); d.erase("cost")
					var o: Vector3i = AiVillage.flattest_origin(w._world_access.generator.get_height, Vector2i(p.x + randi_range(-20, 20), p.z + randi_range(-20, 20)), Building.size_of(d), 1)
					if own.buildings.size() < 40 and BuildMode.site_problem(o, Building.size_of(d), own, w._world_access).is_empty():
						var b: Building = BuildMode.place(id, d, o, own, null, w._world_access, w.get_node("Buildings"))
						if b != null:
							w._on_building_placed(b); alte.append(b)
							for i in 3:
								var h: Variant = _wer(own.units)
								if h != null: h.order_build(b)
							if randi() % 3 == 0: await _f(3); b.take_damage(100000.0)
							elif randi() % 2 == 0: b.add_work(10000.0)
				13: if u != null: Explosion.blast(w, u.global_position, 60.0, {"radius": 4.0, "crater": 2.0}, z if z is Villager else null, w._world_access, geg)
				14: if u != null and z != null: Arrow.shoot(w, u.global_position + Vector3.UP, z, 50.0, {"projectile_speed": 20.0, "hit_radius": 0.8, "explosion": {"radius": 3.0, "crater": 1.5}} if randi() % 2 == 0 else {"projectile_speed": 20.0, "hit_radius": 0.8}, u, w._world_access); if randi() % 2 == 0 and z is Villager: z.take_damage(1000.0, u); if randi() % 2 == 0: u.take_damage(1000.0)
				15: await _act(["ability_1", "ability_2", "ability_3"][randi() % 3]) if InputMap.has_action("ability_1") else pl.abilities.use(randi() % 3)
				16: await _act(["inventory", "research", "class_tree", "build", "map_view", "release_mouse", "toggle_view", "magic"][randi() % 8])
				17:
					var g: Variant = _wer(own.buildings)
					if g != null and g.is_finished(): pl._use_building(g); await _f(2); if randi() % 2 == 0 and own.buildings.size() > 3: g.take_damage(100000.0)
				18: if randi() % 4 == 0: pl.health = 1.0; pl.take_damage(1e12)
				19: pl.global_position = Vector3(p) + Vector3(randi_range(-15, 15), 12, randi_range(-15, 15)); pl.rotation.y = randf() * TAU
				20: if u != null: for k in 4: w._world_access.remove(Vector3i(u.global_position.floor()) - Vector3i(0, k + 1, 0)) if w._world_access.is_loaded(Vector3i(u.global_position.floor()) - Vector3i(0, k + 1, 0), 0) else null
				21: await _act("attack_target" if randi() % 2 == 0 else "follow")
				22:
					if randi() % 6 == 0: GameSession.slot = 1; gespeichert += int(await w.save_game()); GameSession.slot = 0
				23:
					var k: Variant = _wer(own.buildings.filter(func(b): return b.building_id == "barracks" and b.is_finished()))
					if k != null: k.train_queue.append("clubman"); own.add_stock("wood", 50); own.add_stock("stone", 50); own.add_stock("planks", 50)
				24: if u != null and z != null and u is Villager: u.order_work("wood", Vector3i(u.global_position.floor()) + Vector3i(randi_range(-5, 5), 0, randi_range(-5, 5)))
				25: if own.units.size() > 30: for i in 8: var t: Variant = _wer(own.units); if t != null: t.take_damage(1000.0)
			if get_tree().paused: await _act("release_mouse"); if get_tree().paused: await _act("release_mouse")
			if bilder % 1500 == 0: print("* %d s: Leute %d und %d, gespeichert %d" % [(Time.get_ticks_msec() - start) / 1000, own.units.size(), en.units.size(), gespeichert])
		print("= FERTIG nach %d Runden, verwaiste Knoten %d" % [bilder, Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])
		Program.quit(get_tree())
