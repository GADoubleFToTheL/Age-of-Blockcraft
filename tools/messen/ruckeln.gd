class Driver extends "res://_schau/helfer.gd":
	## Bewegung bei 144 Bildern je Sekunde (Fahrplan 1.4): Bewegt sich die Kamera in jedem Bild gleich weit? Folgt der Blick der Maus? Dreht sich jemand auf einen Schlag?
	## Rutscht jemand durchs Bild, wenn er versetzt wird? Aufruf mit EXTRA="--rendering-method dummy --fixed-fps 144" (mit Fenster, sonst lässt sich die Maus nicht fangen;
	## ohne --disable-render-loop, sonst gibt es keine gezeichneten Bilder).
	var w: Node; var cam: Camera3D
	func _kamera() -> Vector3: return cam.get_camera_transform().origin
	func _gehen(titel: String, bilder: int) -> void:
		var schritte: Array[float] = []; await RenderingServer.frame_pre_draw; var l: Vector3 = _kamera()
		for i in bilder:
			await RenderingServer.frame_pre_draw
			var n: Vector3 = _kamera(); schritte.append(Vector2(n.x - l.x, n.z - l.z).length()); l = n
		var still: int = 0; var summe: float = 0.0; var kl: float = 9.0; var gr: float = 0.0
		for s: float in schritte:
			if s < 0.001: still += 1
			summe += s; kl = minf(kl, s); gr = maxf(gr, s)
		print("* %s: %d Bilder, davon ohne Bewegung %d, Schritt im Mittel %.4f, kleinster %.4f, größter %.4f" % [titel, bilder, still, summe / bilder, kl, gr])
	## Außensicht quer durchs Gelände: Bäume, Wände und Hänge drücken die Kamera heran. Springt sie dabei vor und zurück?
	func _gelaende() -> void:
		var pl: Player = w._player; var start: Vector3 = pl.global_position; pl._set_third_person(true)
		for k in 4:
			pl._put_at(start); pl.velocity = Vector3.ZERO; pl.rotation.y = k * PI / 2.0 + 0.3; await _f(150)
			var l: Vector3 = _kamera(); var ld: float = 0.0; var rucke: int = 0; var eng: int = 0; Input.action_press("move_forward")
			for i in 144 * 12:
				await RenderingServer.frame_pre_draw
				if pl.is_on_wall() and pl.is_on_floor(): Input.action_press("jump")
				else: Input.action_release("jump")
				var d: float = (_kamera() - l).dot(-pl.global_basis.z); l = _kamera(); rucke += int(d * ld < -0.00002); ld = d
				eng += int(l.distance_to(pl._head.global_position) < 4.0)
			Input.action_release("move_forward"); Input.action_release("jump")
			print("* Außensicht im Gelände, Richtung %d: in 12 Sekunden %d-mal vor und zurück, Kamera in %d Bildern herangedrückt" % [k, rucke, eng])
		pl._put_at(start); pl._set_third_person(false); await _f(30)
	func run() -> void:
		w = await _start("Normal", "Krieger"); GameSession.slot = 0; w._autosave_seconds = 0.0
		for i in 3000:
			await _f(1)
			if w._player._ground_loaded and w._player.is_on_floor(): break
		cam = get_viewport().get_camera_3d(); await _gelaende(); await _flat(w, 14)
		var pl: Player = w._player
		Input.action_press("move_forward"); await _f(30); await _gehen("Gehen, Ich-Sicht", 144); Input.action_release("move_forward"); await _f(30)
		pl._set_third_person(true); await _f(30)
		Input.action_press("move_back"); await _f(30); await _gehen("Gehen, Außensicht", 144); Input.action_release("move_back"); await _f(30)
		pl._set_third_person(false); await _f(20)
		# Maus: um wie viel ist der Blick im nächsten Bild gedreht?
		var vorher: float = cam.get_camera_transform().basis.get_euler().y; var soll: float = deg_to_rad(-40.0 * pl.mouse_sensitivity)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		var e := InputEventMouseMotion.new(); e.screen_relative = Vector2(40, 0); pl._unhandled_input(e)
		print("* Maus: sofort %.2f Grad" % rad_to_deg(angle_difference(vorher, cam.get_camera_transform().basis.get_euler().y)), " von %.2f" % rad_to_deg(soll))
		await get_tree().process_frame
		print("* Maus: im nächsten Bild %.2f Grad" % rad_to_deg(angle_difference(vorher, cam.get_camera_transform().basis.get_euler().y)))
		# Leute: größte Drehung je Bild, größter Weg je Bild
		var leute: Array = []; var o := pl.global_position
		for i in 8: leute.append(w._add_unit(w._village, "gatherer", "wood", o + Vector3(i - 4, 0.1, -6)))
		for i in 4: leute.append(w._add_unit(w._village, "clubman", "", o + Vector3(i * 2 - 4, 0.1, 6)))
		for i in 4: leute.append(w._add_unit(w._villages[1], "clubman", "", o + Vector3(i * 2 - 4, 0.1, -12)))
		var dreh: float = 0.0; var weg: float = 0.0; var ganz: int = 0; var alt: Dictionary = {}; var erst: Dictionary = {}
		for i in 144 * 25:
			await get_tree().process_frame
			for v: Variant in leute.duplicate():
				if not is_instance_valid(v) or v.is_queued_for_deletion(): leute.erase(v); continue
				var t: Transform3D = v.get_global_transform_interpolated(); var id: int = v.get_instance_id()
				if alt.has(id):
					var a: Transform3D = alt[id]
					var d: float = absf(rad_to_deg(angle_difference(a.basis.get_euler().y, t.basis.get_euler().y)))
					dreh = maxf(dreh, d); weg = maxf(weg, a.origin.distance_to(t.origin)); ganz += int(d > 0.5)
				else: erst[id] = v.global_position.distance_to(t.origin)
				alt[id] = t
		print("* Leute (%d leben noch): größte Drehung in einem Bild %.1f Grad, größter Weg %.3f, Bilder mit Drehung %d, im ersten Bild neben dem Platz %.3f" % [leute.size(), dreh, weg, ganz, erst.values().max()])
		# Versetzen: Wiederkehr, Laden, Ausweichsprung
		var orte: Array[Vector3] = []
		pl.untargetable = false; pl._protected_left = 0.0; pl.global_position += Vector3(9, 0, 9); pl.reset_physics_interpolation(); await _f(10)
		var a0: Vector3 = _kamera(); pl.take_damage(100000.0)
		for i in 5: await get_tree().process_frame; orte.append(_kamera())
		print("* Wiederkehr: von ", a0.snapped(Vector3.ONE * 0.01), " nach ", orte.map(func(v: Vector3) -> Vector3: return v.snapped(Vector3.ONE * 0.01)))
		await _sec(0.5); orte.clear(); var st: Dictionary = pl.save_state(); pl.global_position += Vector3(-15, 3, 4); pl.reset_physics_interpolation(); await _f(10); a0 = _kamera(); pl.load_state(st)
		for i in 5: await get_tree().process_frame; orte.append(_kamera())
		print("* Laden: von ", a0.snapped(Vector3.ONE * 0.01), " nach ", orte.map(func(v: Vector3) -> Vector3: return v.snapped(Vector3.ONE * 0.01)))
		await _sec(1.0); pl.leap(6.0); await _f(3); await _gehen("Ausweichsprung", 50)
		get_tree().quit(0)
