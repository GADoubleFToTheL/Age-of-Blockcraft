class Driver extends "res://_schau/film.gd":
	## Szene: Angriff auf das Dorf. Die Figur fällt den Angreifern in den Rücken, dahinter Dorf und Burg
	func run() -> void:
		await los("Normal", "Krieger"); await dunkel(); seed(5)
		AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), true)
		held(5, ["whirl", "strong_arms", "horn_call", "rock"]); await hin(-22.5, 47.5); dorf_bauen(DORF.filter(func(d: Array) -> bool: return d[0] != "barracks")); await _settled(60.0); faelle(Vector2i(-32, 44), Vector2i(-12, 66))
		leiste("iron_sword"); p.inventory.add("plate_armor", 1)
		for k: int in p.inventory.size():
			if p.inventory.get_slot(k).get("item", "") == "plate_armor": p.inventory.swap_armor(k); break
		p.inventory.select(0)
		for ort: Array in [[-27, 33], [-24, 36], [-19, 30], [-16, 37]]: leute("gatherer", ort[0], ort[1])
		await hin(-20.6, 60.5); await blick(-4.0, 1.0); await still(7.0)
		for i: int in 3: leute("knight", -24.5 + i * 3.2, 45.5)
		for i: int in 3: leute("crossbowman", -24.0 + i * 3.0, 42.0)
		var ai: AiVillage = w._ai; var e: Village = ai.village; var fremd: Array = []; var n: int = 0
		for id: String in ["swordsman", "swordsman", "swordsman", "swordsman", "knight", "spearman", "spearman", "spearman", "archer", "archer", "archer"]:
			var g: Vector3 = grund(-24.6 + (n % 5) * 1.8 + (n / 5) * 0.6, 48.8 + (n / 5) * 1.9); fremd.append(_put(w, e, id, g + Vector3(0.0, 0.1, 0.0))); n += 1
		e.raid.assign(fremd); ai._raiding = true; ai._next_attack = INF
		for s: Villager in fremd: s.order_attack(v.buildings[0])
		await _f(12); print("* Los, Leben ", p.health, " Maus gefangen ", Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
		await an("kampf"); var bi: BlockInteraction = p._interaction; var t: float = 0.0; var hinten: bool = false
		while t < 8.0:  # danach stünde die Kamera im Getümmel zwischen den Gefallenen
			t += 1.0 / FPS; await _f(1)
			var da: Array = fremd.filter(func(u: Variant) -> bool: return Combat.is_alive(u))
			if da.is_empty():
				_lauf(Vector2.ZERO)
				continue
			var ziel: Villager = Combat.nearest(Array(da, TYPE_OBJECT, "Node3D", null), p.global_position, INF); var weit: float = Vector2(ziel.global_position.x - p.global_position.x, ziel.global_position.z - p.global_position.z).length()
			sieh(ziel.global_position + Vector3(0, 1.75 if hinten else 1.25, 0), 0.16, 7.0)
			_lauf(Vector2(0.0, -1.0 if weit > 2.5 else (0.8 if weit < 1.5 else 0.0))); _stufe()
			var nah: int = da.filter(func(u: Node3D) -> bool: return u.global_position.distance_to(p.global_position) < 3.4).size()
			if weit < 4.5 and p.abilities.wait_left("horn_call") <= 0.0: p.abilities.use(3)
			elif nah >= 2 and p.abilities.wait_left("whirl") <= 0.0: p.abilities.use(2)
			if weit < 2.9 and bi._charge >= bi._stat("attack_cooldown", bi.attack_cooldown): tippe("mine")
			if absf(t - 5.6) < 0.5 / FPS: tippe("toggle_view"); hinten = true
		_lauf(Vector2.ZERO); print("* Angreifer übrig ", fremd.filter(func(u: Variant) -> bool: return Combat.is_alive(u)).size(), " Leben ", p.health)
		await aus(); await ende()
