class Driver extends "res://_schau/helfer.gd":
	## Messung: Ein neuer Spieler nimmt das Ziel wörtlich, läuft gleich zum Gegner und schlägt auf sein Lager. Wann hat er gewonnen?
	## Wird er besiegt, läuft er wieder hin. Umgebung: KLASSE (Vorgabe Krieger), STUFE (Leicht, Mittel, Schwer),
	## DAUER (Ende der Messung in Spielsekunden seit Beginn der Partie, Vorgabe 900),
	## SAMMLER=1 (denkt nach: wehrt sich zuerst gegen Kämpfer in der Nähe, jagt dann die Sammler, erst danach schlägt er aufs Lager;
	## dazu eines davon: KREIS=1, beachtet Kämpfer nicht und läuft beim Schlagen immer weiter ums Lager herum, der schnellste Weg;
	## TANZ=1, läuft beim Schlagen hin und her; HOCH=dach, zelle oder eine Zahl: steht auf dem Lager, eingemauert daneben oder daneben auf so vielen Blöcken Erde;
	## FERN=1, hält sich Kämpfer rückwärts laufend vom Leib und schießt dabei: Schütze mit dem Bogen, Magier mit Q),
	## Q=1 (benutzt die Fähigkeit auf Q, sooft es geht; sagt nur beim Magier etwas über den Schaden, beim Schützen ist Q der
	## Ausweichsprung), SCHWERT (Gegenstand aus items.json, den er von Anfang an in der Hand hat, z. B. wood_sword),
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
		var schwert: String = OS.get_environment("SCHWERT")
		if schwert != "":
			p.inventory.add(schwert, 1)
			for i in p.inventory.hotbar_size:
				if p.inventory.get_slot(i).get("item", "") == schwert: p.inventory.select(i)
			print("*   In der Hand: ", p.inventory.get_selected())
		if OS.get_environment("SAMMLER") != "":
			await _klug(w, p, ziel, dauer, mit_q); return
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
	func _druck(a: String, an: bool) -> void:
		if an != Input.is_action_pressed(a):
			if an: Input.action_press(a)
			else: Input.action_release(a)
	func _klug(w: Node, p: Player, ziel: Building, dauer: float, mit_q: bool) -> void:
		var hoch: String = OS.get_environment("HOCH"); var tanz: bool = OS.get_environment("TANZ") != ""; var oben := Vector3.INF
		var ort: Vector3 = p.global_position; var niederlagen: int = 0; var anfuehrer: int = 0; var lebte: bool = false; var am_lager: float = 0.0
		var naechste: float = 60.0; var zahl: int = -1; var takt: int = 0
		var best: float = INF; var seit: float = w._play_time; var ausweich: float = 0.0; var seite: float = 1.0
		var kreis: bool = OS.get_environment("KREIS") != ""; var links: bool = true; var war := Vector3.INF; var huepf: int = 0
		var fern: bool = OS.get_environment("FERN") != ""; var bogen: bool = p.inventory.get_selected().get("item", "") == "bow"
		while is_instance_valid(ziel) and ziel.health > 0.0 and w._play_time < dauer:
			await get_tree().physics_frame
			if not is_instance_valid(ziel): break
			var t: float = w._play_time; takt += 1; ausweich -= 1.0 / 60.0; huepf -= 1
			if p.global_position.distance_to(ort) > 30.0: niederlagen += 1; best = INF; seit = t  # besiegt, steht wieder am Startpunkt
			ort = p.global_position
			var lebt: bool = Combat.is_alive(w._ai.village.leader)
			if lebte and not lebt: anfuehrer += 1; print("*   Minute %.1f: Anführer besiegt, Figur hat noch %d Leben" % [t / 60.0, p.health])
			lebte = lebt
			if t > naechste:
				naechste += 60.0; print("*   Minute %.0f: Lager %d Leben, Figur %d Leben, %d-mal besiegt, %.0f s am Lager, Anführer %d-mal besiegt, Gegner %s" % [t / 60.0, ziel.health,
					p.health, niederlagen, am_lager, anfuehrer, w._ai.plan_state().units])
			var kaempfer: Array[Node3D] = []; var sammler: Array[Node3D] = []
			for u: Node3D in Combat.targets_of(w._village.enemies, false):
				if not Combat.is_alive(u): continue
				if not u.can_fight(): sammler.append(u)
				elif u.global_position.distance_to(ort) < (24.0 if fern else 14.0): kaempfer.append(u)
			if sammler.size() != zahl: zahl = sammler.size(); print("*   Minute %.1f: Gegner hat noch %d Sammler" % [t / 60.0, zahl])
			var drin: bool = hoch == "zelle" and ort.distance_to(oben) < 1.0  # eingemauert: nur noch aufs Lager schlagen
			var z: Node3D = null if drin else Combat.nearest(kaempfer if not kaempfer.is_empty() and not kreis else sammler, ort, INF)
			var kasten: AABB = ziel.get_aim_aabb() if z == null else Combat.box_of(z)
			var d: Vector3 = kasten.get_center() - p._head.global_position; var weit: float = Vector2(d.x, d.z).length()
			var nah: bool = Combat.distance_to_box(p._head.global_position, kasten) < 2.6
			if nah: best = INF; seit = t; am_lager += 1.0 / 60.0 if z == null else 0.0
			else:
				if weit < best - 0.5: best = weit; seit = t
				if t - seit > 1.5 and ausweich <= 0.0: ausweich = 1.0; seite = -seite; seit = t; best = INF
			p.rotation.y = atan2(-d.x, -d.z) + (seite * 1.3 if ausweich > 0.0 and not nah else 0.0); p._head.rotation.x = clampf(atan2(d.y, weit), -1.5, 1.5)
			# HOCH: Die Sammler sind weg und er ist da, also hinauf (das Klettern selbst wird nicht gespielt). Von dort trifft er alles in Reichweite.
			var dort: bool = hoch != "" and sammler.is_empty() and p._ground_loaded and Combat.distance_to_box(ort, ziel.get_aim_aabb()) < 3.5
			if dort and oben == Vector3.INF:
				oben = Vector3(ziel.get_aim_aabb().get_center().x, ziel.get_aim_aabb().end.y + 0.1, ziel.get_aim_aabb().get_center().z)
				if hoch == "zelle":  # sieben Blöcke Erde: drei Seiten, zwei hoch, und ein Dach; die vierte Seite ist das Lager selbst
					var c := Vector3i(floori(ziel.get_aabb().end.x), ziel.origin.y, floori(ziel.get_aabb().get_center().z))
					for r: Vector3i in [Vector3i(1, 0, 0), Vector3i(1, 1, 0), Vector3i(0, 0, 1), Vector3i(0, 1, 1), Vector3i(0, 0, -1), Vector3i(0, 1, -1), Vector3i(0, 2, 0), Vector3i(0, -1, 0)]:
						if not w._world_access.is_solid(c + r): w._world_access.set_block(c + r, "dirt")
					oben = Vector3(c) + Vector3(0.5, 0.05, 0.5)
				elif hoch != "dach":
					var c := Vector3i(floori(ziel.get_aabb().end.x) + 1, 0, floori(ziel.get_aabb().get_center().z)); c.y = w._world_access.ground_y(c.x, c.z, ziel.origin.y + 6, 20)
					for i in int(hoch): w._world_access.set_block(c + Vector3i(0, i, 0), "dirt")
					oben = Vector3(c) + Vector3(0.5, int(hoch) + 0.1, 0.5)
			if dort and ort.distance_to(oben) > 0.6: p.global_position = oben; p.velocity = Vector3.ZERO
			if fern and z in kaempfer:
				var ab: float = z.global_position.distance_to(ort); var vor: Vector3 = z.velocity * ab / (30.0 if bogen else 24.0)
				d += Vector3(vor.x, 0.0, vor.z); weit = Vector2(d.x, d.z).length()
				p.rotation.y = atan2(-d.x, -d.z); p._head.rotation.x = clampf(atan2(d.y, weit), -1.5, 1.5)
				if takt % 30 == 0:
					if ab < 10.0 and ort.distance_to(war) < 0.8:
						if huepf > 0: links = not links
						huepf = 45  # hinten geht es nicht weiter: hüpfen und schräg vorbei
					war = ort
				_druck("move_forward", false); _druck("move_back", ab < 10.0); _druck("jump", huepf > 0)
				_druck("move_left", huepf > 0 and links); _druck("move_right", huepf > 0 and not links)
				var frei: bool = Combat.has_sight(w._world_access, p._head.global_position, kasten.get_center())  # sonst vergeudet er seine Pfeile
				_druck("mine", bogen and frei and takt % 90 >= 3)
				if not bogen and frei and ab < 19.0: p.abilities.use(1)
				best = INF; seit = t; continue
			_druck("move_back", false)
			var rund: bool = kreis and nah and z == null
			if rund and takt % 30 == 0:  # hängt er an einer Stufe oder einem Baum: hüpfen, dann andersherum
				if ort.distance_to(war) < 0.8:
					if huepf > 0: links = not links
					huepf = 45
				war = ort
			_druck("move_forward", not nah and not dort); _druck("jump", (not nah and not dort) or (rund and huepf > 0)); _druck("mine", nah and takt % 90 >= 3)
			_druck("move_left", (tanz and nah and not dort and takt % 80 < 40) or (rund and links))
			_druck("move_right", (tanz and nah and not dort and takt % 80 >= 40) or (rund and not links))
			if mit_q and weit < 15.0: p.abilities.use(1)
		for a: String in ["move_forward", "move_back", "move_left", "move_right", "jump", "mine"]: Input.action_release(a)
		await _f(3)
		_ergebnis(w, ziel, "%.0f s am Lager, %d-mal besiegt, Anführer %d-mal besiegt" % [am_lager, niederlagen, anfuehrer])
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
