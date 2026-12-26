class Driver extends "res://_schau/helfer.gd":
	## Probekämpfe: ein einfacher „Bot“ steuert die Figur wie ein Spieler (Tasten, Fadenkreuz, Q/C/T) gegen echte Einheiten.
	## Umgebung: KLASSE (none, mage, healer, warrior, builder, archer), STIL (0 oder 1, nur bei Magier, Schütze, none), LAGE (Textanfang, mehrere mit | getrennt, z. B. „Min 34|Schwer“), SAAT.
	## Trupp gegen Trupp ohne die Figur: PAARE="machine_gunner:6/pistoleer:10 pistoleer:10/rocketeer:3+clubman:4", MAL (Kämpfe je Paar und Lage, Vorgabe 4). Drei Lagen: Beide rücken
	## vor, dann steht erst die rechte Seite bereit, dann die linke. Zahl = Leben, das dem Sieger bleibt, als Anteil (minus: Die rechte Seite gewinnt).
	const T := 1.0
	const WAHL := {
		"none": [], 
		"mage": ["frost_ring", "wildfire", "fire_chunk", "fire_lance", "wide_mind", "great_impact", "deep_frost"],
		"healer": ["blessing", "tough_heart", "great_healing", "burning_light", "wide_ring", "inner_calm", "new_dawn"],
		"warrior": ["whirl", "strong_arms", "horn_call", "rock", "quick_blade", "second_wind", "wide_whirl"],
		"builder": ["blast_charge", "tool_care", "all_hands", "big_charge", "long_arm", "reserves", "overtime"],
		"archer": ["arrow_fan", "thrifty", "arrow_rain", "quick_hands", "dense_fan", "master_archer", "cloudburst"]}
	const NAMEN := {"none": "Krieger", "mage": "Magier", "healer": "Heiler", "warrior": "Krieger", "builder": "Baumeister", "archer": "Schütze"}
	const LAGEN := [
		{"n": "Min 20 4K allein", "l": 3, "waffe": "stone_sword", "r": "", "f": {"clubman": 4}, "e": {}, "x": 3},
		{"n": "Min 20 4K mit 2 K", "l": 3, "waffe": "stone_sword", "r": "", "f": {"clubman": 4}, "e": {"clubman": 2}, "x": 3, "alle": true},
		{"n": "Falken Min 26 2K+3St allein", "l": 3, "waffe": "stone_sword", "r": "", "f": {"clubman": 2, "slinger": 3}, "e": {}, "x": 3},
		{"n": "Falken Min 26 Bronze 2K+3St allein", "l": 4, "waffe": "bronze_sword", "r": "", "f": {"clubman": 2, "slinger": 3}, "e": {}, "x": 3},
		{"n": "Falken Min 26 Rüstung 2K+3St allein", "l": 4, "waffe": "bronze_sword", "r": "bronze_armor", "f": {"clubman": 2, "slinger": 3}, "e": {}, "x": 3},
		{"n": "Falken Min 26 2K+3St mit 2 K", "l": 3, "waffe": "stone_sword", "r": "", "f": {"clubman": 2, "slinger": 3}, "e": {"clubman": 2}, "x": 3, "alle": true},
		{"n": "Falken Min 26 2K+3St mit 4 K", "l": 3, "waffe": "stone_sword", "r": "", "f": {"clubman": 2, "slinger": 3}, "e": {"clubman": 4}, "x": 3, "alle": true},
		{"n": "Min 45: 9 K, Bronze, eigene: 5 Speere", "l": 5, "waffe": "bronze_sword", "r": "bronze_armor", "f": {"clubman": 9}, "e": {"spearman": 5}, "x": 3, "alle": true},
		{"n": "Min 59: 11 K + 2 Sp, Eisen, eigene: 4 Sp + 3 Schw", "l": 6, "waffe": "iron_sword", "r": "iron_armor", "f": {"clubman": 11, "spearman": 2}, "e": {"spearman": 4, "swordsman": 3}, "x": 3, "alle": true},
		{"n": "Min 68: 12 K + 3 Sp + 3 P, Eisen, eigene: 4 Sp + 6 Schw", "l": 7, "waffe": "iron_sword", "r": "iron_armor", "f": {"clubman": 12, "spearman": 3, "pistoleer": 3}, "e": {"spearman": 4, "swordsman": 6}, "x": 3, "alle": true},
		{"n": "Min 76: 9 K + 4 Sp + 2 Schw + 4 P, Eisen, eigene: 6 Schw + 4 P", "l": 7, "waffe": "iron_sword", "r": "iron_armor", "f": {"clubman": 9, "spearman": 4, "swordsman": 2, "pistoleer": 4}, "e": {"swordsman": 6, "pistoleer": 4}, "x": 3, "alle": true},
		{"n": "Min 34 5K+3S+2W gegen 4 Sp + 3 Schw", "l": 4, "waffe": "bronze_sword", "r": "bronze_armor", "f": {"clubman": 5, "spearman": 3, "swordsman": 2}, "e": {"spearman": 4, "swordsman": 3}, "x": 3, "alle": true},
		{"n": "Min 34 5K+3S+2W gegen 8 Sp", "l": 4, "waffe": "bronze_sword", "r": "bronze_armor", "f": {"clubman": 5, "spearman": 3, "swordsman": 2}, "e": {"spearman": 8}, "x": 3, "alle": true},
		{"n": "Min 44 8K+1S+2W+3B gegen 5 Sp + 2 Schw", "l": 5, "waffe": "bronze_sword", "r": "bronze_armor", "f": {"clubman": 8, "spearman": 1, "swordsman": 2, "archer": 3}, "e": {"spearman": 5, "swordsman": 2}, "x": 3, "alle": true},
		{"n": "Schwer Min 28 12K gegen 8 K", "l": 4, "waffe": "bronze_sword", "r": "", "f": {"clubman": 12}, "e": {"clubman": 8}, "x": 2, "alle": true},
		{"n": "Schwer Min 36 9K+5S+1W gegen 6 Sp + 3 Schw", "l": 5, "waffe": "bronze_sword", "r": "bronze_armor", "f": {"clubman": 9, "spearman": 5, "swordsman": 1}, "e": {"spearman": 6, "swordsman": 3}, "x": 3, "alle": true},
		{"n": "Schwer Min 43 12K+2S+4W gegen 6 Sp + 4 Schw", "l": 5, "waffe": "bronze_sword", "r": "bronze_armor", "f": {"clubman": 12, "spearman": 2, "swordsman": 4}, "e": {"spearman": 6, "swordsman": 4}, "x": 3, "alle": true},
		{"n": "Schwer Min 57 18K+4S+2P gegen 6 Sp + 6 Schw", "l": 6, "waffe": "iron_sword", "r": "iron_armor", "f": {"clubman": 18, "spearman": 4, "pistoleer": 2}, "e": {"spearman": 6, "swordsman": 6}, "x": 3, "alle": true}]
	var w: Node; var p: Player; var o: Vector3; var enemy: Village; var own: Village; var kl: String
	var used: Dictionary = {}
	func _alive(v: Village) -> Array: return v.units.filter(func(u: Variant) -> bool: return Combat.is_alive(u))
	func _wipe(v: Village) -> void:
		var all: Array = v.units.duplicate(); v.units.clear()
		for u: Variant in all:
			if is_instance_valid(u): u.free()
	func _set_key(a: String, on: bool) -> void:
		if on != Input.is_action_pressed(a):
			if on: Input.action_press(a)
			else: Input.action_release(a)
	func _aim_at(at: Vector3) -> void:
		var d: Vector3 = at - p._head.global_position
		p.rotation.y = atan2(-d.x, -d.z); p._head.rotation.x = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -1.5, 1.5)
	func _use(slot: int) -> void:
		var id: String = p.hero.ability_on(slot)
		if not id.is_empty() and p.hero.researched.has(id) and p.abilities.wait_left(id) <= 0.0 and p.abilities.energy >= p.hero.ability(id)["energy"]:
			if p.abilities.use(slot).is_empty(): used[slot] = int(used.get(slot, 0)) + 1
	func _count(foes: Array, at: Vector3, r: float) -> int: return foes.filter(func(f): return f.global_position.distance_to(at) <= r).size()
	func _fight(s: Dictionary, bow: bool, kite: bool) -> Dictionary:
		_wipe(enemy); _wipe(own); used = {}
		for a: String in ["mine", "move_forward", "move_back"]: _set_key(a, false)
		p.inventory.load_state({}); p.inventory.add("bow" if bow else s["waffe"], 1); p.inventory.add("arrow", 64)
		if s["r"] != "":
			p.inventory.add(s["r"], 1)
			for i in p.inventory.size():
				if p.inventory.get_slot(i).get("item", "") == s["r"]: p.inventory.swap_armor(i); break
		p.inventory.select(0)
		p.global_position = o + Vector3(0, 0, -6 if kite else 0); p.velocity = Vector3.ZERO; p.buffs = Buffs.new()
		if kl != "none":
			for id: String in p.hero.researched.keys():
				if p.hero._is_paid(id): p.hero.researched.erase(id)
			var learned: Array = []
			for id: String in WAHL[kl]:
				if learned.size() < int(s["l"]) - 1 and int(p.hero.get_techs()[id]["age"]) <= int(s["l"]): learned.append(id)
			p.hero.load_state({"xp": p.hero._config["levels"][int(s["l"]) - 1], "learned": learned})
		p._update_max_health(); p.health = p.max_health; p.abilities.refill(); p.untargetable = false; p._protected_left = 0.0; p._interaction._charge = 9.0
		var i := 0; var n := 0
		for id: String in s["f"]: n += int(s["f"][id])
		for id: String in s["f"]:
			for k in int(s["f"][id]):
				var u: Villager = _put(w, enemy, id, p.global_position + Vector3((i - (n - 1) / 2.0) * 1.6, 0.1, -18 - randf() * 2.0)); u.order_attack(p); i += 1
		var friends: Array = []
		for id: String in s["e"]:
			for k in int(s["e"][id]): friends.append(_put(w, own, id, p.global_position + Vector3((k - 1.5) * 2.0, 0.1, -2.0)))
		var t := 0.0; var lost := 0.0; var last: float = p.health; var won := false; var leap := 0.0
		while t < 120.0:
			await get_tree().physics_frame
			var dt: float = get_physics_process_delta_time(); t += dt; leap -= dt
			if p.untargetable: lost += last; break
			lost += maxf(0.0, last - p.health); last = p.health
			var foes: Array = _alive(enemy)
			if foes.is_empty(): won = true; break
			foes.sort_custom(func(a, b): return a.global_position.distance_squared_to(p.global_position) < b.global_position.distance_squared_to(p.global_position))
			var near: Villager = foes[0]; var d: float = Vector2(near.global_position.x - p.global_position.x, near.global_position.z - p.global_position.z).length()
			for f: Variant in friends:
				if Combat.is_alive(f) and not f.is_attacking(): f.order_attack(Combat.nearest(Combat.targets_of([enemy] as Array[Village]), f.global_position, INF))
			if s.has("alle"):
				for f: Villager in foes:
					if f.foe() == null or f.foe() == p and f.global_position.distance_to(p.global_position) > 4.0:
						var best: Node3D = Combat.nearest(Combat.targets_of(enemy.enemies), f.global_position, INF)
						if best != null and best != f.foe(): f.order_attack(best)
			_aim_at(near.global_position + Vector3(0, 0.95, 0))
			var close: int = _count(foes, p.global_position, 3.3)
			match kl:
				"mage":
					if d > 4.5 and d < 16.0 and _count(foes, near.global_position, 4.0) >= mini(2, foes.size()): _use(3)
					if _count(foes, p.global_position, 5.0) >= 2: _use(2)
					if d < 18.0: _use(1)
				"healer":
					if p.health < p.max_health * 0.4: _use(3)
					if close >= 1: _use(2)
					if p.health < p.max_health - 20.0 or (p.hero.researched.has("burning_light") and _count(foes, p.global_position, 5.0) >= 3): _use(1)
				"warrior":
					if d < 5.0: _use(3)
					if close >= 2: _use(2)
				"builder":
					if d < 8.0: _use(2)
				"archer":
					if d > 5.0 and d < 25.0 and _count(foes, near.global_position, 4.0) >= mini(2, foes.size()): _use(3)
					if d < 12.0: _use(2)
					if d < 2.6 and leap <= 0.0: _set_key("move_back", false); _use(1); leap = 0.5
			var back: bool = kite and d < 4.0 and p.global_position.z < o.z + 24.0
			_set_key("move_back", back and leap <= 0.0)
			var bi: BlockInteraction = p._interaction  # klicken statt halten: nach einem Sieg muss man die Taste kurz loslassen
			var ready: bool = bi._charge >= (p.stat("ranged_cooldown", 1.0) if bow else bi._stat("attack_cooldown", bi.attack_cooldown))
			if bow: _set_key("mine", ready and d < 28.0)
			else:
				_set_key("mine", ready and d < 2.9)
				_set_key("move_forward", not kite and kl != "mage" and d > 2.2 and d < (14.0 if friends.is_empty() else 40.0))
		for a: String in ["mine", "move_forward", "move_back"]: _set_key(a, false)
		var share: float = p.health / p.max_health if won else 0.0
		return {"won": won, "t": t, "lost": lost, "share": share, "left": _alive(enemy).size(), "max": p.max_health, "friends": _alive(own).size(), "used": used.duplicate()}
	func _duel(sides: PackedStringArray, waits: int) -> float:
		_wipe(enemy); _wipe(own); p.global_position = o + Vector3(24, 0, 24)
		var full: Array[float] = [0.0, 0.0]; var goals: Array[Vector3] = [o + Vector3(0, 0.1, 17), o + Vector3(0, 0.1, -17)]
		for i: int in 2:
			var ids: Array[String] = []
			for part: String in sides[i].split("+"):
				for k: int in int(part.get_slice(":", 1)): ids.append(part.get_slice(":", 0))
			for k: int in ids.size():
				var u: Villager = _put(w, [own, enemy][i], ids[k], goals[1 - i] + Vector3((k - (ids.size() - 1) / 2.0) * 1.5, 0, randf()))
				full[i] += u.max_health
				if waits != i: u.order_advance(goals[i] + Vector3((k - (ids.size() - 1) / 2.0) * 1.5, 0, 0))
		for step: int in 60 * 120:
			await get_tree().physics_frame
			p.untargetable = true; p._protected_left = 9.0
			if _alive(own).is_empty() or _alive(enemy).is_empty(): break
		var left := func(v: Village) -> float: return _alive(v).reduce(func(sum: float, u: Villager) -> float: return sum + u.health, 0.0)
		return left.call(own) / full[0] - left.call(enemy) / full[1]
	func _duels() -> void:
		var times: int = maxi(1, int(OS.get_environment("MAL"))) if OS.get_environment("MAL") != "" else 4
		for pair: String in OS.get_environment("PAARE").split(" "):
			for waits: int in [-1, 1, 0]:
				var results: Array[float] = []
				for i: int in times: results.append(await _duel(pair.split("/"), waits))
				print("* %-44s %-22s links gewinnt %d von %d   %s" % [pair, ["beide rücken vor", "links rückt vor", "rechts rückt vor"][[-1, 1, 0].find(waits)],
					results.filter(func(r: float) -> bool: return r > 0.0).size(), times, " ".join(results.map(func(r: float) -> String: return "%+.2f" % r))])
	func run() -> void:
		kl = OS.get_environment("KLASSE") if OS.get_environment("PAARE") == "" else "none"; seed(int(OS.get_environment("SAAT")))
		w = await _start("Normal", NAMEN[kl]); p = w._player; get_viewport().disable_3d = true
		Sounds._get_node()._voices = 0  # Zeitraffer: die Ton-Ausgabe der Engine räumt nach zwei Bildern auf, das ist hier zu kurz
		var c: Vector3i = await _flat(w, 26); o = Vector3(c) + Vector3(0.5, 0.05, 0.5)
		enemy = w._village.enemies[0]; own = w._village; w._ai.set_process(false)
		if kl == "none":
			p.hero._class = {}; p.hero.class_id = ""; p.hero._techs = {}; p.hero.researched = {}; p.hero.age = 1
		w.process_mode = Node.PROCESS_MODE_INHERIT
		Engine.time_scale = T; Engine.physics_ticks_per_second = int(60 * T); Engine.max_physics_steps_per_frame = 64; Engine.max_fps = 0
		if OS.get_environment("PAARE") != "":
			await _duels(); print("= FERTIG"); get_tree().quit(0); return
		var styles: Array = [[false, false]]
		if kl == "archer": styles = [[true, false], [true, true]]
		elif kl == "mage": styles = [[false, false], [false, true]]
		elif kl == "none": styles = [[false, false], [true, true]]
		var start: int = Time.get_ticks_msec()
		if OS.get_environment("STIL") != "": styles = [styles[int(OS.get_environment("STIL"))]]
		var f0: int = Engine.get_process_frames(); var ms0: int = Time.get_ticks_msec()
		for style: Array in styles:
			for s: Dictionary in LAGEN.filter(func(x: Dictionary) -> bool: return Array(OS.get_environment("LAGE").split("|")).any(func(begin: String) -> bool: return str(x["n"]).begins_with(begin))):
				var r: Array = []
				for i in int(s["x"]): r.append(await _fight(s, style[0], style[1]))
				var m := func(k: String) -> float: return r.reduce(func(a, b): return a + float(b[k]), 0.0) / r.size()
				print("* %-10s %-7s %-42s Sieg %3d%%  Zeit %5.1f  verloren %6.1f von %3d  Rest %3d%%  übrig %.1f  Eigene %.1f  %s" % [kl, ("Bogen" if style[0] else "Schwert") + ("+w" if style[1] else ""), s["n"], roundi(m.call("won") * 100), m.call("t"), m.call("lost"), r[0]["max"], roundi(m.call("share") * 100), m.call("left"), m.call("friends"), r[0]["used"]])
		print("* Spielzeit je Bild: %.3f s" % ((Time.get_ticks_msec() - ms0) / 1000.0 * T / (Engine.get_process_frames() - f0)))
		print("= FERTIG nach ", (Time.get_ticks_msec() - start) / 1000, " s"); get_tree().quit(0)
