## Drehbuch der Titelbilder: stellt die Szenen aus Figuren, Häusern, Land und Licht des Spiels und nimmt sie in Ebenen auf.
## Starten: erst tools/verkauf/held.py (malt dem Helden das entschlossene Gesicht), dann PATCH=$AOB_ARBEIT/verkauf/patch tools/schauen.sh titelbild tools/verkauf/titelbild.gd 900
## (NUR=hoch: nur diese Szene, KLEIN=0.5: halbe Größe zum Ausprobieren).
## Die Ebenen kommen nach $AOB_ARBEIT/verkauf/ebenen/<szene>_<ebene>.png, daraus setzt tools/verkauf/kapseln.py alle Bilder zusammen.
## Maße: Die Kamera steht im Nullpunkt, einen Block über dem Boden, und schaut nach Norden. s = Blöcke nach rechts, d = Blöcke voraus.
## Blick einer Figur: 0 = in die Kamera, + = nach links im Bild.

## Kleines Stück Land mit gestellter Höhe, aber mit Bäumen, Kraut und Oberfläche des Spiels
class Land extends WorldGenerator:
	var hoehe: Callable
	var wald: Callable  # (x, z) -> [wie dicht 0 bis 1, Baumart]
	var bloecke: VoxelBlockyLibraryBase
	var _kronen: Dictionary = {}
	func _init() -> void:
		super()
		var arten: Dictionary = GameData.load_json(GameData.WORLD_PATH)["land"]["tree_kinds"]
		for art: String in arten:
			for h: int in range(3, 12): _kronen[art + str(h)] = LandGenerator.crowns_of(arten[art], h)
			_kronen[art] = arten[art]["leaves"]
	func get_height(x: int, z: int) -> int: return hoehe.call(x, z)
	func cover_block(x: int, z: int) -> String: return "sand" if get_height(x, z) <= Driver.WASSER - 1 else "grass"
	func tree_in_cell(cx: int, cz: int) -> Dictionary:
		var zufall := RandomNumberGenerator.new(); zufall.seed = hash(Vector2i(cx, cz) * 7 + Vector2i(3, 11))
		var x: int = cx * 8 + zufall.randi_range(2, 5); var z: int = cz * 8 + zufall.randi_range(2, 5); var was: Array = wald.call(x, z)
		if zufall.randf() >= float(was[0]): return {}
		var h: int = zufall.randi_range(6, 9) if was[1] == "fir" else zufall.randi_range(4, 6); var formen: Array = _kronen[was[1] + str(h)]
		var baum: Dictionary = {"base": Vector3i(x, get_height(x, z) + 1, z), "height": h, "art": was[1]}
		baum.merge(formen[zufall.randi() % formen.size()], true); return baum
	func crown_of(baum: Dictionary) -> Array[Vector3i]: return baum["cells"]
	func _leaves_of(baum: Dictionary) -> int: return number_of(_kronen[baum["art"]], bloecke)
	func _add_flint(_b: VoxelBuffer, _o: Vector3i, _x: int, _z: int, _s: int) -> void: pass


class Driver extends "res://_schau/helfer.gd":
	const BLAU := "#3f74d8"
	const ROT := "#d8392c"
	const WASSER := -6  # so hoch steht der Fluss
	## Jede Gruppe liegt auf ihrer eigenen Ebene: So bekommt sie ihr eigenes Licht und ihr eigenes Foto.
	const WEIT := 52.0  # ab so vielen Blöcken ist das Land „ferne“: Sie bleibt zart im Dunst, wenn kapseln.py das nahe Land abdunkelt
	const ALLES := 0xFFFFF  # Ein Licht gilt nur, wenn die Kamera auch seine eigene Ebene sieht: ohne das hier stünde jede Gruppe im Dunkeln
	const EBENEN := {"himmel": 0, "ferne": 1 << 12, "land": 1 << 12, "volk": 1 << 11, "rote": 1 << 10, "held": 1 << 9}

	## Szenen. kamera: [Neigung nach oben, Blickfeld (Grad hoch)], burg: [s, d, Höhe ihres Hügels, so viel warmes Licht von vorn], himmel: [Stand der Wolken (0 bis 1), dort steht die Glut (Grad nach rechts)], dunst: [ab, bis], hang: [ab so viel s steigt er links, rechts an, ab so viel d links, rechts, höchstens so hoch rechts], held: [s, d, blick, Schwert vor oder hoch], anfuehrer: [s, d, blick, um so viel angehoben],
	## rote und volk: [Figur, s, d, blick, was sie tut (siehe _stelle), was sie hält (ohne Angabe ihre Waffe aus dem Spiel, "" = nichts)], fahnen: [s, d, Länge der Stange, weht nach (180 = links), Farbe]
	const SZENEN := {
		"quer": {"groesse": Vector2i(3840, 2200), "kamera": [4.8, 36.5], "burg": [-7.5, 36.0, 3.0, 0.15], "himmel": [0.36, -14.0], "dunst": [34.0, 140.0], "hang": [-2.5, 1.3, 5.2, 5.0, 3.0], "held": [0.88, 3.45, 20.0, "vor"], "anfuehrer": [-2.30, 5.2, -40.0, 0.34],
			"rote": [["spearman", -3.15, 8.8, -40.0, "geht", ""], ["spearman", -5.0, 9.6, -50.0, "geht", ""], ["spearman", -4.98, 12.4, -44.0, "speer"], ["clubman", -4.33, 12.6, -44.0, "fackel", ""]],
			"volk": [["gatherer", 2.82, 6.9, 14.0, "geht", ""], ["spearman", 3.66, 7.0, 12.0, "wache"], ["knight", 3.01, 8.5, 14.0, "geht", ""], ["rocketeer", 3.56, 8.6, 12.0, "geht"], ["mage", 4.29, 8.6, 14.0, "geht"], ["archer", 4.88, 8.7, 14.0, "geht", ""], ["swordsman", 4.20, 12.3, 14.0, "ruft"]],
			"fahnen": [[6.9, 12.9, 3.5, 172.0, BLAU], [-5.6, 12.0, 3.4, 150.0, "#a3201c"]]},
		"breit": {"groesse": Vector2i(3840, 1400), "kamera": [5.4, 29.0], "burg": [-10.3, 36.0, 3.0, 0.15], "himmel": [0.14, -14.0], "dunst": [34.0, 140.0], "hang": [-4.8, 2.3, 7.0, 7.0, 3.0], "held": [0.38, 4.2, 12.0, "vor"], "anfuehrer": [-4.45, 7.8, -40.0, 0.0],
			"rote": [["clubman", -6.05, 9.9, -46.0, "geht"], ["spearman", -7.2, 10.6, -50.0, "geht"], ["clubman", -6.95, 12.4, -44.0, "fackel"], ["spearman", -7.7, 13.2, -44.0, "geht", ""]],
			"volk": [["gatherer", 3.0, 7.8, 14.0, "ruft", "iron_shovel"], ["mage", 3.03, 8.4, 14.0, "geht"], ["knight", 4.05, 8.4, 14.0, "wache"], ["spearman", 4.97, 8.4, 12.0, "wache"], ["rocketeer", 5.68, 8.5, 14.0, "geht"], ["archer", 4.27, 10.1, 14.0, "geht"], ["pistoleer", 5.07, 10.15, 14.0, "geht"], ["healer", 5.80, 10.1, 14.0, "geht"], ["clubman", 6.50, 10.1, 14.0, "geht", ""], ["spearman", 6.70, 13.2, 14.0, "speer"], ["spearman", 8.65, 13.2, 14.0, "speer"], ["spearman", 9.62, 13.2, 14.0, "speer"]],
			"fahnen": [[5.6, 13.9, 3.6, 172.0, BLAU], [9.0, 13.0, 3.6, 168.0, BLAU], [-7.9, 13.0, 3.6, 150.0, "#a3201c"]]},
		"hoch": {"groesse": Vector2i(1900, 2270), "kamera": [5.2, 50.0], "burg": [6.9, 36.0, 10.0, 0.9], "himmel": [0.97, 12.0], "dunst": [60.0, 200.0], "hang": [-0.9, 0.5, 5.2, 6.4, 1.0], "held": [0.0, 3.35, 8.0, "hoch"], "anfuehrer": [-1.72, 5.6, -24.0, 0.0],
			"rote": [["clubman", -2.95, 8.2, -30.0, "fackel"], ["spearman", -2.2, 8.8, -26.0, "speer"], ["spearman", -3.7, 9.8, -34.0, "speer"], ["clubman", -2.7, 10.6, -28.0, "fackel"], ["swordsman", -4.1, 11.4, -30.0, "ruft"], ["spearman", -3.3, 12.6, -30.0, "speer"]],
			"volk": [["gatherer", 1.76, 6.2, -2.0, "winkt", "iron_shovel"], ["rocketeer", 1.06, 8.0, 0.0, "geht"], ["knight", 2.27, 8.3, 0.0, "geht", ""], ["mage", 3.08, 8.6, 0.0, "geht"], ["spearman", 1.40, 9.0, 2.0, "speer"]],
			"fahnen": [[-4.0, 10.8, 3.3, 160.0, "#a3201c"]]},
		"tal": {"groesse": Vector2i(2880, 1620), "kamera": [3.0, 34.0], "burg": [-7.0, 36.0, 3.0, 0.15], "himmel": [0.14, -12.0], "dunst": [34.0, 140.0], "hang": [-99.0, 99.0, 9.0, 9.0, 0.0], "rote": [], "volk": [], "fahnen": []},
	}

	var _b: SubViewport
	var _kamera: Camera3D
	var _welt: Environment
	var _sonne: DirectionalLight3D
	var _bloecke: Dictionary = GameData.load_json(GameData.BLOCKS_PATH)
	var _bib: VoxelBlockyLibraryBase
	var _leute: Dictionary = GameData.load_json(GameData.UNITS_PATH)
	var _haeuser: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)
	var _hoehen: Dictionary = {}
	var _burg: Vector2
	var _hang: Array
	var _huegel: float
	var _rau := FastNoiseLite.new()

	func run() -> void:
		await _f(6)
		if get_tree().current_scene != null: get_tree().current_scene.queue_free()  # der Startbildschirm stört nur
		_bib = BlockLibrary.build(_bloecke); _rau.seed = 5; _rau.frequency = 1.0 / 46.0; _rau.fractal_octaves = 3
		for name_: String in SZENEN:
			if OS.get_environment("NUR") in ["", name_]: await _szene(name_, SZENEN[name_])
		get_tree().quit(0)

	func _szene(name_: String, s: Dictionary) -> void:
		var t: int = Time.get_ticks_msec(); _burg = Vector2(s["burg"][0], s["burg"][1]); _hang = s["hang"]; _huegel = s["burg"][2]; _buehne(); _land(); _dorf()
		for n: Node in _b.get_children(): if n is Node3D: _gruppe(n, "land")
		_licht(s["himmel"], s["dunst"]); _strahler(Vector2(225, 24), "#ffc07a", s["burg"][3], EBENEN["land"])
		if s.has("held"):
			var held: Figure = _figur("warrior", s["held"][0], s["held"][1], s["held"][2], BLAU, "", "iron_sword", 1.95)
			_haltung(held, {"arm-left": Vector3(-80, -26, 0), "leg-left": Vector3(-16, 0, 0), "leg-right": Vector3(14, 0, 0), "torso": Vector3(2, 6, 0), "head": Vector3(3, -4, 2)})  # die freie Faust geballt vor der Brust
			if s["held"][3] == "vor": _haltung(held, {"arm-right": Vector3(-64, 0, -44)}); _klinge(held, Vector3(-0.38, 1.0, 0.1))
			else: _haltung(held, {"arm-right": Vector3(-158, 0, -20)}); _klinge(held, Vector3(-0.35, 1.0, 0.0))
			_gruppe(held, "held")
		if s.has("anfuehrer"):
			var eber: Figure = _figur("clubman", s["anfuehrer"][0], s["anfuehrer"][1], s["anfuehrer"][2], ROT, "boar_lord", "club", 1.98); eber.position.y += s["anfuehrer"][3]
			_haltung(eber, {"arm-right": Vector3(-118, 0, -18), "waffe": -30.0, "arm-left": Vector3(-20, 0, 16), "leg-left": Vector3(-14, 0, 0), "head": Vector3(4, 6, 0)}); _gruppe(eber, "rote")
		var i: int = 0
		for seite: String in ["rote", "volk"]:
			for p: Array in s[seite]:
				var f: Figure = _figur(p[0], p[1], p[2], p[3], ROT if seite == "rote" else BLAU, "boar_pelt" if seite == "rote" else "", p[5] if p.size() > 5 else "iron_pickaxe" if p[0] == "gatherer" else "-"); i += 1
				_stelle(f, p[4], i); _gruppe(f, seite)
		for p: Array in s["fahnen"]: _gruppe(_fahne(Vector3(p[0], _oben(p[0], p[1]), -p[1]), p[2], p[3], p[4], i), "volk" if p[4] == BLAU else "rote"); i += 1
		await _aufnehmen(name_, Vector2i(Vector2(s["groesse"]) * (float(OS.get_environment("KLEIN")) if OS.get_environment("KLEIN") != "" else 1.0)), s["kamera"])
		print("* Szene ", name_, ": ", (Time.get_ticks_msec() - t) / 1000.0, " s")

	# --- Bühne und Licht ----------------------------------------------------------------------------------------------
	func _buehne() -> void:
		if _b != null: _b.free()
		_b = SubViewport.new(); _b.own_world_3d = true; _b.msaa_3d = Viewport.MSAA_4X; _b.render_target_update_mode = SubViewport.UPDATE_DISABLED; add_child(_b)
		_sonne = DirectionalLight3D.new(); _sonne.shadow_enabled = true; _sonne.shadow_blur = 1.5; _sonne.directional_shadow_max_distance = 90.0; _sonne.layers = ALLES; _b.add_child(_sonne)
		RenderingServer.directional_shadow_atlas_set_size(8192, true)
		var w := WorldEnvironment.new(); w.environment = load("res://assets/sky/environment.tres").duplicate(true); _b.add_child(w); _welt = w.environment; _welt.fog_enabled = true
		_kamera = Camera3D.new(); _kamera.far = 900.0; _b.add_child(_kamera); _kamera.current = true

	## Abend: Die Glut steht hinter der Burg, das Hauptlicht kommt von links vorn, jede Gruppe hat dazu ihr eigenes Streiflicht.
	func _licht(himmel: Array, dunst: Array) -> void:
		var daten: Dictionary = GameData.load_json(GameData.DAYLIGHT_PATH)
		for zeit: Dictionary in daten["times"]: if zeit["night"] < 0.5: zeit["sun"] = [256.0, 17.0]
		var tag := Daylight.new(); _b.add_child(tag); tag.setup(daten, _sonne, _welt, 0.67); tag.set_process(false)
		_welt.fog_depth_begin = dunst[0]; _welt.fog_depth_end = dunst[1]
		for w: Array in [["sky_high", "#1b2560"], ["sky_low", "#c9688a"], ["sun_core", "#fff0b8"], ["cloud_light", "#ffd0a0"], ["cloud_shade", "#6b5a94"]]:
			var c: Color = Color.html(w[1]).srgb_to_linear(); RenderingServer.global_shader_parameter_set(w[0], Vector3(c.r, c.g, c.b))
		for w: Array in [["sun_glow", Color("#ffa64a").srgb_to_linear()], ["sun_glow_size", 0.38], ["sun_place", Daylight.direction(Vector2(himmel[1], 2.0))], ["cave_light", 1.0], ["cloud_drift", Vector2(himmel[0], 0.0)]]:
			RenderingServer.global_shader_parameter_set(w[0], w[1])
		_strahler(Vector2(70, 30), "#8f9cff", 0.55, EBENEN["held"] | EBENEN["volk"]); _strahler(Vector2(205, 26), "#ffd3a0", 0.6, EBENEN["held"])
		_strahler(Vector2(335, 24), "#ff8a3c", 1.5, EBENEN["rote"]); _strahler(Vector2(200, 40), "#b9a0e0", 0.15, EBENEN["rote"]); _strahler(Vector2(325, 22), "#ffb060", 0.9, EBENEN["volk"])

	func _strahler(richtung: Vector2, farbe: String, kraft: float, maske: int) -> void:
		var l := DirectionalLight3D.new(); l.light_color = Color.html(farbe); l.light_energy = kraft; l.light_cull_mask = maske; l.layers = maske; l.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		_b.add_child(l); l.basis = Basis.looking_at(-Daylight.direction(richtung))

	# --- Land und Dorf ------------------------------------------------------------------------------------------------
	func _fluss(x: float, d: float) -> float: return absf(x - (6.0 + 9.0 * sin(d / 13.0 + 0.9) + (d - 24.0) * 0.10))  # Abstand zur Mitte

	## Vorn eine ebene Wiese zwischen zwei Hängen, die nach hinten ansteigen wie Ränge: links kommen die Roten, rechts steht das eigene Volk. Dahinter Tal, Burgberg und Höhen.
	func _hoehe(x: int, z: int) -> int:
		var d: float = -z; var h: float = lerpf(0.0, -6.0, smoothstep(8.5, 19.0, d)) + _rau.get_noise_2d(x, z) * lerpf(0.0, 4.0, smoothstep(9.0, 26.0, d))
		h += 7.0 * smoothstep(-15.0, -27.0, x) * smoothstep(12.0, 24.0, d) * (1.0 - smoothstep(34.0, 50.0, d))
		var aus: float = 1.0 - smoothstep(17.0, 24.0, d); var schraeg: float = 0.12 * (d - 7.0)
		h = maxf(h, aus * maxf(clampf((d - _hang[2]) / 2.6, 0.0, 3.0) * smoothstep(_hang[0], _hang[0] - 1.2, x + 0.5 + schraeg), clampf((d - _hang[3]) / 2.6, 0.0, _hang[4]) * smoothstep(_hang[1], _hang[1] + 1.2, x + 0.5 - schraeg)))
		var weit: float = Vector2(x, d).distance_to(_burg)
		if weit < 17.0: h = lerpf(h, _huegel - 3.0, 1.0 - smoothstep(10.0, 17.0, weit))
		if weit < 6.2: h = _huegel if weit < 5.2 else _huegel - 2.0
		if d > 17.0 and weit > 11.0: h = lerpf(-8.0, h, smoothstep(1.6, 4.6, _fluss(x, d)))
		return roundi(h + lerpf(0.0, 20.0, smoothstep(56.0, 112.0, d)) * (0.75 + _rau.get_noise_2d(x * 1.5 + 300, z * 1.5)))

	func _wald(x: int, z: int) -> Array:
		var d: float = -z
		if d < 20.0 or Vector2(x, d).distance_to(_burg) < 15.0 or _fluss(x, d) < 4.5 or (absf(x / d - 0.24) < 0.14 and d < 60.0) or absf(x / d - _burg.x / _burg.y) < 0.15: return [0.0, "round"]  # hinter dem Kopf des Helden und hinter der Burg bleibt der Himmel frei
		if d > 56.0: return [0.8, "fir" if _rau.get_noise_2d(x, z + 900) > -0.05 else "round"]
		return [0.55 if x > 3 or x < -20 else 0.15, "round" if _rau.get_noise_2d(x, z + 500) > -0.1 else "fir"]

	func _kraut(x: int, z: int) -> String:
		var n: int = posmod(hash(Vector2i(x, z)), 1000)
		if -z > 30 or -z < 7 or _hoehen[Vector2i(x, z)] < WASSER: return ""
		return "tall_grass" if n < 200 else "flower_white" if n < 212 else "flower_red" if n < 220 else "flower_blue" if n < 228 else ""

	func _land() -> void:
		var g := Land.new(); g.bloecke = _bib; g.hoehe = _hoehe; g.wald = _wald; g.use_blocks({}, _bib)
		var ecke := Vector3i(-110, -14, -128); var puffer := VoxelBuffer.new(); puffer.create(220, 52, 138); g._generate_block(puffer, ecke, 0); _hoehen = {}
		var setz := func(id: String, x: int, y: int, z: int) -> void: puffer.set_voxel(WorldGenerator.number_of(id, _bib), x - ecke.x, y - ecke.y, z - ecke.z, 0)
		for z: int in range(ecke.z, ecke.z + 138):
			for x: int in range(ecke.x, ecke.x + 220):
				var h: int = _hoehe(x, z); _hoehen[Vector2i(x, z)] = h; var kraut: String = _kraut(x, z)
				for y: int in range(h + 1, WASSER): setz.call("water", x, y, z)
				if h < WASSER: setz.call("sand", x, h, z)
				if kraut != "" and puffer.get_voxel(x - ecke.x, h + 1 - ecke.y, z - ecke.z, 0) == 0: setz.call(kraut, x, h + 1, z)
				var mitte := Vector2(x + 0.5, 0.5 - z) - _burg - Vector2(0.5, 0.5)
				if absf(mitte.length() - 8.8) < 0.6 and absf(rad_to_deg(atan2(mitte.x, -mitte.y)) - 12.0) > 13.0:  # Ringmauer mit Zinnen, vorn eine Lücke fürs Tor
					for y: int in range(0, 4 if (x + z) % 2 == 0 else 3): setz.call("rubble", x, y + int(_huegel) - 3, z)
		var netz := VoxelMesherBlocky.new(); netz.library = _bib; var boden := MeshInstance3D.new(); boden.mesh = netz.build_mesh(puffer, []); boden.position = Vector3(ecke + Vector3i.ONE); boden.layers = 1 | Figure.GROUND_LAYER
		_b.add_child(boden)

	func _dorf() -> void:
		var x: float = _burg.x; var d: float = _burg.y; var y: float = _huegel - 2.0
		for h: Array in [["castle", x + 0.5, d + 0.5, 8.0, y + 3.0], ["watchtower", x - 6.6, d - 6.6, 10.0, y], ["watchtower", x + 9.0, d - 2.4, -10.0, y], ["hut", x - 3.0, d - 6.6, 20.0, y], ["stone_house", x + 6.0, d - 4.6, -30.0, y],
			["storehouse", x + 11.5, d - 9.0, -20.0]]:
			var daten: Dictionary = _haeuser[h[0]]; var haus: Node3D = Building.build_model(daten["model"]); Models.dye(haus, Color.html(BLAU)); Models.show_site(haus, Vector3.ONE * 99.0, true)
			haus.position = Vector3(h[1], h[4] if h.size() > 4 else _oben(h[1], h[2]), -h[2]); haus.rotation_degrees.y = h[3]; _b.add_child(haus)
			if daten.has("light"): var l: OmniLight3D = Lights.create(daten["light"]); var an: Array = daten["light"]["at"]; l.position = Vector3(an[0], an[1], an[2]); haus.add_child(l)

	func _oben(s: float, d: float) -> float: return float(_hoehen.get(Vector2i(floori(s), floori(-d)), 0)) + 1.0

	# --- Figuren ------------------------------------------------------------------------------------------------------
	func _figur(modell: String, s: float, d: float, blick: float, tuch: String, teil: String = "", waffe: String = "-", hoch: float = 1.8) -> Figure:
		var f: Figure = Figure.create(modell, hoch, Color.html(tuch), teil); _b.add_child(f); f.set_process(false); var art: Dictionary = _leute.get(modell, {})
		if waffe == "-": f.hold(str(art.get("weapon", "")) if art.get("weapon") != null else "", art.has("ranged"))
		else: f.hold(waffe, false)
		for n: MeshInstance3D in f.find_children("*", "MeshInstance3D", true, false): n.lod_bias = 16.0
		f.position = Vector3(s, _oben(s, d), -d); f.rotation_degrees.y = 180.0 - blick; _spiele(f, "idle", 0.0); return f

	func _spiele(f: Figure, was: String, sekunde: float) -> void:
		f._animations.play(was, 0.0); f._animations.seek(minf(sekunde, f._animations.current_animation_length), true); f._animations.pause()

	## Feste Winkel je Körperteil. „waffe“ dreht die Waffe in der Faust: 0 = senkrecht auf dem Arm, -90 = sie verlängert ihn.
	func _haltung(f: Figure, teile: Dictionary) -> void:
		for t: String in teile:
			if t != "waffe": (f.find_child(t, true, false) as Node3D).rotation_degrees = teile[t]
			elif f._weapon != null: f._weapon.rotate_object_local(Vector3.RIGHT, deg_to_rad(teile[t]))

	## Was eine Figur aus der Menge tut; die Nummer sorgt dafür, dass nicht alle gleich stehen.
	func _stelle(f: Figure, was: String, nummer: int) -> void:
		var z: float = fmod(nummer * 0.618, 1.0) - 0.5; _spiele(f, "walk", 0.1 + 0.35 * (z + 0.5)); (f.find_child("head", true, false) as Node3D).rotation_degrees += Vector3(-3.0, 10.0 * z, 4.0 * z)
		var bein: Array = ["leg-left", "leg-right"] if nummer % 2 == 0 else ["leg-right", "leg-left"]; _haltung(f, {bein[0]: Vector3(13.0 + 8.0 * z, 0, 0), bein[1]: Vector3(-3, 0, 0)})  # kleiner Schritt: Ein hoch gehobenes Bein zeigt von unten nur eine schwarze Sohle
		match was:
			"ruft":
				_haltung(f, {"arm-right": Vector3(-146.0 + 24.0 * z, 0, -16.0 - 8.0 * z)})
				if f._weapon != null: _klinge(f, Vector3(-0.15 + 0.5 * z, 1, 0.15))
			"speer": _haltung(f, {"arm-right": Vector3(-38, 0, -16)}); _klinge(f, Vector3(0.10 * z - 0.05, 1, 0.05), 0.3)
			"winkt": _haltung(f, {"arm-right": Vector3(-152, 0, -3)}); _klinge(f, Vector3(-0.08, 1, 0.15))  # Arm dicht am Kopf: Die Schaufel bleibt neben dem Ellbogen des Helden frei
			"wache": _haltung(f, {"arm-right": Vector3(-38, 0, -6)}); _klinge(f, Vector3(0.10 * z - 0.05, 1, 0.05), 0.3)
			"fackel": _haltung(f, {"arm-left": Vector3(-156.0 + 20.0 * z, 0, 18)}); _fackel(f)

	## Richtet die Klinge im Bild aus: wohin sie zeigt, die flache Seite zur Kamera; rutsch = so tief steckt der Griff in der Faust.
	func _klinge(f: Figure, wohin: Vector3, rutsch: float = 0.0) -> void:
		var w: Node3D = f._weapon; var gross: Vector3 = w.global_basis.get_scale(); var y: Vector3 = wohin.normalized(); var x: Vector3 = Vector3(0, 2, 0) - w.global_position; x = (x - y * x.dot(y)).normalized()
		w.global_basis = Basis(x * gross.x, y * gross.y, x.cross(y) * gross.z); w.global_position += y * rutsch

	## Die Fackel aus dem Spiel in der linken Faust, ohne die Steine an ihrem Fuß, dazu ihr Licht
	func _fackel(f: Figure) -> void:
		var block: Dictionary = _bloecke["torch"]; var stab: Node3D = Models.open(BlockLibrary.TILE_DIR + block["model"] + ".glb"); var bild: MeshInstance3D = stab.find_children("*", "MeshInstance3D", true, false)[0]; var ohne := ArrayMesh.new()
		for i: int in bild.mesh.get_surface_count():
			var teile: Array = bild.mesh.surface_get_arrays(i); var punkte: PackedVector3Array = teile[Mesh.ARRAY_VERTEX]; var alle: PackedInt32Array = teile[Mesh.ARRAY_INDEX]; var bleibt: PackedInt32Array = []
			for k: int in range(0, alle.size(), 3): if maxf(punkte[alle[k]].y, maxf(punkte[alle[k + 1]].y, punkte[alle[k + 2]].y)) > 0.2: bleibt.append_array(alle.slice(k, k + 3))
			teile[Mesh.ARRAY_INDEX] = bleibt; ohne.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, teile)
		bild.mesh = ohne; f.add_child(stab); var faust: Vector3 = f.to_local((f.find_child("arm-left", true, false) as Node3D).to_global(Vector3(0.21, -0.87, 0.0)))
		var schief := Basis(Vector3.RIGHT, deg_to_rad(-10.0)); stab.transform = Transform3D(schief, faust - schief * Vector3(0.5, 0.45, 0.5)); var l: OmniLight3D = Lights.create(block["light"]); stab.add_child(l)
		l.global_position = stab.to_global(Vector3(0.5, 1.0, 0.5)).move_toward(Vector3(0, 2, 0), 0.4)

	## Fahne im Wind: weht nach „richtung“ (Grad im Bild: 0 = nach rechts, 180 = nach links)
	func _fahne(fuss: Vector3, stange: float, richtung: float, farbe: String, phase: float) -> Node3D:
		var k := Node3D.new(); _b.add_child(k); k.position = fuss; k.rotation_degrees.z = 4.0; var holz := MeshInstance3D.new(); var rund := CylinderMesh.new(); rund.top_radius = 0.035; rund.bottom_radius = 0.045; rund.height = stange; rund.radial_segments = 8; holz.mesh = rund; holz.position.y = stange / 2.0
		var braun := StandardMaterial3D.new(); braun.albedo_color = Color("#7a4f2c"); holz.material_override = braun; k.add_child(holz)
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var a: float = deg_to_rad(richtung); var hin := Vector3(cos(a), 0.0, -sin(a)); var quer := Vector3(-hin.z, 0.0, hin.x); var nx: int = 48; var ny: int = 20
		for i: int in nx + 1:
			for j: int in ny + 1:
				var u: float = i / float(nx); var v: float = j / float(ny); var w: float = sin(u * 7.5 - phase + v * 0.9) * 0.75 + sin(u * 13.0 - phase * 1.7 - v * 1.6) * 0.25; var spitze: float = 1.0 - 0.34 * (1.0 - absf(2.0 * v - 1.0)) * smoothstep(0.55, 1.0, u)  # Schwalbenschwanz
				st.set_uv(Vector2(u, v)); st.add_vertex(Vector3.UP * (stange - 0.04 - v * 1.15 * (1.0 - 0.12 * u) - 0.26 * u * u + 0.05 * sin(u * 6.0 - phase) * u) + hin * (u * 1.9 * spitze) + quer * 0.17 * w * (0.18 + 0.82 * u))
		for i: int in nx:
			for j: int in ny: for n: int in [0, ny + 1, 1, 1, ny + 1, ny + 2]: st.add_index(i * (ny + 1) + j + n)
		st.generate_normals(); var tuch := MeshInstance3D.new(); tuch.mesh = st.commit(); var stoff := StandardMaterial3D.new(); stoff.albedo_color = Color.html(farbe); stoff.cull_mode = BaseMaterial3D.CULL_DISABLED; stoff.roughness = 0.95
		stoff.specular_mode = BaseMaterial3D.SPECULAR_DISABLED; stoff.backlight_enabled = true; stoff.backlight = Color.html(farbe) * 0.45; tuch.material_override = stoff; tuch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; k.add_child(tuch); return k

	# --- Aufnehmen ----------------------------------------------------------------------------------------------------
	func _gruppe(n: Node3D, name_: String) -> void:
		for x: Node in [n] + n.find_children("*", "GeometryInstance3D", true, false): if x is GeometryInstance3D: x.layers = 1 | EBENEN[name_] | (x.layers & Figure.GROUND_LAYER)
		for x: Node in n.find_children("*", "Light3D", true, false): x.layers = ALLES

	## Alles außer dem Himmel wird ohne Himmel aufgenommen (durchsichtiger Grund), alles eine Stufe dunkler: So bleiben die Lichter heil, kapseln.py hellt wieder auf.
	func _aufnehmen(name_: String, groesse: Vector2i, kamera: Array) -> void:
		var ziel: String = ProjectSettings.globalize_path("res://").path_join("../../verkauf/ebenen").simplify_path(); DirAccess.make_dir_recursive_absolute(ziel)
		_b.size = groesse; _kamera.fov = kamera[1]; _kamera.position = Vector3(0, 2, 0); _kamera.rotation_degrees.x = kamera[0]; _welt.tonemap_exposure = 0.6; RenderingServer.global_shader_parameter_set("exposure", 0.6)
		var leer: Environment = _welt.duplicate(); leer.background_mode = Environment.BG_CLEAR_COLOR
		for e: String in EBENEN:
			_b.transparent_bg = e != "himmel"; _kamera.environment = leer if e != "himmel" else null; _kamera.cull_mask = EBENEN[e]; _kamera.near = WEIT if e == "ferne" else 0.05; _kamera.far = WEIT if e == "land" else 900.0
			for i: int in 2: _b.render_target_update_mode = SubViewport.UPDATE_ONCE; RenderingServer.force_draw(); await get_tree().process_frame
			_b.get_texture().get_image().save_png("%s/%s_%s.png" % [ziel, name_, e])
