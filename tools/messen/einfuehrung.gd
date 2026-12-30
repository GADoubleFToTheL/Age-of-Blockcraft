class Driver extends "res://_schau/helfer.gd":
	## Testlauf der Einführung: ein Neuling, der nur den Kasten „Nächster Schritt“ liest. Wann hat er Lager, erste Forschung und Kaserne?
	## Er denkt bei jedem neuen Schritt 20 Sekunden nach und tut dann nur, was dasteht: Er kennt nur Tasten, die schon einmal im Kasten
	## standen, klickt an, was der Text nennt, und holt selbst, was die unterste Zeile als fehlend nennt. Wege springt er, wartet dafür
	## aber je 5 Blöcke eine Sekunde. Hängt er länger als STUR Sekunden an einem Schritt, ist die Einführung dort nicht zu verstehen.
	## Umgebung: MODUS (Vorgabe Normal), KLASSE (Krieger), STUFE (Mittel), DENKT (20), STUR (420), DAUER (Spielsekunden, Vorgabe 1500).
	## Aufruf: EXTRA="--rendering-method dummy --fixed-fps 60 --disable-render-loop" tools/schauen.sh einfuehrung tools/messen/einfuehrung.gd 900
	const KLICK: float = 1.0  ## Sekunden je Mausklick
	const TEMPO: float = 5.0  ## Blöcke je Sekunde
	var w: Node
	var wa: WorldAccess
	var p: Player
	var hud: Hud
	var card: GuideCard
	var _merkt: float = 0.0  ## wann die letzte Zwischenmeldung kam
	var _gelernt: Dictionary = {}  ## Eingabe -> Taste, sobald sie einmal im Kasten stand

	func _env(name: String, sonst: String) -> String:
		return OS.get_environment(name) if OS.get_environment(name) != "" else sonst

	func _zeit() -> float:
		return w._play_time

	func _uhr(t: float) -> String:
		return "%d:%02d" % [int(t) / 60, int(t) % 60]

	func _warte(sekunden: float) -> void:
		var bis: float = _zeit() + sekunden
		while _zeit() < bis:
			await _f(1)
			if _zeit() - _merkt >= 60.0:
				_merkt = _zeit()
				print("~  %s  %s %s | %s | Leben %d | Vorrat %s | Rucksack %s" % [_uhr(_merkt), card._number.text, card._name.text, card._status.text, p.health,
					w._village.stock, _rucksack()])

	func _rucksack() -> Dictionary:
		var alles: Dictionary = {}
		for i: int in p.inventory.size():
			var feld: Dictionary = p.inventory.get_slot(i)
			if not feld.is_empty(): alles[feld["item"]] = int(alles.get(feld["item"], 0)) + int(feld.get("count", 1))
		return alles

	# --- Lesen ---
	func _name() -> String:
		return card._name.text if is_instance_valid(card) and card.visible and card._text.text != card._guide.data["done"] else ""

	func _stand() -> String:
		return card._status.text if is_instance_valid(card) and card.visible else ""

	## Merkt sich die Tasten, die im Text in eckigen Klammern stehen.
	func _lies(text: String) -> void:
		for fund: RegExMatch in RegEx.create_from_string("\\[([^\\]]+)\\]").search_all(text):
			for action: String in Controls.actions():
				if InputMap.has_action(action) and Controls.name_of(Controls.code_of(action)) == fund.get_string(1):
					_gelernt[action] = InputMap.action_get_events(action)[0]

	func _taste(action: String) -> InputEvent:
		if not _gelernt.has(action):
			print("= FEHLER: Die Taste für „%s“ stand noch nie im Kasten" % Controls.actions()[action]["name"]); get_tree().quit(1)
			return InputMap.action_get_events(action)[0]
		return _gelernt[action]

	# --- Drücken und Klicken ---
	func _druecke(taste: InputEvent, unten: bool) -> void:
		var e: InputEvent = taste.duplicate()
		e.set("pressed", unten)
		if e is InputEventMouseButton:
			e.position = get_viewport().get_visible_rect().size / 2.0
		Input.parse_input_event(e)
		await _f(2)

	func _tippe(taste: InputEvent) -> void:
		await _druecke(taste, true); await _druecke(taste, false); await _warte(KLICK)

	func _zeige(punkt: Vector2) -> Vector2:
		var auf: Vector2 = get_tree().root.get_final_transform() * punkt
		Input.warp_mouse(auf); await _f(3)
		return auf

	func _klicke(punkt: Vector2, knopf: int = MOUSE_BUTTON_LEFT) -> void:
		var auf: Vector2 = await _zeige(punkt)
		for unten: bool in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = knopf; e.pressed = unten; e.position = auf; e.global_position = auf
			Input.parse_input_event(e); await _f(2)
		await _warte(KLICK)

	func _mitte(c: Control) -> Vector2:
		return c.get_global_rect().get_center()

	## Klickt einen sichtbaren Knopf an, auf dem dieser Text steht; false = keiner da oder er ist gesperrt.
	func _knopf(text: String) -> bool:
		for b: Button in hud.find_children("*", "Button", true, false):
			if b.is_visible_in_tree() and (b.title.text if b is PictureButton else b.text).begins_with(text) and not b.disabled:
				await _klicke(_mitte(b)); return true
		return false

	# --- Gehen und Schauen ---
	func _schau(ziel: Vector3) -> void:
		var d: Vector3 = ziel - p._head.global_position
		p.rotation.y = atan2(-d.x, -d.z)
		p._head.rotation.x = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -1.55, 1.55)
		p._place_head()

	func _geh(ort: Vector3) -> void:
		await _warte(p.global_position.distance_to(ort) / TEMPO)
		p._put_at(ort + Vector3.UP * 0.05); p.velocity = Vector3.ZERO
		await _f(10)

	## Ein freier Platz, von dem aus die Mitte dieses Kastens (Block oder Gebäude) zu sehen ist: so nah wie möglich an der Figur.
	func _platz_vor(kasten: AABB, weit: Array) -> Vector3:
		var punkt: Vector3 = kasten.get_center()
		var beste := Vector3.INF
		for r: float in weit:
			for i: int in 12:
				var x: int = floori(punkt.x + cos(TAU * i / 12.0) * r); var z: int = floori(punkt.z + sin(TAU * i / 12.0) * r)
				var y: int = wa.ground_y(x, z, floori(punkt.y) + 4, 12)
				var ort := Vector3(x + 0.5, y, z + 0.5)
				if y < -999 or wa.is_solid(Vector3i(x, y, z)) or wa.is_solid(Vector3i(x, y + 1, z)): continue
				if w._village.all_buildings().any(func(b: Building) -> bool: return b.get_aim_aabb().grow(0.6).has_point(ort + Vector3.UP * 0.5)): continue
				var auge: Vector3 = ort + Vector3.UP * p._eye_height
				if auge.distance_to(punkt) > 9.0: continue
				var hit: VoxelRaycastResult = wa.raycast(auge, auge.direction_to(punkt), auge.distance_to(punkt))
				if hit != null and not kasten.has_point(Vector3(hit.position) + Vector3.ONE * 0.5) and (wa.block_at(hit.position) == "log" or not wa.blocks[wa.block_at(hit.position)].get("plant", false)) \
						and auge.distance_to(kasten.intersects_ray(auge, auge.direction_to(punkt))) > hit.distance: continue
				if ort.distance_to(p.global_position) < beste.distance_to(p.global_position): beste = ort
		return beste

	# --- Sammeln ---
	## Der nächste Stamm, an den man sich stellen kann: alle seine Blöcke, von unten nach oben.
	func _baum() -> Array[Vector3i]:
		var log: int = wa._library.get_model_index_from_resource_name("log"); var hier := Vector3i(p.global_position.floor()); var fuesse: Array[Vector3i] = []
		for x: int in range(-40, 41):
			for z: int in range(-40, 41):
				for y: int in range(-12, 13):
					var c: Vector3i = hier + Vector3i(x, y, z)
					if wa._tool.get_voxel(c) == log and wa.is_ground(c + Vector3i.DOWN): fuesse.append(c)
		fuesse.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return (a - hier).length_squared() < (b - hier).length_squared())
		for fuss: Vector3i in fuesse:
			if _platz_vor(AABB(fuss, Vector3.ONE), [2.0, 3.0]) == Vector3.INF: continue
			var stamm: Array[Vector3i] = []
			while wa._tool.get_voxel(fuss) == log: stamm.append(fuss); fuss += Vector3i.UP
			return stamm
		return []

	## Hackt an Bäumen, bis genug da ist. genug: fragt nach jedem Block.
	func _holz(genug: Callable) -> void:
		var stamm: Array[Vector3i] = _baum()
		if stamm.is_empty(): print("= FEHLER: kein Baum in der Nähe"); await _warte(20.0); return
		await _geh(_platz_vor(AABB(stamm[0], Vector3.ONE), [2.0, 3.0]))
		await _druecke(_taste("mine"), true)
		for c: Vector3i in stamm:
			var bis: float = _zeit() + 12.0
			while wa.block_at(c) == "log" and _zeit() < bis:
				_schau(Vector3(c) + Vector3.ONE * 0.5); await _warte(0.05)
			if genug.call(): break
		await _druecke(_taste("mine"), false)

	## Gräbt schräg nach unten, ohne selbst in das Loch zu fallen, und dreht sich weiter, sobald er nichts mehr erreicht.
	func _stein(genug: Callable) -> void:
		for i: int in 18:
			p._head.rotation.x = deg_to_rad(-58.0); p.rotation.y += deg_to_rad(20.0); p._place_head(); await _f(2)
			var hit: VoxelRaycastResult = p._interaction.pointed_voxel()
			if hit == null or p._interaction.pointed_thing(hit) != null: continue
			await _druecke(_taste("mine"), true)
			var ohne: float = 0.0
			while ohne < 0.5 and not genug.call():
				await _warte(0.1)
				ohne = 0.0 if p._interaction.pointed_voxel() != null and p._interaction.pointed_thing(p._interaction.pointed_voxel()) == null else ohne + 0.1
			await _druecke(_taste("mine"), false)
			if genug.call(): return

	## „Es fehlen: 28 Holz, 4 Stein“: holt es selbst. Ohne Spitzhacke kann er keinen Stein holen, dann wartet er auf seine Leute.
	func _hole_was_fehlt() -> void:
		await _zur_figur()
		var fehlt: String = _stand(); var name: String = card._name.text
		var genug := func(stoff: String) -> bool: return not _stand().contains(stoff) or card._name.text != name
		if fehlt.contains("Holz"):
			await _holz(genug.bind("Holz"))
		elif fehlt.contains("Stein") and _waehle("wood_pickaxe"):
			await _stein(genug.bind("Stein"))
		else:
			await _warte(5.0)

	## Dreht am Mausrad, bis die Spitzhacke in der Hand ist.
	func _waehle(id: String) -> bool:
		if p.inventory.count(id) == 0: return false
		for i: int in p.inventory.hotbar_size:
			if p.inventory.get_selected().get("item", "") == id: return true
			var e := _taste("hotbar_next").duplicate() as InputEventMouseButton
			for unten: bool in [true, false]: e.pressed = unten; Input.parse_input_event(e.duplicate())
			Input.flush_buffered_events()
		return p.inventory.get_selected().get("item", "") == id

	# --- Fenster und Karte ---
	func _zur_figur() -> void:
		if p._window != null: await _tippe(_taste("release_mouse"))  # Esc schließt jedes Fenster
		if p._map_view.active: await _tippe(_taste("map_view"))

	func _zur_karte() -> void:
		if p._window != null: await _tippe(_taste("release_mouse"))
		if not p._map_view.active: await _tippe(_taste("map_view"))

	## Klickt unten auf den Reiter und das Gebäude und dann auf den ersten Fleck, an dem der Kasten grün ist, von der Bildmitte nach außen.
	func _baue_auf_der_karte(gebaeude: String) -> bool:
		await _zur_karte(); await _warte(1.0)
		for data: Dictionary in w._buildings_data.values():
			if data["name"] == gebaeude: await _knopf(data["group"])  # der einzige Reiter ist nicht zu sehen
		if not await _knopf(gebaeude): print("* Kein Knopf für ", gebaeude); return false
		var mitte: Vector2 = get_viewport().get_visible_rect().size / 2.0
		for r: int in range(0, 7):
			for i: int in maxi(1, r * 6):
				await _zeige(mitte + Vector2.from_angle(TAU * i / maxf(1.0, r * 6.0)) * r * 45.0)
				if p._build_mode._problem.is_empty() and p._build_mode._ghost.visible:
					await _klicke(mitte + Vector2.from_angle(TAU * i / maxf(1.0, r * 6.0)) * r * 45.0)
					if not p._build_mode.active: return true
		print("* Kein Platz: ", p._build_mode._problem)
		p._build_mode.set_active(false)
		return false

	# --- Die Schritte: was ein Leser aus dem Text macht ---
	func _tu(name: String) -> void:
		if name.contains("Holz hacken") or name.contains("Holz sammeln"):
			await _holz(func() -> bool: return _name() != name)
		elif name == "Lager bauen":
			await _lager()
		elif name.contains("Bretter"):
			await _bretter()
		elif name.contains("Spitzhacke"):
			await _spitzhacke()
		elif name.contains("bauen"):  # Werkbank, Denkerhütte, Kaserne, Hütte: auf der Karte
			if _stand().begins_with("Es fehlen"): await _hole_was_fehlt()
			elif _stand().begins_with("Im Bau"): await _warte(2.0)
			elif await _baue_auf_der_karte(name.trim_suffix(" bauen")): await _warte(3.0)
		elif name.contains("erforschen"):
			if _stand().begins_with("Es fehlen"): await _hole_was_fehlt(); return
			if p._window != hud.research_tree:
				await _zur_figur(); await _tippe(_taste("research"))
			if not await _knopf(name.trim_suffix(" erforschen")): await _warte(2.0)
		elif name.contains("Soldaten"):
			await _soldat()

	func _lager() -> void:
		if not _stand().begins_with("Im Bau"):
			if _stand().begins_with("Es fehlen"): await _hole_was_fehlt(); return
			await _tippe(_taste("build"))
			for i: int in 36:  # umschauen, bis der Kasten grün ist
				p._head.rotation.x = deg_to_rad([-20.0, -28.0, -14.0][i / 12]); p.rotation.y += TAU / 12.0; p._place_head(); await _warte(0.5)
				if p._build_mode._problem.is_empty() and p._build_mode._ghost.visible: break
			if not p._build_mode._problem.is_empty():
				print("* Lager: ", p._build_mode._problem); await _tippe(_taste("build")); return
			await _tippe(_taste("mine"))
		var site: Building = w._village.buildings.back() if not w._village.buildings.is_empty() else null
		if site == null or site.is_finished(): return
		if p.global_position.distance_to(site.get_aabb().get_center()) > 8.0: await _geh(_platz_vor(site.get_aabb(), [4.0, 5.0, 6.0]))
		_schau(site.get_aabb().get_center())
		await _druecke(_taste("mine"), true)
		var bis: float = _zeit() + 40.0
		while not site.is_finished() and _zeit() < bis: await _warte(0.2)
		await _druecke(_taste("mine"), false)

	func _feld(item: String) -> ItemSlot:
		for i: int in p.inventory.size():
			if p.inventory.get_slot(i).get("item", "") == item: return hud.inventory_window._slots[i]
		return null

	func _leeres_feld() -> ItemSlot:
		for i: int in p.inventory.size():
			if p.inventory.get_slot(i).is_empty(): return hud.inventory_window._slots[i]
		return null

	func _bretter() -> void:
		if p.inventory.count("wood") == 0:  # alles Holz liegt im Dorf-Vorrat oder ist verbaut: noch einen Baum fällen
			await _zur_figur()
			await _holz(func() -> bool: return p.inventory.count("wood") >= 4); return
		if p._window == null: await _zur_figur(); await _tippe(_taste("inventory"))
		await _klicke(_mitte(_feld("wood")))
		await _klicke(_mitte(hud.inventory_window._grid_slots[0]))
		var name: String = card._name.text
		for i: int in 8:
			await _klicke(_mitte(hud.inventory_window._result_slot))
			if _name() != name or p.inventory.grid[0].is_empty(): break
		if _name() == name: await _tippe(_taste("inventory"))  # zu wenig Holz: Fenster zu und von vorn

	## Klickt das Rezept an und legt es, wie es dann blass im Raster steht: je Feld ein Stück mit der rechten Maustaste (steht unten im Fenster).
	func _lege(rezept: String, felder: Dictionary) -> void:
		var fenster: InventoryWindow = hud.inventory_window
		await _klicke(_mitte(fenster._tabs[fenster._recipes[rezept]["group"]]))
		await _klicke(_mitte(fenster._tiles[rezept]))
		for item: String in felder:
			if _feld(item) == null: print("* Für %s fehlt %s" % [rezept, item]); return
			await _klicke(_mitte(_feld(item)))
			for feld: int in felder[item]: await _klicke(_mitte(fenster._grid_slots[feld]), MOUSE_BUTTON_RIGHT)
			if not p.inventory.hand.is_empty(): await _klicke(_mitte(_leeres_feld()))  # Rest zurücklegen
		await _klicke(_mitte(fenster._result_slot))
		if not p.inventory.hand.is_empty(): await _klicke(_mitte(_leeres_feld()))

	func _an_gebaeude(id: String) -> bool:
		await _zur_figur()
		for b: Building in w._village.buildings:
			if b.building_id != id or not b.is_finished(): continue
			var ort: Vector3 = _platz_vor(b.get_aim_aabb(), [2.0, 3.0, 4.0, 5.0])
			if ort == Vector3.INF: print("* Kein Platz vor ", id); return false
			await _geh(ort); _schau(b.get_aim_aabb().get_center()); await _f(5)
			await _tippe(_taste("interact"))
			if p._window == null: print("* %s ging nicht auf: im Fadenkreuz %s, Figur bei %s, Haus %s" % [id, p._interaction.usable_building, p.global_position, b.get_aim_aabb()])
			return p._window != null
		return false

	func _spitzhacke() -> void:
		if not await _an_gebaeude("workbench"): await _warte(5.0); return
		if p.inventory.count("stick") < 2: await _lege("stick", {"planks": [0]})
		await _lege("wood_pickaxe", {"planks": [1, 3, 5], "stick": [4, 7]})

	## Klickt in der Karte auf das Dach der Kaserne und in ihrem Fenster auf den Keulenkämpfer.
	func _soldat() -> void:
		if _stand().begins_with("In Ausbildung"): await _warte(2.0); return
		if _stand().begins_with("Es fehlen"): await _hole_was_fehlt(); return
		if not card._text.text.contains("Keulenkämpfer"): await _warte(5.0); return
		await _zur_karte(); await _warte(1.0)
		for b: Building in w._village.buildings:
			if b.building_id != "barracks" or not b.is_finished(): continue
			var haus: AABB = b.get_aim_aabb()
			var dach: Vector2 = get_viewport().get_camera_3d().unproject_position(haus.get_center() + Vector3.UP * haus.size.y * 0.4)
			if not get_viewport().get_visible_rect().has_point(dach) or hud._build_board.get_global_rect().has_point(dach):  # nicht zu sehen: Er schiebt die Karte hin
				p._map_view.global_position = Vector3(haus.get_center().x, p._map_view.global_position.y, haus.get_center().z); await _warte(2.0)
				dach = get_viewport().get_camera_3d().unproject_position(haus.get_center() + Vector3.UP * haus.size.y * 0.4)
			await _klicke(dach)
			if p._window != hud.train_window: print("* Die Kaserne ging nicht auf: geklickt bei %s auf %s" % [dach, get_viewport().gui_get_hovered_control()]); continue
			await _klicke(_mitte(hud.train_window.get_button("clubman")))
		await _warte(1.0)

	func run() -> void:
		OS.set_environment("STUFE", _env("STUFE", "Mittel"))
		w = await _start(_env("MODUS", "Normal"), _env("KLASSE", "Krieger"))
		GameSession.slot = 0; w._autosave_seconds = 0.0
		get_tree().root.disable_3d = true
		wa = w._world_access; p = w._player; hud = p.get_node("HUD"); card = hud.find_children("*", "GuideCard", true, false)[0]
		var denkt: float = float(_env("DENKT", "20")); var stur: float = float(_env("STUR", "420")); var dauer: float = float(_env("DAUER", "1500"))
		print("= %s, %s, Stufe %s: los bei %s, im Kasten steht „%s“" % [_env("MODUS", "Normal"), _env("KLASSE", "Krieger"), GameSession.difficulty_id, _uhr(_zeit()), card._name.text])
		var zuletzt: String = ""; var seit: float = _zeit(); var fertig: Dictionary = {}
		var gebaut := func(id: String) -> bool: return w._village.buildings.any(func(b: Building) -> bool: return b.building_id == id and b.is_finished())
		while _zeit() < dauer:
			if not is_instance_valid(card) or card.is_queued_for_deletion(): break
			var name: String = _name()
			if name.is_empty() and p._window != null and not card.visible:  # hinter dem Fenster ist er weg: Fenster zu, um weiterzulesen
				await _warte(2.0); await _tippe(_taste("release_mouse"))
			elif name.is_empty() or name.begins_with("Dein Dorf"): await _warte(0.5)
			elif name != zuletzt:
				print("= %s  %s %s | %s | %s" % [_uhr(_zeit()), card._number.text, name, card._text.text, card._status.text])
				zuletzt = name; seit = _zeit(); _lies(card._text.text); await _warte(denkt)
			elif _zeit() - seit > stur:
				print("= HÄNGT bei „%s“ seit %d s: %s" % [name, _zeit() - seit, _stand()]); get_tree().quit(1); return
			else:
				await _tu(name); await _warte(0.2)
			for was: Array in [["Lager", gebaut.call("storehouse")], ["Forschung", w._village.research.researched.has("stone_tools")], ["Kaserne", gebaut.call("barracks")],
					["Soldat", w._village.research.reached.has("first_soldier")], ["Hütte", gebaut.call("hut")]]:
				if was[1] and not fertig.has(was[0]): fertig[was[0]] = _uhr(_zeit())
		print("= Fertig nach: %s | Kasten weg nach %s: %s" % [", ".join(fertig.keys().map(func(k: String) -> String: return "%s %s" % [k, fertig[k]])), _uhr(_zeit()), not is_instance_valid(card)])
		get_tree().quit(0)
