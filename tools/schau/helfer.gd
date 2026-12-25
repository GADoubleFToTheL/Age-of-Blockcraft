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
func _click(text: String, nth: int = 0) -> bool:
	var found: Array = get_tree().root.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.is_visible_in_tree() and (b.title.text if b is PictureButton else b.text).begins_with(text))
	if found.size() <= nth: print("KEIN KNOPF ", text); return false
	found[nth].pressed.emit(); return true
func _act(name: String) -> void:
	for p: bool in [true, false]:
		var e := InputEventAction.new(); e.action = name; e.pressed = p; Input.parse_input_event(e); await _f(1)
func _key(code: int) -> void:
	for p: bool in [true, false]:
		var e := InputEventKey.new(); e.physical_keycode = code; e.pressed = p; Input.parse_input_event(e); await _f(1)
## Startet eine Partie über die Knöpfe des Startbildschirms.
func _start(mode: String, klasse: String) -> Node:
	await _f(10); _click("Neues Spiel", 0); await _f(3); _click(mode); await _f(3)
	if not mode.contains("friedlich"):
		_click(OS.get_environment("STUFE") if OS.get_environment("STUFE") != "" else "Mittel"); await _f(3)
	_click(klasse)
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
