extends "res://_schau/helfer.gd"
## Helfer für Drehbücher: echte Eingaben, Häuser setzen, Texte lesen
var w: Node
var wa: WorldAccess
var p: Player
var hud: Hud
var map: MapView
var v: Village
var fehler: int = 0

func los(mode: String = "Normal", klasse: String = "Krieger") -> void:
	get_tree().root.disable_3d = true
	w = await _start(mode, klasse)
	GameSession.slot = 0; w._autosave_seconds = 0.0
	nimm()

func nimm() -> void:
	w = get_tree().current_scene
	wa = w._world_access; p = w._player; hud = p.get_node("HUD"); map = p._map_view; v = w._village

func card() -> GuideCard:
	var a: Array = hud.find_children("*", "GuideCard", true, false)
	return null if a.is_empty() else a[0]

func pruefe(was: String, ok: bool, dazu: String = "") -> void:
	print("%s %s%s" % ["*" if ok else "= FALSCH:", was, "" if dazu.is_empty() else " | " + dazu])
	if not ok: fehler += 1

func druecke(action: String, unten: bool) -> void:
	var e: InputEvent = InputMap.action_get_events(action)[0].duplicate()
	e.set("pressed", unten)
	if e is InputEventMouseButton:
		var auf: Vector2 = get_tree().root.get_final_transform() * get_viewport().get_mouse_position()
		e.position = auf; e.global_position = auf
	Input.parse_input_event(e); await _f(2)

func tippe(action: String) -> void:
	await druecke(action, true); await druecke(action, false)

func zeige(punkt: Vector2) -> Vector2:
	var auf: Vector2 = get_tree().root.get_final_transform() * punkt
	Input.warp_mouse(auf); await _f(2)
	var e := InputEventMouseMotion.new(); e.position = auf; e.global_position = auf; Input.parse_input_event(e); await _f(1)
	return auf

func klicke(punkt: Vector2, knopf: int = MOUSE_BUTTON_LEFT) -> void:
	var auf: Vector2 = await zeige(punkt)
	for unten: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = knopf; e.pressed = unten; e.position = auf; e.global_position = auf
		Input.parse_input_event(e); await _f(2)

func ziehe(von: Vector2, bis: Vector2, knopf: int = MOUSE_BUTTON_LEFT) -> void:
	var auf: Vector2 = await zeige(von)
	var e := InputEventMouseButton.new(); e.button_index = knopf; e.pressed = true; e.position = auf; e.global_position = auf
	Input.parse_input_event(e); await _f(2)
	auf = await zeige(bis)
	var l := InputEventMouseButton.new(); l.button_index = knopf; l.pressed = false; l.position = auf; l.global_position = auf
	Input.parse_input_event(l); await _f(2)

func mitte(c: Control) -> Vector2:
	return c.get_global_rect().get_center()

func knopf(text: String) -> Button:
	for b: Button in hud.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text.begins_with(text): return b
	return null

## Haus ohne Kosten setzen; fertig = sofort fertig. at: untere Ecke
func haus(id: String, at: Vector3i, fertig: bool = true, dorf: Village = null, leer: bool = true) -> Building:
	var d: Village = v if dorf == null else dorf
	var data: Dictionary = w._buildings_data[id].duplicate(); data.erase("cost")
	if leer: data.erase("spawns")
	var b: Building = BuildMode.place(id, data, at, d, null, wa, w.get_node("Buildings"))
	b.data = w._buildings_data[id] if not leer else data
	w._on_building_placed(b)
	if fertig: b.add_work(100000.0)
	return b

func texte(fenster: Node) -> String:
	return "\n".join(fenster.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.is_visible_in_tree()).map(func(l: Label) -> String: return l.text))

func kasten() -> String:
	var c: GuideCard = card()
	if c == null: return "(kein Kasten)"
	return "%s [%s] %s | %s | %s" % ["" if c.visible else "(unsichtbar)", c._number.text, c._name.text, c._text.text, c._status.text]

func bild(name: String, drei_d: bool = true) -> void:
	if RenderingServer.get_rendering_device() == null: return  # ohne Zeichner kein Bild
	get_tree().root.disable_3d = not drei_d
	await _f(2)
	if RenderingServer.render_loop_enabled:
		await _shot(name, 2)
	else:  # Zeitraffer mit --disable-render-loop: nur hier zeichnen
		for i: int in 3: RenderingServer.force_draw(false); await _f(1)
		get_viewport().get_texture().get_image().save_png("res://" + name + ".png")
	get_tree().root.disable_3d = true
	for teil: Control in get_tree().root.find_children("*", "Control", true, false):  # ragt etwas hinaus?
		if (teil is PanelContainer or teil is Label or teil is Button) and teil.is_visible_in_tree() and not get_viewport().get_visible_rect().grow(0.5).encloses(teil.get_global_rect()):
			print("*    ragt hinaus: ", name, " ", teil.get_class(), " ", teil.get_global_rect(), " ", teil.get("text"))

func fensterflaeche(f: Control) -> Rect2:
	return (f.find_children("*", "PanelContainer", true, false)[0] as Control).get_global_rect()

## Dachmitte in der Karte
func dach(b: Building, hoch: float = 1.0) -> Vector2:
	var box: AABB = b.get_aim_aabb()
	return map._camera.unproject_position(box.get_center() + Vector3.UP * box.size.y * 0.5 * hoch)

func karte(an: bool) -> void:
	if map.active != an: await tippe("map_view")
	await _f(5)

# ---- Zusätze der Prüfung p73 ----
## Neues Spiel über die Knöpfe, ohne die Uhr anzuhalten
func neu(mode: String, klasse: String, stufe: String = "Mittel") -> void:
	get_tree().root.disable_3d = true
	await _f(10); _click("Neues Spiel", 0); await _f(3); _number(); _click(mode); await _f(3)
	if not mode.contains("friedlich"): _click(stufe); await _f(3)
	_click(klasse)
	await warte_welt()

func warte_welt() -> void:
	for i in 900:
		await _f(2)
		var s: Node = get_tree().current_scene
		if s != null and s.name == "World" and s.get("_world_access") != null: break
	nimm()
	while LoadingScreen.is_open(): await _f(1)
	for i in 600:
		await _f(2)
		if p._ground_loaded and p.is_on_floor(): break
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await _f(5)

func uhr(t: float) -> void:  # Uhr stellen, sie läuft weiter
	w._daylight.time = t; await _f(2)

func zeit(sek: float) -> void:
	var bis: float = w._play_time + sek
	while w._play_time < bis: await _f(1)

func blick(gier: float, nick: float) -> void:  # Grad; gier 0 = Norden, 90 = Osten
	p.rotation.y = deg_to_rad(-gier); p.get_node("Head").rotation.x = deg_to_rad(nick); await _f(2)

func hinweis() -> String: return hud._hint.text.replace("\n", " / ") if hud._hint.visible else "(kein Hinweis)"

func maus_drehen(dx: float, dy: float) -> void:
	var e := InputEventMouseMotion.new(); e.relative = Vector2(dx, dy); e.screen_relative = e.relative; Input.parse_input_event(e); await _f(1)

## Freier Bauplatz im echten Gelände nahe an dieser Stelle
func platz(id: String, um: Vector3, weit: int = 14) -> Variant:
	var g: Array = w._buildings_data[id]["size"]; var size := Vector3i(int(g[0]), int(g[1]), int(g[2]))
	var beste: Variant = null; var nah: float = INF
	for x: int in range(-weit, weit + 1):
		for z: int in range(-weit, weit + 1):
			var sx: int = floori(um.x) + x; var sz: int = floori(um.z) + z
			var y: int = wa.ground_y(sx, sz, floori(um.y) + 12, 40)
			if y < -900: continue
			var o: Vector3i = BuildMode.footprint_origin(Vector3i(sx, y, sz), size) if false else Vector3i(sx, y, sz)
			var d: float = Vector2(x, z).length()
			if d < nah and BuildMode.site_problem(o, size, v, wa) == "": nah = d; beste = o
	return beste

func klein(scale: float) -> void: get_viewport().scaling_3d_scale = scale

## Ein Bild ohne es zu speichern (Zeichenschleife ist aus)
func aufnahme(n: int = 1) -> Image:
	get_tree().root.disable_3d = false
	for i: int in n: RenderingServer.force_draw(false)
	var im: Image = get_viewport().get_texture().get_image(); get_tree().root.disable_3d = true
	im.convert(Image.FORMAT_RGB8); return im

func foto(name: String, n: int = 3) -> Image:
	var im: Image = null
	get_tree().root.disable_3d = false
	for i: int in n: RenderingServer.force_draw(false); await _f(1)
	im = get_viewport().get_texture().get_image(); get_tree().root.disable_3d = true
	im.convert(Image.FORMAT_RGB8); im.save_jpg("res://" + name + ".jpg", 0.92); print("* Bild ", name); return im

func mittel(im: Image) -> Vector3:
	var d: PackedByteArray = im.get_data(); var s := Vector3.ZERO; var n: int = 0
	for i: int in range(0, d.size() - 2, 21): s += Vector3(d[i], d[i + 1], d[i + 2]); n += 1
	return s / n

func abstand(a: Image, b: Image) -> Vector2:  # mittlerer Unterschied, Anteil der Punkte mit mehr als 12
	var x: PackedByteArray = a.get_data(); var y: PackedByteArray = b.get_data(); var s: int = 0; var viel: int = 0; var n: int = 0
	for i: int in range(0, x.size() - 2, 9):
		var u: int = maxi(absi(x[i] - y[i]), maxi(absi(x[i + 1] - y[i + 1]), absi(x[i + 2] - y[i + 2]))); s += u; n += 1
		if u > 12: viel += 1
	return Vector2(float(s) / n, 100.0 * viel / n)

## Fadenkreuz auf einen Punkt der Welt richten (Ich-Sicht)
func ziele(punkt: Vector3) -> void:
	var kopf: Node3D = p.get_node("Head"); var k: Vector3 = p.get_node("Head/ShoulderArm/SpringArm3D/Camera3D").global_position
	var r: Vector3 = (punkt - k).normalized()
	p.rotation.y = atan2(-r.x, -r.z); kopf.rotation.x = asin(clampf(r.y, -1.0, 1.0)); await _f(3)
func taste(code: Key, strg: bool = false) -> void:
	for step: Array in ([[KEY_CTRL, true], [code, true], [code, false], [KEY_CTRL, false]] if strg else [[code, true], [code, false]]):
		var e := InputEventKey.new(); e.physical_keycode = step[0]; e.pressed = step[1]; e.ctrl_pressed = strg and step[0] != KEY_CTRL or step == [KEY_CTRL, true]
		Input.parse_input_event(e); await _f(1)
	await _f(2)
func halte(action: String, bilder: int) -> void:
	await druecke(action, true); await _f(bilder - 2); await druecke(action, false)
func gehe(action: String, sek: float) -> void:
	await druecke(action, true); await zeit(sek); await druecke(action, false)
func lampen() -> int: return w._lights.find_children("*", "OmniLight3D", true, false).size()
func fackeln() -> Array: return w._lights.torches.keys()
func hab(id: String) -> int: return p.inventory.count(id)
## Feld (Schnellleiste), in dem dieser Gegenstand liegt, mit der Zahlentaste wählen
func nimm_in_hand(id: String) -> bool:
	for i: int in p.inventory.hotbar_size:
		if String(p.inventory.get_slot(i).get("item", "")) == id:
			await taste((KEY_1 + i) as Key); return p.inventory.selected == i
	return false
func inv() -> InventoryWindow: return hud.inventory_window
func feld_von(id: String) -> int:
	for i: int in p.inventory.size():
		if String(p.inventory.get_slot(i).get("item", "")) == id: return i
	return -1
## Fackeln im Inventar mit der Maus herstellen: Holz ins obere, Stock ins untere Feld, n-mal aufs Ergebnis
func stelle_fackeln_her(n: int) -> void:
	await tippe("inventory"); await _f(15)
	await klicke(mitte(inv()._slots[feld_von("wood")])); await klicke(mitte(inv()._grid_slots[0]))
	await klicke(mitte(inv()._slots[feld_von("stick")])); await klicke(mitte(inv()._grid_slots[3]))
	print("*  Raster belegt, Ergebnis: ", inv()._result_slot.tooltip_text, " | Sperrgrund: '", inv()._problem.text, "'")
	for i: int in n: await klicke(mitte(inv()._result_slot))
	await tippe("inventory")
func setze() -> Dictionary:
	var vorher: int = fackeln().size(); hud._hint.text = ""; var alt: Array = fackeln()
	await tippe("place"); await _f(2)
	var neue: Array = fackeln().filter(func(c: Vector3i) -> bool: return not c in alt)
	return {"neu": neue, "hinweis": hud._hint.text, "zahl": fackeln().size() - vorher}
## Knopf irgendwo im Bild, mit der Maus geklickt
func klick_knopf(wurzel: Node, text: String) -> bool:
	for b: Button in wurzel.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and (b.text.begins_with(text) or texte(b).begins_with(text)): await klicke(mitte(b)); return true
	print("= KEIN KNOPF ", text); return false
func laden_ueber_menue(foto_menue: String = "") -> void:
	if map.active: await tippe("map_view")
	await tippe("release_mouse"); await _f(5)
	if not await klick_knopf(hud, "Speichern und zum Startbildschirm"): print("= FALSCH: kein Knopf zum Speichern")
	v = null; w = null
	for i: int in 600:
		await _f(2)
		if get_tree().current_scene != null and get_tree().current_scene.name != "World": break
	await _f(30)
	if foto_menue != "": await foto(foto_menue)
	_click("Weiterspielen"); await warte_welt()
