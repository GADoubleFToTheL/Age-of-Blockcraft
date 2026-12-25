class Driver extends "res://_schau/helfer.gd":
	## Das Große Portal, zwei Messungen.
	## Ohne BAU: Fällt ein laufendes Portal rechtzeitig, wenn alle Verteidiger daheim sind? Ebener Boden, das Gegner-Volk führt seine Leute wie im Spiel, die
	## Verteidiger stehen acht Blöcke vor dem Portal, die Figur hilft nicht mit. FRIST: so viele der 300 Sekunden bleiben den Angreifern nach dem Weg
	## von Dorf zu Dorf (160 Blöcke im Schritt des Langsamsten). LAEUFE je Fall (Vorgabe 5), AB: erst ab diesem Fall, LEBEN statt des Lebens aus buildings.json.
	## BAU=1: Baut der Gegner sein Portal, schaltet er es ein, gewinnt er? Er hat reichlich von allem und spielt seinen ganzen Plan ab MINUTE (Vorgabe 118, ab 75 will
	## er die Magie). KRISTALL: so viel davon liegt schon da (Vorgabe 60, so viel kostet der Weg samt Portal), den Rest graben seine Sammler. DAUER in Spielminuten
	## (Vorgabe 40), HZ=30 rechnet gröber und schneller (dann auch --fixed-fps 30).
	const FRIST: float = 245.0
	## Das Heer des Spielers aus dorf.gd (HAEUSER), bis zur Pulverzeit alles
	const SPIELER: Dictionary = {"clubman": 2, "spearman": 2, "swordsman": 2, "archer": 2, "pistoleer": 2, "machine_gunner": 2, "rocketeer": 1}
	## Dasselbe ohne Maschinengewehr und Rakete
	const ZEHN: Dictionary = {"clubman": 2, "spearman": 2, "swordsman": 2, "archer": 2, "pistoleer": 2}
	## Was der Gegner nach zwei Stunden meist hat (GAME_DESIGN.md, Etappe 16: 12 bis 19 Angreifer mit 1 bis 4 Pistolen), dazu sein Anführer
	const GEGNER: Dictionary = {"clubman": 8, "spearman": 3, "swordsman": 2, "archer": 2, "pistoleer": 2}
	## Gemischt wie der Plan in ai.json (30 Soldaten), auf 20 und auf 8 verkleinert
	const ZWANZIG: Dictionary = {"clubman": 8, "spearman": 3, "swordsman": 2, "archer": 2, "pistoleer": 3, "machine_gunner": 1, "rocketeer": 1}
	const ACHT: Dictionary = {"clubman": 3, "spearman": 1, "swordsman": 1, "archer": 1, "pistoleer": 1, "machine_gunner": 1}
	const FAELLE: Array = [  # Angreifer, Verteidiger, Türme neben dem Portal, wem es gehört
		[ZWANZIG, SPIELER, 0, "Spieler"], [ACHT, SPIELER, 0, "Spieler"], [ZWANZIG, SPIELER, 2, "Spieler"], [ZWANZIG, {}, 0, "Spieler"], [ACHT, {}, 0, "Spieler"],
		[ZWANZIG, GEGNER, 0, "Gegner"], [ACHT, GEGNER, 0, "Gegner"], [ZWANZIG, GEGNER, 1, "Gegner"],
		[ZWANZIG, ZEHN, 0, "Spieler"]]
	var w: Node; var o: Vector3i
	func _zahl(name: String, vorgabe: float) -> float:
		return float(OS.get_environment(name)) if OS.get_environment(name) != "" else vorgabe
	func _haus(dorf: Village, id: String, wo: Vector3i) -> Building:
		var data: Dictionary = w._buildings_data[id].duplicate(); data.erase("cost"); data.erase("spawns")
		var haus: Building = BuildMode.place(id, data, o + wo, dorf, null, w._world_access, w.get_node("Buildings"))
		w._on_building_placed(haus); haus.add_work(10000.0); return haus
	func _fuelle(block: String, von: Vector3i, bis: Vector3i) -> void:  # "" = Luft
		var tool: VoxelTool = w._world_access._tool; tool.channel = VoxelBuffer.CHANNEL_TYPE; tool.mode = VoxelTool.MODE_SET
		tool.value = 0 if block == "" else w._world_access._library.get_model_index_from_resource_name(block); tool.do_box(o + von, o + bis)
	func _ebne() -> void:  # ebener Boden, auch wo zuletzt gegraben wurde oder eine Rakete einschlug
		_fuelle("", Vector3i(-16, 0, -32), Vector3i(16, 16, 12)); _fuelle("grass", Vector3i(-16, -1, -32), Vector3i(16, -1, 12)); _fuelle("dirt", Vector3i(-16, -5, -32), Vector3i(16, -2, 12))
	func _lebende(leute: Array) -> Array:
		return leute.filter(func(e: Variant) -> bool: return Combat.is_alive(e))
	func _kampf(fall: Array) -> Array:  # [zerstört?, Sekunden, übrige Angreifer, übrige Verteidiger, Leben des Portals]
		var ai: AiVillage = w._ai; var eigen: Array = []; var fremd: Array = []; var haeuser: Array = []
		var hier: Village = w._village if fall[3] == "Spieler" else ai.village; var dort: Village = ai.village if fall[3] == "Spieler" else w._village
		var haus: Building = _haus(hier, "great_portal", Vector3i(-3, 0, -2)); haeuser.append(haus)
		haus.health = _zahl("LEBEN", haus.max_health); haus.max_health = haus.health
		for i: int in int(fall[2]): haeuser.append(_haus(hier, "watchtower", Vector3i(-7 + 12 * i, 0, -2)))
		if hier == ai.village:  # sein Dorf ist jetzt hier: Er verteidigt den Umkreis seiner Mitte
			ai.center = Vector3(o); ai._leader_left = 0.0
			if not Combat.is_alive(hier.leader): ai.think()
			hier.leader.global_position = Vector3(o) + Vector3(0.5, 0.1, -6.0)
		for seite: Array in [[fall[1], hier, -10.0, eigen], [fall[0], dort, -28.0, fremd]]:
			var alle: Array = []
			for id: String in seite[0]:
				for i: int in int(seite[0][id]): alle.append(id)
			alle.shuffle()
			for i: int in alle.size():
				seite[3].append(_put(w, seite[1], alle[i], Vector3(o) + Vector3(0.5 + (i % 10 - (mini(10, alle.size()) - 1) / 2.0) * 1.6 + randf_range(-0.3, 0.3), 0.1, seite[2] - 2.0 * floori(i / 10.0) + randf_range(-0.5, 0.5))))
		haus.portal.start(); haus.portal.left = 1e6  # die Frist zählt hier selbst, sonst käme das Fenster zum Sieg
		var zeit: float = 0.0
		while zeit < FRIST and is_instance_valid(haus) and haus.health > 0.0 and not _lebende(fremd).is_empty():
			await get_tree().physics_frame; zeit += get_physics_process_delta_time()
			if dort == w._village and is_instance_valid(haus) and haus.health > 0.0:
				for u: Unit in _lebende(fremd):
					if u.foe() == null: u.order_attack(haus)  # der Spieler hat sie auf das Portal geschickt
		var weg: bool = not is_instance_valid(haus) or haus.health <= 0.0
		var ergebnis: Array = [weg, zeit, _lebende(fremd).size(), _lebende(eigen).size(), 0.0 if weg else haus.health]
		ai.village.raid.clear(); ai._raiding = false; ai._storming = false
		for einheit: Variant in eigen + fremd:
			if is_instance_valid(einheit): einheit.village.units.erase(einheit); einheit.queue_free()
		for rest: Variant in haeuser:
			if is_instance_valid(rest): hier.remove_building(rest); rest.queue_free()
		_ebne(); await _f(5)
		return ergebnis
	func run() -> void:
		seed(int(_zahl("SAAT", 1)))
		w = await _start("Normal", "Krieger"); GameSession.slot = 0; w._autosave_seconds = 0.0; get_viewport().disable_3d = true
		w._player.untargetable = true; w._player.set_physics_process(false)
		while w._ai.village.main_building == null: await _f(1)
		if OS.get_environment("BAU") != "":
			await _baut(); return
		var laeufe: int = int(_zahl("LAEUFE", 5))
		o = Vector3i(w._player.global_position.floor()); o.y = w._world_access.generator.get_height(o.x, o.z) + 1
		w._ai._plan.clear(); w._reported = "lost"; await _settled(300.0)
		_ebne()
		for einheit: Villager in w._ai.village.units.duplicate(): w._ai.village.units.erase(einheit); einheit.queue_free()
		await _settled(300.0)
		for fall: Array in FAELLE.slice(int(_zahl("AB", 0))):
			var texte: Array = []; var weg: int = 0
			for i: int in laeufe:
				var e: Array = await _kampf(fall); weg += int(e[0])
				texte.append("%s nach %.0f s, übrig %d Angreifer, %d Verteidiger%s" % ["zerstört" if e[0] else "steht", e[1], e[2], e[3], "" if e[0] else ", Portal %.0f" % e[4]])
				print("*   ", texte.back())
			print("* Portal: %s. %s gegen %s, %d Türme: zerstört in %d von %d Läufen" % [fall[3], fall[0], fall[1], fall[2], weg, laeufe])
		get_tree().quit(0)
	func _baut() -> void:
		var ai: AiVillage = w._ai; var dorf: Village = ai.village; var forschung: Research = dorf.research
		Engine.physics_ticks_per_second = int(_zahl("HZ", 60)); w._player.process_mode = Node.PROCESS_MODE_DISABLED
		for schritt: Dictionary in ai._plan:
			if schritt.get("research", "") == "rune_lore": break
			if schritt.has("research"): forschung.researched[schritt["research"]] = true
		forschung.age = 4; forschung.points = 100000.0
		for ding: String in ["wood", "stone", "clay", "flint", "copper_ore", "tin_ore", "iron_ore", "sulfur", "bronze", "iron", "gunpowder"]: dorf.add_stock(ding, 20000)
		dorf.add_stock("crystal", int(_zahl("KRISTALL", 60)))
		var minute: float = _zahl("MINUTE", 118)
		ai._time = 60.0 * minute; ai._next_attack = 1e12
		var haus: Building = null; var stufe: int = 0; var naechste: float = 0.0; var t: float = 0.0
		while t < _zahl("DAUER", 40) and w._reported == "":
			await get_tree().physics_frame
			t = ai._time / 60.0 - minute
			if haus == null:
				for b: Building in dorf.buildings:
					if b.building_id == "great_portal": haus = b
				if haus != null: print("* %.1f min: Baustelle, %.0f Blöcke von der Mitte, neben %d Häusern, Hinweis: %s" % [t, Vector2(haus.get_aabb().get_center().x - ai.center.x, haus.get_aabb().get_center().z - ai.center.z).length(), dorf.buildings.size() - 1, w._player._hud._hint.text])
			elif is_instance_valid(haus) and stufe == 0 and haus.is_finished(): stufe = 1; print("* %.1f min: steht" % t)
			elif is_instance_valid(haus) and stufe == 1 and haus.portal.left > 0.0: stufe = 2; print("* %.1f min: läuft, %s, Hinweis: %s" % [t, Portal.clock(haus.portal.left), w._player._hud._hint.text])
			if t >= naechste:
				naechste += 2.0; print("*   %.0f min: Kristall %d, Mana %d, erforscht %s, Häuser %d, Leute %d, braucht %s" % [t, dorf.get_stock("crystal"), dorf.get_stock("mana"),
					["rune_lore", "rune_lore_2", "rune_mastery", "portal_lore"].filter(func(id: String) -> bool: return forschung.researched.has(id)).size(), dorf.buildings.size(), dorf.units.size(), dorf.planner.needs])
		print("* %.1f min: gemeldet '%s'" % [t, w._reported]); get_tree().quit(0)
