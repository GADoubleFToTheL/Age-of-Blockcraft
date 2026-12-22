class Driver extends "res://_schau/helfer.gd":
	## Messung: Ein neuer Spieler nimmt das Ziel wörtlich, läuft gleich zum Gegner und schlägt auf sein Lager. Wann hat er gewonnen?
	## Umgebung: KLASSE (Vorgabe Krieger), STUFE (Leicht, Mittel, Schwer), DAUER (so viele Spielsekunden schlägt er höchstens, Vorgabe 200).
	func _fehler(text: String) -> void:
		print("= FEHLER: ", text, ", Messung ungültig"); get_tree().quit(1)
	func run() -> void:
		var klasse: String = OS.get_environment("KLASSE") if OS.get_environment("KLASSE") != "" else "Krieger"
		var dauer: float = float(OS.get_environment("DAUER")) if OS.get_environment("DAUER") != "" else 200.0
		var w: Node = await _start("Normal", klasse)
		await _settled(6.0)
		var p: Player = w._player
		while w._ai.village.main_building == null: await _f(1)
		var ziel: Building = w._ai.village.main_building
		var start: float = w._play_time; var voll: float = ziel.health
		print("= %s, Stufe %s: Lager des Gegners hat %d Leben" % [klasse, GameSession.difficulty_id, voll])
		get_viewport().disable_3d = true
		# hinlaufen, bei Hindernissen seitlich ausweichen
		var best: float = INF; var seit: float = start; var ausweich: float = 0.0; var seite: float = 1.0
		Input.action_press("move_forward"); Input.action_press("jump")
		while true:
			await get_tree().physics_frame
			var d: Vector3 = ziel.global_position - p.global_position; var weit: float = Vector2(d.x, d.z).length()
			if weit < 3.6: break
			if weit < best - 0.5: best = weit; seit = w._play_time
			if w._play_time - seit > 1.5 and ausweich <= 0.0: ausweich = 1.2; seite = -seite; seit = w._play_time
			ausweich -= 1.0 / 60.0
			p.rotation.y = atan2(-d.x, -d.z) + (seite * 1.3 if ausweich > 0.0 else 0.0)
			if w._play_time - start > 200.0: _fehler("nicht angekommen, noch %.0f Blöcke" % weit); return
		Input.action_release("move_forward"); Input.action_release("jump")
		# schlagen
		var hieb: float = w._play_time; var naechste: float = hieb + 15.0; var davor: float = voll; var takt: int = 0
		while is_instance_valid(ziel) and ziel.health > 0.0 and w._play_time - hieb < dauer:
			var mitte: Vector3 = ziel.get_aim_aabb().get_center() - p._head.global_position  # trifft auch, wenn er aufs Dach gesprungen ist
			p.rotation.y = atan2(-mitte.x, -mitte.z); p._head.rotation.x = clampf(atan2(mitte.y, Vector2(mitte.x, mitte.z).length()), -1.5, 1.5)
			takt += 1
			if takt % 90 < 3: Input.action_release("mine")  # kurz loslassen und neu drücken, wie ein Mensch, wenn ein Schlag danebenging
			else: Input.action_press("mine")
			await get_tree().physics_frame
			if is_instance_valid(ziel) and w._play_time > naechste:
				naechste += 15.0; print("*   nach %.0f s Schlagen: Lager %d Leben, Figur %d Leben" % [w._play_time - hieb, ziel.health, p.health])
				if ziel.health == davor:  # keine Pfeile mehr: Faust nehmen
					if p.inventory.selected == 8: _fehler("er trifft das Lager nicht"); return
					p.inventory.select(8)
				davor = ziel.health
		Input.action_release("mine"); await _f(3)
		var steht: bool = is_instance_valid(ziel) and ziel.health > 0.0
		print("= Lager %s nach %.1f s Schlagen, %.1f s nach dem Start; gemeldet: '%s'" % ["STEHT NOCH" if steht else "WEG", w._play_time - hieb, w._play_time - start, w._reported])
		get_tree().quit(0)
