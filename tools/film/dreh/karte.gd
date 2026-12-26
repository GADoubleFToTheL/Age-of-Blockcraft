class Driver extends "res://_schau/film.gd":
	## Szene: das Dorf von oben. Leute arbeiten, eine Hütte wird gesetzt, ein Trupp ausgewählt und losgeschickt
	func run() -> void:
		await los("Normal", "Krieger"); await dunkel()
		AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), true)
		held(5, ["whirl", "strong_arms", "horn_call", "rock"]); await hin(-22.5, 38.5); dorf_bauen(); await _settled(60.0)
		for ort: Array in [[-27, 33], [-24, 36], [-19, 30], [-16, 37], [-21, 41], [-27, 39], [-15, 30], [-20, 26], [-26, 27], [-18, 44], [-13, 37], [-22, 32], [-24, 41], [-17, 40]]: leute("gatherer", ort[0], ort[1])
		var trupp: Array = []
		for i: int in 8: trupp.append(leute(["knight", "crossbowman"][i / 4], -19.0 + (i % 4) * 1.6, 45.5 + (i / 4) * 1.8))
		await still(7.0); await blick(0.0, 0.0); await karte(true); map.global_position = Vector3(-21.0, 0.0, 36.0); map.rotation.y = deg_to_rad(46.0)
		zeiger_an(true); maus = Vector2(700, 300); _maus(maus); await still(6.0); await _settled(60.0)
		await an("karte")
		Input.action_press("map_rotate_right", 0.2); await warte(2.4); Input.action_release("map_rotate_right")  # langsam um das Dorf
		var k: Button = bau_knopf("Hütte"); await maus_zu(k.get_global_rect().get_center(), 0.8); await maus_klick(); await warte(0.2)
		var platz_: Variant = freier_platz(Vector3i(3, 2, 3), Vector2i(-18, 40), 4); print("* Bauplatz ", platz_)
		await maus_zu(auf_karte(Vector3(platz_) + Vector3(1.5, 0.0, 1.5)), 1.1); await warte(0.3); await maus_klick(); await warte(0.2); await maus_klick(MOUSE_BUTTON_RIGHT)
		print("* Gebäude: ", v.buildings.size(), " Bauplatz: ", p._build_mode._problem)
		await warte(1.3)
		var kasten_ := Rect2(auf_karte(trupp[0].global_position), Vector2.ZERO)
		for u: Node3D in trupp: kasten_ = kasten_.expand(auf_karte(u.global_position + Vector3(0, 0.9, 0)))
		kasten_ = kasten_.grow(26.0); await maus_zu(kasten_.position, 0.7); await maus_knopf(MOUSE_BUTTON_LEFT, true); await maus_zu(kasten_.end, 0.7); await maus_knopf(MOUSE_BUTTON_LEFT, false)
		print("* ausgewählt: ", map.selected.size()); await warte(0.3)
		await maus_zu(auf_karte(grund(-27.0, 27.0)), 0.7); await maus_klick(MOUSE_BUTTON_RIGHT); await warte(1.8)
		await aus(); await ende()
