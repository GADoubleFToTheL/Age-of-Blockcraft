class Driver extends "res://_schau/helfer.gd":
	## Das Gegner-Dorf über viele Spielminuten: was hat es wann, wie groß sind seine Angriffe?
	## Umgebung: MODUS (Normal, Schnell, Lang), STUFE (Leicht, Mittel, Schwer), DAUER in Spielminuten (Vorgabe 90),
	## RAID=aus (kein Angriff) oder tot (Angreifer fallen kurz vor dem Ziel, wie bei guter Verteidigung), HZ=30 rechnet gröber und schneller,
	## LEICHT=1 lässt Figur und Anzeige weg, SPEICHERN=<Minute> legt einen Spielstand auf Platz 1,
	## VERLUST=<Minute>: Dann fallen vier seiner Sammler. Gemeldet wird, wann er wieder so viele hat.
	## NACHT=1: Freie Leute gehen nachts so weit wie am Tag ("night_reach" in work.json), WALD=<Sekunden> statt "regrow_seconds" in world.json.
	## Am Ende steht für den Tag und jede Nacht, wie oft die Sammler weit weg vom Lager waren.
	var w: Node; var ai: AiVillage; var en: Village; var raids: int = 0
	func _count(list: Array, key: String) -> Dictionary:
		var r: Dictionary = {}
		for x: Variant in list:
			if is_instance_valid(x): r[x.get(key)] = int(r.get(x.get(key), 0)) + 1
		return r
	func _kurz(d: Dictionary) -> String:
		var t: Array = []
		for k: Variant in d: t.append("%s %s" % [k, d[k]])
		return ", ".join(t)
	var gemeldet: Dictionary = {}
	## Wo steckt er, was tut er, welche Blöcke sind um ihn? (Zeilen von oben nach unten: y+3 … y-1, je 7 Felder in x, dann in z)
	func _lage(s: Villager, wa: WorldAccess) -> String:
		var c := Vector3i((s.global_position + Vector3(0.0, 0.1, 0.0)).floor())
		var bild: String = ""
		for y: int in range(3, -2, -1):
			bild += "\n      "
			for x: int in range(-3, 4): bild += "#" if wa.is_solid(c + Vector3i(x, y, 0)) else "."
			bild += "   "
			for z: int in range(-3, 4): bild += "#" if wa.is_solid(c + Vector3i(0, y, z)) else "."
		return "%s bei %s Zustand %s weiter %s Weg %d ganz %s hängt %.1f Ziel %s Foe %s v %s Boden %s Block %s%s" % [s.unit_id, s.global_position.snapped(Vector3.ONE * 0.1), Villager.State.keys()[s._state], Villager.State.keys()[s._resume],
			s._path.size(), s._path_complete, s._stuck_time, s._goal.round(), s._foe != null, s.velocity.snapped(Vector3.ONE * 0.1), s.is_on_floor(), wa.block_at(s._mine_cell), bild]
	func run() -> void:
		var modus: String = OS.get_environment("MODUS") if OS.get_environment("MODUS") != "" else "Normal"
		var dauer: float = float(OS.get_environment("DAUER")) if OS.get_environment("DAUER") != "" else 90.0
		var art: String = OS.get_environment("RAID")
		var laden: bool = OS.get_environment("LADEN") != ""
		if laden:  # Stand aus einem früheren Lauf weiterspielen (liegt schon im Benutzerordner)
			await _f(10); print("* Weiterspielen: ", _click("Weiterspielen"))
			for i in 900:
				await _f(2)
				var sz: Node = get_tree().current_scene
				if sz != null and sz.name == "World" and sz.get("_world_access") != null: break
			w = get_tree().current_scene
			for i in 600:
				await _f(2)
				if w._player._ground_loaded and w._ai != null and w._ai.village.buildings.size() > 0: break
			await _f(60)
		else:
			w = await _start(modus, "Krieger")
			w._daylight._held = false; w._daylight.time = 0.0  # hier zählt auch die Nacht, sonst bleibt es immer Mittag
		get_viewport().disable_3d = true
		ai = w._ai; en = ai.village; GameSession.slot = 0; w._autosave_seconds = 0.0
		var wa: WorldAccess = w._world_access
		var p := Vector3i(w._player.global_position.floor())
		var b: Building
		if laden:
			b = w._village.buildings[0]; print("* geladen: Minute %.1f, Dorf %s" % [ai._time / 60.0, _kurz(_count(en.units, "unit_id"))])
		else:
			var data: Dictionary = w._buildings_data["storehouse"].duplicate(); data.erase("spawns")
			var origin: Vector3i = AiVillage.flattest_origin(wa.generator.get_height, Vector2i(p.x + 6, p.z), Building.size_of(data), 6)
			w._village.add_stock("wood", 40)
			b = BuildMode.place("storehouse", data, origin, w._village, w._player.inventory, wa, w.get_node("Buildings"))
			w._on_building_placed(b); b.add_work(100.0)
		b.max_health = 1e9; b.health = 1e9
		if art == "aus": ai._next_attack = 1e12
		if OS.get_environment("NACHT") != "": en.planner.config["night_reach"] = float(OS.get_environment("NACHT"))
		if OS.get_environment("WALD") != "": w._forest._regrow = float(OS.get_environment("WALD"))
		w.process_mode = Node.PROCESS_MODE_INHERIT
		Engine.max_fps = 0
		if OS.get_environment("HZ") != "": Engine.physics_ticks_per_second = int(OS.get_environment("HZ"))
		if OS.get_environment("LEICHT") != "":  # Figur und Anzeige rechnen nicht mit
			w._player.process_mode = Node.PROCESS_MODE_DISABLED
			for c: Node in w.get_tree().root.find_children("*", "CanvasLayer", true, false): c.process_mode = Node.PROCESS_MODE_DISABLED; c.visible = false
		var ms0: int = Time.get_ticks_msec(); var naechste: float = ai._time if laden else 0.0; var war: bool = false; var schritt: String = ""; var start: float = 0.0
		var alter: int = 1; var verlust: float = float(OS.get_environment("VERLUST")) * 60.0; var soll: int = 0
		var zeit_je: Dictionary = {}; var heim: Dictionary = {}; var vorher: Dictionary = {}; var letzte: float = ai._time; var n_bild: int = 0
		var wo: Dictionary = {}  # Tag, Nacht 1, Nacht 2 … -> [Personen-Minuten, davon weit draußen beim Holz, weit draußen sonst, ohne Arbeit]
		while ai._time < dauer * 60.0:
			await get_tree().process_frame
			n_bild += 1
			if n_bild % 5 == 0:
				var dt: float = ai._time - letzte; letzte = ai._time
				for g: Variant in en.units:
					if g.can_fight(): continue
					var was: String = "(baut)" if g.building_site() != null else (g._wanted_item if g._wanted_item != "" else "(nichts)")
					zeit_je[was] = float(zeit_je.get(was, 0.0)) + dt / 60.0
					var wann: String = "Tag" if w._daylight.night < 0.5 else "Nacht %d" % (int(ai._time / 900.0) + 1)
					# weiter vom Lager, als er nachts von sich aus geht (am Baum steht er bis zu zwei Blöcke dahinter)
					var draussen: bool = g._distance_to_box(AABB(g._home_position(), Vector3.ZERO)) > en.tree_radius * 0.5 + 3.0
					if not wo.has(wann): wo[wann] = [0.0, 0.0, 0.0, 0.0]
					wo[wann][0] += dt / 60.0
					if draussen: wo[wann][1 if g._wanted_item == "wood" else 2] += dt / 60.0
					if was == "(nichts)": wo[wann][3] += dt / 60.0
					var alt: Dictionary = vorher.get(g, {})
					if g.carried.is_empty() and not alt.is_empty():
						for k: String in alt: heim[k] = int(heim.get(k, 0)) + int(alt[k])
					vorher[g] = g.carried.duplicate()
			if verlust > 0.0 and ai._time >= verlust or soll > 0:
				var sammler: Array = en.units.filter(func(u: Villager) -> bool: return not u.can_fight())
				if soll == 0:
					soll = sammler.size(); verlust = 0.0
					for s: Villager in sammler.slice(0, 4): s.take_damage(99999.0)
					print("> %5.1f min  VERLUST: vier von %d Sammlern fallen" % [ai._time / 60.0, soll])
				elif sammler.size() >= soll:
					soll = 0; print("> %5.1f min  WIEDER VOLLZÄHLIG: %d Sammler" % [ai._time / 60.0, sammler.size()])
			if en.research.age != alter:
				alter = en.research.age; print("= %5.1f min  ZEITALTER %d" % [ai._time / 60.0, alter])
			if OS.get_environment("SPEICHERN") != "" and ai._time > 60.0 * float(OS.get_environment("SPEICHERN")) and not ai._raiding:
				GameSession.slot = 1; b.max_health = 300.0; b.health = 300.0
				print("= gespeichert bei %.1f: %s" % [ai._time / 60.0, await w.save_game()]); get_tree().quit(0); return
			if ai._raiding and not war:
				raids += 1; start = ai._time
				print("> %5.1f min  ANGRIFF %d  gewollt %d  zieht los: %s   daheim: %s" % [ai._time / 60.0, raids, ai._attack_size, _kurz(_count(en.raid, "unit_id")), _kurz(_count(en.units.filter(func(u): return u.can_fight() and not u in en.raid), "unit_id"))])
			war = ai._raiding
			if ai._raiding and art == "tot":
				for s: Variant in en.raid.duplicate():
					if Combat.is_alive(s) and s.global_position.distance_to(b.global_position) < 24.0: s.take_damage(99999.0)
					elif Combat.is_alive(s) and ai._time - start > 150.0:
						var stufe: int = int((ai._time - start) / 60.0)
						if int(gemeldet.get(s, 0)) != stufe:
							gemeldet[s] = stufe
							print("*  %5.1f min  NICHT ANGEKOMMEN (%d s): %s" % [ai._time / 60.0, int(ai._time - start), _lage(s, wa)])
						if ai._time - start > 420.0: s.take_damage(99999.0)
			var step: Dictionary = {}
			if Engine.get_process_frames() % 120 == 0:
				var stand: Dictionary = ai.plan_state()
				for x: Dictionary in ai._plan:
					if not AiVillage.step_done(x, stand): step = x; break
			if not step.is_empty() and str(step) != schritt:
				schritt = str(step); print("*  %5.1f min  Schritt %s" % [ai._time / 60.0, schritt])
			if ai._time >= naechste:
				naechste += 300.0
				var voll: int = 0; var alle: int = 0; var waechst: int = 0
				var heimat: Vector3 = ai.center
				for dx in range(-7, 8):
					for dz in range(-7, 8):
						var tree: Dictionary = wa.generator.tree_in_cell(floori(heimat.x / 8.0) + dx, floori(heimat.z / 8.0) + dz)
						if tree.is_empty() or Vector2(tree["base"].x - heimat.x, tree["base"].z - heimat.z).length() > 48.0: continue
						alle += 1
						if wa.growing_trees.has(tree["base"]): waechst += 1; continue
						for y in int(tree["height"]):
							if wa.block_at(tree["base"] + Vector3i(0, y, 0)) == "log": voll += 1; break
				var teile: Array = []
				for k: String in zeit_je: teile.append("%s %.0f min" % [k, zeit_je[k]])
				print("~ %5.1f min  Personen-Minuten: %s || heimgebracht: %s || Bäume im Umkreis 48: %d, davon mit Stamm %d, wachsen %d" % [ai._time / 60.0, ", ".join(teile), _kurz(heim), alle, voll, waechst])
				zeit_je = {}; heim = {}
				var st: Dictionary = {}
				for id: String in ["wood", "stone", "clay", "flint", "copper_ore", "tin_ore", "bronze", "iron_ore", "iron", "sulfur", "gunpowder"]:
					if en.get_stock(id) > 0: st[id] = en.get_stock(id)
				print("= %5.1f min  Zeit.%d FP %4d  Leute: %s | Gebäude: %s | Vorrat: %s | fehlt: %s | sammeln: %s" % [ai._time / 60.0, en.research.age, en.research.points, _kurz(_count(en.units, "unit_id")), _kurz(_count(en.buildings, "building_id")), _kurz(st), _kurz(en.planner.needs), _kurz(_count(en.units.filter(func(u): return not u.can_fight()), "_wanted_item"))])
		for wann: String in wo:
			var z: Array = wo[wann]
			print("= %s: %.0f Personen-Minuten, weit draußen %.0f %% (beim Holz %.0f), ohne Arbeit %.1f %%" % [wann, z[0], 100.0 * (z[1] + z[2]) / z[0], 100.0 * z[1] / z[0], 100.0 * z[3] / z[0]])
		print("= FERTIG: %.0f Spielminuten in %.0f s" % [ai._time / 60.0, (Time.get_ticks_msec() - ms0) / 1000.0]); get_tree().quit(0)
