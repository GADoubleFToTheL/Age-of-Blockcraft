class Driver extends "res://_schau/helfer.gd":
	## Messung: Ein neuer Spieler nimmt das Ziel wörtlich, läuft gleich zum Gegner und schlägt auf sein Lager. Wann hat er gewonnen?
	## Wird er besiegt, läuft er wieder hin. Umgebung: KLASSE (Vorgabe Krieger), STUFE (Leicht, Mittel, Schwer),
	## DAUER (Ende der Messung in Spielsekunden seit Beginn der Partie, Vorgabe 900),
	## SAMMLER=1 (besiegt zuerst die Sammler des Gegners; er bildet keine nach), Q=1 (benutzt die Fähigkeit auf Q,
	## sooft es geht; sagt nur beim Magier etwas über den Schaden, beim Schützen ist Q der Ausweichsprung),
	## TRUPP (statt der Figur schlagen so viele Schwertkämpfer zu, EINHEIT nennt andere aus units.json).
	func _fehler(text: String) -> void:
		print("= FEHLER: ", text, ", Messung ungültig"); get_tree().quit(1)
	func run() -> void:
		var klasse: String = OS.get_environment("KLASSE") if OS.get_environment("KLASSE") != "" else "Krieger"
		var dauer: float = float(OS.get_environment("DAUER")) if OS.get_environment("DAUER") != "" else 900.0
		var w: Node = await _start("Normal", klasse)
		await _settled(6.0)
		var p: Player = w._player
		while w._ai.village.main_building == null: await _f(1)
		var ziel: Building = w._ai.village.main_building
		var voll: float = ziel.health
		print("= %s, Stufe %s: Lager des Gegners hat %d Leben" % [klasse, GameSession.difficulty_id, voll])
		get_viewport().disable_3d = true
		if OS.get_environment("TRUPP") != "":
			await _trupp(w, ziel, int(OS.get_environment("TRUPP")), dauer); return
		var mit_q: bool = OS.get_environment("Q") != ""
		if OS.get_environment("SAMMLER") != "" and not await _sammler(w, p, mit_q): return
		# weit weg: hinlaufen, bei Hindernissen seitlich ausweichen; dicht davor: schlagen
		var weit: float = INF; var best: float = INF; var seit: float = 0.0; var ausweich: float = 0.0; var seite: float = 1.0
		var los: float = w._play_time; var geschlagen: float = 0.0; var niederlagen: int = 0; var takt: int = 0
		var naechste: float = 60.0; var davor: float = voll; var daneben: int = 0; var umstellen: float = 0.0; var laufen: bool = false
		while is_instance_valid(ziel) and ziel.health > 0.0 and w._play_time < dauer:
			await get_tree().physics_frame
			if not is_instance_valid(ziel): break
			var d: Vector3 = ziel.global_position - p.global_position; var vorher: float = weit; weit = Vector2(d.x, d.z).length()
			if weit > vorher + 30.0: niederlagen += 1; best = INF; los = w._play_time  # besiegt, steht wieder am Startpunkt
			var lief: bool = laufen; laufen = umstellen > 0.0 or Combat.distance_to_box(p._head.global_position, ziel.get_aim_aabb()) > (2.0 if lief else 2.6)
			for a: String in ["move_forward", "jump"]:
				if laufen != Input.is_action_pressed(a):
					if laufen: Input.action_press(a)
					else: Input.action_release(a)
			if laufen:
				Input.action_release("mine"); davor = ziel.health; takt = 1
				if not lief: los = w._play_time; best = INF
				if umstellen > 0.0: umstellen -= 1.0 / 60.0; ausweich = 0.1  # steht ungünstig (Boden im Weg): ein Stück ums Lager herum
				if weit < best - 0.5: best = weit; seit = w._play_time
				if w._play_time - seit > 1.5 and ausweich <= 0.0: ausweich = 1.2; seite = -seite; seit = w._play_time
				ausweich -= 1.0 / 60.0
				p.rotation.y = atan2(-d.x, -d.z) + (seite * 1.3 if ausweich > 0.0 else 0.0)
				if w._play_time - los > 200.0: _fehler("nicht angekommen, noch %.0f Blöcke" % weit); return
			else:
				geschlagen += 1.0 / 60.0; takt += 1
				var mitte: Vector3 = ziel.get_aim_aabb().get_center() - p._head.global_position  # trifft auch, wenn er aufs Dach gesprungen ist
				p.rotation.y = atan2(-mitte.x, -mitte.z); p._head.rotation.x = clampf(atan2(mitte.y, Vector2(mitte.x, mitte.z).length()), -1.5, 1.5)
				if mit_q: p.abilities.use(1)
				if takt % 90 < 3: Input.action_release("mine")  # kurz loslassen und neu drücken, wie ein Mensch, wenn ein Schlag danebenging
				else: Input.action_press("mine")
				if takt % 900 == 0:
					daneben = daneben + 1 if ziel.health == davor else 0
					if daneben > 0: p.inventory.select(8); umstellen = 2.0  # keine Pfeile mehr: Faust nehmen, neu hinstellen
					if daneben > 4: _fehler("er trifft das Lager nicht"); return
					davor = ziel.health
			if w._play_time > naechste:
				naechste += 60.0; print("*   Minute %.0f: Lager %d Leben, Figur %d Leben, %d-mal besiegt" % [w._play_time / 60.0, ziel.health, p.health, niederlagen])
		for a: String in ["move_forward", "jump", "mine"]: Input.action_release(a)
		await _f(3)
		_ergebnis(w, ziel, "%.0f s Schlagen, %d-mal besiegt" % [geschlagen, niederlagen])
	func _sammler(w: Node, p: Player, mit_q: bool) -> bool:
		var stop: float = w._play_time + 420.0; var gezaehlt: int = -1; var best: float = INF; var seit: float = w._play_time
		var ausweich: float = 0.0; var seite: float = 1.0; var takt: int = 0
		while w._play_time < stop:
			await get_tree().physics_frame
			var leute: Array[Node3D] = []
			leute.assign(w._ai.village.units.filter(func(u: Variant) -> bool: return Combat.is_alive(u) and not u.can_fight()))
			if leute.size() != gezaehlt: gezaehlt = leute.size(); best = INF; print("*   Minute %.1f: Gegner hat noch %d Sammler" % [w._play_time / 60.0, gezaehlt])
			if leute.is_empty(): break
			var z: Node3D = Combat.nearest(leute, p.global_position, INF)
			var d: Vector3 = Combat.box_of(z).get_center() - p._head.global_position; var weit: float = Vector2(d.x, d.z).length()
			takt += 1; ausweich -= 1.0 / 60.0
			if weit < best - 0.5: best = weit; seit = w._play_time
			if w._play_time - seit > 1.5 and ausweich <= 0.0: ausweich = 0.8; seite = -seite; seit = w._play_time; best = INF
			p.rotation.y = atan2(-d.x, -d.z) + (seite * 1.3 if ausweich > 0.0 else 0.0); p._head.rotation.x = clampf(atan2(d.y, weit), -1.5, 1.5)
			if weit > 1.2: Input.action_press("move_forward")
			else: Input.action_release("move_forward")
			if Combat.distance_to_box(p._head.global_position, Combat.box_of(z)) < 2.6 and takt % 90 >= 3: Input.action_press("mine"); Input.action_release("jump")
			else: Input.action_release("mine"); Input.action_press("jump")
			if mit_q and weit < 15.0: p.abilities.use(1)
		for a: String in ["move_forward", "jump", "mine"]: Input.action_release(a)
		if gezaehlt != 0: _fehler("Sammler nicht besiegt")
		return gezaehlt == 0
	func _trupp(w: Node, ziel: Building, anzahl: int, dauer: float) -> void:
		var art: String = OS.get_environment("EINHEIT") if OS.get_environment("EINHEIT") != "" else "swordsman"
		var voll: float = ziel.health; var leute: Array = []
		for i in anzahl:
			var x: int = floori(ziel.global_position.x) + i * 2 - anzahl; var z: int = floori(ziel.global_position.z) + 8
			var y: int = w._world_access.ground_y(x, z, ziel.origin.y + 12, 40)
			leute.append(_put(w, w._village, art, Vector3(x + 0.5, y + 0.1, z + 0.5))); leute.back().order_attack(ziel)
		while ziel.health == voll and w._play_time < dauer: await get_tree().physics_frame
		var erster: float = w._play_time
		while is_instance_valid(ziel) and ziel.health > 0.0 and w._play_time < dauer:
			await get_tree().physics_frame
			for u: Variant in leute:
				if is_instance_valid(ziel) and Combat.is_alive(u) and u.foe() == null: u.order_attack(ziel)
		await _f(3)
		_ergebnis(w, ziel, "%d x %s, %.1f s nach dem ersten Treffer" % [anzahl, art, w._play_time - erster])
	func _ergebnis(w: Node, ziel: Variant, text: String) -> void:
		var steht: bool = is_instance_valid(ziel) and ziel.health > 0.0
		print("= Lager %s in Minute %.1f (%s)%s; gemeldet: '%s'" % ["STEHT NOCH" if steht else "WEG", w._play_time / 60.0, text, ", noch %d Leben" % ziel.health if steht else "", w._reported])
		get_tree().quit(0)
