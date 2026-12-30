class Driver extends "res://_schau/helfer.gd":
	## Wie oft und wie lange stecken im Gedränge zwei Leute desselben Dorfes ineinander (Mitten näher als 0,3 Blöcke)? Sieben Lagen zu 14 Sekunden, alle sind unsterblich.
	## FAELLE = Auswahl der Lagen (Textanfang, mit | getrennt), z. B. „5|10“ und „8“ in zwei Läufen gleichzeitig.
	var w: Node; var p: Player; var o: Vector3; var ai: Village; var own: Village
	func _wipe(v: Village) -> void:
		var all: Array = v.units.duplicate(); v.units.clear()
		for u: Variant in all: if is_instance_valid(u): u.free()
	func _press(on: bool, action: String) -> void:
		if on: Input.action_press(action)
		else: Input.action_release(action)
	func _aim(at: Vector3) -> void:
		var d: Vector3 = at - p._head.global_position; p.rotation.y = atan2(-d.x, -d.z)
	func _line(v: Village, ids: Array, n: int, ahead: float, tough: bool = true) -> Array:
		var all: Array = []
		for i: int in n:
			var u: Villager = _put(w, v, ids[i % ids.size()], o + Vector3((i % 5 - 2.0) * 1.4, 0.1, -ahead - (i % 2) * 1.2 - (i / 5) * 2.5))
			if tough: u.max_health = 1e6; u.health = 1e6
			all.append(u)
		return all
	func run() -> void:
		seed(7)
		w = await _start("Normal", "Krieger"); p = w._player; own = w._village; ai = w._ai.village
		w._ai.set_process(false); w._ai.set_physics_process(false); w._daylight.hold(0.35)
		var f: Vector3i = await _flat(w, 14); o = Vector3(f) + Vector3(0.5, 0.05, 0.5)
		for x: int in range(-14, 15):
			for z: int in range(-14, 15):
				for y: int in range(0, 6): if w._world_access.is_solid(f + Vector3i(x, y, z)): w._world_access.set_block(f + Vector3i(x, y, z), "")
				if not w._world_access.is_solid(f + Vector3i(x, -1, z)): w._world_access.set_block(f + Vector3i(x, -1, z), "dirt")
		await _f(30)
		var ids: Array = ["swordsman", "knight", "spearman", "clubman", "swordsman"]
		for mode: String in ["5 gegen Figur, steht", "5 gegen Figur, geht vor", "5 gegen Figur, seitlich", "10 gegen Figur, steht", "8 gegen 8", "8 gegen Haus", "8 marschieren"]:
			var want: String = OS.get_environment("FAELLE")
			if want != "" and not Array(want.split("|")).any(func(s: String) -> bool: return mode.begins_with(s)): continue
			_wipe(ai); _wipe(own); p.global_position = o; p.velocity = Vector3.ZERO; p.untargetable = false; p._protected_left = 0.0
			var house: Building = null; var groups: Array = []
			match mode.get_slice(",", 0):
				"8 gegen 8":
					p.global_position = o + Vector3(0, 0, 13); p.untargetable = true
					groups = [_line(ai, ids, 8, 6.0), _line(own, ids, 8, -4.0)]
					for u: Villager in groups[0]: u.order_advance(o + Vector3(0, 0, 4))
					for u: Villager in groups[1]: u.order_advance(o + Vector3(0, 0, -6))
				"8 gegen Haus":
					p.global_position = o + Vector3(0, 0, 13); p.untargetable = true
					var data: Dictionary = (w._buildings_data["storehouse"] as Dictionary).duplicate(); data.erase("cost")
					house = BuildMode.place("storehouse", data, f + Vector3i(-1, 0, 2), own, null, null, w.get_node("Buildings"), true, 0); w._on_building_placed(house); house.add_work(9999.0); house.max_health = 1e6; house.health = 1e6
					groups = [_line(ai, ids, 8, 6.0)]
					for u: Villager in groups[0]: u.order_attack(house)
				"8 marschieren":
					p.global_position = o + Vector3(0, 0, 13); p.untargetable = true
					groups = [_line(ai, ids, 8, 4.0)]
					for u: Villager in groups[0]: u.order_move(o + Vector3(9, 0, 9))
				_:
					var n: int = int(mode); groups = [_line(ai, ids, n, 7.0)]
					for u: Villager in groups[0]: u.order_attack(p)
			var frames: int = 0; var bad: int = 0; var standing: int = 0; var longest: int = 0; var run_of: Dictionary = {}; var least: float = 9.0; var pair_frames: int = 0; var reach: float = 0.0
			for step: int in 900:
				p.health = p.max_health
				if mode.begins_with("5") or mode.begins_with("10"): _aim(groups[0][0].global_position)
				var on: bool = step > 150 and step % 90 < 40
				if mode.ends_with("geht vor") and Input.is_action_pressed("move_forward") != on: _press(on, "move_forward")
				if mode.ends_with("seitlich") and Input.is_action_pressed("move_left") != on: _press(on, "move_left")
				await get_tree().physics_frame
				if step < 60: continue
				frames += 1; var tight: bool = false; var still: bool = false
				for g: int in groups.size():
					var all: Array = groups[g]
					for a: int in all.size():
						if all[a]._attack_left > 0.0 or all[a]._state != Unit.State.ATTACK: reach += 1.0 / (all.size() * groups.size())
						for b: int in a:
							var d: Vector3 = all[a].global_position - all[b].global_position; var far: float = Vector2(d.x, d.z).length(); var key: int = g * 1000 + a * 20 + b
							least = minf(least, far)
							if far < 0.3:
								tight = true; pair_frames += 1; run_of[key] = int(run_of.get(key, 0)) + 1; longest = maxi(longest, run_of[key])
								if Walker._is_standing(all[a]) and Walker._is_standing(all[b]): still = true
							else: run_of[key] = 0
				if tight: bad += 1
				if still: standing += 1
			Input.action_release("move_forward"); Input.action_release("move_left")
			print("* %s: %.0f %% der Zeit steckt ein Paar ineinander (beide stehend %.0f %%), im Schnitt %.2f Paare, am Stück höchstens %.1f s, kleinster Abstand %.2f, im Kampf %.0f %%" % [mode, 100.0 * bad / frames, 100.0 * standing / frames, float(pair_frames) / frames, longest / 60.0, least, 100.0 * reach / frames])
			if house != null: house.take_damage(1.0e9)
			await _f(5)
		get_tree().quit(0)
