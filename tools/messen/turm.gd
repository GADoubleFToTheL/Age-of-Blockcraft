class Driver extends "res://_schau/helfer.gd":
	## Was bringt ein Wachturm? Echte Angreifer, geführt vom Gegner-Volk wie im Spiel, gegen ein Lager mit und ohne Türme und Verteidiger, auf ebenem Boden.
	## Rest: + so viel ihres Lebens behalten die Verteidiger (Türme und Leute zusammen), − so viel behalten die Angreifer. LAEUFE je Fall (Vorgabe 6),
	## AB: erst ab diesem Fall (Vorgabe 0).
	## Die Angreifer gehen zuerst auf das Haus los, das ihnen am nächsten steht: Steht der Turm „davor“, ist er das, sonst das Lager. Die eigenen Leute stehen
	## acht Blöcke vor dem Lager, wer angreift, trifft zuerst auf sie.
	## HAUS=castle: dasselbe mit der Burg statt des Turms und Angriffen, wie sie ab Minute 40 kommen. Die Zeit sagt, wie lange sie dort stehen.
	## HAUS=cannon_tower: der Geschützturm gegen zwölf gemischte Angreifer der Pulverzeit, zuerst neben acht eigenen Leuten ohne ihn und mit ihm, dann allein,
	## danach allein gegen einen Trupp mit drei Raketenschützen, zuletzt gegen 16 Nahkämpfer, wie sie um Minute 60 kommen: zwei Türme allein, einer allein, einer neben
	## acht Leuten. SCHADEN: ein anderer Wert für "damage" zum Ausprobieren.
	const FAELLE: Array = [  # Angreifer, eigene Leute, Türme davor, Türme neben dem Lager, so viele Blöcke hoch steht der daneben auf einem Sockel aus Erde
		[{"clubman": 4}, {"clubman": 3}, 0, 0], [{"clubman": 4}, {"clubman": 3}, 1, 0], [{"clubman": 4}, {}, 1, 0], [{"clubman": 4}, {}, 2, 0], [{"clubman": 4}, {}, 0, 1], [{"clubman": 8}, {}, 0, 1],
		[{"clubman": 6, "spearman": 4}, {"clubman": 6}, 0, 0], [{"clubman": 6, "spearman": 4}, {"clubman": 6}, 1, 0], [{"clubman": 6, "spearman": 4}, {"clubman": 6}, 2, 0],
		[{"clubman": 4}, {}, 0, 1, 6]]
	const BURG: Array = [[{"clubman": 8, "spearman": 4, "swordsman": 2}, {}, 1, 0], [{"clubman": 8, "spearman": 4, "swordsman": 2}, {}, 0, 1],
		[{"clubman": 8, "spearman": 2, "swordsman": 2, "knight": 2}, {}, 0, 1], [{"clubman": 5, "spearman": 2}, {}, 0, 1], [{"clubman": 8, "spearman": 4, "swordsman": 2}, {"clubman": 4, "spearman": 3}, 0, 1]]
	const ZWOELF: Dictionary = {"clubman": 5, "spearman": 3, "swordsman": 2, "knight": 2}
	const SECHZEHN: Dictionary = {"clubman": 8, "spearman": 4, "swordsman": 3, "knight": 1}
	const ACHT: Dictionary = {"spearman": 3, "swordsman": 3, "pistoleer": 2}
	const GESCHUETZ: Array = [[ZWOELF, ACHT, 0, 0], [ZWOELF, ACHT, 0, 1], [ZWOELF, {}, 0, 1], [{"clubman": 4, "spearman": 2, "swordsman": 2, "knight": 1, "rocketeer": 3}, {}, 0, 1],
		[SECHZEHN, {}, 0, 2], [SECHZEHN, {}, 0, 1], [SECHZEHN, ACHT, 0, 1]]
	var turm: String = "watchtower"
	var w: Node; var o: Vector3i
	func _haus(id: String, wo: Vector3i) -> Building:
		var data: Dictionary = w._buildings_data[id].duplicate(); data.erase("cost"); data.erase("spawns")
		if id == turm and OS.get_environment("SCHADEN") != "": data["damage"] = float(OS.get_environment("SCHADEN"))
		var haus: Building = BuildMode.place(id, data, o + wo, w._village, null, w._world_access, w.get_node("Buildings"))
		w._on_building_placed(haus); haus.add_work(10000.0); return haus
	func _fuelle(block: String, von: Vector3i, bis: Vector3i) -> void:  # "" = Luft
		var tool: VoxelTool = w._world_access._tool; tool.channel = VoxelBuffer.CHANNEL_TYPE; tool.mode = VoxelTool.MODE_SET
		tool.value = 0 if block == "" else w._world_access._library.get_model_index_from_resource_name(block); tool.do_box(o + von, o + bis)
	func _ebne() -> void:  # ebener Boden, auch wo zuletzt gegraben wurde
		_fuelle("", Vector3i(-16, 0, -32), Vector3i(16, 16, 12)); _fuelle("grass", Vector3i(-16, -1, -32), Vector3i(16, -1, 12)); _fuelle("dirt", Vector3i(-16, -5, -32), Vector3i(16, -2, 12))
	func _leben(ziele: Array) -> float:
		return ziele.reduce(func(sum: float, ziel: Variant) -> float: return sum + (maxf(0.0, ziel.health) if is_instance_valid(ziel) else 0.0), 0.0)
	func _kampf(fall: Array) -> Array:
		var ai: AiVillage = w._ai; var eigen: Array = []; var fremd: Array = []; var tuerme: Array = []
		var lager: Building = _haus("storehouse", Vector3i(-1, 0, -2))
		for i: int in int(fall[2]): tuerme.append(_haus(turm, Vector3i(-1 + 4 * i, 0, -8)))  # die Angreifer kommen aus -z
		var sockel: int = fall[4] if fall.size() > 4 else 0
		if sockel > 0: _fuelle("dirt", Vector3i(4, 0, -1), Vector3i(5, sockel - 1, 0))
		for i: int in int(fall[3]): tuerme.append(_haus(turm, Vector3i(4 - 11 * i, sockel, -1)))  # der zweite auf der anderen Seite
		for seite: Array in [[fall[1], w._village, -10.0, eigen], [fall[0], ai.village, -26.0, fremd]]:
			for id: String in seite[0]:
				for i: int in int(seite[0][id]): seite[3].append(_put(w, seite[1], id, Vector3(o) + Vector3(0.5 + (i - (int(seite[0][id]) - 1) / 2.0) * 1.5 + randf_range(-0.4, 0.4), 0.1, seite[2] + randf_range(-1.0, 1.0))))
		ai.village.raid.assign(fremd); ai._raiding = true; ai._next_attack = INF
		var erstes: Node3D = Combat.nearest(w._village.buildings, fremd[0].global_position, INF)
		for soldat: Villager in fremd: soldat.order_attack(erstes)
		var voll: Vector2 = Vector2(_leben(eigen + tuerme), _leben(fremd)); var zeit: float = 0.0
		while zeit < 240.0 and _leben(fremd) > 0.0 and (_leben(eigen + tuerme) > 0.0 or voll.x == 0.0): await get_tree().physics_frame; zeit += get_physics_process_delta_time()
		var rest: float = _leben(eigen + tuerme) / maxf(1.0, voll.x) if _leben(fremd) <= 0.0 else -_leben(fremd) / voll.y
		var stand: float = lager.health / lager.max_health if is_instance_valid(lager) else 0.0; var leute: int = eigen.filter(func(e: Variant) -> bool: return Combat.is_alive(e)).size()
		ai._raiding = false; ai.village.raid.clear()
		for einheit: Variant in eigen + fremd:
			if is_instance_valid(einheit): einheit.village.units.erase(einheit); einheit.queue_free()
		for haus: Building in w._village.buildings.duplicate(): w._village.remove_building(haus); haus.queue_free()
		_ebne()
		await _f(5); return [rest, zeit, stand, leute]
	func run() -> void:
		seed(int(OS.get_environment("SAAT")) if OS.get_environment("SAAT") != "" else 1)
		w = await _start("Normal", "Krieger"); GameSession.slot = 0; w._autosave_seconds = 0.0; get_viewport().disable_3d = true
		if OS.get_environment("HAUS") != "": turm = OS.get_environment("HAUS")
		var laeufe: int = int(OS.get_environment("LAEUFE")) if OS.get_environment("LAEUFE") != "" else 6
		o = Vector3i(w._player.global_position.floor()); o.y = w._world_access.generator.get_height(o.x, o.z) + 1; w._player.untargetable = true; w._player.set_physics_process(false)
		w._ai._plan.clear(); w._reported = "lost"; await _settled(300.0)  # „verloren“ gilt als schon gemeldet, sonst hielte das Fenster dazu das Spiel an
		_ebne()
		for einheit: Villager in w._ai.village.units.duplicate(): w._ai.village.units.erase(einheit); einheit.queue_free()
		await _settled(300.0)
		for fall: Array in {"watchtower": FAELLE, "castle": BURG, "cannon_tower": GESCHUETZ}[turm].slice(int(OS.get_environment("AB"))):
			var reste: Array = []; var texte: Array = []
			for i: int in laeufe:
				var e: Array = await _kampf(fall); reste.append(e[0]); texte.append("%+.2f (%.0f s, Lager %.0f %%, %d Leute)" % [e[0], e[1], 100.0 * e[2], e[3]])
			print("* %s gegen %s, Türme davor %d, neben dem Lager %d%s: im Mittel %+.2f, gewonnen %d von %d. Einzeln: %s" % [fall[0], fall[1], fall[2], fall[3], " auf %d Blöcken" % fall[4] if fall.size() > 4 else "", reste.reduce(func(a: float, b: float) -> float: return a + b) / laeufe, reste.filter(func(r: float) -> bool: return r > 0.0).size(), laeufe, ", ".join(texte)])
		get_tree().quit(0)
