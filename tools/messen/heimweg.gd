class Driver extends "res://_schau/helfer.gd":
	## Messung: Ein Lager, zwei Leute, und die Figur steht sieben Minuten davor, wie jemand, der in der Karte plant. Was liegt nach 375 Sekunden
	## im Vorrat, wie lange ist einer höchstens auf dem Heimweg, und wie lange bleibt einer höchstens in der Figur stehen?
	## Umgebung: DAUER (Spielsekunden seit dem Lager, Vorgabe 420), ABSEITS=1 (zum Vergleich: die Figur steht 16 Blöcke vom Lager weg).
	func run() -> void:
		var dauer: float = float(OS.get_environment("DAUER")) if OS.get_environment("DAUER") != "" else 420.0
		var w: Node = await _start("Normal", "Krieger"); await _settled(6.0)
		get_viewport().disable_3d = true; GameSession.slot = 0; w._autosave_seconds = 0.0
		var data: Dictionary = w._buildings_data["storehouse"]; var wa: WorldAccess = w._world_access; var p: Player = w._player; var o: Vector3i
		for r in range(4, 40):
			o = AiVillage.flattest_origin(wa.generator.get_height, Vector2i(int(p.global_position.x) + r, int(p.global_position.z)), Building.size_of(data), 3)
			if BuildMode.site_problem(o, Building.size_of(data), w._village, wa).is_empty(): break
		w._village.add_stock("wood", 20)
		var b: Building = BuildMode.place("storehouse", data, o, w._village, p.inventory, wa, w.get_node("Buildings"))
		w._on_building_placed(b); b.add_work(1000.0)
		if OS.get_environment("ABSEITS") != "": p.global_position += Vector3(-3.0, 12.0, -14.0); p._ground_loaded = false
		await _f(10)
		print("* Lager %s, Figur bei %s" % [b.get_aabb(), p.global_position.snapped(Vector3.ONE * 0.1)])
		var start: float = w._play_time; var naechste: float = 60.0; var gewertet: bool = false
		var seit: Dictionary = {}; var laengster: float = 0.0; var steht: Dictionary = {}; var laengstes_stehen: float = 0.0; var durch: int = 0; var drin: Dictionary = {}
		while w._play_time - start < dauer:
			await get_tree().physics_frame
			var t: float = w._play_time - start
			for u: Villager in w._village.units:
				if not u.carried.is_empty() and (u._state in [Villager.State.RETURN, Villager.State.WAIT, Villager.State.FIND] or (u._state == Villager.State.MINE and u._resume == Villager.State.RETURN)):
					if not seit.has(u): seit[u] = t
					if t - seit[u] > laengster and int(t - seit[u]) % 15 == 0 and int(laengster) != int(t - seit[u]) and t - seit[u] > 14.0:
						print("*  %3.0f s: seit %.0f s auf dem Heimweg bei %s, Figur %.2f daneben" % [t, t - seit[u], u.global_position.snapped(Vector3.ONE * 0.1), u.global_position.distance_to(p.global_position)])
					laengster = maxf(laengster, t - seit[u])
				else: seit.erase(u)
				if u.get_body_aabb().intersects(p.get_body_aabb()):
					if not drin.has(u): drin[u] = true; durch += 1
					if Vector2(u.velocity.x, u.velocity.z).length() < 0.1:
						if not steht.has(u): steht[u] = t
						laengstes_stehen = maxf(laengstes_stehen, t - steht[u])
					else: steht.erase(u)
				else: drin.erase(u); steht.erase(u)
			if t >= naechste:
				naechste += 60.0; print("~  %3.0f s: %s | Vorrat %s" % [t, ", ".join(w._village.units.map(func(u: Villager) -> String: return "%s (%s)" % [Villager.State.keys()[u._state], u._wanted_item])), w._village.stock])
			if t >= 375.0 and not gewertet:
				gewertet = true; print("= Nach 375 s: %d Stein, %d Feuerstein, %d Holz, %d Lehm" % [w._village.get_stock("stone"), w._village.get_stock("flint"), w._village.get_stock("wood"), w._village.get_stock("clay")])
		print("= Längster Heimweg %.1f s. In der Figur: %d-mal, längstes Stehen darin %.1f s" % [laengster, durch, laengstes_stehen]); get_tree().quit(0)
