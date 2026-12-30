class Driver extends "res://_schau/film.gd":
	## Die acht Bilder der Spielmodi und Schwierigkeitsgrade: echte Szenen, im laufenden Spiel gestellt und fotografiert (Welt 21). Gestartet wird es
	## von karten.py, das die Fotos auch verkleinert und abrundet. BILDER="easy fast" macht nur diese.
	## Plätze zählen vom Auge der Kamera aus: voraus und nach rechts, in Blöcken. Blick 0 schaut in die Kamera, 90 zum linken Bildrand.
	var cam: Camera3D
	var foe: Village
	var von: Vector2  ## hier steht die Kamera (x, z) …
	var az: float  ## … und dahin schaut sie: Grad von Norden über Osten
	var da: Array[Node] = []  ## die Leute im Bild
	var haeuser: Array[Building] = []  ## die Häuser an diesem Ort

	func _bereit() -> void:
		await los("Endlose Welt, friedlich")
		for layer: Node in get_tree().root.find_children("*", "CanvasLayer", true, false): layer.visible = false
		p.set_physics_process(false); p.visible = false; p._sway.visible = false; p._interaction.process_mode = Node.PROCESS_MODE_DISABLED; p._interaction._cursor.visible = false
		var wahl: Dictionary = GameData.load_json(GameData.SETTINGS_PATH); wahl["graphics"].merge({"view_distance": 128, "ssao": true, "glow": true}, true); w._apply_options(wahl)
		cam = Camera3D.new(); cam.far = 600.0; w.add_child(cam); cam.current = true
		GameSession.nation = "boar"; var data: Dictionary = GameData.load_game(GameData.AI_PATH)
		foe = w._new_village(GameData.load_game(GameData.SETTINGS_PATH), GameData.load_game(GameData.ITEMS_PATH))
		Effects._node = null  # keine Brösel und Blätter in der Luft, wo gerade umgebaut wurde
		foe.is_foe = true; foe.name = data["name"]; foe.unit_limit = 99; foe.cloth = Color.html(data["cloth"]); foe.nation = data
	func ort(d: float, s: float) -> Vector2:
		var a: float = deg_to_rad(az); return von + Vector2(sin(a), -cos(a)) * d + Vector2(cos(a), sin(a)) * s
	func fuss(at: Vector2) -> Vector3: return Vector3(at.x, wa.ground_y(floori(at.x), floori(at.y), 60, 120), at.y)
	## Der nächste Ort: Kamera, Blick, und warten, bis die Landschaft steht. Die Häuser vom letzten Ort kommen weg
	func platz_da(x: float, z: float, richtung: float) -> void:
		for b: Building in haeuser: b.village.buildings.erase(b); b.free()
		haeuser.clear(); von = Vector2(x, z); az = richtung; var mitte_: Vector2 = ort(14.0, 0.0)
		p.global_position = Vector3(mitte_.x, wa.generator.get_height(floori(mitte_.x), floori(mitte_.y)) + 3.0, mitte_.y); p.reset_physics_interpolation()
		cam.global_position = p.global_position
		for i: int in 900:
			await _f(3); get_tree().root.disable_3d = true  # gezeichnet wird nur für die Fotos, das Ladebild schaltet es wieder ein
			if wa.is_area_loaded(AABB(p.global_position - Vector3(40, 24, 40), Vector3(80, 60, 80))): break
		await _settled(300.0)
	## Ebnet den Boden zwischen zwei Ecken auf die Höhe y, wie man es vor einem Bau täte
	func ebne(von_: Vector2i, bis: Vector2i, y: int) -> void:
		faelle(von_, bis)
		for x: int in range(von_.x, bis.x + 1):
			for z: int in range(von_.y, bis.y + 1):
				for h: int in range(y + 1, y + 9):
					if wa.block_at(Vector3i(x, h, z)) != "": wa.remove(Vector3i(x, h, z))
				for h: int in range(y - 3, y): if not wa.is_solid(Vector3i(x, h, z)): wa.set_block(Vector3i(x, h, z), "dirt")
				if wa.block_at(Vector3i(x, y, z)) != "grass": wa.set_block(Vector3i(x, y, z), "grass")
	func mauer(von_: Vector2i, bis: Vector2i, y: int, hoch: int, block: String) -> void:
		for x: int in range(von_.x, bis.x + 1):
			for z: int in range(von_.y, bis.y + 1):
				for h: int in hoch: wa.set_block(Vector3i(x, y + h, z), block)
	func pflanzen(liste: Array) -> void:
		for eine: Array in liste: wa.set_block(Vector3i(fuss(ort(eine[1], eine[2])).floor()), eine[0])
	func mensch(id: String, dorf: Village, d: float, s: float, blick_: float, haltung: String, sekunde: float = 0.0, teile: Dictionary = {}) -> Villager:
		var unit: Villager = _put(w, dorf, id, fuss(ort(d, s))); unit.process_mode = Node.PROCESS_MODE_DISABLED; unit._health_bar.visible = false
		unit.rotation.y = -deg_to_rad(az + 180.0 + blick_); var a: AnimationPlayer = unit._figure._animations; a.play(haltung, 0.0); a.seek(minf(sekunde, a.current_animation_length), true)
		for teil: String in teile: (unit._figure.find_child(teil, true, false) as Node3D).rotation_degrees += teile[teil]
		for mesh: MeshInstance3D in unit.find_children("*", "MeshInstance3D", true, false): mesh.lod_bias = 8.0
		unit.reset_physics_interpolation(); da.append(unit); return unit
	func leer() -> void:
		for unit: Villager in da: unit.village.units.erase(unit); unit.free()
		da.clear()
	func haus_hin(id: String, dorf: Village, x: int, y: int, z: int, dreh_: int = 0, fertig: float = 1.0) -> Building:
		var data: Dictionary = w._buildings_data[id].duplicate(); data.erase("cost"); data.erase("spawns")
		var b: Building = BuildMode.place(id, data, Vector3i(x, y, z), dorf, null, wa, w.get_node("Buildings"), true, dreh_); b.add_work(b.build_time() * fertig); haeuser.append(b); return b
	func foto_von(name_: String, hoch: float, nick: float, fov: float, unscharf: float = 0.0, warm: int = 3) -> void:
		var boden: Vector3 = fuss(von); cam.position = boden + Vector3.UP * hoch; cam.rotation_degrees = Vector3(nick, -az, 0.0); cam.fov = fov
		cam.attributes = null
		if unscharf > 0.0:
			var linse := CameraAttributesPractical.new(); linse.dof_blur_far_enabled = true; linse.dof_blur_far_distance = unscharf; linse.dof_blur_far_transition = unscharf; linse.dof_blur_amount = 0.05; cam.attributes = linse
		await _settled(120.0); get_tree().root.disable_3d = false; await _f(warm); _photo(1).save_png("res://%s.png" % name_); get_tree().root.disable_3d = true; print("* Foto ", name_)

	## Trampelpfad von hier nach da, wie ihn viele Schritte austreten
	func pfad(a: Vector2, b: Vector2, breit: float = 0.9) -> void:
		for i: int in int(a.distance_to(b) * 3.0) + 1:
			var m: Vector2 = a.move_toward(b, i / 3.0)
			for x: int in range(-2, 3):
				for z: int in range(-2, 3):
					var c := Vector2i(floori(m.x) + x, floori(m.y) + z); var weit: float = (Vector2(c) + Vector2(0.5, 0.5)).distance_to(m)
					w._worn._trails[c] = maxf(w._worn._trails.get(c, 0.0), clampf(1.0 - (weit - breit) / 1.2, 0.0, 0.95)); w._worn._paint(c)
		w._worn._dirty = true
	## Fackel in die Faust: Modell und Licht wie auf dem Boden, aber ohne die Steine am Fuß. Das Licht rückt ein Stück zur Kamera, sonst bleibt der Stiel schwarz
	func fackel(unit: Villager, arm_: String = "arm-left", griff: float = 0.45) -> void:
		var block: Dictionary = wa.blocks["torch"]; var stab: Node3D = Models.open(BlockLibrary.TILE_DIR + block["model"] + ".glb")
		var bild: MeshInstance3D = stab.find_children("*", "MeshInstance3D", true, false)[0]; var ohne_steine := ArrayMesh.new()
		for flaeche: int in bild.mesh.get_surface_count():
			var teile: Array = bild.mesh.surface_get_arrays(flaeche); var punkte: PackedVector3Array = teile[Mesh.ARRAY_VERTEX]; var alle: PackedInt32Array = teile[Mesh.ARRAY_INDEX]; var bleibt: PackedInt32Array = []
			for i: int in range(0, alle.size(), 3):
				if maxf(punkte[alle[i]].y, maxf(punkte[alle[i + 1]].y, punkte[alle[i + 2]].y)) > 0.2: bleibt.append_array(alle.slice(i, i + 3))
			teile[Mesh.ARRAY_INDEX] = bleibt; ohne_steine.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, teile)
		bild.mesh = ohne_steine; unit.add_child(stab)
		var faust: Vector3 = unit.to_local((unit._figure.find_child(arm_, true, false) as Node3D).to_global(Vector3(0.21 if arm_ == "arm-left" else -0.21, -0.87, 0.0)))
		var schraeg := Basis(Vector3.RIGHT, deg_to_rad(-12.0)); stab.transform = Transform3D(schraeg, faust - schraeg * Vector3(0.5, griff, 0.5))
		var licht: OmniLight3D = Lights.create(block["light"]); stab.add_child(licht); var flamme: Vector3 = stab.to_global(Vector3(0.5, 1.0, 0.5)); licht.global_position = flamme.move_toward(Vector3(von.x, flamme.y, von.y), 0.4)
	## Himmel: Wolken schieben (0 bis 1 = einmal ganz durchgezogen), Mond an diese Stelle (Grad von Norden über Osten, Grad hoch)
	func himmel(zeit_: float, zug: float, mond: Vector2 = Vector2(150, 45)) -> void:
		w._daylight._data["moon"] = [mond.x, mond.y]; (w._environment.sky.sky_material as ShaderMaterial).set_shader_parameter("moon", Daylight.direction(mond))
		w._daylight._sky_step = -1; w._daylight.hold(zeit_); await _f(1); RenderingServer.global_shader_parameter_set("cloud_drift", Vector2(zug, 0.0))
	## Das eigene Tor mit einem Stück Mauer, dreimal derselbe Blick
	func tor_bauen() -> void:
		await platz_da(-90.5, 20.5, 28.0); var y: int = int(fuss(ort(5.0, 0.9)).y) - 1; var tor: Vector2 = ort(12.5, -3.9); var x: int = floori(tor.x) - 2; var z: int = floori(tor.y)
		ebne(Vector2i(x - 12, z - 9), Vector2i(x + 10, floori(von.y) + 2), y)
		mauer(Vector2i(x + 4, z), Vector2i(x + 5, z), y + 1, 4, "rubble"); mauer(Vector2i(x + 5, z - 8), Vector2i(x + 5, z - 1), y + 1, 4, "rubble"); haus_hin("gate", v, x, y + 1, z)
		faelle(Vector2i(-132, 4), Vector2i(-92, 46)); az = 26.0  # im Westen frei: Die Abendsonne soll das Tor treffen
		pfad(ort(12.0, -3.9), ort(6.0, 0.5)); pfad(ort(6.0, 0.5), ort(0.0, 2.2))
		pflanzen([["flower_white", 9.6, -3.3], ["flower_white", 8.6, -2.6], ["flower_blue", 8.9, -4.2], ["flower_red", 6.0, -2.5], ["flower_red", 5.4, -1.9], ["tall_grass", 5.2, -2.6], ["tall_grass", 11.3, 0.9], ["flower_white", 8.6, 3.6], ["tall_grass", 9.4, 2.9]])

	const SCHRITT: Dictionary = {"leg-left": Vector3(-14, 0, 0), "leg-right": Vector3(12, 0, 0)}
	const HOCH: Dictionary = {"arm-left": Vector3(-150, 0, 20)}  ## die Fackel über dem Kopf
	## Leicht: heller Tag, ein einzelner Keulenkämpfer
	func easy() -> void:
		mensch("clubman", foe, 4.9, 1.0, 42.0, "holding-right", 0.0, SCHRITT)
		await himmel(0.55, 0.41); await foto_von("easy", 1.1, 2.7, 34.0, 16.0)
	## Mittel: Abendsonne, derselbe Mann mit zwei anderen
	func medium() -> void:
		mensch("clubman", foe, 4.9, 0.75, 42.0, "holding-right", 0.0, SCHRITT); mensch("archer", foe, 7.0, -1.05, 40.0, "walk", 0.45); mensch("spearman", foe, 6.5, 2.45, 34.0, "holding-right", 0.0, {"leg-left": Vector3(14, 0, 0), "leg-right": Vector3(-16, 0, 0)})
		await himmel(0.665, 0.59); await foto_von("medium", 1.1, 2.7, 34.0, 16.0)
	## Schwer: Mondnacht, der ganze Trupp mit Anführer
	func hard() -> void:
		for at: Vector2 in [ort(10.5, -1.7), ort(10.2, -5.7)]: wa.set_block(Vector3i(fuss(at).floor()), "torch")  # hinter den Leuten und neben dem Bild: Sonst liegt das Tor im Dunkeln
		var chef: Villager = mensch("leader", foe, 4.7, 1.05, 32.0, "holding-right", 0.0, SCHRITT.merged({"arm-right": Vector3(8, 0, -24)})); chef._figure.show_weapon(false); fackel(chef, "arm-right", 0.2)
		mensch("clubman", foe, 6.0, -0.95, 40.0, "holding-right", 0.0, SCHRITT); mensch("swordsman", foe, 6.0, 2.6, 30.0, "attack-melee-right", 0.1); mensch("knight", foe, 7.4, -0.3, 34.0, "walk", 0.45)
		fackel(mensch("spearman", foe, 8.8, -1.25, 36.0, "holding-right", 0.0, HOCH)); fackel(mensch("crossbowman", foe, 9.6, -0.35, 40.0, "idle", 0.0, HOCH)); fackel(mensch("spearman", foe, 7.7, 2.95, 30.0, "holding-right", 0.0, HOCH))
		mensch("spearman", foe, 9.6, 1.35, 36.0, "holding-right"); mensch("clubman", foe, 9.4, 4.1, 30.0, "holding-right"); fackel(mensch("clubman", foe, 10.8, 2.7, 36.0, "holding-right", 0.0, HOCH)); mensch("spearman", foe, 11.4, 0.55, 40.0, "holding-right")
		await himmel(0.85, 0.45, Vector2(28.0, 14.5)); await foto_von("hard", 1.1, 2.7, 34.0, 16.0)

	## Schnell: Morgensonne, eine Hütte ohne Dachspitze (der Schnitt liegt über dem Tuchband), einer rennt mit der Bronzespitzhacke herbei
	func fast() -> void:
		await platz_da(-14.0, 26.0, 215.0); faelle(Vector2i(-46, 10), Vector2i(-2, 60)); haus_hin("hut", v, -19, -1, 34, 2, 0.7)
		mensch("gatherer", v, 7.7, -2.9, 165.0, "interact-right", 0.15)._figure.hold("stone_axe"); mensch("gatherer", v, 9.6, -0.8, 95.0, "attack-melee-right", 0.1)._figure.hold("wood_axe")
		mensch("gatherer", v, 5.2, 1.3, 65.0, "sprint", 0.2, {"torso": Vector3(10, 0, 0), "head": Vector3(-10, 0, 0), "arm-right": Vector3(-30, 0, 0), "arm-left": Vector3(34, 0, 0)})._figure.hold("bronze_pickaxe")  # weiter ausgeschritten sticht das Bein durch den Kittel
		await himmel(0.035, 0.36); await foto_von("fast", 1.1, 3.6, 31.0, 16.0)
	## Normal: zwei von uns vor dem Hauptlager der Gegner, davor ihr Anführer
	func normal() -> void:
		await platz_da(142.0, 32.0, 35.0); faelle(Vector2i(130, 8), Vector2i(162, 44)); ebne(Vector2i(138, 11), Vector2i(158, 34), 6); haus_hin("storehouse", foe, 150, 7, 21, 0)
		pfad(ort(10.0, 1.6), ort(5.0, -0.4)); pfad(ort(5.0, -0.4), ort(0.0, -0.6))
		mensch("leader", foe, 7.9, 1.15, 12.0, "holding-right", 0.0, SCHRITT); mensch("swordsman", v, 4.3, -1.0, 205.0, "attack-melee-right", 0.1); mensch("spearman", v, 6.4, -2.85, 210.0, "walk", 0.2)
		await himmel(0.56, 0.36); await foto_von("normal", 1.1, 5.0, 34.0, 18.0)
	## Lang: ein Ritter blickt am Abend auf das ganze Dorf der Gegner
	func long() -> void:
		await platz_da(4.0, 58.0, 260.0); faelle(Vector2i(-46, 28), Vector2i(20, 78))
		for haus_: Array in [["castle", -21, 44], ["storehouse", -14, 53], ["barracks", -22, 49], ["hut", -22, 56], ["hut", -28, 51], ["hut", -15, 62], ["hut", -6, 57], ["storehouse", -25, 63]]:
			var y: int = -99
			for x: int in 3: for z: int in 3: y = maxi(y, wa.ground_y(haus_[1] + x, haus_[2] + z, 60, 120))
			haus_hin(haus_[0], foe, haus_[1], y, haus_[2], 1)
		von = Vector2(14.0, 56.0); az = 262.0; var oben: int = int(fuss(von).y)
		for x: int in range(8, 13):  # eine Stufe im Hang, auf der er steht
			for z: int in range(55, 61):
				if Vector2(x + 0.5, z + 0.5).distance_to(ort(3.7, -1.5)) < 2.3: for h: int in range(wa.ground_y(x, z, 60, 120), oben): wa.set_block(Vector3i(x, h, z), "grass" if h == oben - 1 else "dirt")
		mensch("knight", v, 3.6, -1.0, 190.0, "holding-right", 0.0, {"head": Vector3(0, -38, 0)})
		mensch("spearman", foe, 25.0, 7.8, 250.0, "walk", 0.3); mensch("clubman", foe, 26.0, 13.5, 100.0, "holding-right")  # unten zwischen Lager und Burg
		await himmel(0.66, 0.45); await foto_von("long", 1.85, -6.0, 40.0, 60.0)

	## Hütte am See, zweimal derselbe Blick: friedlich am Morgen, mit Gegnern bei Nacht
	func see_bauen() -> void:
		await platz_da(-30.0, 44.0, 245.0); faelle(Vector2i(-52, 30), Vector2i(-20, 62))
		for x: int in range(-46, -24):
			for z: int in range(32, 60):
				var c := Vector3i(x, wa.ground_y(x, z, 60, 120) - 1, z)
				if c.y >= -4 and wa.block_at(c) == "sand": wa.set_block(c, "grass")
		ebne(Vector2i(-44, 42), Vector2i(-36, 53), -4); ebne(Vector2i(-35, 38), Vector2i(-31, 52), -4); haus_hin("hut", v, -40, -3, 49, 1)
		pflanzen([["flower_red", 3.6, -1.7], ["flower_white", 4.2, -2.2], ["tall_grass", 3.4, -1.0], ["flower_blue", 5.2, -2.4], ["flower_white", 5.6, 0.1], ["tall_grass", 3.7, 1.9], ["flower_red", 4.4, 2.3], ["flower_red", 6.8, 2.9], ["tall_grass", 7.8, 2.5]])
	func endless_peaceful() -> void:
		mensch("gatherer", v, 6.0, 1.5, 55.0, "pick-up", 0.2, {"head": Vector3(-35, 0, 0)})._figure.show_weapon(false)
		await himmel(0.08, 0.24); await foto_von("endless_peaceful", 0.2, 3.0, 33.0, 16.0)
	func endless() -> void:
		for einer: Array in [["clubman", -3.4, 0.0, 20.0], ["spearman", -1.8, 3.5, -15.0], ["clubman", 0.6, 0.5, 35.0], ["archer", 3.2, 5.0, 0.0], ["spearman", 13.4, 0.0, -20.0], ["clubman", 15.6, 4.5, 10.0], ["archer", 18.8, 0.5, 30.0], ["clubman", 21.0, 3.0, -10.0]]:
			var d: float = 24.0  # am anderen Ufer: wie weit rechts, wie weit vom Wasser, wohin er schaut
			while d < 70.0 and minf(fuss(ort(d, einer[1])).y, fuss(ort(d + 0.6, einer[1])).y) < -4.5: d += 0.5
			fackel(mensch(einer[0], foe, d + 0.6 + einer[2], einer[1], einer[3], "holding-right", 0.0, HOCH.merged(SCHRITT)))
		var wache: Villager = mensch("archer", v, 6.0, 1.5, 65.0, "holding-right", 0.0, SCHRITT); wache._figure.show_weapon(false); fackel(wache, "arm-right", 0.3)
		await himmel(0.85, 0.80, Vector2(250.0, 14.5)); await foto_von("endless", 0.2, 3.0, 33.0)

	func run() -> void:
		await _bereit(); var gewollt: PackedStringArray = OS.get_environment("BILDER").split(" ", false); var steht: String = ""
		for name_: String in ["easy", "medium", "hard", "fast", "normal", "endless_peaceful", "endless", "long"]:
			if not gewollt.has(name_): continue
			var ort_: String = {"easy": "tor_bauen", "medium": "tor_bauen", "hard": "tor_bauen", "endless_peaceful": "see_bauen", "endless": "see_bauen"}.get(name_, "")
			if ort_ != "" and ort_ != steht: await call(ort_)
			steht = ort_; await call(name_); leer()
		get_tree().quit(0)
