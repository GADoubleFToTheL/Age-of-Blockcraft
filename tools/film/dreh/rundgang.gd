class Driver extends "res://_schau/film.gd":
	## Szene: zu Fuß durch das Tor ins Dorf bis vor die Burg
	func run() -> void:
		await los("Normal", "Krieger"); await dunkel()
		AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), true)
		held(5, ["whirl", "strong_arms", "horn_call", "rock"]); leiste("iron_sword"); await hin(-23.0, 47.5); dorf_bauen(DORF.filter(func(d: Array) -> bool: return d[0] != "barracks")); await _settled(60.0)
		faelle(Vector2i(-41, 47), Vector2i(-6, 53)); var oben: int = grund(-23.0, 50.0).y + 3
		for x: int in range(-40, -5):  # die Mauer, wie man sie im Spiel aus Stein setzt: überall gleich hoch, bis auf den Boden
			for y: int in range(int(grund(x + 0.5, 50.5).y), oben + 1): wa.set_block(Vector3i(x, y, 50), "stone")
		await _settled(60.0)
		var tor: Building = BuildMode.place("gate", _ohne("gate"), Vector3i(-25, oben - 3, 50), v, null, wa, w.get_node("Buildings"), true, 0)
		w._on_building_placed(tor); tor.add_work(1000.0); print("* Tor bei ", tor.origin, ", Mauer oben ", oben)
		for ort: Array in [[-27, 33], [-24, 36], [-19, 30], [-16, 37], [-21, 41], [-27, 39], [-15, 30], [-26, 27], [-18, 44], [-22, 32], [-24, 41], [-17, 40]]: leute("gatherer", ort[0], ort[1])
		for ort: Array in [[-22.6, 24.5], [-17.4, 24.5]]: leute("knight", ort[0], ort[1])
		for i: int in 3: leute("crossbowman", -20.0 + i * 1.7, 47.0)
		await hin(-22.9, 61.5); await blick(-2.0, 1.0); await still(7.0); await _settled(60.0)
		await an("rundgang")
		await geh_zu(Vector3(-23.0, 0, 44.0), 0.8, 6.0, Vector3(-22.6, 1.0, 40.0), 0.05)  # durchs Tor
		await geh_zu(Vector3(-20.8, 0, 32.0), 0.8, 5.0, Vector3(-20.0, 2.0, 21.0), 0.05)  # am Lager und Markt vorbei zur Burg
		for i: int in 42: sieh(Vector3(-20.0, 3.6, 20.0), 0.06); await _f(1)
		await aus(); await ende()
	func _ohne(id: String) -> Dictionary:
		var d: Dictionary = w._buildings_data[id].duplicate(); d.erase("cost"); d.erase("spawns"); return d
