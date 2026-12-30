class Driver extends "res://_schau/helfer.gd":
	## Messung in Echtzeit: Wie viele Bilder je Sekunde bleiben bei 80, 140 und 200 Leuten, wenn das Zeichnen 5 oder 9 ms braucht (durch Warten nachgestellt)?
	## Nur Vergleiche auf demselben Rechner gelten: vorher und nachher messen, sonst läuft nichts nebenher. Aufruf mit EXTRA="--headless --max-fps 60".
	class Zeichnen extends Node:
		var ms: float = 0.0
		func _process(_d: float) -> void: OS.delay_usec(int(ms * 1000.0))
	func _rate(titel: String, z: Zeichnen) -> void:
		for ms: float in [5.0, 9.0]:
			z.ms = ms; await _f(20)
			var t: int = Time.get_ticks_usec(); var p0: int = Engine.get_physics_frames(); var n: int = 0; var laengste: int = 0; var l: int = t; var c: float = _cpu()
			while Time.get_ticks_usec() - t < 5000000:
				await get_tree().process_frame; n += 1
				var j: int = Time.get_ticks_usec(); laengste = maxi(laengste, j - l); l = j
			var s: float = (Time.get_ticks_usec() - t) / 1e6; var ph: float = Engine.get_physics_frames() - p0
			print("* %-34s Zeichnen %.0f ms: %.0f Bilder/s, längstes Bild %.0f ms, Spieltempo %.0f %%, Rechenzeit je Spielschritt (1/60 s) %.1f ms" % [titel, ms, n / s, laengste / 1000.0, 100.0 * ph / 60.0 / s, (_cpu() - c) / maxf(1.0, ph)])
	func _cpu() -> float:  # Rechenzeit des Haupt-Fadens in ms, ohne fremde Programme
		return float(FileAccess.open("/proc/self/schedstat", FileAccess.READ).get_line().get_slice(" ", 0)) / 1e6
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
	## Was kosten die Wirkungen (Effects)? 25 gegen 25 auf freiem Feld vor der Figur, alle Waffen, vierzigfaches Leben. Alle Viertelsekunde fällt einer und
	## wird ersetzt, jede Sekunde platzt etwas, daneben die Splitter von vier Sammlern. Hinten wird eine Hütte sechsmal je Sekunde getroffen, alle fünf
	## Sekunden stürzt sie ein. PAARE-mal (Vorgabe 24) im Wechsel SEK Sekunden (Vorgabe 2) mit und ohne: kurz und oft, dann hebt sich auf, was nebenher läuft.
	## Auf vollem Rechner schwankt der Kampf trotzdem mehr, als die Wirkungen kosten. RUHE=1 misst sie dann genauer: Alle stehen still, die Treffer kommen von
	## hier, 70 je Sekunde wie im Kampf. Was mit Wirkungen dazukommt, wird durch die Kosten des Kampfes ohne sie geteilt, der dazwischen immer wieder läuft.
	## Aufruf: TEIL=kampf SAAT=1 EXTRA="--headless --fixed-fps 60 --disable-render-loop".
	## Das Zeichnen misst derselbe Aufruf mit Bild: PAARE=12 RES=960x540 EXTRA="--fixed-fps 60". Die Schlacht hält sechsmal an, je zehn Schritte später nach
	## einer Explosion, und die Wirkungen gehen im selben Bild an und aus. Ohne Grafikkarte zeichnet das Programm selbst, darum zählen alle Fäden.
	const WARM: int = 150  # Spielschritte, bis so viele umfallen und liegen wie danach auch
	func _env(name: String, otherwise: float) -> float:
		return float(OS.get_environment(name)) if OS.get_environment(name) != "" else otherwise
	## Mittelwert der Unterschiede mit minus ohne, geteilt durch ohne, in Prozent, und wie weit er daneben liegen kann (mittlerer Fehler).
	func _more(sums: Array) -> Array:
		var n: int = sums[0].size(); var base: float = 0.0; var by: float = 0.0; var off: float = 0.0
		for i: int in n: base += sums[0][i] / n; by += (sums[1][i] - sums[0][i]) / n
		for i: int in n: off += pow(sums[1][i] - sums[0][i] - by, 2.0)
		return [base, base + by, 100.0 * by / maxf(0.001, base), 100.0 * sqrt(off / maxi(1, n * (n - 1))) / maxf(0.001, base)]
	func _threads() -> float:  # Rechenzeit aller Fäden in ms, auf 10 ms genau
		var parts: PackedStringArray = FileAccess.open("/proc/self/stat", FileAccess.READ).get_line().split(" "); return (float(parts[13]) + float(parts[14])) * 10.0
	func _kampf() -> void:
		seed(int(OS.get_environment("SAAT"))); var w: Node = await _start("Normal", "Krieger"); GameSession.slot = 0; w._autosave_seconds = 0.0
		get_tree().root.disable_3d = true  # beim Vorlauf braucht es kein Bild
		var o: Vector3 = Vector3(await _flat(w, 14)) + Vector3(0.5, 0.05, 0.5); var sides: Array[Village] = [w._village, w._ai.village]; w._player._protected_left = 1e9; w._player._head.rotation.x = -0.15
		var kinds: Array[String] = ["clubman", "spearman", "swordsman", "archer", "pistoleer", "machine_gunner"]; var fighters: Array = [[], []]
		var drawn: bool = DisplayServer.get_name() != "headless"
		var order: Array = [1] if drawn else [1, 0, 0, 1] if _env("RUHE", 0.0) == 0.0 else [1, 0, 0, 1, -1]; var still: Array[bool] = [false]; var fights: Array = []  # 1 = mit, 0 = ohne, -1 = der Kampf zum Teilen
		var join: Callable = func(side: int) -> void:
			var unit: Villager = _put(w, sides[side], kinds[randi() % kinds.size()], o + Vector3(randf_range(-8.0, 8.0), 0.0, -4.0 - side * 5.0 - randf() * 3.0)); fighters[side].append(unit)
			unit.max_health *= 40.0; unit.health = unit.max_health; if not fighters[1 - side].is_empty(): unit.order_attack(fighters[1 - side].pick_random())
			unit.set_physics_process(not still[0])
		for village: Village in sides: village.unit_limit = 500
		await _f(5); await _settled(600.0)
		for i: int in 25: join.call(0); join.call(1)
		var plan: Dictionary = w._buildings_data["hut"].duplicate(); plan.erase("cost"); plan.erase("spawns"); var hut: Array[Building] = [null]
		var stone: Dictionary = w._world_access.blocks["stone"]; var effects: Effects = Effects._node; var ticks: int = 0 if drawn else int(60.0 * _env("SEK", 2.0)); var sums: Array = [[], []]; var draws: Array = [[], []]; await _f(120)
		for part: int in int(_env("PAARE", 24.0)) / 2 * order.size():
			var kind: int = order[part % order.size()]; var on: int = maxi(kind, 0); Effects._node = effects if on == 1 else null; still[0] = order.size() == 5 and kind >= 0
			for unit: Villager in fighters[0] + fighters[1]:
				unit.set_physics_process(not still[0])
				if still[0]: unit._figure.play("idle")  # sonst schlägt er weiter, bis er ersetzt ist, und das kostet nur am Anfang der Ruhe
			if on == 0:  # was vom Abschnitt davor noch liegt, steckt und fliegt, zählt hier nicht
				for lies: Effects.Fallen in effects._fallen: lies.figure.queue_free()
				for sticks: Effects.Stuck in effects._stuck: sticks.look.queue_free()
				effects._fallen.clear(); effects._stuck.clear(); effects._until = [0.0, 0.0]
			var from: int = Engine.get_physics_frames() + WARM; var last: int = from - WARM - 1; var cost: float = 0.0; var all: float = 0.0; var worst: float = 0.0; var frames: int = 0
			while Engine.get_physics_frames() - from < ticks or drawn and Engine.get_physics_frames() % 60 != part * 10 % 60 + 5:
				if frames == 0 and Engine.get_physics_frames() >= from: cost = _cpu(); all = _threads()
				for tick: int in range(last + 1, Engine.get_physics_frames() + 1):
					if tick % 15 == 0: var side: int = tick / 15 % 2; fighters[side].pop_front().take_damage(1e9, w._player); join.call(side)
					if still[0] and tick % 6 == 0:
						for i: int in 7: (fighters[randi() % 2].pick_random() as Villager).take_damage(0.01, w._player)
					if tick % 60 == 0: Explosion.blast(o + Vector3(randf_range(-6.0, 6.0), 0.5, -8.0), 20.0, {"radius": 3.0}, null, null, sides[0])
					if tick % 300 == 0:
						if is_instance_valid(hut[0]): hut[0].take_damage(1e9, w._player)
						hut[0] = BuildMode.place("hut", plan, Vector3i(o) + Vector3i(-1, 0, -13), sides[0], null, w._world_access, w.get_node("Buildings"))
					elif tick % 10 == 0 and is_instance_valid(hut[0]): hut[0].take_damage(0.01, w._player)
					for i: int in 4:
						var cell := Vector3i(o) + Vector3i(i * 2 - 3, 0, -3)
						if tick % 18 == i * 4: Effects.chips(AABB(Vector3(cell), Vector3.ONE), o + Vector3.UP, stone, 2)
						if tick % 120 == i * 30: Effects.burst(cell, stone)
				last = Engine.get_physics_frames(); var before: float = _cpu(); await get_tree().process_frame; if cost > 0.0: worst = maxf(worst, _cpu() - before); frames += 1
			if drawn:
				get_tree().paused = true; get_tree().root.disable_3d = false; await _shot("kampf_%d" % part, 40 if part == 0 else 6)  # das erste Bild richtet noch alles ein
				var bright: Array = w.find_children("*", "MeshInstance3D", true, false).filter(func(mesh: MeshInstance3D) -> bool: return mesh.material_overlay == Figure.white)
				for shown: int in [1, 0, 0, 1, 1, 0, 0, 1]:
					effects.visible = shown == 1
					for mesh: MeshInstance3D in bright: mesh.material_overlay = Figure.white if shown == 1 else null
					await _f(3); all = _threads(); await _f(3); draws[shown].append((_threads() - all) / 3.0)
				print("* Halt %d: %d Liegende, ohne / mit %s ms je Bild" % [part, effects._fallen.size(), ", ".join(range(-4, 0).map(func(i: int) -> String: return "%.0f / %.0f" % [draws[0][i], draws[1][i]]))])
				get_tree().root.disable_3d = true; get_tree().paused = false; continue
			cost = (_cpu() - cost) / (Engine.get_physics_frames() - from); all = (_threads() - all) / frames
			if kind < 0: fights.append(cost)
			else: sums[on].append(cost); draws[on].append(all)
			print("* %s %s: %.2f ms je Spielschritt, längstes Bild %.0f ms, alle Fäden %.1f ms je Bild, %d Leute" % ["Ruhe" if still[0] else "Kampf", ["ohne", "mit"][on], cost, worst, all, fighters[0].size() + fighters[1].size()])
		if drawn: print("* Zeichnen: ohne %.0f, mit %.0f ms je Bild = %+.1f %% (± %.1f)" % _more(draws)); get_tree().quit(0); return
		Effects._node = effects; var more: Array = _more(sums)
		if not fights.is_empty():
			var fight: float = fights.reduce(func(a: float, b: float) -> float: return a + b) / fights.size()
			print("* Wirkungen allein: %.2f ms je Spielschritt, der Kampf ohne sie %.2f ms, also %+.1f %% (± %.1f)" % [more[1] - more[0], fight, 100.0 * (more[1] - more[0]) / fight, more[3] * more[0] / fight])
			get_tree().quit(0); return
		print("* Kampf: Rechnen ohne %.2f, mit %.2f ms je Spielschritt = %+.1f %% (± %.1f). Alle Fäden ohne %.1f, mit %.1f ms je Bild = %+.1f %% (± %.1f)" % (more + _more(draws))); get_tree().quit(0)
	## Was kosten zwölf Wachtürme und acht Tore bei 200 Leuten? PAARE-mal (Vorgabe 12) im Wechsel SEK Sekunden (Vorgabe 4) mit und ohne, zuerst ist kein
	## Angreifer da, dann stehen 24 mitten im Dorf, denen nichts etwas anhat. Aufruf: TEIL=turm EXTRA="--headless --fixed-fps 60 --disable-render-loop".
	## Die Karte eines Tors (Building.way) steht einzeln da: Sie wird höchstens alle 30 Sekunden neu gerechnet, und nur, wenn jemand sie braucht.
	func _tuerme(w: Node, p: Vector3i) -> void:
		var tuerme: Array = []; var tore: Array = []; var ticks: int = int(60.0 * _env("SEK", 4.0))
		for wo: Vector2i in AiVillage.site_wishes(Vector2i(p.x, p.z), 40, 5):
			if tuerme.size() < 12 and _haus(w, "watchtower", wo): tuerme.append(w._village.buildings.back())
			elif tore.size() < 8 and _haus(w, "gate", wo): tore.append(w._village.buildings.back())
		for haus: Building in tuerme + tore: haus.health = 1e9; haus.max_health = 1e9  # sonst fallen sie mitten in der Messung
		var ranged: Dictionary = tuerme[0].data["ranged"]; var passages: Array = tore.map(func(tor: Building) -> StaticBody3D: return tor._passage)
		print("* gebaut: %d Türme, %d Tore, %d Leute" % [tuerme.size(), tore.size(), w._village.units.size()])
		for tor: Building in tore.slice(0, 3):
			var blocked: Dictionary = Building.blocked_columns(w._village.all_buildings(), w._village)
			var map: Pathfinder = Pathfinder.map_around(Vector3i(tor._lane[0].x, tor.origin.y, tor._lane[0].y), w._world_access.is_solid, blocked)
			var whole: float = 0.0; var worst: float = 0.0
			while not map.is_grown(): var step: float = _cpu(); map.grow(Building.MAP_STEP); step = _cpu() - step; whole += step; worst = maxf(worst, step)
			print("* Karte eines Tors: %d Felder in %.0f ms, je Bild %d Felder in %.1f ms, längstens %.1f ms" % [map._done.size(), whole, Building.MAP_STEP, whole * Building.MAP_STEP / maxf(1.0, map._done.size()), worst])
		for angreifer: int in [0, 24]:
			for i: int in angreifer:
				var turm: Node3D = tuerme[i % tuerme.size()]; var feind: Villager = _put(w, w._ai.village, "clubman", turm.global_position + Vector3(randf_range(-3.0, 3.0), 0.5, 3.0)); feind.health = 1e9; feind.max_health = 1e9
			var sums: Array = [[], []]; await _f(200); var ganz: float = await _schritt(4 * ticks)
			var alle: Array = w._village.units + w._ai.village.units  # Sie halten still: Ihre Arbeit schwankt von Sekunde zu Sekunde mehr, als die Türme kosten
			for unit: Villager in alle: unit.process_mode = Node.PROCESS_MODE_DISABLED
			for part: int in 2 * int(_env("PAARE", 12.0)):
				var on: int = [1, 0, 0, 1][part % 4]
				for turm: Building in tuerme:
					if on == 1: turm.data["ranged"] = ranged
					else: turm.data.erase("ranged")
				for i: int in tore.size(): tore[i]._passage = passages[i] if on == 1 else null
				await _f(60); sums[on].append(await _schritt(ticks))
			for unit: Villager in alle: unit.process_mode = Node.PROCESS_MODE_INHERIT
			var more: Array = _more(sums); var teil: float = 100.0 / ganz
			print("* Zwölf Türme und acht Tore, %d Angreifer: %.3f ms je Spielschritt = %.2f %% (± %.2f) von %.2f ms mit 200 Leuten in Bewegung" % [angreifer, more[1] - more[0], (more[1] - more[0]) * teil, more[3] * more[0] / 100.0 * teil, ganz])
	func _schritt(ticks: int) -> float:  # Rechenzeit je Spielschritt in ms, über so viele Schritte
		var from: int = Engine.get_physics_frames(); var cost: float = _cpu()
		while Engine.get_physics_frames() - from < ticks: await get_tree().process_frame
		return (_cpu() - cost) / (Engine.get_physics_frames() - from)
	## Was kostet ein Bild? Ein Dorf mit 60 Leuten, die stillhalten, aus den Augen der Figur und in der Karte (Zoom 35 und 80), dann eine Wiese mit Bäumen bei ORT ("x,z,Grad",
	## 0 = Norden, 90 = Osten, Vorgabe -23,13,176 in Welt 21): Rechenzeit aller Fäden je Bild, davon der Haupt-Faden, Zeichenaufrufe, Dreiecke, Grafikspeicher. Ohne Grafikkarte zeichnet der
	## Rechner selbst: Es gilt nur das Verhältnis zweier Stände, beide gleichzeitig gestartet. Aufruf: TEIL=bild ZAHL=21 RES=1280x720 EXTRA="--fixed-fps 60" [GRAFIK=low].
	func _cost(name: String, frames: int = 40) -> void:
		await _f(10); var all: float = _threads(); var main: float = _cpu(); var calls: float = 0.0; var faces: float = 0.0
		for i: int in frames:
			await get_tree().process_frame
			calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME); faces += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		print("* bild %-12s %.0f ms je Bild, Haupt-Faden %.1f ms, %.0f Aufrufe, %.0f Dreiecke, %.0f MB Grafikspeicher" % [name, (_threads() - all) / frames, (_cpu() - main) / frames,
			calls / frames, faces / frames, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	func _bild(w: Node, p: Vector3i) -> void:
		get_tree().root.disable_3d = true; _dorf(w, Vector2i(p.x, p.z), 4, 12); await _settled(600.0)
		_leute(w, "gatherer", 30, "wood"); _leute(w, "archer", 15); _leute(w, "swordsman", 15); await _f(300); await _settled(600.0)
		for unit: Villager in w._village.units: unit.set_physics_process(false)
		var player: Player = w._player; var map: MapView = player._map_view; player.set_physics_process(false); player._head.rotation.x = -0.12
		player.global_position = Vector3(p.x + 0.5, w._world_access.ground_y(p.x, p.z + 18, p.y + 60, 120) + 1.0, p.z + 18.5); player.rotation.y = 0.0; await _f(30); await _settled(600.0)
		get_tree().root.disable_3d = false; await _f(20); await _shot("dorf"); await _cost("Dorf")
		player._set_map_view(true); map.global_position = Vector3(p); await _f(60)
		for zoom: float in [35.0, 80.0]: map._distance = zoom; map._place_camera(); await _f(30); await _settled(900.0); await _f(10); await _shot("karte_%d" % int(zoom)); await _cost("Karte %d" % int(zoom))
		player._set_map_view(false); get_tree().root.disable_3d = true
		var place: PackedStringArray = (OS.get_environment("ORT") if OS.get_environment("ORT") != "" else "-23,13,176").split(","); var x: int = int(place[0]); var z: int = int(place[1])
		player.global_position = Vector3(x + 0.5, w._world_access.generator.get_height(x, z) + 1.0, z + 0.5); player.rotation.y = deg_to_rad(-float(place[2])); player._head.rotation.x = 0.0; await _f(60); await _settled(900.0)
		get_tree().root.disable_3d = false; await _f(20); await _shot("wiese"); await _cost("Wiese")
	func run() -> void:
		if OS.get_environment("GRAFIK") != "": Options.set_preset(OS.get_environment("GRAFIK"))  # low, medium oder high statt der Vorgabe
		if OS.get_environment("TEIL") == "kampf": await _kampf(); return
		var w: Node = await _start("Normal", "Krieger"); GameSession.slot = 0; w._autosave_seconds = 0.0; var p := Vector3i(w._player.global_position.floor()); var z := Zeichnen.new(); w.add_child(z)
		if OS.get_environment("TEIL") == "bild": z.queue_free(); await _bild(w, p); get_tree().quit(0); return
		if OS.get_environment("TEIL") == "turm":
			_dorf(w, Vector2i(p.x, p.z), 8, 25); _leute(w, "gatherer", 100, "wood"); _leute(w, "archer", 40); _leute(w, "swordsman", 60); await _settled(); await _tuerme(w, p); get_tree().quit(0); return
		await _rate("Anfang", z); z.ms = 0.0
		_dorf(w, Vector2i(p.x, p.z), 8, 25); await _settled()
		_leute(w, "gatherer", 40, "wood"); _leute(w, "archer", 20); _leute(w, "swordsman", 20); await _f(200); await _rate("80 Einheiten", z); z.ms = 0.0
		_leute(w, "gatherer", 20, "wood"); _leute(w, "archer", 20); _leute(w, "swordsman", 20); await _f(200); await _rate("140 Einheiten", z); z.ms = 0.0
		_leute(w, "gatherer", 40, "wood"); _leute(w, "swordsman", 20); await _f(200); await _rate("200 Einheiten", z)
		get_tree().quit(0)
