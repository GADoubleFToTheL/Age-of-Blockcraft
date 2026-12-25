class Driver extends "res://_schau/helfer.gd":
	## Alles Kurzlebige (Effects) als Bildfolgen. Aufruf mit EXTRA="--fixed-fps 60": Dann ist ein Schritt genau 1/60 s, egal wie voll der Rechner
	## ist. Auswahl mit BLICKE: treffer, tod, rand, abbau, farben, karte, niederlage.
	## BLICKE="treffer tod" RES=960x540 EXTRA="--fixed-fps 60" tools/schauen.sh <name> tools/schau/wirkung.gd 900
	const LONG: Array[int] = [0, 2, 6, 12, 21, 36, 60, 90, 132]  # 0,03 bis 2,2 s
	var _w: Node
	var _p: Player
	var _at: Vector3  ## Boden unter der Figur, Mitte des Blocks
	func _wants(name: String) -> bool:
		var wanted: String = OS.get_environment("BLICKE")
		return wanted == "" or name in wanted.split(" ")
	## Baut den Block cell in seconds Sekunden ab, wie es die Figur täte. Ihr eigener Takt für Töne hängt an der echten Uhr, in einer Bildfolge also
	## daran, wie voll der Rechner ist: Darum läuft er hier nach.
	class Digger extends Node:
		var world: Node; var cell: Vector3i; var seconds: float; var many: int; var time: float = 0.0
		func _process(delta: float) -> void:
			var player: Player = world._player; var block: Dictionary = world._world_access.blocks[world._world_access.block_at(cell)]; player.swing(); player._interaction._set_progress(time / seconds)
			if floorf(time / 0.3) > floorf((time - delta) / 0.3): Effects.chips(AABB(Vector3(cell), Vector3.ONE), player._head.global_position, block, many)
			time += delta
			if time >= seconds: player._interaction._set_progress(0.0); player._interaction._cursor.visible = false; world._world_access.remove(cell); set_process(false)
	func _dig(name: String, block: String, tool: String, seconds: float, steps: Array) -> void:
		var cell: Vector3i = Vector3i(_at.floor()) + Vector3i(0, 1, -2); _w._world_access.set_block(cell + Vector3i.DOWN, "stone"); _w._world_access.set_block(cell, block)
		_p.inventory.load_state({}); _p.inventory._slots[0] = {} if tool == "" else {"item": tool, "count": 1}; _p.inventory.select(0); _p._interaction.set_process(false)
		_p._interaction._cursor.transform = Transform3D(Basis.IDENTITY, Vector3(cell)); _p._interaction._cursor.visible = true; await _f(5); await _settled(300.0)
		var digger := Digger.new(); digger.world = _w; digger.cell = cell; digger.seconds = seconds; digger.many = 2 if tool == "" else 4
		_sheet(name, await _film(steps, func() -> void: _w.add_child(digger)), 5); digger.free(); _p._interaction.set_process(true); await _f(90)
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
		if _wants("abbau"):
			await _dig("abbau_werkzeug", "stone", "iron_pickaxe", 0.9, [0, 2, 10, 20, 30, 38, 50, 53, 56, 60, 66, 75, 90, 105, 118])
			await _dig("abbau_hand", "log", "", 1.5, [0, 2, 20, 40, 60, 75, 88, 91, 94, 100, 108, 116, 130, 145, 155])
		if _wants("farben"):  # je Block kurz nach dem Zerspringen
			var images: Array = []
			for block: String in _w._world_access.blocks:
				var cell: Vector3i = Vector3i(_at.floor()) + Vector3i(0, 1, -3); _w._world_access.set_block(cell, block); await _f(5); await _settled(300.0)
				images.append(_photo()); _w._world_access.remove(cell); await _f(8); images.append(_photo()); await _f(80)
			_sheet("farben", images, 8, 0.4, Rect2(0.25, 0.25, 0.5, 0.5))
		if _wants("karte"):
			var units: Array = range(8).map(func(i: int) -> Villager: return _foe(["swordsman", "archer", "clubman", "spearman"][i % 4], i % 4 * 1.6 - 2.4, 2.0 + i / 4 * 2.0, PI))
			_p._set_map_view(true); await _f(60); await _settled(300.0)
			_sheet("karte", await _film(LONG, func() -> void:
				for i: int in units.size(): units[i].take_damage(1.0 if i % 2 == 0 else 1e5, _p)), 3, 0.5, Rect2(0.25, 0.25, 0.5, 0.5)); _p._set_map_view(false); await _f(5)
		if _wants("niederlage"):
			_sheet("niederlage", await _film([0, 1, 10, 30, 45, 60, 75, 100], func() -> void: _p.take_damage(1e6)), 4)
		get_tree().quit(0)
