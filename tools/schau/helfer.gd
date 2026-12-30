class_name Helf
extends Node
## Gemeinsame Helfer für die Klassen-Spieltests
func _f(n: int) -> void:
	for i in n: await get_tree().process_frame
func _sec(t: float) -> void:
	var until: int = Time.get_ticks_msec() + int(t * 1000)
	while Time.get_ticks_msec() < until: await get_tree().process_frame
func _shot(name: String, frames: int = 2) -> void:
	await _f(frames)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://" + name + ".png")
## Drückt den Knopf, der auf Deutsch so anfängt, auch wenn das Spiel gerade Englisch spricht.
func _click(text: String, nth: int = 0) -> bool:
	var found: Array = get_tree().root.find_children("*", "Button", true, false).filter(func(b: Button) -> bool:
		var shown: String = b.title.text if b is PictureButton else b.text
		return b.is_visible_in_tree() and (shown.begins_with(text) or shown.begins_with(GameData.say(text))))
	if found.size() <= nth: print("KEIN KNOPF ", text); return false
	found[nth].pressed.emit(); return true
## Wählt eine Kachel im Startbildschirm und geht mit dem blauen Knopf weiter.
func _choose(text: String) -> void:
	_click(text); await _f(1)
	get_tree().root.find_children("*", "MainMenu", true, false)[0]._panel.actions.get_child(0).pressed.emit(); await _f(3)
func _act(name: String) -> void:
	for p: bool in [true, false]:
		var e := InputEventAction.new(); e.action = name; e.pressed = p; Input.parse_input_event(e); await _f(1)
func _key(code: int) -> void:
	for p: bool in [true, false]:
		var e := InputEventKey.new(); e.physical_keycode = code; e.pressed = p; Input.parse_input_event(e); await _f(1)
## Trägt auf der Seite mit den Modi die Zahl der Welt ein (ZAHL, Vorgabe 1): Sonst wären Bilder und Messungen nicht vergleichbar.
func _number() -> void:
	var field := get_tree().root.find_child("WorldNumber", true, false) as LineEdit
	field.text = OS.get_environment("ZAHL") if OS.get_environment("ZAHL") != "" else "1"; field.text_changed.emit(field.text)
## Startet eine Partie über die Knöpfe des Startbildschirms.
func _start(mode: String, klasse: String) -> Node:
	await _f(10); _click("Neues Spiel", 0); await _f(3); _number(); await _choose(mode)
	if not mode.contains("friedlich"): await _choose(OS.get_environment("STUFE") if OS.get_environment("STUFE") != "" else "Mittel")
	await _choose(klasse)
	for i in 900:
		await _f(2)
		var s: Node = get_tree().current_scene
		if s != null and s.name == "World" and s.get("_world_access") != null: break
	var w: Node = get_tree().current_scene
	w._daylight.hold(0.35)  # immer mittags, sonst sind Bilder und Messungen nicht vergleichbar
	while LoadingScreen.is_open(): await _f(1)
	for i in 400:
		await _f(2)
		if w._player._ground_loaded: break
	var p := Vector3i(w._player.global_position)
	for i in 200:
		if w._world_access.is_area_loaded(AABB(Vector3(p) - Vector3(24, 20, 24), Vector3(48, 40, 48))): break
		await _f(5)
	for i in 900:  # sie kommt aus 40 Blöcken Höhe herunter
		if w._player.is_on_floor(): break
		await _f(1)
	await _f(20)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	return w
## Ebene Fläche rund um die Figur
func _flat(w: Node, r: int = 12) -> Vector3i:
	var o := Vector3i(w._player.global_position.floor()); var wa: WorldAccess = w._world_access
	for x in range(-r, r + 1):
		for z in range(-r, r + 1):
			for y in range(0, 12):
				var c := o + Vector3i(x, y, z)
				if wa.is_solid(c): wa.remove(c)  # nicht am Spiel vorbei: Sonst fehlt es im Spielstand
			wa.set_block(o + Vector3i(x, -1, z), "grass")
			wa.set_block(o + Vector3i(x, -2, z), "stone")
	await _sec(1.5)
	w._player.global_position = Vector3(o) + Vector3(0.5, 0.1, 0.5); w._player.velocity = Vector3.ZERO; w._player.rotation.y = 0.0
	await _sec(0.5)
	return o
## Nach VoxelTool.do_box, das am Spiel vorbeigeht: Ohne diese Meldung gilt die eingeebnete Fläche weiter als unterirdisch und hat dunkle Rechtecke.
func _dug(w: Node, from: Vector3i, to: Vector3i) -> void:
	var access: WorldAccess = w._world_access
	for x: int in range(from.x, to.x + 1):
		for z: int in range(from.z, to.z + 1): access.changed.emit(Vector3i(x, access.generator.get_height(x, z), z))
func _put(w: Node, village: Village, id: String, at: Vector3) -> Villager:
	return w._add_unit(village, id, "", at)
func run() -> void: pass


## Wartet, bis das Gelände fertig aufgebaut ist (sonst kommen Änderungen an Blöcken erst viel später ins Bild).
func _settled(limit: float = 25.0) -> void:
	var t: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < limit * 1000.0:
		var tasks: Dictionary = VoxelEngine.get_stats()["tasks"]
		if int(tasks["meshing"]) + int(tasks["main_thread"]) + int(tasks["generation"]) == 0:
			return
		await _f(2)


## Ab jetzt zeichnet das Spiel nur noch, wenn _photo() es verlangt. Alles dazwischen läuft so schnell wie ganz ohne Bild.
func _blind() -> void:
	RenderingServer.render_loop_enabled = false
## Das Bild von genau jetzt. Nach _blind() der einzige Augenblick, in dem gezeichnet wird; warm = so oft vorher schon (Himmel, neue Shader).
func _photo(warm: int = 0) -> Image:
	for i: int in warm + 1: RenderingServer.force_draw()
	var image: Image = get_viewport().get_texture().get_image(); image.convert(Image.FORMAT_RGB8); return image
## Mehrere Bilder als eine Tafel; part = welcher Teil jedes Bilds (0 bis 1), scale = wie stark verkleinert.
func _sheet(name: String, images: Array, columns: int, scale: float = 0.5, part: Rect2 = Rect2(0, 0, 1, 1)) -> void:
	var whole := Vector2(images[0].get_size()); var size := Vector2i(whole * part.size * scale); var rows: int = ceili(images.size() / float(columns))
	var sheet := Image.create_empty(columns * (size.x + 4), rows * (size.y + 4), false, Image.FORMAT_RGB8); sheet.fill(Color("#3a332c"))
	for i: int in images.size():
		var cut: Image = images[i].get_region(Rect2i(Rect2(whole * part.position, whole * part.size))); cut.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(cut, Rect2i(Vector2i.ZERO, size), Vector2i(i % columns, i / columns) * (size + Vector2i(4, 4)))
	sheet.save_png("res://%s.png" % name); print("* ", name)
## Bildfolge: Bild 0 ist der Augenblick davor, dann läuft start, danach je ein Bild nach so vielen Schritten. Mit EXTRA="--fixed-fps 60" ist ein
## Schritt genau 1/60 s, egal wie voll der Rechner ist.
func _film(steps: Array, start: Callable) -> Array:
	var images: Array = []
	for i: int in int(steps[-1]) + 1:
		if i == 1: start.call()
		if i > 0: await get_tree().process_frame
		if i in steps: images.append(_photo())
	return images
