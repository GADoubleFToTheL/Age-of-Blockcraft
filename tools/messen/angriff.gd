class Grund extends "res://_schau/helfer.gd":
	## Ganze Angriffe auf ein Dorf im echten Gelände, geführt vom Gegner-Volk, die Figur wehrt sie mit echten Tasten ab.
	## KLASSE=Krieger TEILE=angriff LAEUFE=3 FAELLE="clubman:4;0;1;;3;stone_sword;" (Trupp; Türme; Figur dabei; eigene Leute; Stufe; Waffe; Rüstung), mehrere Fälle mit Leerzeichen.
	## Mit EXTRA="--rendering-method dummy --fixed-fps 60 --disable-render-loop", rund eineinhalb Minuten für fünf Fälle.
	## Hier der gemeinsame Teil: Tasten und Mausklicks, Spielzeit statt Uhrzeit, Häuser und Leute hinstellen.
	var w: Node; var p: Player; var hud: Hud; var v: Village; var e: Village; var wa: WorldAccess; var ai: AiVillage; var karte: Node3D; var kam: Camera3D
	func _anfang(modus: String = "Normal", klasse: String = "Krieger") -> void:
		_blind()  # gezeichnet wird nur für ein Foto, dazwischen läuft es so schnell wie ohne Bild
		w = await _start(modus, klasse); p = w._player; hud = p._hud; v = w._village; wa = w._world_access; ai = w._ai; karte = p.get_node("MapView"); kam = karte._camera
		if not v.enemies.is_empty(): e = v.enemies[0]
		w._autosave_seconds = 0.0; w._viewer.view_distance = 80; await _wach()
	## Wächter gegen einen Stillstand: Steht das Spiel ungewollt still (Fenster verlor den Fokus), sagt er es und macht weiter.
	var _still: int = 0
	func _process(_delta: float) -> void:
		if name != "Driver" or p == null or not is_instance_valid(p): return
		_still = _still + 1 if get_tree().paused else 0
		if _still > 400:
			_still = 0; print("* STILLSTAND aufgehoben, Fenster: ", p._window.name if p._window != null else "keins"); p._set_window(null); get_tree().paused = false
	## Unter xvfb hat das Fenster manchmal keinen Fokus: Dann wartet das Spiel im Esc-Menü. Wie ein Spieler: Esc.
	func _wach() -> void:
		await _f(5)
		if get_tree().paused: print("* Esc-Menü war offen (Fenster ohne Fokus), Esc gedrückt"); await _key(KEY_ESCAPE); await _f(5)
		if get_tree().paused: p._set_window(null); get_tree().paused = false; print("* Esc half nicht")
	func _spiel(sekunden: float) -> void:
		var bis: float = w._play_time + sekunden
		while w._play_time < bis: await _f(1)
	## Wartet, bis die Bedingung stimmt, höchstens so viele Spielsekunden. true = sie stimmt.
	func _bis(was: Callable, hoechstens: float) -> bool:
		var bis: float = w._play_time + hoechstens
		while w._play_time < bis:
			if was.call(): return true
			await _f(1)
		return was.call()
	func _zeige(punkt: Vector2) -> Vector2:
		var auf: Vector2 = get_tree().root.get_final_transform() * punkt
		Input.warp_mouse(auf)
		var m := InputEventMouseMotion.new(); m.position = auf; m.global_position = auf; Input.parse_input_event(m); await _f(3)
		return auf
	func _knopf(knopf: int, unten: bool, auf: Vector2) -> void:
		var k := InputEventMouseButton.new(); k.button_index = knopf; k.pressed = unten; k.position = auf; k.global_position = auf
		k.button_mask = MOUSE_BUTTON_MASK_LEFT if unten and knopf == MOUSE_BUTTON_LEFT else 0
		Input.parse_input_event(k); await _f(2)
	func _klick_auf(punkt: Vector2, knopf: int = MOUSE_BUTTON_LEFT) -> void:
		var auf: Vector2 = await _zeige(punkt)
		await _knopf(knopf, true, auf); await _knopf(knopf, false, auf)
	func _klick_c(c: Control) -> void: await _klick_auf(c.get_global_rect().get_center())
	## Sichtbarer Knopf mit diesem Textanfang (auch gesperrt), sonst null.
	func _such(text: String) -> Button:
		for b: Button in get_tree().root.find_children("*", "Button", true, false):
			if b.is_visible_in_tree() and (b.title.text if b is PictureButton else b.text).begins_with(text): return b
		return null
	func _druck(text: String) -> bool:
		var b: Button = _such(text)
		if b == null: print("* KEIN KNOPF ", text); return false
		await _klick_c(b); return true
	func _bild(name: String, warm: int = 1) -> void:
		await _f(2)
		if OS.get_environment("BILDER") == "1": _photo(warm).save_png("res://" + name + ".png"); print("* Bild ", name)
	func _hinweis() -> String: return hud._hint.text if hud._hint.visible else ""
	func _boden(x: float, z: float) -> Vector3:
		var y: int = wa.ground_y(floori(x), floori(z), wa.generator.get_height(floori(x), floori(z)) + 20, 60)
		return Vector3(x, y, z)
	func _haus(id: String, at: Vector3i, dorf: Village, fertig: float = 1.0, turn: int = 0, spawns: bool = false) -> Building:
		var data: Dictionary = w._buildings_data[id].duplicate(); data.erase("cost")
		if not spawns: data.erase("spawns")
		var haus: Building = BuildMode.place(id, data, at, dorf, null, wa, w.get_node("Buildings"), true, turn)
		haus.data = w._buildings_data[id] if spawns else haus.data
		w._on_building_placed(haus); haus.add_work(haus.build_time() * fertig); return haus
	func _platz(id: String, wunsch: Vector2i, radius: int = 6) -> Vector3i:
		return AiVillage.flattest_origin(wa.generator.get_height, wunsch, Building.size_of(w._buildings_data[id]), radius)
	func _weg(dorf: Village) -> void:
		for u: Variant in dorf.units.duplicate():
			dorf.units.erase(u)
			if is_instance_valid(u): u.queue_free()
	func _abriss(dorf: Village) -> void:
		for b: Building in dorf.buildings.duplicate(): dorf.remove_building(b); b.queue_free()
	## Echte Taste oder Maustaste: das Ereignis, das im Spiel auf dieser Aktion liegt.
	func _set_key(a: String, on: bool) -> void:
		if on == Input.is_action_pressed(a): return
		var k: InputEvent = InputMap.action_get_events(a)[0].duplicate(); k.pressed = on
		if k is InputEventMouseButton: k.position = get_viewport().get_visible_rect().size / 2.0; k.global_position = k.position
		Input.parse_input_event(k)
	## Kurz antippen: drückt jetzt, lässt nach drei Schritten los.
	func _tipp(a: String) -> void:
		if Input.is_action_pressed(a): return
		_set_key(a, true); get_tree().create_timer(0.06, true, true).timeout.connect(_set_key.bind(a, false))
	func _pfeile() -> Array: return w.get_node("Buildings").get_children().filter(func(n: Node) -> bool: return n is Arrow)
	## An: Niemand greift die Figur an (sie ist „nicht da“). Aus: ganz normal.
	func _tabu(an: bool) -> void: p._protected_left = 1e9 if an else 0.0; p.untargetable = an
	## Übernimmt die laufende Partie von einem anderen Teil.
	func _erbe(von: Node) -> void:
		w = von.w; p = von.p; hud = von.hud; v = von.v; e = von.e; wa = von.wa; ai = von.ai; karte = von.karte; kam = von.kam
	func teil() -> void: pass
class Angriff extends Grund:
	## Der Angriff im echten Gelände von Welt 1, geführt vom Gegner-Volk wie im Spiel. Dorf wie in Minute 20: Lager, zwei Hütten, Denkerhütte, Kaserne, fünf Sammler.
	## Umgebung: FAELLE="Truppe;Türme;Figur …" (Truppe z. B. clubman:4+spearman:2, Türme 2 = zwei Wachtürme, 2+castle:1+cannon_tower:1 = dazu Burg und
	## Geschützturm, Figur 0 = weit weg, 1 = Krieger mit Steinschwert kämpft mit), LAEUFE (3).
	## RING=17 = dazu eine Mauer aus Bruchstein um das ganze Dorf, drei Blöcke hoch, mit einem Tor zum Gegner hin; SCHUETZEN=4 = so viele eigene Bogenschützen oben auf der Mauer neben dem Tor.
	var o: Vector3i; var plaetze: Array = []; var richtung: Vector2
	var _war := Vector3.INF; var _hopp: float = 0.0; var _takt: int = 0
	## Schütze: hält zehn Blöcke Abstand, zielt vor, schießt, sobald der Bogen gespannt und die Bahn frei ist. Pfeilfächer unter 12 Blöcken.
	func _bahn(ziel: Vector3) -> bool:
		var ray := PhysicsRayQueryParameters3D.create(p._head.global_position, ziel); ray.exclude = [p.get_rid()]
		var stoss: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(ray)
		return Combat.has_sight(wa, p._head.global_position, ziel) and (stoss.is_empty() or not stoss["collider"] is Building)
	func _bogen(near: Villager) -> void:
		var ab: float = near.global_position.distance_to(p.global_position); var m: Vector3 = near.global_position + Vector3(0, 0.95, 0) + near.velocity * Vector3(1, 0, 1) * ab / 32.0
		var d: Vector3 = m - p._head.global_position; var weit: float = Vector2(d.x, d.z).length(); _takt += 1; _hopp -= 1.0 / 60.0
		p.rotation.y = atan2(-d.x, -d.z); p._head.rotation.x = clampf(atan2(d.y, weit), -1.5, 1.5)
		var frei: bool = _bahn(m); var bi: BlockInteraction = p._interaction
		if _takt % 30 == 0:
			if (Input.is_action_pressed("move_forward") or Input.is_action_pressed("move_back")) and p.global_position.distance_to(_war) < 0.6: _hopp = 0.6
			_war = p.global_position
		_set_key("mine", bi._charge >= p.stat("ranged_cooldown", 1.0) and frei and weit < 28.0)
		_set_key("move_back", weit < 7.0); _set_key("move_forward", weit > 7.0 and (weit > 24.0 or not frei) and weit < 60.0); _set_key("jump", _hopp > 0.0)
		if weit < 12.0 and frei: _tipp("ability_2")
	func _use(slot: int) -> void:
		var id: String = p.hero.ability_on(slot)
		if not id.is_empty() and p.hero.researched.has(id) and p.abilities.wait_left(id) <= 0.0 and p.abilities.energy >= p.hero.ability(id)["energy"]: p.abilities.use(slot)
	func _count(foes: Array, at: Vector3, r: float) -> int: return foes.filter(func(f: Node3D) -> bool: return f.global_position.distance_to(at) <= r).size()
	func _bot() -> void:
		var foes: Array = e.raid.filter(func(u: Variant) -> bool: return Combat.is_alive(u))
		if foes.is_empty() or p.untargetable:
			for a: String in ["mine", "move_forward", "move_back", "jump"]: _set_key(a, false)
			return
		var near: Villager = Combat.nearest(Array(foes, TYPE_OBJECT, "Node3D", null), p.global_position, INF)
		var kl: String = p.hero.class_id
		var d: Vector3 = near.global_position + Vector3(0, 0.95, 0) - p._head.global_position; var weit: float = Vector2(d.x, d.z).length()
		var frei: bool = _bahn(near.global_position + Vector3(0, 0.95, 0))
		if kl == "archer":
			if frei and weit > 5.0 and weit < 25.0 and _count(foes, near.global_position, 4.0) >= mini(2, foes.size()): _use(3)
			_bogen(near); return
		p.rotation.y = atan2(-d.x, -d.z); p._head.rotation.x = clampf(atan2(d.y, weit), -1.5, 1.5)
		var close: int = _count(foes, p.global_position, 3.3)
		match kl:
			"mage":
				if frei and weit > 4.5 and weit < 16.0 and _count(foes, near.global_position, 4.0) >= mini(2, foes.size()): _use(3)
				if _count(foes, p.global_position, 5.0) >= 2: _use(2)
				if frei and weit < 18.0: _use(1)
			"healer":
				if p.health < p.max_health * 0.4: _use(3)
				if close >= 1: _use(2)
				if p.health < p.max_health - 20.0 or (p.hero.researched.has("burning_light") and _count(foes, p.global_position, 5.0) >= 3): _use(1)
			"warrior":
				if weit < 5.0: _use(3)
				if close >= 2: _use(2)
			"builder":
				if weit < 8.0: _use(2)
		var bi: BlockInteraction = p._interaction; var ready: bool = bi._charge >= bi._stat("attack_cooldown", bi.attack_cooldown)
		var halt: bool = kl == "mage" and frei and weit < 15.0  # der Magier bleibt stehen und wirft, er läuft nicht hinein
		_hopp -= 1.0 / 60.0; _takt += 1
		if _takt % 30 == 0:
			if Input.is_action_pressed("move_forward") and p.global_position.distance_to(_war) < 0.6: _hopp = 0.5
			_war = p.global_position
		_set_key("mine", ready and weit < 2.9); _set_key("move_back", kl == "mage" and weit < 4.0); _set_key("move_forward", weit > 2.2 and weit < 60.0 and not halt); _set_key("jump", (p.is_on_wall() and weit > 2.2) or _hopp > 0.0)
	var _mauer: Dictionary = {}; var _tor: Building
	## Ringmauer im echten Gelände. Was vom letzten Kampf übrig ist, kommt vorher weg.
	func _ringmauer(r: int, mitte: Vector2i) -> void:
		for c: Vector3i in _mauer: if wa.block_at(c) == "rubble": wa.remove(c)
		_mauer.clear()
		for i in range(-r, r + 1):
			for s: Vector2i in [Vector2i(i, r), Vector2i(i, -r), Vector2i(r, i), Vector2i(-r, i)]:
				var fuss := Vector3i(_boden(mitte.x + s.x, mitte.y + s.y))
				for h in 3 if not _mauer.has(fuss + Vector3i.DOWN) else 0: wa.place(fuss + Vector3i.UP * h, "rubble"); _mauer[fuss + Vector3i.UP * h] = true
		var seite: int = (1 if richtung.x > 0.0 else 3) if absf(richtung.x) > absf(richtung.y) else (0 if richtung.y > 0.0 else 2)
		var laengs: Vector3i = [Vector3i.RIGHT, Vector3i.BACK][seite % 2]; var hinaus: Vector3i = [Vector3i.BACK, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.LEFT][seite]
		var at: Vector3i = Vector3i(mitte.x, 0, mitte.y) + hinaus * r - laengs * 2; at.y = -999
		for k in 4: at.y = maxi(at.y, Vector3i(_boden(at.x + laengs.x * k, at.z + laengs.z * k)).y - 3)
		_tor = _haus("gate", at, v, 1.0, seite)
		for k in 4:
			for d: int in [-3, -2, -1, 1, 2, 3]:  # davor und dahinter eben
				var c: Vector3i = at + laengs * k + hinaus * d; wa.set_block(c + Vector3i.DOWN, "dirt")
				for h in 4: wa.remove(c + Vector3i.UP * h)
		for c: Vector3i in _mauer.keys(): if wa.block_at(c) != "rubble": _mauer.erase(c)
	## Bogenschützen auf der Mauer, abwechselnd links und rechts vom Tor.
	func _auf_die_mauer(n: int) -> Array:
		var m := Vector2(_tor.get_aabb().get_center().x, _tor.get_aabb().get_center().z); var oben: Dictionary = {}
		for c: Vector3i in _mauer: if not oben.has(Vector2i(c.x, c.z)) or oben[Vector2i(c.x, c.z)] < c.y: oben[Vector2i(c.x, c.z)] = c.y
		var saeulen: Array = oben.keys(); saeulen.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return Vector2(a).distance_to(m) < Vector2(b).distance_to(m))
		return saeulen.slice(1, 1 + 2 * n).filter(func(s: Vector2i) -> bool: return saeulen.find(s) % 2 == 1).map(func(s: Vector2i) -> Node3D: return _put(w, v, "archer", Vector3(s.x + 0.5, oben[s] + 1.1, s.y + 0.5)))
	const WAHL := {"mage": ["frost_ring", "wildfire", "fire_chunk", "fire_lance", "wide_mind"], "healer": ["blessing", "tough_heart", "great_healing", "burning_light", "wide_ring"],
		"warrior": ["whirl", "strong_arms", "horn_call", "rock", "quick_blade"], "builder": ["blast_charge", "tool_care", "all_hands", "big_charge", "long_arm"], "archer": ["arrow_fan", "thrifty", "arrow_rain", "quick_hands", "dense_fan"]}
	func _lauf(truppe: String, tuerme: String, figur: bool, eigene: String, stufe: int, waffe: String, ruestung: String) -> String:
		ai._raiding = false; e.raid.clear(); _weg(v); _abriss(v)
		for u: Variant in e.units.duplicate(): e.units.erase(u); u.queue_free()
		await _f(5)
		for eintrag: Array in plaetze: _haus(eintrag[0], eintrag[1], v)
		var lager: Building = v.buildings[0]; v.main_building = lager; w._reported = "lost"
		var tl: Array = []; var wuensche: Array = [Vector2i(5, 0), Vector2i(-5, 1), Vector2i(1, 6), Vector2i(1, -6), Vector2i(6, 6), Vector2i(-6, -5), Vector2i(7, -6), Vector2i(-6, 7),
			Vector2i(9, 0), Vector2i(0, 9), Vector2i(-10, 0), Vector2i(0, -10), Vector2i(10, 9), Vector2i(-11, 9)]
		for teil: String in tuerme.split("+", false):
			var id: String = teil.get_slice(":", 0) if ":" in teil else "watchtower"
			for i: int in int(teil.get_slice(":", 1)):
				for wunsch: Vector2i in wuensche:
					var ecke: Vector3i = _platz(id, Vector2i(lager.origin.x + 1, lager.origin.z + 1) + wunsch, 2)
					if not BuildMode.site_problem(ecke, Building.size_of(w._buildings_data[id]), v, wa).is_empty(): continue
					tl.append(_haus(id, ecke, v)); wuensche.erase(wunsch); break
		var ring: int = int(OS.get_environment("RING"))
		if ring > 0: _ringmauer(ring, Vector2i(o.x + 5, o.z - 2))
		var leute: Array = []
		for i: int in 5: leute.append(_put(w, v, "gatherer", _boden(lager.origin.x - 3.5 + 2.0 * i, lager.origin.z + 5.5) + Vector3(0.5, 0.1, 0.5)))
		if figur:
			_tabu(false); p.inventory.load_state({}); p.inventory.add("bow" if p.hero.class_id == "archer" else waffe, 1); p.inventory.add("arrow", 64)
			if ruestung != "":
				p.inventory.add(ruestung, 1)
				for k: int in p.inventory.size():
					if p.inventory.get_slot(k).get("item", "") == ruestung: p.inventory.swap_armor(k); break
			p.inventory.select(0); p.buffs = Buffs.new()
			var gelernt: Array = []
			for id: String in WAHL[p.hero.class_id]:
				if gelernt.size() < stufe - 1 and int(p.hero.get_techs()[id]["age"]) <= stufe: gelernt.append(id)
			p.hero.load_state({"xp": p.hero._config["levels"][stufe - 1], "learned": gelernt}); p._update_max_health(); p.health = p.max_health; p.abilities.refill(); p._protected_left = 0.0; p._interaction._charge = 9.0
			p._put_at(_boden(lager.origin.x + 1.5, lager.origin.z + 4.5) + Vector3(0, 0.2, 0))
		else: _tabu(true); p._put_at(_boden(o.x - richtung.x * 45.0, o.z - richtung.y * 45.0) + Vector3(0, 0.2, 0))
		var mein: Array = []
		for teil: String in eigene.split("+", false):
			for i: int in int(teil.get_slice(":", 1)): mein.append(_put(w, v, teil.get_slice(":", 0), _boden(lager.origin.x + 1.5 + richtung.x * 5.0 - richtung.y * (mein.size() - 2) * 1.5, lager.origin.z + 1.5 + richtung.y * 5.0 + richtung.x * (mein.size() - 2) * 1.5) + Vector3(0.5, 0.1, 0.5)))
		if ring > 0 and OS.get_environment("SCHUETZEN") != "": mein.append_array(_auf_die_mauer(int(OS.get_environment("SCHUETZEN"))))
		await _spiel(1.0)
		var fremd: Array = []; var n: int = 0
		for teil: String in truppe.split("+"):
			for i: int in int(teil.get_slice(":", 1)):
				var quer := Vector2(-richtung.y, richtung.x) * (n % 7 - 3) * 1.6; var ort: Vector2 = Vector2(o.x, o.z) + richtung * (38.0 + 2.0 * (n / 7)) + quer
				fremd.append(_put(w, e, teil.get_slice(":", 0), _boden(ort.x, ort.y) + Vector3(0.5, 0.1, 0.5))); n += 1
		var erstes: Node3D = Combat.nearest(v.buildings, ai.center, INF)
		ai.village.raid.assign(fremd); ai._raiding = true; ai._next_attack = INF
		for s: Villager in fremd: s.order_attack(erstes)
		var los: float = w._play_time; var gefallen: int = 0; var zuletzt: float = p.health; var verloren: float = 0.0
		var auf_figur: int = 0; var takte: int = 0; var haeuser: Array = v.buildings.duplicate(); var stand: Dictionary = {}; var haus_schaden: float = 0.0; var erster_schlag: float = -1.0; var beim_haus: Dictionary = {}
		for b: Building in haeuser: stand[b] = b.health
		while w._play_time - los < 120.0 and Combat.is_alive(lager) and fremd.any(func(u: Variant) -> bool: return Combat.is_alive(u)):
			await get_tree().physics_frame
			for b: Variant in haeuser:
				var jetzt: float = b.health if is_instance_valid(b) else 0.0
				if jetzt < stand[b]:
					haus_schaden += stand[b] - jetzt; stand[b] = jetzt
					if erster_schlag < 0.0: erster_schlag = w._play_time - los
			if figur:
				_bot(); verloren += maxf(0.0, zuletzt - p.health); zuletzt = p.health
				takte += 1; auf_figur += int(fremd.any(func(u: Variant) -> bool: return Combat.is_alive(u) and u.foe() == p))
				if p.untargetable and gefallen == 0: gefallen = roundi(w._play_time - los)
		for a: String in ["mine", "move_forward", "move_back", "jump"]: _set_key(a, false)
		var rest: int = fremd.filter(func(u: Variant) -> bool: return Combat.is_alive(u)).size()
		var anfangs: int = plaetze.size()
		if ring > 0: print("*   Mauer: %d von %d Blöcken fehlen, Tor %.0f von %.0f" % [_mauer.keys().filter(func(c: Vector3i) -> bool: return wa.block_at(c) != "rubble").size(), _mauer.size(), _tor.health if is_instance_valid(_tor) else 0.0, w._buildings_data["gate"]["health"]])
		print("*   erster Schlag auf ein Haus nach %.0f s, Schaden an Häusern und Türmen zusammen %.0f, Pfeile übrig %d" % [erster_schlag, haus_schaden, p.inventory.count("arrow")])
		return "%s nach %.0f s: Angreifer übrig %d von %d, Eigene übrig %d von %d, Lager %.0f %%, Türme %d von %d (%s), andere Häuser weg %d, Sammler tot %d von 5%s" % ["ABGEWEHRT" if rest == 0 else "LAGER WEG" if not Combat.is_alive(lager) else "LÄUFT NOCH", w._play_time - los, rest, fremd.size(), mein.filter(func(u: Variant) -> bool: return Combat.is_alive(u)).size(), mein.size(),
			100.0 * lager.health / lager.max_health if is_instance_valid(lager) else 0.0, tl.filter(func(t: Variant) -> bool: return Combat.is_alive(t)).size(), tl.size(), " ".join(tl.map(func(t: Variant) -> String: return "%.0f" % t.health if is_instance_valid(t) else "0")),
			anfangs - v.buildings.filter(func(b: Building) -> bool: return not b in tl and b != _tor).size(), 5 - leute.filter(func(u: Variant) -> bool: return Combat.is_alive(u)).size(), (", ein Angreifer ging %d %% der Zeit auf die Figur los, Figur %.0f von %.0f Leben, verlor %.0f%s" % [roundi(100.0 * auf_figur / maxf(1.0, takte)), p.health, p.max_health, verloren, ", besiegt nach %d s" % gefallen if gefallen > 0 else ""]) if figur else ""]
	func teil() -> void:
		seed(7); if karte.active: await _key(KEY_TAB); await _f(5)
		w._reported = "lost"; ai.set_process(true); Input.mouse_mode = Input.MOUSE_MODE_CAPTURED; print("* Maus gefangen: ", Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
		while not ai._started: await _f(5)
		ai._plan.clear(); ai._attack["guard"] = 0; ai._leader = {}; o = Vector3i(p.global_position.floor()); richtung = Vector2(ai.center.x - o.x, ai.center.z - o.z).normalized()
		for eintrag: Array in [["storehouse", 6, -6], ["hut", -7, -8], ["hut", -8, 2], ["study", 14, -10], ["barracks", 14, 2]]: plaetze.append([eintrag[0], _platz(eintrag[0], Vector2i(o.x + eintrag[1], o.z + eintrag[2]), 3)])
		print("* Plätze ", plaetze, ", Gegner in Richtung ", richtung)
		var laeufe: int = int(OS.get_environment("LAEUFE")) if OS.get_environment("LAEUFE") != "" else 3
		for fall: String in OS.get_environment("FAELLE").split(" "):
			var teile: PackedStringArray = fall.split(";")
			for i: int in laeufe: print("* %s | %s | %s" % [p.hero.class_id, fall, await _lauf(teile[0], teile[1], teile[2] == "1", teile[3], int(teile[4]), teile[5], teile[6])])
		print("* --- Angriff fertig")
class Driver extends Grund:
	func run() -> void:
		var kl: String = OS.get_environment("KLASSE")
		await _anfang("Normal", kl if kl != "" else "Krieger"); await _settled(200.0); print("* Geladen nach %d s" % (Time.get_ticks_msec() / 1000))
		var alt: Node = self
		for name: String in OS.get_environment("TEILE").split(" "):
			var t: Grund = {"angriff": Angriff}[name].new(); add_child(t); t._erbe(alt); await t.teil(); _erbe(t)
			print("* === ", name, " fertig nach %d s" % (Time.get_ticks_msec() / 1000)); t.queue_free()
		print("= FERTIG"); get_tree().quit(0)
