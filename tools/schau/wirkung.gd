class Driver extends "res://_schau/helfer.gd":
	## Alles Kurzlebige (Effects) als Bildfolgen. Aufruf mit EXTRA="--fixed-fps 60": Dann ist ein Schritt genau 1/60 s, egal wie voll der Rechner
	## ist. Auswahl mit BLICKE: treffer, tod, rand, niederlage, karte.
	## BLICKE="treffer tod" RES=960x540 EXTRA="--fixed-fps 60" tools/schauen.sh <name> tools/schau/wirkung.gd 900
	const LONG: Array[int] = [0, 2, 6, 12, 21, 36, 60, 90, 132]  # 0,03 bis 2,2 s
	var _w: Node
	var _p: Player
	var _at: Vector3  ## Boden unter der Figur, Mitte des Blocks
	func _wants(name: String) -> bool:
		var wanted: String = OS.get_environment("BLICKE")
		return wanted == "" or name in wanted.split(" ")
	func _foe(id: String, side: float, ahead: float, turn: float) -> Villager:
		var unit: Villager = _put(_w, _w._ai.village, id, _at + Vector3(side, 0.05, -ahead)); unit.set_physics_process(false); unit.rotation.y = turn; return unit
	func _gone(units: Array) -> void:
		for unit: Villager in units: _w._ai.village.units.erase(unit); unit.queue_free()
	func run() -> void:
		_blind(); OS.set_environment("STUFE", "Schwer")
		_w = await _start("Normal", "Krieger"); GameSession.slot = 0; _w._autosave_seconds = 0.0; _w._viewer.view_distance = 80; _w._ai.village.unit_limit = 99
		_p = _w._player; await _settled(600.0); var ground: Vector3i = await _flat(_w, 14); await _settled(600.0)
		_at = Vector3(ground) + Vector3(0.5, 0.0, 0.5); _p._set_window(null); _p.inventory.load_state({}); _p._hud.visible = false; _p._head.rotation.x = -0.12; await _f(5); _photo(20)
		if _wants("treffer"):
			var front: Villager = _foe("swordsman", -0.9, 3.4, PI); var side: Villager = _foe("archer", 0.9, 3.4, PI / 2.0); await _f(30)
			_sheet("treffer", await _film([0, 1, 2, 4, 6, 8, 11, 21], func() -> void: front.take_damage(1.0, _p); side.take_damage(1.0, _p)), 4); _gone([front, side])
		if _wants("tod"):
			var front: Villager = _foe("swordsman", -1.1, 3.8, PI); var side: Villager = _foe("archer", 1.1, 3.8, PI / 2.0); await _f(30)
			_sheet("tod", await _film(LONG, func() -> void: front.take_damage(1e5, _p); side.take_damage(1e5, _p)), 3)
		if _wants("rand"):
			var foe: Villager = _foe("swordsman", 0.0, 2.2, PI); await _f(30)
			_sheet("rand", await _film([0, 1, 6, 12, 18, 24, 30, 38], func() -> void: _p.take_damage(1.0, foe)), 4); _gone([foe])
		if _wants("karte"):
			var units: Array = range(8).map(func(i: int) -> Villager: return _foe(["swordsman", "archer", "clubman", "spearman"][i % 4], i % 4 * 1.6 - 2.4, 2.0 + i / 4 * 2.0, PI))
			_p._set_map_view(true); await _f(60); await _settled(300.0)
			_sheet("karte", await _film(LONG, func() -> void:
				for i: int in units.size(): units[i].take_damage(1.0 if i % 2 == 0 else 1e5, _p)), 3, 0.5, Rect2(0.25, 0.25, 0.5, 0.5)); _p._set_map_view(false); await _f(5)
		if _wants("niederlage"):
			_sheet("niederlage", await _film([0, 1, 10, 30, 45, 60, 75, 100], func() -> void: _p.take_damage(1e6)), 4)
		get_tree().quit(0)
