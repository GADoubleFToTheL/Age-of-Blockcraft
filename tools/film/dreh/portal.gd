class Driver extends "res://_schau/film.gd":
	## Szene: Das Große Portal wird nachts eingeschaltet, der Blick wandert an der Lichtsäule hoch
	func run() -> void:
		await los("Normal", "Krieger"); await dunkel()
		AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), true)
		held(6, ["whirl", "strong_arms", "horn_call", "rock", "quick_blade"]); leiste("iron_sword"); await hin(-20.0, 43.5)
		dorf_bauen(DORF.filter(func(d: Array) -> bool: return d[0] != "barracks" and not (d[0] == "hut" and d[1] > -20))); v.research.age = 5; v.research.changed.emit(); await _settled(60.0)
		faelle(Vector2i(-28, 42), Vector2i(-6, 62)); var tor: Building = stelle("great_portal", -16, 54, 0, 1.0, 3); print("* Portal ", tor.origin)
		var m: float = tor.origin.x + 3.5; var z: float = tor.origin.z
		for i: int in 3:  # links und rechts ein Spalier, die Mitte bleibt frei
			for s: float in [-1.0, 1.0]: leute("knight" if i == 0 else "crossbowman", m + s * (4.4 + i * 0.5), z - 1.6 - i * 2.0)
		for s: float in [-1.0, 1.0]: leute("gatherer", m + s * 6.6, z - 3.0)
		for ort: Array in [[m - 5.5, z - 8.0], [m + 5.5, z - 8.0]]:
			var g: Vector3 = grund(ort[0], ort[1]); wa.set_block(Vector3i(floori(ort[0]), int(g.y), floori(ort[1])), "torch")
		w._daylight.hold(0.82); await hin(m, z - 13.0); await ziele(Vector3(m, tor.origin.y + 3.6, z + 1.5)); await still(7.0); await _settled(60.0)
		await an("portal"); await warte(0.6); tor.portal.start(); await warte(1.5)
		dreh(0.0, 9.0, 1.8); await lauf("move_forward", 1.2, 0.5); await warte(0.8); await schwenk(0.0, 17.0, 2.0); await warte(1.0)
		await aus(); await ende()
