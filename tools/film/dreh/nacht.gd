class Driver extends "res://_schau/film.gd":
	## Szene: Es wird Nacht über dem Dorf (Zeitraffer), dann zu Fuß im Dunkeln
	func run() -> void:
		await los("Normal", "Krieger"); await dunkel()
		AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), true)
		held(5, ["whirl", "strong_arms", "horn_call", "rock"]); leiste("torch"); await hin(-22.5, 38.5); dorf_bauen(); await _settled(60.0)
		for ort: Array in [[-27, 33], [-24, 36], [-19, 30], [-16, 37], [-21, 41], [-27, 39], [-15, 30], [-26, 27], [-18, 44], [-22, 32], [-24, 41], [-17, 40]]: leute("gatherer", ort[0], ort[1])
		for i: int in 3: leute("knight", -21.5 + i * 1.8, 25.5)
		for ort: Array in [[-20, 36], [-24, 34], [-16, 35], [-23, 41], [-18, 42], [-20, 28]]:
			var g: Vector3 = grund(ort[0] + 0.5, ort[1] + 0.5); wa.set_block(Vector3i(ort[0], int(g.y), ort[1]), "torch")
		print("* Fackeln: ", w._lights.torches.size()); await still(7.0); await blick(0.0, 0.0); await karte(true); map.global_position = Vector3(-21.0, 0.0, 33.0); map.rotation.y = deg_to_rad(10.0)
		w._daylight.hold(0.655); await still(6.0); await _settled(60.0)
		await an("nacht_karte"); Input.action_press("map_rotate_right", 0.10)
		for i: int in range(1, int(5.0 * FPS) + 1): w._daylight.hold(lerpf(0.655, 0.80, sanft(minf(1.0, i / (4.5 * FPS))))); await _f(1)
		Input.action_release("map_rotate_right"); await aus(); await karte(false)
		w._daylight.hold(0.82); await hin(-19.5, 46.5); await blick(-8.0, 0.0); await still(3.0); await _settled(60.0)
		await an("nacht_fuss"); await geh_zu(Vector3(-21.2, 0, 34.0), 1.0, 4.2, Vector3(-20.5, 2.2, 21.0), 0.04); await geh_zu(Vector3(-20.6, 0, 28.8), 0.8, 2.5, Vector3(-20.5, 3.2, 21.0), 0.05); await warte(0.6)
		await aus(); await ende()
