extends "res://_schau/ph.gd"
## Aufnahme-Helfer fürs Video. Aufgenommen wird mit Godots eigenem Film-Schreiber (--write-movie): ein Bild je Durchlauf, der Ton passend dazu.
## Zwischen den Szenen ist das Zeichnen aus; „ANFANG“ und „SCHNITT“ sagen, welche Bilder zählen.
const FPS: float = 30.0
var _offen: String = ""

func an(name: String, vorlauf: int = 8) -> void:  # ab hier zeichnen, nach dem Vorlauf zählt es
	if _schwarz != null: _schwarz.visible = false
	get_tree().root.disable_3d = false; RenderingServer.render_loop_enabled = true
	await _f(vorlauf); _offen = name; print("* ANFANG ", name, " ", Engine.get_process_frames(), " um ", Time.get_ticks_msec())
func aus() -> void:
	print("* SCHNITT ", _offen, " ", Engine.get_process_frames(), " um ", Time.get_ticks_msec()); await _f(2)
	await dunkel()
## Schwarzes Bild, dann nicht mehr zeichnen: Der Film-Schreiber hält auch jetzt jedes Bild fest, schwarze brauchen kaum Platz
var _schwarz: CanvasLayer = null
func dunkel() -> void:
	if _schwarz == null:
		_schwarz = CanvasLayer.new(); _schwarz.layer = 127; var r := ColorRect.new(); r.color = Color.BLACK; r.set_anchors_preset(Control.PRESET_FULL_RECT); r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_schwarz.add_child(r); get_tree().root.add_child(_schwarz)
	_schwarz.visible = true; get_tree().root.disable_3d = true; await _f(3); RenderingServer.render_loop_enabled = false
func ende() -> void:
	print("* FERTIG"); await _f(3); get_tree().quit(0)

static func sanft(t: float) -> float: return t * t * (3.0 - 2.0 * t)

## Umschauen wie mit der Maus: insgesamt so viele Grad nach rechts und nach oben, in so vielen Sekunden, sanft an- und auslaufend
func schwenk(rechts: float, hoch: float, sekunden: float) -> void:
	var n: int = maxi(1, int(sekunden * FPS)); var vor: float = 0.0
	for i: int in range(1, n + 1):
		var t: float = sanft(float(i) / n); var e := InputEventMouseMotion.new()
		e.screen_relative = Vector2(rechts, -hoch) * (t - vor) / p.mouse_sensitivity / p._look_factor; e.relative = e.screen_relative; vor = t
		Input.parse_input_event(e); await _f(1)
## Dasselbe nebenher, während anderes läuft
func dreh(rechts: float, hoch: float, sekunden: float) -> void: schwenk(rechts, hoch, sekunden)
func lauf(richtung: String, sekunden: float, stark: float = 1.0) -> void:
	Input.action_press(richtung, stark); await _f(int(sekunden * FPS)); Input.action_release(richtung)
func halten(taste_name: String, sekunden: float) -> void:
	await druecke(taste_name, true); await _f(int(sekunden * FPS)); await druecke(taste_name, false)
func warte(sekunden: float) -> void: await _f(int(sekunden * FPS))
## Blick sofort auf einen Punkt (vor der Aufnahme)
func schau(punkt: Vector3) -> void: await ziele(punkt)
## Winkel (rechts, hoch) in Grad vom jetzigen Blick zu diesem Punkt
func winkel_zu(punkt: Vector3) -> Vector2:
	var k: Vector3 = p.get_node("Head/ShoulderArm/SpringArm3D/Camera3D").global_position; var r: Vector3 = (punkt - k).normalized()
	var gier: float = atan2(-r.x, -r.z); var nick: float = asin(clampf(r.y, -1.0, 1.0))
	return Vector2(-rad_to_deg(wrapf(gier - p.rotation.y, -PI, PI)), rad_to_deg(nick - p.get_node("Head").rotation.x))
func schwenk_zu(punkt: Vector3, sekunden: float) -> void:
	var g: Vector2 = winkel_zu(punkt); await schwenk(g.x, g.y, sekunden)

## Figur versetzen, auf den Boden dort
func hin(x: float, z: float) -> void:
	p.global_position = Vector3(x, wa.generator.get_height(floori(x), floori(z)) + 3.0, z); p.velocity = Vector3.ZERO; p.reset_physics_interpolation()
	for i: int in 900:
		await _f(2)
		if wa.is_area_loaded(AABB(p.global_position - Vector3(30, 20, 30), Vector3(60, 40, 60))) and wa.has_collision(Vector3i(p.global_position.floor())): break
	p.global_position = Vector3(x, wa.ground_y(floori(x), floori(z), floori(p.global_position.y) + 12) + 0.1, z); p.velocity = Vector3.ZERO; p.reset_physics_interpolation(); await _f(10)

## Haus auf den gewachsenen Boden: die Ecke bei x, z, so tief wie der Boden in der Mitte
func bau(id: String, x: int, z: int, dreh_: int = 0, fertig: float = 1.0, dorf: Village = null) -> Building:
	var d: Village = v if dorf == null else dorf
	var data: Dictionary = w._buildings_data[id].duplicate(); data.erase("cost"); data.erase("spawns")
	var size: Vector3i = Building.size_of(data, dreh_)
	var y: int = wa.ground_y(x + size.x / 2, z + size.z / 2, 60, 120)
	for ix: int in range(-1, size.x + 1):  # Bäume auf dem Platz weg, wie beim Spielen vorher gefällt
		for iz: int in range(-1, size.z + 1):
			for iy: int in range(0, size.y + 12):
				var c := Vector3i(x + ix, y + iy, z + iz)
				if wa.block_at(c) != "": wa.remove(c)
	var b: Building = BuildMode.place(id, data, Vector3i(x, y, z), d, null, wa, w.get_node("Buildings"), true, dreh_)
	w._on_building_placed(b); b.add_work(b.build_time() * fertig); return b
func leute(id: String, x: float, z: float, dorf: Village = null) -> Villager:
	return _put(w, v if dorf == null else dorf, id, Vector3(x, wa.ground_y(floori(x), floori(z), 60, 120) + 0.1, z))

# ---- Das Dorf am See (Welt 21) ----
## Haus, Mitte x, z, Drehung. Es kommt auf den ebensten freien Platz nahe dabei, wie beim Bauen im Spiel; Bäume dort werden ganz gefällt.
const DORF: Array = [["storehouse", -25, 31, 0], ["castle", -20, 21, 0], ["market", -17, 33, 3], ["stone_house", -28, 22, 0], ["stone_house", -12, 26, 3],
	["hut", -31, 29, 1], ["hut", -30, 36, 1], ["smithy", -12, 34, 3], ["barracks", -23, 45, 2], ["hut", -13, 41, 3], ["scriptorium", -29, 42, 1], ["watchtower", -33, 24, 0],
	["workbench", -22, 34, 0], ["smelter", -10, 39, 0]]
var stehen: Dictionary = {}  # Name -> [Häuser]

func freier_platz(size: Vector3i, wunsch: Vector2i, radius: int = 3) -> Variant:
	var alle: Array = []
	for dz: int in range(-radius, radius + 1):
		for dx: int in range(-radius, radius + 1):
			var ecke := Vector2i(wunsch.x + dx - size.x / 2, wunsch.y + dz - size.z / 2); var tief: int = 999; var hoch: int = -999
			for x: int in size.x:
				for z: int in size.z: var h: int = wa.generator.get_height(ecke.x + x, ecke.y + z); tief = mini(tief, h); hoch = maxi(hoch, h)
			alle.append([(hoch - tief) * 100.0 + Vector2(dx, dz).length(), Vector3i(ecke.x, hoch + 1, ecke.y)])
	alle.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for k: Array in alle:
		if BuildMode.site_problem(k[1], size, v, wa) == "": return k[1]
	return null

## Fällt alle Bäume, deren Krone diese Fläche berührt
func faelle(von: Vector2i, bis: Vector2i) -> void:
	var g: WorldGenerator = wa.generator
	for cx: int in range(floori((von.x - 8) / 8.0), floori((bis.x + 8) / 8.0) + 1):
		for cz: int in range(floori((von.y - 8) / 8.0), floori((bis.y + 8) / 8.0) + 1):
			var baum: Dictionary = g.tree_in_cell(cx, cz)
			if baum.is_empty(): continue
			var fuss: Vector3i = baum["base"]; var r: int = int(baum.get("reach", 2))
			if fuss.x + r < von.x or fuss.x - r > bis.x or fuss.z + r < von.y or fuss.z - r > bis.y: continue
			for y: int in int(baum["height"]): wa.remove(fuss + Vector3i(0, y, 0))
			for o: Vector3i in g.crown_of(baum):
				if wa.block_at(fuss + o).contains("leaves") or wa.block_at(fuss + o).contains("needles"): wa.remove(fuss + o)

func stelle(id: String, x: int, z: int, dreh_: int = 0, fertig: float = 1.0, radius: int = 3, dorf: Village = null) -> Building:
	var data: Dictionary = w._buildings_data[id].duplicate(); data.erase("cost"); data.erase("spawns"); var d: Village = v if dorf == null else dorf
	var size: Vector3i = Building.size_of(data, dreh_); var ecke: Variant = freier_platz(size, Vector2i(x, z), radius)
	if ecke == null: print("* KEIN PLATZ für ", id); return null
	faelle(Vector2i(ecke.x - 1, ecke.z - 1), Vector2i(ecke.x + size.x, ecke.z + size.z))
	var b: Building = BuildMode.place(id, data, ecke, d, null, wa, w.get_node("Buildings"), true, dreh_)
	w._on_building_placed(b); b.add_work(b.build_time() * fertig); stehen.get_or_add(id, []).append(b); return b

## Eine weit gediehene Partie: Forschung bis ins Mittelalter, Vorrat, Dorf
func dorf_bauen(liste: Array = DORF) -> void:
	v.research.age = 4; v.research.points = 142.0
	for id: String in GameData.load_json(GameData.TECHS_PATH):
		if int(GameData.load_json(GameData.TECHS_PATH)[id]["age"]) <= 4: v.research.researched[id] = true
	for id: String in GameData.load_json(GameData.MILESTONES_PATH): v.research.reached[id] = true  # längst geschafft, sonst meldet sich jeder Vorrat als neues Ziel
	v.research.changed.emit()
	for zeile: Array in [["wood", 310], ["stone", 420], ["clay", 96], ["bronze", 38], ["iron", 44], ["flint", 60], ["mana", 24]]: v.add_stock(zeile[0], zeile[1])
	for e: Array in liste: stelle(e[0], e[1], e[2], e[3])
	for x: int in range(-38, -3):  # auf dem Dorfplatz liegen keine Findlinge mehr
		for z: int in range(14, 50):
			var fels: Vector3i = Vector3i(grund(x + 0.5, z + 0.5).floor())
			for hoch: int in 2:
				if wa.block_at(fels + Vector3i(0, hoch, 0)) in ["mossy_rock", "rotten_stump", "snowy_rock"]: wa.remove(fels + Vector3i(0, hoch, 0))
	print("* Dorf: ", v.buildings.map(func(b: Building) -> String: return "%s %s" % [b.building_id, b.origin]))

## Volle Schnellleiste wie mitten in einer Partie; dieser Gegenstand liegt in der Hand
func leiste(hand: String) -> void:
	for zeile: Array in [["iron_sword", 1], ["bow", 1], ["arrow", 48], ["iron_pickaxe", 1], ["iron_axe", 1], ["iron_shovel", 1], ["torch", 22], ["stone", 64], ["wood", 40]]: p.inventory.add(zeile[0], zeile[1])
	for i: int in p.inventory.hotbar_size:
		if p.inventory.get_slot(i).get("item", "") == hand: p.inventory.select(i)

# ---- Sanft zielen und laufen ----
## Ein Stück weiter zu diesem Punkt schauen, wie eine ruhige Hand an der Maus: Anteil je Bild, höchstens so viele Grad
func sieh(punkt: Vector3, anteil: float = 0.14, hoechstens: float = 7.0) -> void:
	var g: Vector2 = (winkel_zu(punkt) * anteil).limit_length(hoechstens)
	if g.length() < 0.02: return
	var e := InputEventMouseMotion.new(); e.screen_relative = Vector2(g.x, -g.y) / p.mouse_sensitivity / p._look_factor; e.relative = e.screen_relative; Input.parse_input_event(e)
var _klemmt: int = 0
## Zu diesem Punkt laufen, dabei auf „blick“ schauen (sonst auf das Ziel); springt an Stufen
func geh_zu(ziel: Vector3, nah: float, hoechstens: float = 8.0, auf: Variant = null, anteil: float = 0.10) -> void:
	for i: int in int(hoechstens * FPS):
		var d := Vector2(ziel.x - p.global_position.x, ziel.z - p.global_position.z)
		if d.length() <= nah: break
		var weg: Vector2 = d.normalized().rotated(p.rotation.y)  # Laufrichtung aus Sicht der Figur
		_lauf(Vector2(weg.x, weg.y)); sieh(auf if auf != null else Vector3(ziel.x, p.get_node("Head").global_position.y - 0.1, ziel.z), anteil * minf(1.0, i / 12.0))
		_stufe(); await _f(1)
	_lauf(Vector2.ZERO); print("*   angekommen ", p.global_position.snapped(Vector3.ONE * 0.1), " Bild ", Engine.get_process_frames())
func _lauf(r: Vector2) -> void:
	for a: Array in [["move_right", r.x], ["move_left", -r.x], ["move_back", r.y], ["move_forward", -r.y]]:
		if a[1] > 0.08: Input.action_press(a[0], minf(a[1], 1.0))
		elif Input.is_action_pressed(a[0]): Input.action_release(a[0])
func _stufe() -> void:
	_klemmt = _klemmt + 1 if p.is_on_wall() else 0
	if _klemmt == 2: Input.action_press("jump")
	elif Input.is_action_pressed("jump"): Input.action_release("jump")
## Zeit vergehen lassen, ohne zu zeichnen
func still(sekunden: float) -> void: await _f(int(sekunden * FPS))
## Boden an dieser Stelle
func grund(x: float, z: float) -> Vector3: return Vector3(x, wa.ground_y(floori(x), floori(z), 60, 120), z)
## Klasse auf diese Stufe, alles Genannte gelernt
func held(stufe: int, gelernt: Array) -> void:
	p.hero.load_state({"xp": float(p.hero._config["levels"][stufe - 1]) + 260.0, "learned": gelernt}); p._update_max_health(); p.health = p.max_health; p.abilities.refill()

## Eine Mauer, wie man sie im Spiel setzt: Bruchstein bis auf den Boden, überall gleich hoch, mit Pfeilern und Zinnen. aus: hier steht das Tor
func mauer(z: int, von: int, bis: int, oben: int, aus: Rect2i) -> void:
	for x: int in range(von, bis):
		var pfeiler: bool = posmod(x - aus.position.x + 1, 7) == 0 and not (x >= aus.position.x - 1 and x <= aus.end.x)
		for tief: int in 2 if pfeiler else 1:
			for y: int in range(int(grund(x + 0.5, z + tief + 0.5).y), oben + (2 if pfeiler else 1)): wa.set_block(Vector3i(x, y, z + tief), "rubble")
		if not pfeiler and posmod(x - aus.position.x, 2) == 1 and (x < aus.position.x or x >= aus.end.x): wa.set_block(Vector3i(x, oben + 1, z), "rubble")

# ---- Mauszeiger: Der echte gehört zu Windows und fehlt im Film, darum hier gezeichnet ----
var zeiger: CanvasLayer = null
var maus := Vector2(640, 380)
func zeiger_an(an_: bool) -> void:
	if zeiger == null:
		zeiger = CanvasLayer.new(); zeiger.layer = 120; get_tree().root.add_child(zeiger)
		var form := PackedVector2Array([Vector2(0, 0), Vector2(0, 17), Vector2(4, 13.4), Vector2(6.8, 19.6), Vector2(9.4, 18.4), Vector2(6.7, 12.4), Vector2(12, 12)])
		var rand := Line2D.new(); rand.points = form; rand.closed = true; rand.width = 2.2; rand.default_color = Color(0.05, 0.05, 0.05); rand.joint_mode = Line2D.LINE_JOINT_ROUND; zeiger.add_child(rand)
		var weiss := Polygon2D.new(); weiss.polygon = form; weiss.color = Color.WHITE; weiss.name = "W"; zeiger.add_child(weiss)
	zeiger.visible = an_; zeiger.offset = maus
func _maus(punkt: Vector2) -> void:
	var auf: Vector2 = get_tree().root.get_final_transform() * punkt; var e := InputEventMouseMotion.new()
	e.position = auf; e.global_position = auf; e.relative = punkt - maus; e.button_mask = MOUSE_BUTTON_MASK_LEFT if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) else 0
	Input.warp_mouse(auf); Input.parse_input_event(e); maus = punkt; zeiger.offset = punkt
func maus_zu(punkt: Vector2, sekunden: float) -> void:
	var von: Vector2 = maus; var n: int = maxi(1, int(sekunden * FPS))
	for i: int in range(1, n + 1): _maus(von.lerp(punkt, sanft(float(i) / n))); await _f(1)
func maus_knopf(knopf_: int, unten: bool) -> void:
	var auf: Vector2 = get_tree().root.get_final_transform() * maus; var e := InputEventMouseButton.new()
	e.button_index = knopf_; e.pressed = unten; e.position = auf; e.global_position = auf; Input.parse_input_event(e); await _f(1)
func maus_klick(knopf_: int = MOUSE_BUTTON_LEFT) -> void: await maus_knopf(knopf_, true); await _f(2); await maus_knopf(knopf_, false)
func auf_karte(ort: Vector3) -> Vector2: return map._camera.unproject_position(ort)
func bau_knopf(text: String) -> Button:
	for b: Node in hud.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and str(b.title.text if b is PictureButton else b.text).begins_with(text): return b
	print("* KEIN KNOPF ", text); return null
