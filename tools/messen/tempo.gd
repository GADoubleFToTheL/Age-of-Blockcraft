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
	func run() -> void:
		var w: Node = await _start("Normal", "Krieger"); GameSession.slot = 0; w._autosave_seconds = 0.0; var p := Vector3i(w._player.global_position.floor()); var z := Zeichnen.new(); w.add_child(z)
		await _rate("Anfang", z); z.ms = 0.0
		_dorf(w, Vector2i(p.x, p.z), 8, 25); await _settled()
		_leute(w, "gatherer", 40, "wood"); _leute(w, "archer", 20); _leute(w, "swordsman", 20); await _f(200); await _rate("80 Einheiten", z); z.ms = 0.0
		_leute(w, "gatherer", 20, "wood"); _leute(w, "archer", 20); _leute(w, "swordsman", 20); await _f(200); await _rate("140 Einheiten", z); z.ms = 0.0
		_leute(w, "gatherer", 40, "wood"); _leute(w, "swordsman", 20); await _f(200); await _rate("200 Einheiten", z)
		get_tree().quit(0)
