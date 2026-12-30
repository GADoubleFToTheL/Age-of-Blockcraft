class Driver extends "res://_schau/helfer.gd":
	## Alles Kurzlebige (Effects) als Bildfolgen. Aufruf mit EXTRA="--fixed-fps 60": Dann ist ein Schritt genau 1/60 s, egal wie voll der Rechner
	## ist. Auswahl mit BLICKE: treffer, hieb, tod, liegen, rand, abbau, zielen, farben, geschosse, pfeil, rakete, haus, explosion, nacht, karte,
	## karte_explosion, karte_haus, fenster, niederlage, schlacht.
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
			var player: Player = world._player; var mining: BlockInteraction = player._interaction
			if time < seconds:
				player.swing(); mining._break_open(cell, world._world_access.blocks[world._world_access.block_at(cell)], time / seconds)
				if floorf(time / 0.3) > floorf((time - delta) / 0.3): Effects.chips(AABB(Vector3(cell), Vector3.ONE), player._head.global_position, world._world_access.blocks[world._world_access.block_at(cell)], many)
			time += delta
			if time >= seconds and mining._cursor.visible: mining._cursor.visible = false; world._world_access.remove(cell)
			if time >= seconds + BlockInteraction.CRACKS_STAY: mining._cracks.visible = false; set_process(false)
	func _dig(name: String, block: String, tool: String, seconds: float, steps: Array) -> void:
		var cell: Vector3i = Vector3i(_at.floor()) + Vector3i(0, 1, -2); _w._world_access.set_block(cell + Vector3i.DOWN, "stone"); _w._world_access.set_block(cell, block)
		_p.inventory.load_state({}); _p.inventory._slots[0] = {} if tool == "" else {"item": tool, "count": 1}; _p.inventory.select(0); _p._interaction.set_process(false)
		var box: AABB = _p._interaction._frame_of(cell); _p._interaction._cracks.scale = box.size * 1.004  # um das Laub geht der Rahmen außen herum
		_p._interaction._cursor.transform = Transform3D(Basis.from_scale(box.size), Vector3(cell) + box.position); _p._interaction._cursor.visible = true; await _f(5); await _settled(300.0)
		var digger := Digger.new(); digger.world = _w; digger.cell = cell; digger.seconds = seconds; digger.many = 2 if tool == "" else 4
		_sheet(name, await _film(steps, func() -> void: _w.add_child(digger)), 5); digger.free(); _p._interaction.set_process(true); await _f(90)
	func _ranged(path: String, id: String) -> Dictionary:
		var data: Dictionary = GameData.load_json(path)[id]; return data.get("equipment", data)["ranged"]
	func _fly(from: Vector3, to: Vector3, ranged: Dictionary) -> Arrow:
		return Arrow.create(_w, _at + from, _at + to, 1.0, ranged, null, _w._world_access)
	func _bang(name: String, at: Vector3) -> void:
		_sheet(name, await _film(LONG, func() -> void: Explosion.blast(_at + at, 1.0, _ranged(GameData.ITEMS_PATH, "rocket_launcher")["explosion"], null, _w._world_access, null)), 3); await _f(120)
	func _foe(id: String, side: float, ahead: float, turn: float) -> Villager:
		var unit: Villager = _put(_w, _w._ai.village, id, _at + Vector3(side, 0.05, -ahead)); unit.set_physics_process(false); unit.rotation.y = turn; return unit
	func _house(id: String, at: Vector3, as_site: bool = false, village: Village = null) -> Building:
		var data: Dictionary = _w._buildings_data[id].duplicate(); data.erase("cost"); data.erase("spawns"); var size: Vector3i = Building.size_of(data)
		var house: Building = BuildMode.place(id, data, Vector3i((_at + at).floor()) - Vector3i(size.x / 2, 0, size.z / 2), _w._village if village == null else village, null, _w._world_access, _w.get_node("Buildings"), as_site)
		if as_site: house.add_work(house.build_time() * 0.6)
		return house
	func _gone(units: Array) -> void:
		for unit: Villager in units: _w._ai.village.units.erase(unit); unit.queue_free()
	func run() -> void:
		_blind(); OS.set_environment("STUFE", "Schwer")
		_w = await _start("Normal", "Krieger"); GameSession.slot = 0; _w._autosave_seconds = 0.0; _w._viewer.view_distance = 80; _w._ai.village.unit_limit = 99
		_p = _w._player; await _settled(600.0); var ground: Vector3i = await _flat(_w, 14); await _f(5); await _settled(600.0)
		_at = Vector3(ground) + Vector3(0.5, 0.0, 0.5); _p._set_window(null); _p.inventory.load_state({}); _p._hud.visible = false; _p._head.rotation.x = -0.12; await _f(5); _photo(20)
		Effects._node._now += 20000.0  # wie nach fünf Stunden: Ihre Uhr läuft in den Shadern als kleine Zahl und darf nicht ungenau werden
		if _wants("treffer"):
			var front: Villager = _foe("swordsman", -0.9, 3.4, PI); var side: Villager = _foe("archer", 0.9, 3.4, PI / 2.0); await _f(30)
			_sheet("treffer", await _film([0, 1, 2, 4, 6, 8, 11, 21], func() -> void: front.take_damage(1.0, _p); side.take_damage(1.0, _p)), 4); _gone([front, side])
		if _wants("hieb"):  # der eigene Hieb mit dem Schwert aus beiden Sichten, dazu ein Soldat von der Seite
			for outside: bool in [false, true]:
				_p.inventory._slots[0] = {"item": "iron_sword", "count": 1}; _p.inventory.select(0); _p._set_third_person(outside); var foe: Villager = _foe("swordsman", 0.0, 2.2, PI); await _f(40)
				_sheet("hieb_schulter" if outside else "hieb_ich", await _film([0, 1, 2, 3, 5, 7, 9, 14], func() -> void: _p.swing(); foe.take_damage(1.0, _p); _p.slash()), 4); _gone([foe]); await _f(30)
			_p._set_third_person(false); _p.inventory.load_state({}); var own: Villager = _put(_w, _w._village, "swordsman", _at + Vector3(-0.75, 0.05, -3.2)); own.set_physics_process(false); own.rotation.y = -PI / 2.0
			var other: Villager = _foe("clubman", 0.75, 3.2, PI / 2.0); await _f(30)
			_sheet("hieb_soldat", await _film([0, 1, 2, 3, 5, 7, 9, 14], func() -> void: own._figure.slash(); other.take_damage(1.0, own)), 4); _gone([other]); _w._village.units.erase(own); own.queue_free()
		if _wants("tod"):
			var front: Villager = _foe("swordsman", -1.1, 3.8, PI); var side: Villager = _foe("archer", 1.1, 3.8, PI / 2.0); await _f(30)
			_sheet("tod", await _film(LONG, func() -> void: front.take_damage(1e5, _p); side.take_damage(1e5, _p)), 3)
		if _wants("liegen"):  # von links: Rücken zur Wand, zur Grube und zum Haus, auf einer Säule, in einem Loch
			var world: WorldAccess = _w._world_access; var o := Vector3i(_at.floor()); var house: Building = _house("hut", Vector3(0.5, 0.0, -9.0))
			for x: int in range(-6, -2):
				for y: int in 3: world.set_block(o + Vector3i(x, y, -6), "stone")
			for x: int in range(-2, 0):
				for z: int in range(-8, -5):
					for y: int in 3: world.remove(o + Vector3i(x, -1 - y, z))
			world.set_block(o + Vector3i(4, 0, -5), "stone"); world.remove(o + Vector3i(6, -1, -5))
			for y: int in 2: world.set_block(o + Vector3i(0, y, 0), "stone")
			await _f(5); await _settled(300.0); _p._put_at(_at + Vector3(0.0, 2.05, 0.0)); _p._head.rotation.x = -0.3; await _f(20)
			var units: Array = [_foe("spearman", -4.0, 4.7, PI), _foe("clubman", -1.5, 4.5, PI), _foe("swordsman", 1.2, 0.0, PI), _foe("archer", 4.0, 5.0, PI), _foe("pistoleer", 6.0, 5.0, PI)]
			units[2].global_position.z = house.get_aim_aabb().end.z + 0.45; units[3].global_position.y += 1.0; units[4].global_position.y -= 1.0; await _f(30)
			_sheet("liegen", await _film([0, 8, 16, 24, 40, 80], func() -> void: units.map(func(unit: Villager) -> void: unit.take_damage(1e5, _p))), 2); await _f(90)
			house.queue_free(); for y: int in 2: world.remove(o + Vector3i(0, y, 0))
			_p._put_at(_at + Vector3(0.0, 0.05, 0.0)); _p._head.rotation.x = -0.12; await _f(20)
		if _wants("rand"):
			var foe: Villager = _foe("swordsman", 0.0, 2.2, PI); await _f(30)
			_sheet("rand", await _film([0, 1, 6, 12, 18, 24, 30, 38], func() -> void: _p.take_damage(1.0, foe)), 4); _gone([foe])
		if _wants("abbau"):
			await _dig("abbau_werkzeug", "stone", "iron_pickaxe", 0.9, [0, 2, 10, 20, 30, 38, 50, 53, 56, 60, 66, 75, 90, 105, 118])
			await _dig("abbau_hand", "log", "", 1.5, [0, 2, 20, 40, 60, 75, 88, 91, 94, 100, 108, 116, 130, 145, 155])
			await _dig("abbau_erde", "grass", "", 0.9, [0, 2, 10, 20, 30, 38, 50, 53, 56, 60, 66, 75, 90, 105, 118])
			await _dig("abbau_laub", "leaves", "", 0.6, [0, 2, 8, 14, 20, 26, 32, 35, 38, 42, 48, 58, 72, 86, 100])
		if _wants("zielen"):  # die Winkel um den angezielten Block auf hellem und dunklem Grund: Tag, darunter Nacht
			var cell: Vector3i = Vector3i(_at.floor()) + Vector3i(0, 0, -3); var cursor: MeshInstance3D = _p._interaction._cursor; var images: Array = []; _p._interaction.set_process(false); _p._head.rotation.x = -0.35
			for hour: float in [0.35, 0.86]:
				_w._daylight.hold(hour); await _f(60)
				for block: String in ["grass", "stone", "log", "snow", "sand"]:
					_w._world_access.set_block(cell, block); cursor.transform = Transform3D(Basis.IDENTITY, Vector3(cell)); cursor.visible = true; await _f(5); await _settled(300.0); images.append(_photo())
			_sheet("zielen", images, 5, 1.0, Rect2(0.3, 0.2, 0.4, 0.55)); cursor.visible = false; _w._world_access.remove(cell); _w._daylight.hold(0.35); _p._head.rotation.x = -0.12; _p._interaction.set_process(true); await _f(60)
		if _wants("farben"):  # je Block kurz nach dem Zerspringen
			var images: Array = []
			for block: String in _w._world_access.blocks:
				var cell: Vector3i = Vector3i(_at.floor()) + Vector3i(0, 1, -3); _w._world_access.set_block(cell, block); await _f(5); await _settled(300.0)
				images.append(_photo()); _w._world_access.remove(cell); await _f(8); images.append(_photo()); await _f(80)
			_sheet("farben", images, 8, 0.4, Rect2(0.25, 0.25, 0.5, 0.5))
		if _wants("geschosse"):  # stehen still in der Luft: von der Seite, darunter schräg von hinten
			var kinds: Array = [_ranged(GameData.ITEMS_PATH, "bow"), _ranged(GameData.UNITS_PATH, "leader"), _ranged(GameData.ITEMS_PATH, "rocket_launcher"), _ranged(GameData.UNITS_PATH, "rocketeer")]
			var images: Array = []
			for away: Vector3 in [Vector3(9, 0, 0), Vector3(5, 0.5, -9)]:
				for kind: Dictionary in kinds:
					var shot: Arrow = _fly(Vector3(-0.3, 1.5, -1.9), Vector3(-0.3, 1.5, -1.9) + away, kind); shot.set_process(false); await _f(3); images.append(_photo()); shot.free()
			_sheet("geschosse", images, 4, 1.0, Rect2(0.25, 0.25, 0.5, 0.5))
		if _wants("pfeil"):  # nach vorn und quer durchs Bild, in Stämme und in den Boden: Pfeil und Speer
			var ground_cell := Vector3i(_at.floor()); _w._world_access.remove(ground_cell + Vector3i(0, 0, -2))
			for y: int in 3: _w._world_access.set_block(ground_cell + Vector3i(1, y, -6), "log"); _w._world_access.set_block(ground_cell + Vector3i(-3, y, -5), "log")
			var bow: Dictionary = _ranged(GameData.ITEMS_PATH, "bow"); var spear: Dictionary = _ranged(GameData.UNITS_PATH, "leader")
			await _f(5); await _settled(300.0); _sheet("pfeil", await _film([0, 6, 12, 18, 30, 120, 370, 385], func() -> void:
				for shot: Array in [[bow, Vector3(0.2, 1.4, -1.0), Vector3(1.0, 1.7, -5.5)], [bow, Vector3(-0.2, 1.4, -1.0), Vector3(-1.0, 0.8, -5.0)], [bow, Vector3(3.5, 1.4, -5.0), Vector3(-2.5, 2.1, -5.0)],
					[spear, Vector3(3.5, 1.4, -4.8), Vector3(-2.5, 1.2, -4.8)], [spear, Vector3(3.0, 1.4, -3.5), Vector3(0.9, 0.9, -3.5)]]: _fly(shot[1], shot[2], shot[0])), 4)
		if _wants("rakete"):
			_sheet("rakete", await _film([0, 4, 9, 14, 19, 24, 27, 33, 45], func() -> void: _fly(Vector3(0.3, 1.3, -0.8), Vector3(-1.5, 0.2, -11.0), _ranged(GameData.ITEMS_PATH, "rocket_launcher"))), 3); await _f(120)
		if _wants("haus"):  # getroffen, dann stürzt es ein; dasselbe mit einer Baustelle und einem großen Haus
			for y: int in 2: _w._world_access.remove(Vector3i(_at.floor()) + Vector3i(0, y, -2))  # steht nach „abbau“ noch im Weg
			var hut: Building = _house("hut", Vector3(0.0, 0.0, -5.0)); await _f(30); _sheet("haus_treffer", await _film([0, 1, 3, 6, 12, 21, 36, 48], func() -> void: hut.take_damage(1.0, _p)), 4)
			_sheet("haus_einsturz", await _film(LONG, func() -> void: hut.take_damage(1e6, _p)), 3); await _f(30)
			var site: Building = _house("hut", Vector3(0.0, 0.0, -5.0), true); await _f(30); _sheet("haus_baustelle", await _film(LONG, func() -> void: site.demolish()), 3); await _f(30)
			var hall: Building = _house("barracks", Vector3(0.0, 0.0, -7.0)); await _f(30); _sheet("haus_gross", await _film(LONG, func() -> void: hall.take_damage(1e6, _p)), 3); await _f(30)
		if _wants("explosion"): _p.rotation.y = PI / 2.0; await _f(3); await _bang("explosion", Vector3(-8.0, 0.3, 0.0))
		if _wants("nacht"): _w._daylight.hold(0.86); _p.rotation.y = -PI / 2.0; await _f(90); _photo(10); await _bang("explosion_nacht", Vector3(8.0, 0.3, 0.0)); _w._daylight.hold(0.35); _p.rotation.y = 0.0; await _f(60)
		if _wants("karte"):
			var units: Array = range(8).map(func(i: int) -> Villager: return _foe(["swordsman", "archer", "clubman", "spearman"][i % 4], i % 4 * 1.6 - 2.4, 2.0 + i / 4 * 2.0, PI))
			_p._set_map_view(true); await _f(60); await _settled(300.0)
			_sheet("karte", await _film(LONG, func() -> void:
				for i: int in units.size(): units[i].take_damage(1.0 if i % 2 == 0 else 1e5, _p)), 3, 0.5, Rect2(0.25, 0.25, 0.5, 0.5)); _p._set_map_view(false); await _f(5)
		if _wants("karte_explosion"):
			_p._set_map_view(true); await _f(60); await _settled(300.0)
			_sheet("karte_explosion", await _film(LONG, func() -> void:
				for x: int in [-5, 5]: Explosion.blast(_at + Vector3(x, 0.3, 6.0), 1.0, {"radius": 3.0}, null, null, null)), 3, 0.5, Rect2(0.25, 0.25, 0.5, 0.5)); _p._set_map_view(false); await _f(5)
		if _wants("karte_haus"):  # links getroffen, in der Mitte stürzt eins ein, rechts eine Baustelle
			var houses: Array = [_house("hut", Vector3(-7.0, 0.0, 0.0)), _house("barracks", Vector3(1.0, 0.0, -6.0)), _house("hut", Vector3(8.0, 0.0, 1.0), true)]
			_p._set_map_view(true); await _f(60); await _settled(300.0)
			_sheet("karte_haus", await _film(LONG, func() -> void: houses[0].take_damage(1.0, _p); houses[1].take_damage(1e6, _p); houses[2].take_damage(1e6, _p)), 3, 0.7, Rect2(0.15, 0.15, 0.7, 0.7))
			houses[0].take_damage(1e6); _p._set_map_view(false); await _f(5)
		if _wants("schlacht"):  # Freund und Feind nah und fern, jeder zweite verletzt, dahinter ein heiles und ein beschädigtes Haus des Gegners: Tag, Nacht, Karte
			var units: Array = []; var kinds: Array[String] = ["swordsman", "archer", "clubman", "spearman"]
			for y: int in 2: _w._world_access.remove(Vector3i(_at.floor()) + Vector3i(0, y, -2))  # steht nach „abbau“ noch im Weg
			_p.inventory.load_state({}); _p.inventory._slots[0] = {"item": "iron_sword", "count": 1}; _p.inventory.select(0)
			for i: int in 6:
				units.append(_foe(kinds[i % 4], [-0.9, 0.5, -2.6, 1.6, -0.6, -3.6][i], [1.9, 3.4, 5.0, 7.0, 9.5, 12.5][i], PI))
				var own: Villager = _put(_w, _w._village, kinds[i % 4], _at + Vector3([1.5, -2.2, 3.0, -0.6, 3.4, -2.2][i], 0.05, -[2.6, 4.0, 4.6, 6.0, 8.5, 11.0][i])); own.set_physics_process(false); own.rotation.y = -0.3; units.append(own)
			var houses: Array = [_house("hut", Vector3(-7.5, 0.0, -11.0), false, _w._ai.village), _house("hut", Vector3(8.5, 0.0, -11.0), false, _w._ai.village)]
			houses[1].take_damage(houses[1].max_health * 0.5); _p._put_at(_at + Vector3(0.0, 0.05, 0.0))
			for i: int in units.size():
				if i % 4 < 2: units[i].take_damage(units[i].max_health * [0.35, 0.7, 0.5][i / 4])
			await _f(90)
			for hour: float in [0.35, 0.86]: _w._daylight.hold(hour); await _f(90); _photo(10).save_png("res://schlacht_%s.png" % ("tag" if hour < 0.5 else "nacht"))
			_w._daylight.hold(0.35); _p._set_map_view(true); await _f(60); await _settled(300.0); _photo(10).save_png("res://schlacht_karte.png"); print("* schlacht"); _p._set_map_view(false); await _f(5)
			for unit: Villager in units: (_w._ai.village if unit in _w._ai.village.units else _w._village).units.erase(unit); unit.queue_free()
			for house: Building in houses: house.take_damage(1e6)
			await _f(120)
		if _wants("fenster"):  # getroffen und dann besiegt, während das Inventar offen ist
			_p._hud.visible = true; _p._set_window(_p._hud.inventory_window); await _f(30)
			var images: Array = await _film([0, 3, 60], func() -> void: _p.take_damage(1.0)); images.append_array(await _film([1, 40, 110], func() -> void: _p.take_damage(1e6)))
			_sheet("fenster", images, 3); _p._hud.visible = false; await _f(60)
		if _wants("niederlage"):
			_sheet("niederlage", await _film([0, 1, 10, 30, 45, 60, 75, 100], func() -> void: _p.take_damage(1e6)), 4)
		get_tree().quit(0)
