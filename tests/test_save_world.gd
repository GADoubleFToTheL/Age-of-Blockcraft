extends GdUnitTestSuite
## Die ganze Welt speichern und in einer frischen Welt wieder laden: nichts fehlt, nichts entsteht doppelt.

const WORLD: PackedScene = preload("res://scenes/world.tscn")


## Schreibt mit, was die Engine als Fehler meldet: In Skripten fällt davon nichts auf, im Bericht des Spielers steht es.
class Errors extends Logger:
	var codes: Array[String] = []

	func _log_error(_function: String, _file: String, _line: int, code: String, _rationale: String, _editor_notify: bool, error_type: int,
			_script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_ERROR:
			codes.append(code)


func before() -> void:
	SaveGame.dir = "user://test_saves_world"
	Wins.path = "user://test_siege.cfg"
	GameSession.slot = 1
	GameSession.mode_id = "normal"
	OverwriteWindow.lock_seconds = 0.0


func after() -> void:
	OverwriteWindow.lock_seconds = 1.0
	for file: String in DirAccess.get_files_at(SaveGame.dir):
		DirAccess.remove_absolute(SaveGame.dir.path_join(file))
	DirAccess.remove_absolute(SaveGame.dir)
	DirAccess.remove_absolute(Wins.path)
	Wins.path = "user://siege.cfg"
	SaveGame.dir = "user://saves"
	GameSession.slot = 0
	GameSession.load_save = false
	GameSession.world_seed = 0
	GameSession.nation = GameSession.DEFAULT_NATION
	GameSession.class_id = ""
	GameSession.difficulty_id = GameSession.DEFAULT_DIFFICULTY
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _place(world: Node, village: Village, id: String, origin: Vector3i, finish: bool, turn: int = 0) -> Building:
	var data: Dictionary = (world._buildings_data[id] as Dictionary).duplicate()
	data.erase("cost")
	var building: Building = BuildMode.place(id, data, origin, village, null, null, world.get_node("Buildings"), true, turn)
	world._on_building_placed(building)
	if finish:
		building.add_work(9999.0)
	return building


func _snapshot(world: Node) -> Dictionary:
	return {"villages": world._villages.map(world._village_state), "player": world._player.save_state(),
		"ai": world._ai.save_state(), "forest": world._forest.save_state(), "paths": world._worn.save_state(), "guide_done": world._guide.done}


func test_world_comes_back_as_it_was() -> void:
	GameSession.load_save = false
	var world: Node = WORLD.instantiate()
	add_child(world)
	var village: Village = world._village
	var enemy: Village = village.enemies[0]
	_place(world, village, "storehouse", Vector3i(10, 20, 10), true)  # bringt zwei Dorfbewohner mit
	var site: Building = _place(world, village, "storehouse", Vector3i(20, 20, 10), false)
	site.add_work(5.0)
	var barracks: Building = _place(world, village, "barracks", Vector3i(30, 20, 10), true, 1)
	barracks.train_queue.append("clubman")
	_place(world, village, "barracks", Vector3i(40, 20, 10), false, 3).add_work(5.0)
	_place(world, enemy, "storehouse", Vector3i(160, 20, 0), true)
	world._ai._started = true
	world._ai._time = 700.0
	world._ai.think()  # stellt den Anführer neben sein Lager
	(enemy.leader as Villager).take_damage(30.0)
	village.stock = {"wood": 77, "stone": 31}
	enemy.stock = {"wood": 5}
	village.research.points = 12.5
	village.research.researched["stone_tools"] = true
	village.research.researched["overseers"] = true
	village.research.researched["guards"] = true
	(village.units[0] as Villager).order_follow(world._player)
	(village.units[1] as Villager).carried = {"stone": 4}
	(village.units[1] as Villager).group = 2
	world._player.inventory.add("wood", 9)
	world._worn._trails[Vector2i(-3, 7)] = 0.6  # ein Trampelpfad
	village.pits.append([Vector3i(30, 5, 40), Vector3i.RIGHT, 16, 16, 300.0, [Vector3i(31, 4, 40)]])  # sie muss sich nach dem Laden noch schließen
	world._player.global_position = Vector3(12.5, 23.0, 14.5)
	world._play_time = 321.0
	world._guide.done = true
	get_tree().paused = true  # sonst läuft die Welt weiter, bis der Stand auf der Platte liegt
	assert_bool(await world.save_game()).is_true()
	assert_str(SaveGame.read_header(1)["game_version"]).is_equal(Program.version())
	assert_bool(SaveGame.read_header(1).has("world")).is_false()  # ohne Zahl ist es die Welt von früher
	var before_state: Dictionary = _snapshot(world)
	get_tree().paused = false
	var leader_health: float = (enemy.leader as Villager).health
	Sounds._get_node()
	await get_tree().process_frame  # läuft dieser Test allein, hängt der Knoten für die Töne noch nicht im Spiel
	Sounds._get_node()._streams.erase("break_stone")
	world._world_access.removed.emit(Vector3i(world._player.global_position), "stone")
	assert_bool(Sounds._get_node()._streams.has("break_stone")).is_true()  # ein abgebauter Block ist zu hören
	world.free()

	GameSession.load_save = true
	var loaded: Node = auto_free(WORLD.instantiate())
	add_child(loaded)
	village = loaded._village
	enemy = village.enemies[0]
	assert_dict(_snapshot(loaded)).is_equal(before_state)
	# Was beim normalen Bauen von selbst passiert, darf beim Laden nicht noch einmal passieren.
	assert_int(village.units.size()).is_equal(2)  # nicht noch einmal zwei Start-Dorfbewohner je Lager
	assert_int(enemy.units.size()).is_equal(2)
	assert_float((enemy.leader as Villager).health).is_equal(leader_health)
	loaded._ai.think()
	assert_int(village.all_units().size()).is_equal(5)  # zwei eigene, zwei Sammler, ein Anführer: kein zweiter
	assert_int(village.buildings.size()).is_equal(4)
	assert_int(enemy.buildings.size()).is_equal(1)
	for turned: int in [2, 3]:  # die Kaserne und die Baustelle stehen wieder quer
		assert_that((village.buildings[turned] as Building).size).is_equal(Vector3i(3, 2, 4))
		assert_float(absf((village.buildings[turned] as Building).global_basis.z.x)).is_equal_approx(1.0, 0.001)
	assert_dict(village.stock).is_equal({"wood": 77, "stone": 31})  # nichts bezahlt, nichts geschenkt
	assert_float(village.research.points).is_equal(12.5)  # keine Meilenstein-Punkte ein zweites Mal
	assert_str(village.research.research_problem("scribes", village, loaded._player.inventory)).is_equal("Du hast „Vorarbeiter“ gewählt")
	village.research.age = 3
	assert_str(village.research.research_problem("warlords", village, loaded._player.inventory)).is_equal("Du hast „Wächter“ gewählt")
	village.research.age = 1
	assert_str(village.main_building.building_id).is_equal("storehouse")
	assert_bool(enemy.main_building != null).is_true()
	assert_bool(loaded._had_storehouse).is_true()
	assert_float(loaded._play_time).is_equal(321.0)
	assert_bool((village.units[0] as Villager).is_following()).is_true()
	assert_array(village.units.map(func(unit: Villager) -> int: return unit.group)).is_equal([0, 2])
	assert_int(loaded._player.inventory.count("wood")).is_equal(9)
	# Die Baustelle wird nach dem Laden ganz normal fertig; das Hauptlager des Gegners zählt wieder als Ziel.
	var second: Building = village.buildings[1]
	assert_bool(second.is_finished()).is_false()
	assert_float(second.progress).is_equal_approx(0.5, 0.01)
	second.add_work(9999.0)
	assert_int(village.units.size()).is_greater(2)  # das neue Lager bringt seine Dorfbewohner mit
	assert_str(village.main_building.building_id).is_equal("storehouse")
	assert_bool(village.main_building == village.buildings[0]).is_true()  # Hauptlager bleibt das erste
	(enemy.main_building as Building).take_damage(99999.0)
	assert_bool(loaded._enemy_main_destroyed).is_true()
	assert_str(loaded._reported).is_equal("won")


## Zahl, Landschaften, Platz des Gegners und sein Volk stehen im Stand. Geladen gelten sie und nicht, was der Startbildschirm oder data/world.json
## inzwischen sagen.
func test_the_world_from_a_number_comes_back() -> void:
	GameSession.load_save = false
	GameSession.world_seed = 7
	var world: Node = WORLD.instantiate()
	add_child(world)
	var land: LandGenerator = world._world_access.generator
	assert_int(land.world_seed).is_equal(7)
	assert_array([GameSession.nation, world._village.enemies[0].name]).is_equal(["charcoal", "Köhlerleute"])
	assert_float(world._player.position.y).is_equal(land.get_height(0, 0) + 1.0)
	var enemy_home := Vector2(world._ai.center.x, world._ai.center.z)
	assert_float(enemy_home.distance_to(Vector2(land.sites[1]))).is_less(18.0)  # so weit rückt sein Lager höchstens auf ebenen Boden
	get_tree().paused = true  # sonst läuft die Welt weiter, bis der Stand auf der Platte liegt
	assert_bool(await world.save_game()).is_true()
	get_tree().paused = false
	world.free()
	var header: Dictionary = SaveGame.read_header(1)
	header["world"]["land"]["village_trees"] = 0.0
	assert_str(header["world"]["nation"]).is_equal("charcoal")
	header["world"]["nation"] = "falcon"
	assert_bool(SaveGame.write(1, header, SaveGame.read(1))).is_true()

	GameSession.load_save = true
	GameSession.world_seed = 8
	var loaded: Node = auto_free(WORLD.instantiate())
	add_child(loaded)
	assert_int(GameSession.world_seed).is_equal(7)  # steht im Menü (Esc)
	var falcon: Dictionary = GameData.load_json(GameData.AI_PATH)["nations"]["falcon"]
	assert_str(loaded._hello).is_equal(falcon["hello"])  # gespeichert wurde in den ersten anderthalb Minuten, da stand es noch aus
	var enemy: Village = loaded._village.enemies[0]
	assert_array([enemy.name, enemy.cloth, loaded._ai._plan.size(), loaded._ai._attack["guard"]]) \
		.is_equal(["Falkenleute", Color.html(falcon["cloth"]), falcon["plan"].size(), falcon["attack"]["guard"]])
	GameSession.world_seed = 0
	var again: LandGenerator = loaded._world_access.generator
	assert_int(again.world_seed).is_equal(7)
	assert_vector(Vector2(loaded._ai.center.x, loaded._ai.center.z)).is_equal(enemy_home)
	for x: int in range(-300, 300, 7):
		assert_int(again.get_height(x, 3 * x)).is_equal(land.get_height(x, 3 * x))
	var trees: Callable = func(generator: LandGenerator) -> int:
		return range(64).filter(func(cell: int) -> bool: return not generator.tree_in_cell(cell % 8 - 4, cell / 8 - 4).is_empty()).size()
	assert_int(trees.call(land)).is_greater(20)
	assert_int(trees.call(again)).is_equal(0)  # "village_trees" aus dem Stand


## Nach anderthalb Minuten stellt sich das Volk nebenan vor, einmal und nie neben einer anderen großen Meldung. Verdrängt es gleich wieder
## etwas, kommt es danach noch einmal.
func test_the_neighbours_introduce_themselves_once() -> void:
	GameSession.load_save = false
	GameSession.world_seed = 3
	var world: Node = auto_free(WORLD.instantiate())
	add_child(world)
	GameSession.world_seed = 0
	var hud: Hud = world._player._hud
	var hello: String = GameData.load_json(GameData.AI_PATH)["nations"]["falcon"]["hello"]
	var says := func(seconds: float) -> bool:
		world._process(0.0)
		hud._process(seconds)
		return hud._hint.visible and hud._hint.text == hello
	hud.show_hint("")
	hud._waiting.clear()  # das Ziel vom Spielbeginn ist gelesen
	world._play_time = 89.0
	assert_bool(says.call(0.0)).is_false()
	world._play_time = 90.0
	for busy: Control in [hud._hint, hud._level_cloth, hud._raid_cloth]:
		busy.show()
		assert_bool(says.call(0.0)).override_failure_message("steht neben %s" % busy.name).is_false()
		busy.hide()
	hud._is_clear = false  # ein Fenster ist offen
	assert_bool(says.call(0.0)).is_false()
	hud._is_clear = true
	hud.show_age(world._village.research.age_data(2))
	assert_bool(says.call(0.0)).is_false()
	hud._banner.gone.emit()
	assert_bool(says.call(0.0)).is_true()
	assert_object(hud._hint._picture.texture).is_same(world._village.enemies[0].icon).is_not_null()  # daneben ihr Fahnenzeichen …
	hud.show_hint("Gespeichert", 3.0)
	assert_bool(hud._hint._picture.visible).is_false()  # … aber nicht neben anderen Meldungen
	assert_bool(says.call(2.0)).is_false()
	assert_bool(says.call(2.0)).is_true()
	assert_bool(says.call(Hud.HELLO_SECONDS * 0.6)).is_true()  # jetzt ist es gelesen
	hud.show_hint("Gespeichert", 3.0)
	assert_array([says.call(2.0), says.call(2.0), says.call(2.0)]).is_equal([false, false, false])


## In einer friedlichen Welt wohnt niemand nebenan, also steht auch nirgends ein Name.
func test_a_peaceful_world_names_no_nation() -> void:
	GameSession.load_save = false
	GameSession.mode_id = "endless_peaceful"
	GameSession.world_seed = 3
	var world: Node = auto_free(WORLD.instantiate())
	add_child(world)
	GameSession.world_seed = 0
	GameSession.mode_id = "normal"
	world._play_time = 100.0
	world._process(0.0)
	var hud: Hud = world._player._hud
	assert_array([world._hello, hud.hello, _foe_sign(world)]).is_equal(["", "", {}])


## Das Zeichen für das Dorf des Gegners auf dem Kompass; {} = keins.
func _foe_sign(world: Node) -> Dictionary:
	world._player._hud._process(0.0)
	var signs: Array = world._player._hud._compass.marks.filter(func(mark: Dictionary) -> bool: return mark.has("done"))
	return {} if signs.is_empty() else {"name": signs[0]["name"], "beaten": signs[0]["done"]}


## Setzen klingt nach Aufsetzen, Abbauen nach Zerbrechen.
func test_placed_and_removed_blocks_are_heard() -> void:
	GameSession.load_save = false
	var world: Node = auto_free(WORLD.instantiate())
	add_child(world)
	var access: WorldAccess = world._world_access
	var at := Vector3i(world._player.global_position)
	for i: int in 600:  # das Gelände lädt im Hintergrund
		await get_tree().process_frame
		if access.is_loaded(at):
			break
	var streams: Dictionary = Sounds._get_node()._streams  # welche Töne schon einmal gespielt wurden
	for id: String in ["place_wood", "break_wood"]:
		streams.erase(id)
	access.place(at, "log")
	assert_bool(streams.has("place_wood")).is_true()
	assert_bool(streams.has("break_wood")).is_false()
	access.remove(at)
	assert_bool(streams.has("break_wood")).is_true()


## Mit der rechten Maustaste kommt kein Block in jemanden hinein, weder in die eigenen Leute noch in Gegner: Er klemmte darin fest
## und fiele mit dem nächsten Block durch die Welt. Steht dort niemand, kommt der Block hin.
func test_no_block_is_placed_into_anybody() -> void:
	GameSession.load_save = false
	var world: Node = auto_free(WORLD.instantiate())
	add_child(world)
	var player: Player = world._player
	player.set_physics_process(false)
	var access: WorldAccess = world._world_access
	var feet := Vector3i(player.global_position.floor())
	for i: int in 600:  # das Gelände lädt im Hintergrund
		await get_tree().process_frame
		if access.is_loaded(feet, 5):
			break
	player.global_position = Vector3(feet) + Vector3(0.5, 0, 0.5)
	access.set_block(feet + Vector3i(0, 1, -4), "stone")  # auf Augenhöhe im Fadenkreuz, der neue Block käme davor
	var cell: Vector3i = feet + Vector3i(0, 1, -3)
	player.inventory.add("stone", 5)
	player.inventory.select(range(player.inventory.size()).filter(func(i: int) -> bool: return player.inventory.get_slot(i).get("item", "") == "stone")[0])
	var hints: Array[String] = []
	player._interaction.hint.connect(func(text: String) -> void: hints.append(text))
	var enemy: Village = world._village.enemies[0]
	for someone: Array in [[world._village, "gatherer"], [enemy, "clubman"], [enemy, world._ai._leader["unit"]]]:
		var unit: Villager = world._add_unit(someone[0], someone[1], "", Vector3(cell) + Vector3(1.15, -1.0, 0.5))  # ragt von der Seite hinein
		unit.set_physics_process(false)
		player._interaction._place_selected()
		assert_str(access.block_at(cell)).override_failure_message("Block in %s" % someone[1]).is_empty()
		unit.global_position.x += 0.2  # steht jetzt daneben
	assert_int(player.inventory.count("stone")).is_equal(5)
	assert_array(hints).is_equal(["Jemand steht im Weg", "Jemand steht im Weg", "Jemand steht im Weg"])
	player._interaction._place_selected()
	assert_str(access.block_at(cell)).is_equal("stone")
	assert_int(player.inventory.count("stone")).is_equal(4)


## Gehört wird am Kopf der Figur, auch in der Außensicht; in der Karte ein Stück über der Bildmitte.
func test_you_hear_at_the_head_and_on_the_map_above_its_middle() -> void:
	GameSession.load_save = false
	for i: int in 2:  # zwei Welten nacheinander, die erste endet in der Karte
		var world: Node = WORLD.instantiate()
		add_child(world)
		var player: Player = world._player
		var at_head := func() -> bool:
			var ears: AudioListener3D = get_viewport().get_audio_listener_3d()
			return ears != null and ears.global_transform.is_equal_approx(player._head.global_transform)
		assert_bool(at_head.call()).is_true()
		assert_vector(get_viewport().get_camera_3d().global_position).is_equal_approx(player._head.global_position, Vector3.ONE * 0.01)  # Ich-Sicht
		player.load_state({"third_person": true, "yaw": 1.0, "pitch": -0.5})
		assert_bool(at_head.call()).is_true()
		player._set_map_view(true)
		assert_object(get_viewport().get_camera_3d()).is_same(player._map_view._camera)
		var ears: AudioListener3D = get_viewport().get_audio_listener_3d()
		assert_bool(ears.is_in_group(Sounds.MAP_EARS)).is_true()
		assert_vector(ears.position).is_equal_approx(player._map_view._camera.position * MapView.EARS, Vector3.ONE * 0.01)
		player._set_map_view(false)
		assert_bool(at_head.call()).is_true()
		player.take_damage(99999.0)  # besiegt: Sie steht woanders wieder auf
		assert_bool(at_head.call()).is_true()
		player._set_map_view(true)
		world.free()


## Wer von diesen Leuten kommt quer durch die Figur hindurch? (mit der echten Physik)
func _passing(world: Node, people: Array[Node3D]) -> Array:
	return people.filter(func(unit: Villager) -> bool:
		return not unit.test_move(Transform3D(Basis.IDENTITY, world._player.global_position + Vector3(2, 0, 0)), Vector3(-4, 0, 0)))


## Die eigenen Leute bleiben nie an der Figur hängen, Gegner und ihr Anführer schon: neu gekommen, ausgebildet und geladen.
## Nur Gegner tragen immer einen Lebensbalken.
func test_only_own_people_pass_through_the_player() -> void:
	for load_save: bool in [false, true]:
		GameSession.load_save = load_save
		var world: Node = WORLD.instantiate()
		add_child(world)
		var village: Village = world._village
		var enemy: Village = village.enemies[0]
		if not load_save:
			for i: int in 2:
				world._spawn_unit(_place(world, world._villages[i], "storehouse", Vector3i(10 + 150 * i, 20, 10), true), "clubman", "")
			world._ai._started = true
			world._ai.think()  # stellt den Anführer neben sein Lager
			world._player.global_position = Vector3(12.5, 60.0, 14.5)  # über dem Gelände
			assert_bool(await world.save_game()).is_true()
		await get_tree().physics_frame
		await get_tree().physics_frame
		assert_int(village.people().size()).is_equal(3)
		assert_int(enemy.people().size()).is_equal(4)
		assert_array(_passing(world, village.people())).is_equal(village.people())
		assert_array(_passing(world, enemy.people())).is_empty()
		for person: Villager in village.people() + enemy.people():
			assert_bool(person._health_bar.visible).is_equal(person.village == enemy)
		world.free()


## Karte: Reicht der Boden der Figur nicht bis in die Bildecken, öffnet sie ihr Auge und schließt es wieder mit. Es wächst Ring um Ring
## und nur, solange die Engine nachkommt: Sonst staute sich die Arbeit, und ein gleich danach abgebauter Block bliebe stehen.
func test_the_eye_of_the_map_grows_and_closes() -> void:
	GameSession.load_save = false
	var world: Node = _small_world()
	var player: Player = world._player
	var map: MapView = player._map_view
	await get_tree().process_frame
	await get_tree().process_frame
	assert_int(VoxelEngine.get_stats()["tasks"].values().max()).is_greater(MapView.BACKLOG)  # die Welt lädt gerade erst
	player._set_map_view(true)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_int(map._eye.view_distance).is_equal(0)
	assert_float(map._camera.environment.fog_depth_end).is_less(map._camera.position.length())  # noch kein Boden, alles im Dunst
	assert_str(player._hud._hint.text).is_equal(MapView.LOADING)
	assert_bool(player._hurt.visible).is_false()  # kein roter Rand über der Karte, wenn die Figur unten getroffen wird
	world._viewer.view_distance = 16
	map._view_extra = 48
	map.global_position.x = -1000.0  # so weit weg es geht: Dort hat nur das Auge Boden
	var sizes: Array[int] = []
	for frame: int in 3000:
		if sizes.is_empty() or sizes[-1] != map._eye.view_distance:
			sizes.append(map._eye.view_distance)
		if map._visible_reach() >= 48.0 and absf(map.global_position.y - _ground_below(world, map)) < 0.5:
			break
		await get_tree().process_frame
	assert_array(sizes).contains_exactly([0, 16, 32, 48, 64])
	assert_float(map.global_position.y).is_equal_approx(_ground_below(world, map), 0.5)  # die Karte folgt auch diesem Boden
	assert_bool(world._world_access.map_eye).is_true()
	assert_bool(world._world_access.has_collision(Vector3i(map.global_position.floor()))).is_false()  # aber niemand kommt hin
	player._set_map_view(false)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_int(map._eye.view_distance).is_equal(0)
	assert_bool(world._world_access.map_eye).is_false()
	assert_bool(player._hurt.visible).is_true()
	assert_int(world._viewer.view_distance).is_equal(16)  # die Figur behält ihren Boden
	world.free()


## Eine Welt, die rund um Figur und Dörfer nur wenig Boden lädt: Auf einem vollen Rechner dauert das sonst eine Minute.
func _small_world() -> Node:
	var world: Node = WORLD.instantiate()
	add_child(world)
	for viewer: VoxelViewer in world.find_children("*", "VoxelViewer", true, false):
		viewer.view_distance = mini(viewer.view_distance, 32)  # das Auge der Karte bleibt zu
	return world


func _ground_below(world: Node, map: MapView) -> float:
	return world._world_access.generator.get_height(floori(map.global_position.x), floori(map.global_position.z)) + 1.0


## Weit weg besiegt: Am Lager gibt es zwar immer Boden, gezeichnet ist dort aber noch nichts, ohne Lager fehlt beides. So lange bleibt es
## schwarz, und niemand läuft blind los.
func test_it_stays_black_until_the_land_is_drawn() -> void:
	GameSession.load_save = false
	var world: Node = _small_world()
	var player: Player = world._player
	var dark: ColorRect = player._hurt._dark
	world._viewer.view_distance = 80
	for camp: bool in [false, true]:
		if camp:
			_place(world, world._village, "storehouse", Vector3i(0, 30, 0), true)
			world._process(0.0)  # setzt den Anker
			(world._terrain.get_child(-1) as VoxelViewer).view_distance = 80
		player._put_at(Vector3(400, 80, 0))
		var quiet: int = 0
		var until: int = Time.get_ticks_msec() + 60000
		while quiet < 10 and Time.get_ticks_msec() < until:  # nach Zeit, nicht nach Bildern: Auf einem vollen Rechner laufen die dem Gelände davon
			quiet = quiet + 1 if VoxelEngine.get_stats()["tasks"].values().max() == 0 else 0
			await get_tree().process_frame
		assert_bool(dark.visible).is_false()
		player.untargetable = false
		player.take_damage(1e6)
		var place: Vector3 = player.global_position
		await get_tree().process_frame
		assert_bool(world._world_access.is_visible_around(place, Player.SIGHT)).is_equal(camp)  # am Lager sagt das Gelände ja …
		assert_bool(player._is_land_drawn()).is_false()  # … und trotzdem ist noch nichts zu sehen
		Input.action_press("move_forward")
		for step: int in 2000:
			if player._ground_loaded:
				break
			assert_float(dark.modulate.a).is_equal(1.0)
			assert_float(player.global_position.distance_to(place)).is_less(0.1)
			await get_tree().physics_frame
		Input.action_release("move_forward")
		assert_bool(player._ground_loaded).is_true()
		assert_bool(player._is_land_drawn() or player._hurt._waited >= HurtEdge.LONGEST).is_true()
		assert_bool(dark.visible).is_true()
		for tween: Tween in get_tree().get_processed_tweens():
			tween.custom_step(HurtEdge.OPENING + 0.1)  # gleich ganz offen, ohne zu warten
		assert_bool(dark.visible).is_false()
	world.free()


## Schieben lässt sich die Karte um die Figur, so weit ihr Auge sieht, bei jeder Sichtweite: von zu Hause immer bis zum Gegner.
func test_the_map_reaches_the_enemy_at_any_view_distance() -> void:
	GameSession.load_save = false
	var world: Node = WORLD.instantiate()
	add_child(world)
	world._terrain.set_process(false)  # hier braucht niemand Boden
	var player: Player = world._player
	var map: MapView = player._map_view
	var extra: int = int(GameData.load_json(GameData.SETTINGS_PATH)["map_camera"]["view_extra"])
	player._set_map_view(true)
	for view_distance: int in [96, 128, 160, 192]:
		world._viewer.view_distance = view_distance  # auch mitten in der Karte umstellbar
		assert_int(world._terrain.max_view_distance).is_greater_equal(view_distance + extra)  # sonst kappt es das Gelände
		for target: Array in [[world._ai.center.x, world._ai.center.x], [-1000.0, player.global_position.x - view_distance - extra]]:
			map.global_position = Vector3(target[0], 0.0, player.global_position.z)
			await get_tree().process_frame
			await get_tree().process_frame
			assert_float(map.global_position.x).is_equal_approx(target[1], 0.1)
	world.free()


## Auf einem großen Bildschirm ist die Oberfläche vergrößert: Ein Klick in der Karte trifft trotzdem, wer unter der Maus steht.
## Auswahl und Befehl sind zu hören, ein Befehl, der nicht geht, nicht.
func test_a_click_on_the_map_hits_who_stands_there() -> void:
	GameSession.load_save = false
	var world: Node = _small_world()
	var size: Vector2i = get_tree().root.size
	get_tree().root.size = Vector2i(1920, 1080)
	var map: MapView = world._player._map_view
	world._player._set_map_view(true)
	map._distance = 12.0  # nah heran: Bis der Boden lädt, steht dort noch Dunst, und wen man nicht sieht, den trifft kein Klick
	map._place_camera()
	_place(world, world._village, "storehouse", Vector3i(10, 20, 10), true)  # mit dem Lager kommen zwei Leute
	for frame: int in 2000:  # auch die Karte gleitet erst noch auf den Boden hinunter
		await get_tree().process_frame
		if map._camera.environment.fog_depth_end > 20.0 and absf(map.global_position.y - _ground_below(world, map)) < 0.01:
			break
	var people: Array[Node3D] = world._village.people()
	assert_int(people.size()).is_equal(2)
	for i: int in people.size():
		people[i].process_mode = Node.PROCESS_MODE_DISABLED  # bleibt stehen
		people[i].global_position = map.global_position + Vector3(3.0 * i, 0.0, 1.0)
	for unit: Node3D in people:
		await _click(map._camera.unproject_position(unit.global_position + Vector3.UP * 0.9))
		await get_tree().process_frame
		assert_array(map.selected).contains_exactly([unit])
	var sounds: Sounds = Sounds._get_node()
	var heard := func(id: String) -> bool: return sounds._last.has([id, sounds.get_instance_id()])
	assert_bool(heard.call("selected")).is_true()
	assert_bool(heard.call("order")).is_false()
	var hints: Array[String] = []
	map.hint.connect(func(text: String, _seconds: float) -> void: hints.append(text))
	map._command()
	assert_array(hints).contains_exactly(["Hingehen"])
	assert_bool(heard.call("order")).is_true()
	assert_str(map.order_attack(people[0])).is_equal("Nur Soldaten können angreifen")
	assert_bool(heard.call("order_attack")).is_false()
	sounds._last.clear()
	people[1].global_position = Vector3(5000.0, 0.0, 0.0)  # Boden trägt nur rund um Figur und Dörfer: Dort ginge niemand los
	map._command()
	assert_array(hints).contains_exactly(["Hingehen", MapView.TOO_FAR])
	assert_bool(heard.call("order")).is_false()
	var spot: Vector2 = map._camera.unproject_position(people[0].global_position + Vector3.UP * 0.9)
	map._camera.environment.fog_depth_end = 5.0  # wer ganz im Dunst steht, den wählt niemand aus
	map.set_process(false)
	map._drag_from = spot
	await _click(spot)
	map._finish_selection()
	assert_array(map.selected).is_empty()
	world.free()
	get_tree().root.size = size


## Die Hütte bildet Sammler aus, bis das Dorf voll ist. Der Neue geht von selbst Holz holen. „Erster Soldat“ ist erst ein Soldat.
func test_the_hut_replaces_gatherers() -> void:
	GameSession.load_save = false
	var world: Node = _small_world()
	var village: Village = world._village
	var units: Dictionary = world._units_data
	var items: Dictionary = world._player._items
	var at := Vector3i(world._player.global_position.floor())
	at.y = world._world_access.generator.get_height(at.x, at.z) + 1
	_place(world, village, "storehouse", at + Vector3i(5, 0, 0), true)
	var hut: Building = _place(world, village, "hut", at + Vector3i(-7, 0, 0), true)
	_send_away(world)  # die zwei vom Lager
	for item_id: String in ["stone", "clay", "flint"]:
		village.add_stock(item_id, 100)  # sonst fehlte dem Dorf anderes mehr
	village.add_stock("wood", 120)
	for i: int in 7:
		assert_bool(hut.train("gatherer", units, items, null)).is_true()
	assert_bool(hut.train("gatherer", units, items, null)).is_false()
	assert_str(hut.train_problem("gatherer", units, items, null)).is_equal("Kein Platz (9 von 9) – bau eine Hütte")
	assert_int(village.get_stock("wood")).is_equal(15)
	world._process(14.0)
	assert_int(village.units.size()).is_equal(2)
	world._process(1.0)
	assert_int(village.units.size()).is_equal(3)
	assert_bool(village.research.reached.has("first_soldier")).is_false()
	var fresh: Villager = village.units[2]
	for frame: int in 2000:
		await get_tree().process_frame
		if not fresh.wanted_item().is_empty():
			break
	assert_str(fresh.wanted_item()).is_equal("wood")
	assert_str(world._world_access.block_at(fresh._target)).is_equal("log")
	assert_bool(fresh.is_ordered()).is_false()
	hut.train_queue.clear()
	village.add_stock("wood", 10)
	var barracks: Building = _place(world, village, "barracks", at + Vector3i(0, 0, 8), true)
	assert_bool(barracks.train("clubman", units, items, null)).is_true()
	world._process(15.0)
	assert_bool(village.research.reached.has("first_soldier")).is_true()
	world.free()


## Karte über geladenem Boden, nah heran. Das Lager steht weit weg, und seine zwei Leute auch: Niemand steht im Weg.
## Soldaten führen: Im Rahmen gehen sie den Sammlern dazwischen vor, Strg und eine Zahl merkt sie sich als Gruppe, die Zahl ruft sie auf,
## G lässt sie bis zur Maus vorrücken. Die Sammler arbeiten dabei weiter.
func test_soldiers_are_led_while_the_others_work() -> void:
	var world: Node = await _open_map()
	var player: Player = world._player
	var map: MapView = player._map_view
	var hint: HintBand = player._hud._hint
	var people: Array[Villager] = []
	for i: int in 15:
		var at: Vector3 = map.global_basis * Vector3(i % 5 - 2.0, 0.0, floori(i / 5.0) - 1.0)
		people.append(world._add_unit(world._village, "gatherer" if i < 10 else "clubman", "", map.global_position + at))
		people[i].process_mode = Node.PROCESS_MODE_DISABLED
	var gatherers: Array[Villager] = people.slice(0, 10)
	var soldiers: Array[Villager] = people.slice(10)
	var middle: Vector2 = map._camera.unproject_position(map.global_position)
	var frame := func() -> void:
		await _click(middle - Vector2(250, 200), Vector2(500, 400))
		await get_tree().process_frame
	# Eine Taste, auf Wunsch mit gehaltenem Strg, wie vom Betriebssystem. Ergebnis: der Hinweis danach.
	var key := func(code: Key, with_ctrl: bool = false) -> String:
		for step: Array in [[KEY_CTRL, true], [code, true], [code, false], [KEY_CTRL, false]] if with_ctrl else [[code, true], [code, false]]:
			var event := InputEventKey.new()
			event.physical_keycode = step[0]
			event.pressed = step[1]
			event.ctrl_pressed = with_ctrl
			Input.parse_input_event(event)
		await get_tree().process_frame
		return hint.text
	var sounds: Sounds = Sounds._get_node()
	var heard := func(id: String) -> bool:
		var found: bool = sounds._last.has([id, sounds.get_instance_id()])
		sounds._last.clear()
		return found

	await frame.call()
	assert_array(map.selected).is_equal(soldiers)
	assert_str(hint.text).is_equal("5 Soldaten ausgewählt – Rechte Maustaste: hingehen oder angreifen, G: vorrücken, Strg + Zahl: Gruppe merken")
	await _click(middle + Vector2(0, 100), Vector2.ZERO, MOUSE_BUTTON_RIGHT)
	for person: Villager in people:
		assert_bool(person._state == Villager.State.MOVE).is_equal(person in soldiers)
	assert_bool(gatherers.any(func(person: Villager) -> bool: return person.is_ordered())).is_false()
	for soldier: Villager in soldiers:
		soldier.global_position.x += 5000.0
	await frame.call()
	assert_array(map.selected).is_equal(gatherers)
	assert_str(hint.text).starts_with("10 ausgewählt (10 frei, 0 mit Befehl)")
	assert_str(await key.call(KEY_G)).is_equal("Nur Soldaten können angreifen")
	assert_bool(gatherers.any(func(person: Villager) -> bool: return person.is_ordered())).is_false()
	for soldier: Villager in soldiers:
		soldier.global_position.x -= 5000.0

	await frame.call()
	sounds._last.clear()
	assert_str(await key.call(KEY_2, true)).is_equal("Gruppe 2: 5 gemerkt")
	assert_bool(heard.call("order")).is_true()
	await _click(middle - Vector2(0, 200))  # dort steht niemand
	await get_tree().process_frame
	assert_array(map.selected).is_empty()
	assert_str(await key.call(KEY_2, true)).is_equal("Niemand ausgewählt – erst anklicken oder einen Rahmen ziehen")
	sounds._last.clear()
	assert_str(await key.call(KEY_2)).is_equal("Gruppe 2: 5 ausgewählt")
	assert_array(map.selected).is_equal(soldiers)
	assert_bool(heard.call("selected")).is_true()
	assert_str(await key.call(KEY_3)).is_equal("Gruppe 3 ist leer – erst auswählen, dann Strg+3")
	assert_bool(heard.call("denied")).is_true()
	assert_array(map.selected).is_equal(soldiers)
	# Jeder ist in höchstens einer Gruppe, neu merken ersetzt die alte, und wer fällt, fehlt.
	map._select([soldiers[0]])
	assert_array([map.toggle_follow(player), map.toggle_follow(player)]).is_equal(["1 folgt dir", "1 bleibt stehen"])
	assert_str(await key.call(KEY_3, true)).is_equal("Gruppe 3: 1 gemerkt")
	soldiers[1].take_damage(9999.0)
	assert_str(await key.call(KEY_2)).is_equal("Gruppe 2: 3 ausgewählt")
	map._select([soldiers[0]])
	assert_str(await key.call(KEY_2, true)).is_equal("Gruppe 2: 1 gemerkt")
	assert_str(await key.call(KEY_2)).is_equal("Gruppe 2: 1 ausgewählt")
	assert_str(await key.call(KEY_3)).starts_with("Gruppe 3 ist leer")

	await _click(middle + Vector2(0, 100), Vector2.ZERO, MOUSE_BUTTON_RIGHT)
	map._select([gatherers[0], soldiers[0]])
	sounds._last.clear()
	assert_str(await key.call(KEY_G)).is_equal("1 rückt vor")
	assert_bool(heard.call("order_attack")).is_true()
	assert_that(soldiers[0]._march).is_not_null()
	assert_bool(gatherers[0].is_ordered()).is_false()
	map._select(soldiers.slice(2))
	assert_str(await key.call(KEY_G)).is_equal("3 rücken vor")
	assert_str(await key.call(KEY_X)).starts_with("Nur Sammler entscheiden selbst")
	assert_that(soldiers[2]._march).is_not_null()
	# Zeigt die Maus auf ein Haus des Gegners, greifen sie es an.
	var house: Building = _place(world, world._ai.village, "barracks", Vector3i(map.global_position.floor()) - Vector3i(8, 0, 0), true)
	await _click(_roof_on_map(map, house), Vector2.ZERO, MOUSE_BUTTON_RIGHT)
	soldiers[2].order_stop()
	assert_str(await key.call(KEY_G)).is_equal("3 greifen an")
	assert_object(soldiers[2].foe()).is_same(house)
	# Beim Bauen steht unten, was es kostet, und bei der Figur wählen die Zahlen nur den Gegenstand.
	player._build_mode.set_active(true, "hut")
	await get_tree().process_frame
	for code: Key in [KEY_2, KEY_X]:
		assert_str(await key.call(code)).starts_with("Hütte bauen")
	player._build_mode.set_active(false)
	player._set_map_view(false)
	player._hud._waiting.clear()  # „Ziel geschafft: Erstes Lager!“ von vorhin käme jetzt noch einmal
	var before: String = hint.text
	assert_str(await key.call(KEY_2)).is_equal(before)
	assert_array(map.selected).is_equal(soldiers.slice(2))
	var two := InputEventAction.new()  # ohne Bildschirm fängt das Spiel die Maus nicht ein, darum ohne den Umweg über die Eingabe
	two.action = "hotbar_2"
	two.pressed = true
	assert_bool(player._handle_hotbar_input(two)).is_true()
	assert_int(player.inventory.selected).is_equal(1)
	assert_array(map.selected).is_equal(soldiers.slice(2))
	world.free()


func _open_map() -> Node:
	GameSession.load_save = false
	var world: Node = _small_world()
	var map: MapView = world._player._map_view
	world._player._set_map_view(true)
	map._distance = 12.0
	map._place_camera()
	_place(world, world._village, "storehouse", Vector3i(10, 20, 10), true)
	_send_away(world)
	for frame: int in 2000:  # auch die Karte gleitet erst noch auf den Boden hinunter
		await get_tree().process_frame
		if map._camera.environment.fog_depth_end > 20.0 and absf(map.global_position.y - _ground_below(world, map)) < 0.01:
			break
	return world


func _send_away(world: Node) -> void:
	for unit: Node3D in world._village.units:
		unit.process_mode = Node.PROCESS_MODE_DISABLED
		unit.global_position = Vector3(5000.0, 0.0, 0.0)


## Wo das Dach dieses Gebäudes in der Karte zu sehen ist.
func _roof_on_map(map: MapView, building: Building) -> Vector2:
	var box: AABB = building.get_aim_aabb()
	return map._camera.unproject_position(Vector3(box.get_center().x, box.end.y, box.get_center().z))


## Alles, was in diesem Fenster zu lesen ist: Kopf, Inhalt, Fußzeile.
func _text_of(window: Control) -> String:
	var frame: WindowFrame = window._frame
	var lines: Array = frame._cloth.find_children("*", "Label", true, false) + frame.body.find_children("*", "Label", true, false) \
		+ frame.body.find_children("*", "KeyText", true, false) + [frame.foot]
	return "\n".join(lines.filter(func(line: Control) -> bool: return line.is_visible_in_tree()).map(func(line: Control) -> String: return line.text))


## Ein Klick in der Karte öffnet für jedes eigene Gebäude dasselbe Fenster, auch für eine Baustelle. Was die Figur in die Hand nehmen
## muss, geht nur vor Ort, und das steht dort.
func test_a_click_on_the_map_opens_every_building() -> void:
	var world: Node = await _open_map()
	var player: Player = world._player
	var window: TrainWindow = player._hud.train_window
	var at := Vector3i(player._map_view.global_position.floor())
	var on_site: Dictionary = {"storehouse": "Rohstoffe herausnehmen", "workbench": "Herstellen", "smithy": "Herstellen",
		"rune_table": "Verzaubern", "crystal_shrine": "Umwandeln"}
	assert_int(world._buildings_data.size()).is_greater(10)
	for id: String in world._buildings_data:
		var building: Building = _place(world, world._village, id, at, true)
		_send_away(world)
		building.take_damage(5.5)
		await _click(_roof_on_map(player._map_view, building))
		await get_tree().process_frame
		assert_object(player._window).override_failure_message("Klick auf '%s' öffnet nichts" % id).is_same(window)
		var text: String = _text_of(window)
		assert_str(text).starts_with("%s\nLeben %d von %d\n" % [building.data["name"], building.max_health - 5, building.max_health])
		assert_str(text).contains(Hud.about_text(building.data, player._items)).ends_with("\nEsc: zurück zur Karte")
		if on_site.has(id):
			assert_str(text).contains(on_site[id] + " geht nur vor Ort: Geh mit der Figur hin und drück E.")
		else:
			assert_str(text).not_contains("vor Ort")
		assert_bool(text.contains("Niemand in Ausbildung")).is_equal(building.data.get("opens", "") == "training")
		building.take_damage(99999.0)
		player._set_window(null)
	var site: Building = _place(world, world._village, "barracks", at, false)
	site.add_work(7.0)
	await _click(_roof_on_map(player._map_view, site))
	await get_tree().process_frame
	assert_str(_text_of(window)).starts_with("Kaserne\nIm Bau: 35 %\n").not_contains("Ausbildung")
	site.add_work(99.0)  # wird fertig, während das Fenster offen ist
	await get_tree().process_frame
	await get_tree().process_frame
	assert_str(_text_of(window)).starts_with("Kaserne\nLeben 400 von 400\n").contains("\nKeulenkämpfer\n25\n")
	player._hud._waiting.clear()
	player._hud.show_hint("")
	site.take_damage(99999.0)
	player._physics_process(0.01)
	assert_object(player._window).is_null()
	for frame: int in 2:
		await get_tree().process_frame
	assert_str(player._hud._hint.text).is_equal("Kaserne zerstört!")
	assert_int(player._hud._waiting.size()).is_equal(1)  # die gezeigte: Dazu kommt nichts mehr
	world.free()


## Ein Doppelklick auf das Haus öffnet nur das Fenster: Der zweite Klick bildet nicht aus, was jetzt unter der Maus liegt, und schaltet
## das Große Portal nicht ein (das ließe sich nicht mehr zurücknehmen).
func test_a_double_click_on_the_map_only_opens_the_window() -> void:
	var world: Node = await _open_map()
	var player: Player = world._player
	var window: TrainWindow = player._hud.train_window
	var barracks: Building = _place(world, world._village, "barracks", Vector3i(player._map_view.global_position.floor()), true)
	_send_away(world)
	world._village.stock = {"wood": 500, "stone": 500}
	await _click(_roof_on_map(player._map_view, barracks))
	for frame: int in 3:
		await get_tree().process_frame
	assert_object(player._window).is_same(window)
	var tile: Vector2 = window.get_button("clubman").get_global_rect().get_center()
	for queue: Array in [[], ["clubman"]]:  # danach zählt auch ein Doppelklick: So bildet man schnell mehrere aus
		await _click(tile, Vector2.ZERO, MOUSE_BUTTON_LEFT, true)
		assert_array(barracks.train_queue).is_equal(queue)
	player._close_window()
	await _click(_roof_on_map(player._map_view, _place(world, world._village, "great_portal", barracks.origin + Vector3i(-9, 0, 0), true)))
	for frame: int in 3:
		await get_tree().process_frame
	assert_object(player._window).is_same(window)
	var switch: Vector2 = window._switch.get_global_rect().get_center()
	for runs: bool in [false, true]:
		await _click(switch, Vector2.ZERO, MOUSE_BUTTON_LEFT, true)
		assert_bool(Portal.running(world._village) != null).is_equal(runs)
	world.free()


## Die Taste dreht das Haus vor dem Bauen, in der Karte und bei der Figur. Gebaut wird es so, wie es im Kasten steht, und die Richtung
## bleibt für das nächste.
func test_a_house_is_turned_before_it_is_placed() -> void:
	var world: Node = await _open_map()
	var player: Player = world._player
	var map: MapView = player._map_view
	var village: Village = world._village
	var mode: BuildMode = player._build_mode
	village.stock = {"wood": 40, "stone": 20}
	mode.set_active(true, "barracks")
	assert_vector(mode._house.get_parent_node_3d().rotation).is_equal(Vector3.ZERO)
	Sounds._get_node()._last.clear()
	await _press("rotate_building")
	assert_dict(Sounds._get_node()._last).contains_keys([["click", Sounds._get_node().get_instance_id()]])
	var spot: Vector2
	for way: Vector3 in [Vector3(-7, 0, 0), Vector3(7, 0, 0), Vector3(0, 0, -7), Vector3(-7, 0, -6), Vector3(7, 0, -6)]:  # in der Mitte steht die Figur
		spot = map._camera.unproject_position(map.global_position + way)
		var motion := InputEventMouseMotion.new()
		motion.position = spot * get_viewport().get_stretch_transform().get_scale()
		motion.global_position = motion.position
		Input.parse_input_event(motion)
		await get_tree().process_frame
		await get_tree().process_frame
		if mode._problem.is_empty():
			break
	assert_float(mode._ghost.rotation_degrees.y).is_equal_approx(90.0, 0.001)
	assert_str(player._hud._hint.text).starts_with("Kaserne bauen (40 Holz, 20 Stein) – Linke Maustaste: bauen, %s: drehen, Rechte Maustaste/Esc: abbrechen"
		% Controls.text_of("rotate_building"))
	assert_str(mode._problem).is_empty()
	var ghost: Transform3D = mode._ghost.global_transform
	await _click(spot)
	var barracks: Building = village.buildings[-1]
	assert_str(barracks.building_id).is_equal("barracks")
	assert_int(barracks.turn).is_equal(1)
	assert_that(barracks.size).is_equal(Vector3i(3, 2, 4))
	assert_bool(barracks.global_transform.is_equal_approx(ghost)).is_true()
	mode._placed_at = Time.get_ticks_msec()  # auf vollem Rechner ist bis hier schon mehr Zeit vergangen als bei einem Doppelklick
	await _click(spot)  # Doppelklick beim Setzen: das Fenster der neuen Baustelle bleibt zu
	await get_tree().process_frame
	assert_object(player._window).is_null()
	mode._placed_at -= BuildMode.DOUBLE_CLICK
	await _click(spot)
	await get_tree().process_frame
	assert_object(player._window).is_same(player._hud.train_window)
	player._set_window(null)
	player._set_map_view(false)
	mode.set_active(true, "hut")
	assert_int(mode._turn).is_equal(1)
	for turn: int in [2, 3, 0]:
		await _press("rotate_building")
		assert_int(mode._turn).is_equal(turn)
	mode.set_active(false)
	await _press("rotate_building")
	assert_int(mode._turn).is_equal(0)  # ohne Haus in der Hand tut die Taste nichts
	world.free()


## Auch um ein fernes Lager bleibt das Gelände geladen, wenn die Figur weit weg ist: Sonst stünden seine Leute still. Nahe Lager teilen sich
## einen Anker. Fällt das Hauptlager, rückt das nächste nach und hat schon seinen.
func test_every_storehouse_keeps_its_ground() -> void:
	GameSession.load_save = false
	var world: Node = _small_world()
	var village: Village = world._village
	var houses: Array[Building] = []
	for x: int in [10, 40, 90]:
		houses.append(_place(world, village, "storehouse", Vector3i(x, 20, 10), x != 90))
	var spots: Array = houses.map(func(house: Building) -> Vector3: return house.get_aabb().get_center())
	var anchors := func() -> Array:  # wie viele an welchem der Orte
		return spots.map(func(spot: Vector3) -> int: return world._terrain.get_children().filter(
			func(node: Node) -> bool: return node is VoxelViewer and node.global_position.is_equal_approx(spot)).size())
	assert_array(anchors.call()).is_equal([1, 0, 0])
	houses[2].add_work(9999.0)
	assert_array(anchors.call()).is_equal([1, 0, 1])
	for i: int in 2:
		houses[i].demolish()
	await get_tree().process_frame
	assert_object(village.main_building).is_same(houses[2])
	assert_array(anchors.call()).is_equal([1, 0, 1])
	world._anchors.clear()  # wie nach dem Laden
	world._restore_village(village, {"buildings": [houses[2].save_state()], "main": 0})
	assert_array(anchors.call()).is_equal([1, 0, 2])
	world.free()


## Reparieren in der Karte: Die Zeile im Fenster und der Rechtsklick sagen dasselbe. Auf Befehl packen auch Soldaten an.
func test_the_map_says_when_and_for_what_a_house_is_repaired() -> void:
	var world: Node = await _open_map()
	var player: Player = world._player
	var map: MapView = player._map_view
	var village: Village = world._village
	var window: TrainWindow = player._hud.train_window
	var at := Vector3i(map.global_position.floor())
	var house: Building = _place(world, village, "hut", at, true)
	house.data = world._buildings_data["hut"]  # mit dem Preis, den lässt _place weg
	var roof: Vector2 = _roof_on_map(map, house)
	var soldier: Villager = world._add_unit(village, "clubman", "", map.global_position + Vector3(-4, 0, 0))
	soldier.process_mode = Node.PROCESS_MODE_DISABLED
	var line := func() -> String:
		await _click(roof)
		await get_tree().process_frame
		assert_bool(window._repair.is_visible_in_tree()).is_equal(not window._repair.text.is_empty())
		player._set_window(null)
		return window._repair.text
	var command := func() -> String:
		soldier.order_stop()
		map.selected.assign([soldier])
		await _click(roof, Vector2.ZERO, MOUSE_BUTTON_RIGHT)
		return player._hud._hint.text
	assert_str(await line.call()).is_empty()  # heil
	assert_str(await command.call()).is_equal("Hingehen")
	house.take_damage(100.0)
	assert_str(await line.call()).is_equal("Repariert wird, sobald 10 Sekunden lang niemand angreift.")
	assert_str(await command.call()).is_equal("Hingehen")  # dort wird gekämpft
	assert_object(soldier.building_site()).is_null()
	world._process(10.0)
	village.stock = {"wood": 5}
	Sounds._get_node()._last.clear()
	assert_str(await line.call()).is_equal("Reparieren geht nicht. Es fehlen: 3 Holz")
	assert_str(await command.call()).is_equal("Reparieren geht nicht. Es fehlen: 3 Holz")
	assert_int(soldier._state).is_equal(Villager.State.IDLE)
	assert_dict(Sounds._get_node()._last).not_contains_keys([["order", Sounds._get_node().get_instance_id()]])
	village.stock = {"wood": 8}
	assert_str(await line.call()).is_equal("Reparieren kostet 8 Holz. Freie Leute tun es von selbst.")
	assert_str(await command.call()).is_equal("Reparieren")
	assert_object(soldier.building_site()).is_same(house)
	assert_dict(Sounds._get_node()._last).contains_keys([["order", Sounds._get_node().get_instance_id()]])
	assert_str(await line.call()).is_equal("Wird repariert.")
	soldier.order_stop()
	house.heal(99.0)
	assert_str(await line.call()).is_equal("Reparieren kostet nichts. Freie Leute tun es von selbst.")
	await _click(roof)
	await get_tree().process_frame
	var button: Rect2 = window._demolish.get_global_rect()
	house.heal(99.0)  # wird heil, während das Fenster offen ist: Die Knöpfe bleiben, wo sie sind
	await get_tree().process_frame
	await get_tree().process_frame
	assert_str(window._repair.text).is_empty()
	assert_that(window._demolish.get_global_rect()).is_equal(button)
	player._set_window(null)

	# Auch das Start-Lager des Gegners kennt seinen Preis, sonst reparierte er es bis zum ersten Laden umsonst. Bezahlt hat er es nicht.
	house.demolish()
	soldier.take_damage(9999.0)
	var ai: AiVillage = world._ai
	ai._start_origin = at
	ai._try_start()
	var start: Building = ai.village.buildings[-1]
	assert_that(start.origin).is_equal(at)
	assert_bool(start.is_finished()).is_true()
	start.health *= 0.5
	assert_dict(start.repair_cost()).is_equal({"wood": 5})
	world.free()


## Das Fenster in der Karte: Ausbilden wie vor Ort, Esc und die Karten-Taste führen zurück in die Karte, ein Klick daneben auch, und er
## gilt gleich.
func test_the_window_on_the_map_never_gets_in_the_way() -> void:
	var world: Node = await _open_map()
	var player: Player = world._player
	var hud: Hud = player._hud
	var map: MapView = player._map_view
	var village: Village = world._village
	var barracks: Building = _place(world, village, "barracks", Vector3i(map.global_position.floor()), true)
	var roof: Vector2 = _roof_on_map(map, barracks)
	village.add_stock("wood", 20)
	player.inventory.add("wood", 10)
	Sounds._get_node()._last.clear()
	await _click(roof)
	await get_tree().process_frame
	assert_object(player._window).is_same(hud.train_window)
	assert_dict(Sounds._get_node()._last).contains_keys([["book_open", Sounds._get_node().get_instance_id()]])
	await _click(hud.train_window.get_button("clubman").get_global_rect().get_center())
	assert_object(player._window).is_same(hud.train_window)  # bleibt offen
	assert_int(village.get_stock("wood")).is_equal(0)  # 25 Holz: erst aus dem Vorrat, der Rest aus dem Rucksack
	assert_int(player.inventory.count("wood")).is_equal(5)
	world._process(15.0)
	assert_array(village.units.map(func(unit: Villager) -> String: return unit.unit_id)).is_equal(["gatherer", "gatherer", "clubman"])
	_send_away(world)
	# Esc und die Karten-Taste schließen erst das Fenster, dann das, was dahinter liegt.
	var place: Vector3 = map.global_position
	for action: String in ["release_mouse", "map_view"]:
		await _press(action)
		assert_object(player._window).is_null()
		assert_bool(map.active).is_true()
		assert_vector(map.global_position).is_equal_approx(place, Vector3.ONE * 0.01)
		await _click(roof)
		await get_tree().process_frame
		assert_object(player._window).is_same(hud.train_window)
	await _press("release_mouse")
	await _press("release_mouse")
	assert_object(player._window).is_same(hud.pause_menu)
	player._set_window(null)  # bliebe das Spiel angehalten, hinge der ganze Testlauf
	await _press("map_view")
	assert_bool(map.active).is_false()
	player._set_map_view(true)
	map._distance = 12.0
	map._place_camera()
	# Wer vor dem Haus steht, geht vor. Wer dahinter steht, ist verdeckt: Dann gilt der Klick dem Haus.
	var person: Villager = village.units[0]
	var back: Vector3 = barracks.global_position * Vector3(1, 0, 1) + Vector3(0, barracks.origin.y, 0) + map.global_basis.z * -2.0
	for z: float in [4.0, 0.0]:
		person.global_position = back + map.global_basis.z * z
		await _click(map._camera.unproject_position(person.global_position + Vector3.UP * 0.9))
		await get_tree().process_frame
		assert_array(map.selected).is_equal([person] if z > 0.0 else [])
		assert_object(player._window).is_same(null if z > 0.0 else hud.train_window)
	# Ein Klick neben das offene Fenster schließt es und gilt gleich, Ziehen über ein Haus öffnet nie eins und wählt auch, wer dahinter steht.
	person.global_position = map.global_position + map.global_basis.x * -13.0
	var beside: Vector2 = map._camera.unproject_position(person.global_position + Vector3.UP * 0.9)
	var panel: Control = hud.train_window.find_children("*", "PanelContainer", true, false)[0]
	assert_bool(panel.get_global_rect().has_point(beside)).is_false()
	await _click(beside)
	await get_tree().process_frame
	assert_object(player._window).is_null()
	assert_array(map.selected).is_equal([person])
	# Tasten für die Ausgewählten ebenso: freigeben, vorrücken, Gruppe merken und aufrufen.
	for action: String in ["release_units", "attack_target", "hotbar_1"]:
		player._set_window(hud.train_window)
		await _press(action)
		assert_object(player._window).override_failure_message(action).is_null()
		assert_str(hud._hint.text).is_equal({"release_units": "1 entscheidet wieder selbst", "attack_target": "Nur Soldaten können angreifen",
			"hotbar_1": "Gruppe 1 ist leer – erst auswählen, dann Strg+1"}[action])
	person.global_position = back
	await _click(roof - Vector2(200, 150), Vector2(400, 300))
	await get_tree().process_frame
	assert_object(player._window).is_null()
	assert_array(map.selected).is_equal([person])
	# Durch einen Baum hindurch trifft der Klick das Haus, durch einen Hügel nicht.
	var eye: Vector3 = map._camera.global_position
	var between := Vector3i(eye.lerp(barracks.get_aim_aabb().get_center() + Vector3.UP * barracks._top / 2.0, 0.5).floor())
	for block: String in ["stone", "log"]:
		world._world_access.set_block(between, block)
		await _click(roof)
		await get_tree().process_frame
		assert_object(player._window).override_failure_message("dazwischen: " + block).is_same(null if block == "stone" else hud.train_window)
	player._set_window(null)
	# Auch Befehle gehen durch den Baum: Rechtsklick auf die eigene Baustelle heißt bauen, auf das fremde Haus angreifen.
	var soldier: Villager = village.units[2]
	for owner: Village in [village, world._ai.village]:
		var before: Building = world.get_node("Buildings").get_child(-1)
		before.take_damage(99999.0)
		var target: Building = _place(world, owner, "barracks", before.origin, false)
		map.selected.assign([person, soldier])
		await _click(roof, Vector2.ZERO, MOUSE_BUTTON_RIGHT)
		assert_object(person.building_site() if owner == village else soldier.foe()).is_same(target)
		assert_object(player._window).is_null()
	world.free()


## Abreißen verlangt zwei Entscheidungen: Ein Doppelklick reißt nichts ab, Esc auch nicht. Eine Baustelle ist mit einem Klick weg.
func test_only_yes_tears_a_house_down() -> void:
	var world: Node = await _open_map()
	var player: Player = world._player
	var hint: HintBand = player._hud._hint
	var window: TrainWindow = player._hud.train_window
	var village: Village = world._village
	var at := Vector3i(player._map_view.global_position.floor())
	var open := func(id: String, finish: bool) -> Building:
		var building: Building = _place(world, village, id, at, finish)
		building.data = world._buildings_data[id]  # mit dem Preis, den lässt _place weg
		await _click(_roof_on_map(player._map_view, building))
		await get_tree().process_frame
		return building
	var barracks: Building = await open.call("barracks", true)
	assert_str(_text_of(window)).not_contains("bekommst")
	var button: Rect2 = window._demolish.get_global_rect()
	for i: int in 3:
		await _click(button.end - Vector2.ONE)  # ganz am Rand: Auch dort liegt danach kein „Ja, abreißen“
		await get_tree().process_frame
		assert_str(_text_of(window)).contains("Wirklich abreißen? Du bekommst 20 Holz, 10 Stein zurück.")
		assert_array([window._demolish.is_visible_in_tree(), window._yes.is_visible_in_tree()]).is_equal([false, true])
	await _click(window._no.get_global_rect().get_center())
	await get_tree().process_frame
	assert_str(_text_of(window)).not_contains("Wirklich")
	assert_that(window._demolish.get_global_rect()).is_equal(button)
	assert_bool(window._yes.is_visible_in_tree()).is_false()
	window._demolish.grab_focus()  # nur mit der Tastatur: Enter fragt, noch einmal Enter ist „Nein“
	for asked: bool in [true, false, true]:
		await _press("ui_accept")
		await get_tree().process_frame
		assert_bool((window._no if asked else window._demolish).has_focus()).is_true()
	await _press("release_mouse")
	assert_object(player._window).is_null()
	assert_bool(Combat.is_alive(barracks)).is_true()
	await _click(_roof_on_map(player._map_view, barracks))
	await get_tree().process_frame
	assert_str(_text_of(window)).not_contains("Wirklich")  # die Frage gilt nicht für später
	await _click(button.get_center())
	await get_tree().process_frame
	assert_dict(village.stock).is_empty()
	Sounds._get_node()._last.clear()
	await _click(window._yes.get_global_rect().get_center())
	assert_bool(Combat.is_alive(barracks)).is_false()  # gelöscht wird es erst am Ende des Bildes
	assert_object(player._window).is_null()
	assert_dict(village.stock).is_equal({"wood": 20, "stone": 10})
	assert_str(hint.text).is_equal("Kaserne abgerissen: 20 Holz, 10 Stein wieder im Vorrat")
	assert_dict(Sounds._get_node()._last).contains_keys([["building_destroyed", 0]])  # 0: am Haus, nicht in der Oberfläche

	await open.call("hut", false)
	assert_str(window._demolish.text).is_equal("Bau abbrechen")
	assert_str(_text_of(window)).contains("Du bekommst 30 Holz zurück.").not_contains("Wirklich")
	await _click(window._demolish.get_global_rect().get_center())
	assert_object(player._window).is_null()
	assert_dict(village.stock).is_equal({"wood": 50, "stone": 10})
	assert_str(hint.text).is_equal("Bau abgebrochen: 30 Holz wieder im Vorrat")

	player._use_building(village.main_building)
	await get_tree().process_frame
	assert_bool(window._demolish.disabled).is_true()
	assert_str(_text_of(window)).contains("Dein letztes Lager kannst du nicht abreißen")
	player._set_window(null)

	# Eins weg und eins neu, während die Karte zu ist: Sie zeigt trotzdem Häuser und nicht Bäume, wo jetzt eins steht.
	var hut: Building = _place(world, village, "hut", at, true)
	await get_tree().process_frame
	player._set_map_view(false)
	hut.take_damage(99999.0)
	_place(world, village, "hut", at + Vector3i(10, 0, 0), true)
	player._set_map_view(true)
	var roofs: Image = BlockLibrary._material.get_shader_parameter("roofs").get_image()
	var corner := Vector2i(BlockLibrary._material.get_shader_parameter("roofs_corner"))
	assert_float(roofs.get_pixelv(Vector2i(at.x + 1, at.z + 1) - corner).g).is_equal(0.0)
	assert_float(roofs.get_pixelv(Vector2i(at.x + 11, at.z + 1) - corner).g).is_greater(at.y)
	world.free()


## Fällt ein Haus, in dem noch ausgebildet wird, kommt der Preis zurück: bei beiden Völkern, neu gebaut und nach dem Laden.
func test_a_fallen_barracks_returns_what_its_recruits_cost() -> void:
	GameSession.load_save = false
	var world: Node = WORLD.instantiate()
	add_child(world)
	for i: int in 2:
		_place(world, world._villages[i], "barracks", Vector3i(30 + 130 * i, 20, 10), true).train_queue.assign(["clubman", "clubman"])
	assert_bool(await world.save_game()).is_true()
	GameSession.load_save = true
	var loaded: Node = WORLD.instantiate()
	add_child(loaded)
	for village: Village in world._villages + loaded._villages:
		village.stock = {}
		village.buildings[0].take_damage(99999.0)
		assert_dict(village.stock).is_equal({"wood": 50})
	world.free()
	loaded.free()


## Fällt eines deiner Häuser, steht es da: Vielleicht bist du weit weg. Häuser des Gegners nicht, und das letzte Lager meldet das Spielende.
func test_a_lost_house_is_reported() -> void:
	GameSession.load_save = false
	var world: Node = auto_free(WORLD.instantiate())
	add_child(world)
	world._last_look = 0.0
	var hud: Hud = world._player._hud
	var hut: Building = _place(world, world._village, "hut", Vector3i(30, 20, 10), true)
	hud._hint.say("")
	hud._waiting.clear()
	world._player.untargetable = true  # eben besiegt (beim Bauen ebenso): Die Nachricht kommt gleich danach
	hut.take_damage(99999.0)
	assert_str(hud._hint.text).is_empty()
	world._player.untargetable = false
	await await_millis(1200)
	assert_str(hud._hint.text).is_equal("Hütte zerstört!")
	world._last_look = 0.1
	var last: String = "Dein letztes Lager ist zerstört."
	# Beim ersten Mal steht es im Fenster „Verloren“. Wer danach weiterspielt und es wieder verliert, liest es unten, ebenso in der endlosen Welt.
	for case: Array in [[0, "hut", "Hütte zerstört!"], [1, "hut", ""], [0, "storehouse", ""], [0, "storehouse", last], ["endless", "storehouse", last]]:
		if case[0] is String:
			world._mode = GameData.load_json(GameData.MODES_PATH)[case[0]]
			world._reported = ""
			world._shown = ""
		var village: Village = world._villages[case[0] if case[0] is int else 0]
		var house: Building = _place(world, village, case[1], Vector3i(160 if village.is_foe else 30, 20, 10), true)
		hud._hint.say("")
		hud._waiting.clear()
		house.take_damage(99999.0)
		assert_str(hud._hint.text).is_equal(case[2])
		assert_int(hud._waiting.size()).is_equal(0 if case[2] == "" else 1)  # die gezeigte steht noch darin, sonst wartet nichts
		await await_millis(300)
		assert_bool(world._player._window == hud.end_window).is_equal(case[1] == "storehouse" and case[2] == "")
		world._player._set_window(null)
		world._player.untargetable = false  # gleich nach dem Spielende ist die Figur noch geschützt


func _press(action: String) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
	await get_tree().process_frame


## Klasse: Leben und Aussehen gelten vom Start an, Bauen, Meilensteine und besiegte Gegner geben Erfahrung, alles steht im Spielstand.
func test_class_earns_experience_and_comes_back() -> void:
	GameSession.load_save = false
	GameSession.class_id = "warrior"
	var world: Node = WORLD.instantiate()
	add_child(world)
	var player: Player = world._player
	var hero: Hero = player.hero
	assert_float(player.max_health).is_greater(100.0)
	assert_float(player.health).is_equal(player.max_health)
	var enemy: Village = world._village.enemies[0]
	_place(world, enemy, "storehouse", Vector3i(160, 20, 0), true)
	assert_float(hero.xp).is_equal(0.0)  # was der Gegner baut, zählt nicht
	var given: Dictionary = hero._config["experience"]
	var store: Dictionary = world._buildings_data["storehouse"]
	_place(world, world._village, "storehouse", Vector3i(10, 20, 10), true)
	var expected: float = store["build_time"] * given["building"] + GameData.load_json(GameData.MILESTONES_PATH)["first_storehouse"]["points"] * given["milestone"]
	assert_float(hero.xp).is_equal_approx(expected, 0.01)
	(enemy.units[0] as Villager).take_damage(9999.0)
	expected += world._units_data["gatherer"]["health"] * given["enemy"]
	assert_float(hero.xp).is_equal_approx(expected, 0.01)
	(world._village.units[0] as Villager).take_damage(9999.0)  # eigene Verluste zählen nicht
	assert_float(hero.xp).is_equal_approx(expected, 0.01)
	await get_tree().process_frame  # läuft dieser Test allein, hängt der Knoten für die Töne noch nicht im Spiel
	world._ai._started = true
	world._ai.center = player.global_position  # so nah, dass man die Trommel hört
	assert_dict(_foe_sign(world)).is_equal({"name": "Eberleute", "beaten": false})  # noch nicht da ist nicht besiegt
	Sounds._get_node()._last.clear()
	world._ai.think()
	assert_dict(Sounds._get_node()._last).contains_keys([["leader_back", 0]])
	assert_bool(_foe_sign(world)["beaten"]).is_false()
	player._build_mode.set_active(true)
	player.take_damage(9999.0, enemy.leader)
	assert_bool(player.is_building()).is_false()
	player._build_mode._process(0.0)  # schriebe sonst gleich seinen eigenen Hinweis darüber
	var defeated: String = player._hud._hint.text
	assert_str(defeated).starts_with("Der Anführer des Gegners hat dich besiegt")
	world._village.research.reached["leader_down"] = true  # das Ziel hat er schon: Beim ersten Mal käme noch dessen Erfahrung dazu
	(enemy.leader as Villager).take_damage(9999.0)  # er kommt immer wieder: dafür gibt es weniger, als er Leben hat
	expected += world._units_data["leader"]["worth"] * given["enemy"]
	assert_float(hero.xp).is_equal_approx(expected, 0.01)
	assert_dict(_foe_sign(world)).is_equal({"name": "Eberleute · Anführer besiegt", "beaten": true})
	assert_str(player._hud._hint.text).is_equal(defeated)  # dass man gerade selbst besiegt wurde, geht vor
	player.untargetable = false
	for building: bool in [true, false]:
		player._build_mode.active = building
		world._on_leader_fallen()
		assert_bool(player._hud._hint.text == defeated).is_equal(building)  # beim Bauen bleibt der Bau-Hinweis stehen
	assert_str(player._hud._hint.text).is_equal("Anführer des Gegners besiegt! In 30 Sekunden ist er wieder da, solange ein Lager von ihm steht.")
	hero.gain("block", 5000.0)
	hero.research("rock", world._village, player.inventory)
	assert_float(player.max_health).is_equal(hero.stat("max_health", 100.0))
	assert_float(player.health).is_equal(player.max_health)
	assert_float(player.stat("armor", 0.0)).is_equal(1.0)
	assert_bool(await world.save_game()).is_true()
	assert_str(SaveGame.read_header(1)["class"]).is_equal("warrior")
	assert_int(SaveGame.read_header(1)["level"]).is_equal(hero.age)
	assert_int(SaveGame.read_header(1)["age"]).is_equal(world._village.research.age)  # steht in der Liste der Spielstände
	var before_state: Dictionary = player.save_state()
	var player_max: float = player.max_health
	world.free()

	GameSession.load_save = true
	var loaded: Node = auto_free(WORLD.instantiate())
	add_child(loaded)
	assert_dict(loaded._player.save_state()).is_equal(before_state)
	assert_float(loaded._player.max_health).is_equal(player_max)
	enemy = loaded._village.enemies[0]
	assert_bool(_foe_sign(loaded)["beaten"]).is_true()  # er ist noch nicht zurück
	var before_xp: float = loaded._player.hero.xp
	enemy.buildings[0].take_damage(99999.0)  # auch geladene Gegner zählen
	var reward: float = 300.0 * given["enemy_building"]  # nach "worth", nicht nach dem viel höheren Leben
	assert_float(loaded._player.hero.xp).is_equal_approx(before_xp + reward, 0.01)
	_place(loaded, enemy, "storehouse", Vector3i(170, 20, 0), true)
	enemy.buildings.back().take_damage(99999.0)  # und neu gebaute genauso
	assert_float(loaded._player.hero.xp).is_equal_approx(before_xp + 2.0 * reward, 0.01)
	GameSession.class_id = ""


## Drei Lager, dann eine Hütte: Wer keinen Platz hat, wartet, auch über Speichern und Laden hinweg. Gilt für beide Völker.
func test_people_wait_for_a_hut() -> void:
	GameSession.load_save = false
	var world: Node = WORLD.instantiate()
	add_child(world)
	world._ai._started = true  # die Lager hier stellt der Test hin
	var hint: HintBand = world._player._hud._hint
	for i: int in 2:
		var village: Village = world._villages[i]
		hint.say("")
		for k: int in 3:
			_place(world, village, "storehouse", Vector3i(10 + 150 * i, 20, 10 * k), true)
		assert_int(village.units.size()).is_equal(4)
		assert_int(village.waiting_units()).is_equal(2)
		assert_str(hint.text).is_equal("Kein Platz (4 von 4) – bau eine Hütte für die neuen Leute (Tab, unter „Wohnen und Lager“)" if i == 0 else "")
	assert_str(world._player._hud._village_panel._people.text).is_equal("4/4")
	assert_str(world._player._hud._village_panel._waiting.text).is_equal("2 warten auf eine Hütte")
	assert_bool(await world.save_game()).is_true()
	world.free()

	GameSession.load_save = true
	var loaded: Node = auto_free(WORLD.instantiate())
	add_child(loaded)
	loaded._ai.set_process(false)
	var panel: VillagePanel = loaded._player._hud._village_panel
	for i: int in 2:
		var village: Village = loaded._villages[i]
		var at := Vector3i(30 + 150 * i, 20, 0)
		loaded._process(0.0)
		assert_int(village.units.size()).is_equal(4)
		_place(loaded, village, "hut", at, true)
		loaded._process(0.0)
		assert_int(village.units.size()).is_equal(6)
		assert_int(village.waiting_units()).is_equal(0)
		# Reicht der Platz nur für einen, wartet der andere, bis jemand fällt.
		_place(loaded, village, "storehouse", at + Vector3i(0, 0, 10), true)
		var last: Building = _place(loaded, village, "storehouse", at + Vector3i(0, 0, 20), true)
		assert_int(village.units.size()).is_equal(9)
		assert_int(last.waiting).is_equal(1)
		(village.units[0] as Villager).take_damage(9999.0)
		assert_str(panel._people.text).is_equal("8/9" if i == 0 else "9/9")
		assert_str(panel._waiting.text).is_equal("1 wartet auf eine Hütte" if i == 0 else "")
		loaded._process(0.0)
		assert_str(panel._people.text).is_equal("9/9")
		assert_bool(panel._waiting.visible).is_false()
		assert_array(village.units.map(func(unit: Villager) -> String: return unit.job)).is_equal(
			["stone", "wood", "stone", "wood", "stone", "wood", "stone", "wood", "stone"])
		# Fällt das Lager, kommen auch seine Leute nicht mehr.
		_place(loaded, village, "storehouse", at + Vector3i(0, 0, 30), true).take_damage(99999.0)
		assert_int(village.waiting_units()).is_equal(0)
		assert_str(panel._people.text).is_equal("9/9")
		assert_bool(panel._waiting.visible).is_false()


## Türme schießen in der Welt von selbst, der eigene und der des Gegners. Worauf und wie oft, prüft test_tower.
func test_the_towers_of_both_villages_shoot() -> void:
	GameSession.load_save = false
	var world: Node = auto_free(WORLD.instantiate())
	add_child(world)
	world._ai._started = true
	for i: int in 2:
		var at := Vector3i(10 + 150 * i, 90, 10)  # hoch in der Luft, ohne Berg dazwischen
		_place(world, world._villages[i], "watchtower", at, true)
		world._add_unit(world._villages[1 - i], "clubman", "", Vector3(at) + Vector3(6, 0, 0))
		world._process(0.6)
		assert_array(world.get_node("Buildings").get_children().filter(func(child: Node) -> bool: return child is Arrow)).has_size(i + 1)


## Heiße Öfen des Magiers: nur die eigenen laufen schneller, nicht die des Gegners.
func test_own_ovens_follow_the_class() -> void:
	GameSession.load_save = false
	GameSession.class_id = "mage"
	var world: Node = auto_free(WORLD.instantiate())
	add_child(world)
	world._player.hero.researched["hot_ovens"] = true
	for i: int in 2:
		_place(world, world._villages[i], "smelter", Vector3i(10 + 150 * i, 20, 10), true)
		world._villages[i].stock.merge({"copper_ore": 1, "tin_ore": 1, "wood": 1}, true)
	world._process(8.0)  # ein Durchgang braucht 10 Sekunden
	assert_int(world._village.get_stock("bronze")).is_equal(2)
	assert_int(world._village.enemies[0].get_stock("bronze")).is_equal(0)
	GameSession.class_id = ""


## Bogen und Pfeile des Schützen: einmal am Anfang oder wenn ein alter Stand seine Klasse bekommt, nicht bei jedem Laden.
func test_start_items_are_given_once() -> void:
	GameSession.load_save = false
	GameSession.class_id = "archer"
	var errors := Errors.new()
	OS.add_logger(errors)
	var world: Node = WORLD.instantiate()
	add_child(world)
	await get_tree().process_frame
	var inventory: Inventory = world._player.inventory
	inventory.select(0)  # und dasselbe mit dem Mausrad: am Bogen vorbei
	inventory.select_empty()
	await get_tree().process_frame
	OS.remove_logger(errors)
	assert_array(errors.codes).is_empty()  # der Bogen, gebaut und noch im selben Bild weggeworfen, meldete einen
	assert_int(inventory.count("bow")).is_equal(1)
	assert_int(inventory.count("arrow")).is_equal(32)
	assert_dict(inventory.get_selected()).is_empty()  # mit dem Bogen in der Hand fiele kein Baum
	inventory.remove_item("arrow", 30)
	assert_bool(await world.save_game()).is_true()
	world.free()
	GameSession.load_save = true
	world = WORLD.instantiate()
	add_child(world)
	assert_int(world._player.inventory.count("bow")).is_equal(1)
	assert_int(world._player.inventory.count("arrow")).is_equal(2)
	world._player.inventory.add("dirt", 99999)  # kein Platz mehr für einen zweiten Bogen
	assert_bool(await world.save_game()).is_true()
	world.free()
	var header: Dictionary = SaveGame.read_header(1)
	header.erase("class")  # so sehen Stände von früher aus
	assert_bool(SaveGame.write(1, header, SaveGame.read(1))).is_true()
	world = auto_free(WORLD.instantiate())
	add_child(world)
	assert_int(world._player.inventory.count("arrow")).is_equal(34)
	assert_int(world._village.get_stock("bow")).is_equal(1)
	assert_str(world._player._hud._hint.text).contains("liegt im Dorf-Vorrat")
	GameSession.class_id = ""


## Schwierigkeitsgrad: Beim Laden gilt der aus dem Spielstand, nicht der aus der letzten Partie. Umstellen im Esc-Menü wirkt sofort.
func test_difficulty_comes_from_the_save() -> void:
	var first_after := func(id: String) -> float: return GameData.load_game(GameData.AI_PATH, "normal", id)["attack"]["first_after"]
	GameSession.load_save = false
	GameSession.difficulty_id = "hard"
	var world: Node = WORLD.instantiate()
	add_child(world)
	assert_float(world._ai._next_attack).is_equal(first_after.call("hard"))
	assert_int(world._village.tree_radius).is_equal(Villager.TREE_SEARCH_RADIUS)  # das eigene Dorf bleibt, wie es ist
	assert_bool(await world.save_game()).is_true()
	world.free()
	GameSession.load_save = true
	GameSession.difficulty_id = "medium"
	world = WORLD.instantiate()
	add_child(world)
	assert_str(GameSession.difficulty_id).is_equal("hard")
	assert_float(world._ai._attack["first_after"]).is_equal(first_after.call("hard"))
	var menu: PauseMenu = world._player._hud.pause_menu
	world._player._set_window(menu, "release_mouse")
	assert_str(menu._difficulty.text).is_equal("Schwierigkeitsgrad: Schwer")
	menu._difficulty.pressed.emit()
	var open: bool = menu.visible
	menu.close()  # bliebe das Spiel angehalten, hinge der ganze Testlauf
	assert_bool(open).is_true()
	assert_str(GameSession.difficulty_id).is_equal("easy")
	assert_float(world._ai._next_attack).is_equal(first_after.call("easy"))
	assert_bool(await world.save_game()).is_true()
	world.free()
	var header: Dictionary = SaveGame.read_header(1)
	assert_str(header["difficulty"]).is_equal("easy")
	header.erase("difficulty")  # so sehen Stände von früher aus
	assert_bool(SaveGame.write(1, header, SaveGame.read(1))).is_true()
	world = auto_free(WORLD.instantiate())
	add_child(world)
	assert_str(GameSession.difficulty_id).is_equal(GameSession.DEFAULT_DIFFICULTY)
	assert_float(world._ai._attack["first_after"]).is_equal(first_after.call("medium"))


## Reif für den Aufstieg: Die Forschungen sind da, der Preis liegt im Vorrat.
func _let_advance(village: Village) -> void:
	var next: Dictionary = village.research.next_age()
	for tech: String in next["required_techs"]:
		village.research.researched[tech] = true
	village.stock.merge(next["advance_cost"], true)


## Ein Klick auf „Aufsteigen“ schließt die Forschung und rollt das Banner auf, in beiden Ansichten. Erst wenn es weg ist, meldet sich die neue
## Stufe. Endet das Spiel mit dem Aufstieg, steht nur „Gewonnen!“ da, und steigt der Gegner auf, kommt nichts.
func test_a_new_age_is_celebrated_unless_it_ends_the_game() -> void:
	GameSession.load_save = false
	GameSession.class_id = "warrior"
	for case: Array in [["normal", false], ["normal", true], ["fast", false]]:
		GameSession.mode_id = case[0]
		var wins: bool = case[0] == "fast"
		var world: Node = auto_free(_small_world())
		var player: Player = world._player
		var hud: Hud = player._hud
		var enemy: Village = world._village.enemies[0]
		if not wins:  # auf „Schnell“ wäre damit verloren
			_let_advance(enemy)
			assert_bool(enemy.research.advance(enemy, null)).is_true()
			assert_object(hud._banner).is_null()
		player._set_map_view(case[1])
		_let_advance(world._village)
		player.hero.xp = 100.0  # der Meilenstein bringt 80, ab 120 ist es Stufe 2
		await _press("research")
		await get_tree().process_frame
		assert_bool(hud.research_tree.visible).is_true()
		var boards: Array = hud.research_tree.find_children("*", "PictureButton", true, false).filter(func(tile: PictureButton) -> bool:
			return tile.is_visible_in_tree() and tile.title.text.begins_with("Aufsteigen"))
		await _click((boards[0] as Control).get_global_rect().get_center())
		await get_tree().process_frame
		assert_int(world._village.research.age).is_equal(2)
		assert_int(player.hero.age).is_equal(2)
		assert_bool(hud.research_tree.visible).is_false()
		assert_bool(hud.end_window.visible).is_equal(wins)
		assert_bool(hud._banner == null).is_equal(wins)
		assert_bool(hud._level_cloth.visible).is_false()
		assert_bool(player._map_view.active).is_equal(case[1])
		if not wins:
			assert_object(player._window).is_null()
			assert_str("\n".join(hud._banner.find_children("*", "Label", true, false).map(func(line: Label) -> String: return line.text))) \
				.starts_with("Ein neues Zeitalter\nBronzezeit\nKupfer und Zinn abbauen.")
			hud._banner._tween.custom_step(AgeBanner.SECONDS + 1.0)
			assert_object(hud._banner).is_null()
		else:  # die Stufe wartet hinter „Gewonnen!“
			player._set_window(null)
			await get_tree().process_frame
		assert_bool(hud._level_cloth.visible).is_true()
	GameSession.mode_id = "normal"
	GameSession.class_id = ""


func test_lost_game_is_not_reported_again() -> void:
	GameSession.load_save = false
	var world: Node = WORLD.instantiate()
	add_child(world)
	world._last_look = 0.0  # das Fenster kommt sofort: Erst wer es gesehen hat, bekommt es nach dem Laden nicht noch einmal
	_place(world, world._village, "storehouse", Vector3i(10, 20, 10), true).take_damage(99999.0)  # das letzte Lager fällt
	assert_str(world._reported).is_equal("lost")
	assert_bool(await world.save_game()).is_true()
	world.free()

	GameSession.load_save = true
	var loaded: Node = auto_free(WORLD.instantiate())
	add_child(loaded)
	assert_bool(loaded._had_storehouse).is_true()  # sonst gälte man wieder als „hat noch nie ein Lager gebaut“
	assert_str(loaded._reported).is_equal("lost")
	loaded._village.changed.emit()
	assert_bool(loaded._player._hud.end_window.visible).is_false()  # „Verloren“ erscheint kein zweites Mal
	# Wer weiterspielt, kann danach wieder ein Lager bauen und es erneut verlieren – erst dann wird neu gemeldet.
	assert_str(GameMode.outcome(loaded._mode, false, 1, loaded._had_storehouse, false)).is_equal("lost")


## Sieg mitten in einem Angriff: Die Angreifer kehren um, und vor ihnen wird auch nach dem Laden nicht mehr gewarnt. Der Anführer geht dabei
## von selbst: Das steht nirgends als besiegt. Wer weiterspielt, hat kein Ziel mehr.
func test_victory_ends_a_running_raid() -> void:
	GameSession.load_save = false
	var world: Node = WORLD.instantiate()
	add_child(world)
	world._last_look = 0.0  # der Einsturz bekommt hier keine Zeit, das Fenster kommt sofort
	var enemy: Village = world._village.enemies[0]
	var main: Building = _place(world, enemy, "storehouse", Vector3i(160, 20, 0), true)
	_place(world, enemy, "hut", Vector3i(170, 20, 0), true)  # solange etwas steht, zeigt die Anzeige dorthin
	world._add_unit(enemy, "leader", "", Vector3(160, 20, 10))
	var soldiers: Array[Villager] = []
	for x: int in [100, 104]:
		var soldier: Villager = world._add_unit(enemy, "clubman", "", Vector3(x, 20, 0))
		soldier.order_attack(world._player)
		soldiers.append(soldier)
	enemy.raid.assign(soldiers)
	main.take_damage(99999.0)
	assert_str(world._reported).is_equal("won")
	assert_bool(world._guide.done).is_true()
	assert_object(enemy.leader).is_null()
	_assert_nobody_beaten(world)
	world._player._interaction.world = null  # hier gibt es kein Gelände, auf das sie warten könnte
	world._player._ground_loaded = true
	world._player._physics_process(0.1)
	assert_bool(world._player.untargetable).is_true()  # hinter dem Fenster „Gewonnen!“ kann sie sich nicht wehren
	world._player._set_window(null)
	world._player._physics_process(world._player._protection + 0.1)
	assert_bool(world._player.untargetable).is_false()  # danach zählt sie wieder als Ziel
	assert_array(enemy.raid).is_empty()
	assert_array(soldiers.map(func(s: Villager) -> bool: return s.is_attacking() or s.is_idle())).is_equal([false, false])
	enemy.raid.append(soldiers[0])  # so sehen Stände von früher aus: Sieg mit laufendem Angriff, und der Anführer steht noch da
	world._add_unit(enemy, "leader", "", Vector3(160, 20, 10))
	assert_bool(await world.save_game()).is_true()
	world.free()

	GameSession.load_save = true
	var loaded: Node = auto_free(WORLD.instantiate())
	add_child(loaded)
	enemy = loaded._village.enemies[0]
	var fighters: Array = enemy.units.filter(func(unit: Villager) -> bool: return unit.can_fight())
	assert_array(fighters.map(func(s: Villager) -> bool: return s.is_attacking() or s.is_idle())).is_equal([false, false])  # beide gehen heim
	assert_array(enemy.raid).is_empty()
	assert_bool(loaded._ai.is_processing()).is_false()
	assert_bool(loaded._guide.done).is_true()
	assert_object(enemy.leader).is_null()
	_assert_nobody_beaten(loaded)
	assert_bool(SaveGame.read_header(1)["won"]).is_true()  # fürs Ladebild
	assert_str(loaded._player._hud._hint.text).is_equal("Gewonnen – du spielst weiter.")  # und nicht: „aus einer neueren Spielversion“


func _assert_nobody_beaten(world: Node) -> void:
	assert_dict(_foe_sign(world)).is_equal({"name": "Eberleute", "beaten": false})


func test_unit_that_no_longer_exists_leaves_the_training_queue() -> void:
	GameSession.load_save = false
	var world: Node = WORLD.instantiate()
	add_child(world)
	var barracks: Building = _place(world, world._village, "barracks", Vector3i(30, 20, 10), true)
	barracks.train_queue.assign(["clubman", "gone_unit"])
	assert_bool(await world.save_game()).is_true()
	world.free()

	GameSession.load_save = true
	var loaded: Node = auto_free(WORLD.instantiate())
	add_child(loaded)
	assert_array((loaded._village.buildings[0] as Building).train_queue).is_equal(["clubman"])


## Den letzten Stand hat eine neuere Fassung gespeichert, und nicht alles darin kennt diese: Sie sagt, was fehlt, und speichert weiter.
## Der volle Stand steht als voriges Spiel da. Liegt dort schon ein anderes, bleibt er als Datei.
func test_a_save_from_a_newer_version_says_what_is_missing() -> void:
	GameSession.load_save = false
	GameSession.class_id = "archer"
	var world: Node = WORLD.instantiate()
	add_child(world)
	_place(world, world._village, "storehouse", Vector3i(10, 20, 10), true)
	_place(world, world._village, "barracks", Vector3i(30, 20, 10), true).train_queue.append("clubman")
	assert_bool(await world.save_game()).is_true()
	world.free()
	SaveGame.settle_seconds = 0.0
	GameSession.load_save = true
	var header: Dictionary = SaveGame.read_header(1).merged({"game_version": "0.9"}, true)
	var state: Dictionary = SaveGame.read(1)
	var village: Dictionary = state["villages"][0]
	village["buildings"][1]["queue"].append("future_unit")
	for i: int in 2:  # beim zweiten Mal fehlen von allem zwei, und das vorige Spiel ist ein anderes
		village["buildings"].append((village["buildings"][0] as Dictionary).merged({"id": "future_house"}, true))
		village["units"].append((village["units"][0] as Dictionary).merged({"id": "future_unit"}, true))
		state["player"]["inventory"]["slots"][10 + i] = {"item": "future_sword", "count": 1}
		state["player"]["hero"]["learned"].append("future_ability_%d" % i)
		for file: String in DirAccess.get_files_at(SaveGame.dir):
			DirAccess.remove_absolute(SaveGame.dir.path_join(file))
		if i == 1:
			SaveGame.write(1, header.merged({"game": 7}, true), {"other": 7})
		SaveGame.write(1, header, state)
		world = WORLD.instantiate()
		add_child(world)
		assert_str(world._player._hud._hint.text).is_equal("Dieser Spielstand stammt aus einer neueren Spielversion. Hier fehlt deshalb etwas: "
			+ ["1 Gebäude, 2 Leute, 1 Gegenstand, 1 Fähigkeit.\nStarte am besten die neueste Version und lade dort auf Platz 1 das vorige Spiel.",
			"2 Gebäude, 3 Leute, 2 Gegenstände, 2 Fähigkeiten.\nStarte am besten die neueste Version."][i])
		for save: int in 3:
			assert_bool(await world.save_game("auto")).is_true()
		world.free()
		assert_dict(SaveGame.read(1, SaveGame.OTHER_GAME)).is_equal([state, {"other": 7}][i])
		assert_bool(Array(DirAccess.get_files_at(SaveGame.dir)).any(func(file: String) -> bool:
			return SaveGame._load(SaveGame.dir.path_join(file))[1] == state)).is_true()
	SaveGame.settle_seconds = 60.0
	GameSession.class_id = ""


## Zweimal aus Versehen die ältere Fassung gestartet, dazwischen in der neuen erst den unvollständigen Stand weitergespielt, dann den
## vollen: Der unvollständige ist nun weiter, ersetzt den vollen aber nie. Der steht jedes Mal als voriges Spiel da.
func test_an_incomplete_save_never_replaces_the_whole_one() -> void:
	for file: String in DirAccess.get_files_at(SaveGame.dir):
		DirAccess.remove_absolute(SaveGame.dir.path_join(file))
	SaveGame.settle_seconds = 0.0
	GameSession.load_save = false
	GameSession.class_id = "archer"
	var world: Node = WORLD.instantiate()
	add_child(world)
	assert_bool(await world.save_game()).is_true()
	world.free()
	GameSession.load_save = true
	var newer: Dictionary = SaveGame.read_header(1).merged({"game_version": "0.9", "play_time": 100.0}, true)
	var whole: Dictionary = SaveGame.read(1)
	whole["villages"][0]["buildings"].append({"id": "future_house"})
	SaveGame.write(1, newer, whole)
	for start: int in 2:
		world = WORLD.instantiate()
		add_child(world)
		assert_str(world._player._hud._hint.text).contains("lade dort auf Platz 1 das vorige Spiel")
		assert_bool(await world.save_game("auto")).is_true()
		world.free()
		assert_dict(SaveGame.read(1, SaveGame.OTHER_GAME)).is_equal(whole)
		var rest: Dictionary = SaveGame.read_header(1)
		assert_array([MainMenu._incomplete(rest, newer), MainMenu._incomplete(newer, rest)]).is_equal([" · unvollständig", ""])
		SaveGame.write(1, rest.merged({"game_version": "0.9", "play_time": 900.0 + start}, true), SaveGame.read(1))
		assert_bool(SaveGame.take(1, SaveGame.OTHER_GAME)).is_true()
		newer["play_time"] += 60.0
		whole["play_time"] = newer["play_time"]
		SaveGame.write(1, newer, whole)
	assert_dict(SaveGame.read(1)).is_equal(whole)
	SaveGame.settle_seconds = 60.0
	GameSession.class_id = ""


func test_unreadable_save_starts_a_new_game() -> void:
	DirAccess.remove_absolute(SaveGame.path(1))
	GameSession.load_save = true
	var world: Node = auto_free(WORLD.instantiate())
	add_child(world)
	assert_int(world._village.buildings.size()).is_equal(0)
	assert_float(world._play_time).is_equal(0.0)
	assert_int(GameSession.slot).is_equal(0)  # es speichert nicht: sonst verdrängte es den vorigen Stand
	GameSession.slot = 1


## Als hätte ein zweites Fenster auf Platz 1 gespeichert.
func _other_window_saves(world: Node, minutes: int) -> void:
	SaveGame.write(2, {"mode": "fast", "difficulty": "hard", "class": "mage", "level": 3, "play_time": minutes * 60.0,
		"block_names": world._block_names, "saved_at": "heute"}, {"other": minutes})
	DirAccess.copy_absolute(SaveGame.path(2), SaveGame.path(1))


## Wartet auf die Rückfrage und drückt diesen Knopf ("" = Esc). minutes: so viel Spielzeit muss beim fremden Stand stehen;
## meanwhile läuft, während die Frage offen ist.
func _answer_question(world: Node, answer: String, minutes: int = 42, meanwhile: Callable = Callable()) -> void:
	var from: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - from < 180000:  # vor der Frage gibt das Gelände seinen Stand heraus, auf einem belegten Rechner nach einer Minute
		await get_tree().process_frame
		var windows: Array = world.find_children("*", "OverwriteWindow", true, false).filter(
			func(window: OverwriteWindow) -> bool: return not window.is_queued_for_deletion() and not window._buttons[0].disabled)
		if windows.is_empty():
			continue
		assert_bool(get_tree().paused).is_true()
		var texts: Array = windows[0].find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
		assert_array(texts).contains(["Platz 1", "Magier, Stufe 3", "Schnell · Gegner: Schwer · %d min" % minutes, "Dieses Spiel", "Normal · Gegner: Mittel"])
		if meanwhile.is_valid():
			meanwhile.call()
		if answer.is_empty():
			var esc := InputEventAction.new()
			esc.action = "release_mouse"
			esc.pressed = true
			windows[0]._unhandled_input(esc)
			return
		for button: Button in windows[0].find_children("*", "Button", true, false):
			if button.text == answer:
				button.pressed.emit()
				return
		fail("Diesen Knopf gibt es nicht: " + answer)
		return
	fail("Es wurde nicht gefragt")


func test_asks_before_replacing_another_save() -> void:
	GameSession.load_save = false
	SaveGame.remember(1)
	var world: Node = WORLD.instantiate()
	add_child(world)
	var unsaved: Label = world._player._hud._village_panel._unsaved
	assert_bool(await world.save_game()).is_true()
	assert_bool(await world.save_game("auto")).is_true()  # der eigene Stand: keine Frage
	assert_bool(unsaved.visible).is_false()
	_other_window_saves(world, 42)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for case: Array in [["auto", "Nicht speichern"], ["", ""], ["", "Nicht speichern"]]:
		_answer_question(world, case[1])
		assert_bool(await world.save_game(case[0])).is_false()
		assert_bool(get_tree().paused).is_false()
		assert_str(world._player._hud._hint.text).starts_with("Nicht gespeichert")
		assert_bool(SaveGame.read_header(1)["mode"] == "fast").is_true()
	await get_tree().process_frame  # jetzt erst ist das letzte Fenster wirklich weg
	assert_bool(await world.save_game("auto")).is_false()  # von selbst fragt es wegen desselben Stands nicht noch einmal
	assert_int(world.find_children("*", "OverwriteWindow", true, false).size()).is_equal(0)
	assert_bool(SaveGame.read_header(1)["mode"] == "fast").is_true()
	assert_bool(unsaved.visible).is_true()  # solange es nicht speichert, steht das da
	_answer_question(world, "")  # beim Verlassen: Esc bleibt im Spiel
	await world._leave(true)
	for frame: int in 3:
		await get_tree().process_frame
	assert_array(get_tree().root.find_children("*", "MainMenu", true, false)).is_empty()  # nicht zum Startbildschirm gewechselt
	assert_bool(world._leave_unsaved).is_false()
	_answer_question(world, "Überschreiben")
	assert_bool(await world.save_game()).is_true()
	assert_bool(SaveGame.read_header(1)["mode"] == "normal").is_true()
	assert_bool(SaveGame.read_header(1, SaveGame.OTHER_GAME)["mode"] == "fast").is_true()  # der überschriebene bleibt als voriges Spiel
	assert_bool(unsaved.visible).is_false()
	assert_bool(await world.save_game("auto")).is_true()  # ab jetzt wieder ohne Frage
	world.free()


## Das zweite Fenster speichert noch einmal, während die Frage offen ist: Die Antwort galt dem Stand davor, also fragt das Spiel neu.
func test_asks_again_if_the_other_save_changed_meanwhile() -> void:
	GameSession.load_save = false
	SaveGame.remember(1)
	var world: Node = WORLD.instantiate()
	add_child(world)
	_other_window_saves(world, 42)
	var answers := func() -> void:
		await _answer_question(world, "Überschreiben", 42, _other_window_saves.bind(world, 50))
		await _answer_question(world, "Nicht speichern", 50)
	answers.call()
	assert_bool(await world.save_game()).is_false()
	assert_float(SaveGame.read_header(1)["play_time"]).is_equal(3000.0)
	world.free()


## Geht das Esc-Menü genau beim automatischen Speichern auf, steht das Spiel nach der Antwort weiter still, bis das Menü zu ist.
func test_question_leaves_an_open_menu_paused() -> void:
	GameSession.load_save = false
	SaveGame.remember(1)
	var world: Node = WORLD.instantiate()
	add_child(world)
	_other_window_saves(world, 42)
	_answer_question(world, "Nicht speichern")
	world._player._set_window(world._player._hud.pause_menu, "release_mouse")
	assert_bool(await world.save_game("auto")).is_false()
	assert_bool(get_tree().paused).is_true()
	world._player._set_window(null)
	assert_bool(get_tree().paused).is_false()
	get_tree().paused = false  # bliebe es angehalten, hinge der ganze Testlauf
	world.free()


## Die Frage geht mitten im Spiel auf. Ein Klick aus dem Kampf oder Esc in der ersten Sekunde ist keine Antwort, danach schon.
func test_question_ignores_clicks_in_the_first_second() -> void:
	OverwriteWindow.lock_seconds = 1.0
	var size: Vector2i = get_tree().root.size
	get_tree().root.size = Vector2i(1920, 1080)  # ohne Bildschirm ist das Fenster winzig, und Klicks träfen nichts
	var header: Dictionary = {"mode": "normal", "class": "mage", "level": 3, "play_time": 60.0, "block_names": [], "saved_at": "heute"}
	SaveGame.write(1, header.duplicate(), {})
	var answers: Array[String] = []
	var menu: Control = auto_free(Control.new())
	add_child(menu)
	var behind: WindowFrame = WindowFrame.open_in(menu, "Menü")
	var ask := func() -> void: answers.append(await OverwriteWindow.ask(self, header, false, false))
	ask.call()
	assert_bool(behind.visible).is_false()  # sonst sprängen die Pfeiltasten in das Fenster dahinter
	var from: int = Time.get_ticks_msec()
	await get_tree().process_frame
	var window: OverwriteWindow = find_children("*", "OverwriteWindow", false, false)[0]
	for i: int in 3:
		await _click(window._buttons[0].get_global_rect().get_center())
		var esc := InputEventAction.new()
		esc.action = "release_mouse"
		esc.pressed = true
		Input.parse_input_event(esc)
		await get_tree().process_frame
	assert_array(answers).is_empty()
	assert_bool(window._buttons.all(func(button: Button) -> bool: return button.disabled)).is_true()
	while window._buttons[0].disabled and Time.get_ticks_msec() - from < 20000:
		await get_tree().process_frame
	assert_int(Time.get_ticks_msec() - from).is_greater(800)  # das Bild, in dem die Frage aufgeht, zählt mit: bis zu 0,13 s
	await _press("ui_down")
	assert_object(get_viewport().gui_get_focus_owner()).is_same(window._frame.back)  # die Pfeiltasten beginnen beim sicheren „Weiterspielen“
	await _click(window._buttons[0].get_global_rect().get_center())
	assert_array(answers).is_equal(["overwrite"])
	get_tree().paused = false  # bliebe es angehalten, hinge der ganze Testlauf
	await get_tree().process_frame
	assert_bool(behind.visible).is_true()
	get_tree().root.size = size
	OverwriteWindow.lock_seconds = 0.0


## Klick auf eine Stelle der Oberfläche. Die Maus meldet Bildpunkte, und die Oberfläche ist mit dem Bildschirm gewachsen.
## drag: So weit zieht er die Maus bis zum Loslassen.
func _click(at: Vector2, drag: Vector2 = Vector2.ZERO, button: MouseButton = MOUSE_BUTTON_LEFT, double: bool = false) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
		event.double_click = double and pressed
		event.position = (at if pressed else at + drag) * get_viewport().get_stretch_transform().get_scale()
		event.global_position = event.position
		Input.parse_input_event(event)
	await get_tree().process_frame


class HalfLoadedWorld extends "res://scripts/world/world.gd":
	func _restore(saved: Dictionary) -> void:
		super(saved)
		Program.script_errors += 1  # als wäre mittendrin ein Skriptfehler aufgetreten


## Fehlt nach dem Laden womöglich ein Teil, wird nie gespeichert: Beim zweiten Mal wäre auch der vorige Stand verloren.
func test_a_half_loaded_world_never_overwrites_the_save() -> void:
	GameSession.load_save = false
	var world: Node = WORLD.instantiate()
	add_child(world)
	assert_bool(await world.save_game()).is_true()
	world.free()
	var content: PackedByteArray = FileAccess.get_file_as_bytes(SaveGame.path(1))
	GameSession.load_save = true
	world = WORLD.instantiate()
	world.set_script(HalfLoadedWorld)
	add_child(world)
	assert_str(world._player._hud._hint.text).starts_with("Beim Laden ging etwas schief.")
	world._player._hud.pause_menu.visible = true
	assert_str(world._player._hud.pause_menu._quit.text).is_equal("Beenden")  # nicht „Speichern und beenden“
	world._player._hud.pause_menu.visible = false
	assert_bool(await world.save_game()).is_false()
	assert_bool(FileAccess.get_file_as_bytes(SaveGame.path(1)) == content).is_true()
	world.free()
	GameSession.slot = 1


## Das Gelände schreibt Änderungen erst weg, wenn alles andere geladen ist. Das Speichern wartet darauf nicht: Es gilt der Augenblick,
## in dem es beginnt, für den Rucksack genauso wie für die Welt.
func test_saving_never_waits_for_the_terrain() -> void:
	GameSession.load_save = false
	var world: Node = WORLD.instantiate()
	add_child(world)
	var access: WorldAccess = world._world_access
	var at := Vector3i(world._player.global_position)
	for i: int in 3600:  # das Gelände lädt im Hintergrund
		await get_tree().process_frame
		if access.is_loaded(at):
			break
	world._terrain.stream.artificial_save_latency_usec = 2000000
	world._player.inventory.add("stone", 5)
	access.set_block(at + Vector3i.UP * 5, "dirt")
	var finished: Array[bool] = []
	var save := func() -> void: finished.append(await world.save_game())
	save.call()
	world._player.inventory.remove_item("stone", 5)
	access.set_block(at + Vector3i.UP * 6, "dirt")
	for i: int in 5:
		await get_tree().process_frame
	assert_array(finished).is_equal([true])
	var saved: Dictionary = SaveGame.read(1)
	world._player.inventory.load_state(saved["player"]["inventory"])
	assert_int(world._player.inventory.count("stone")).is_equal(5)
	var stream: VoxelStreamMemory = WorldAccess.stream_with(saved["terrain"])
	for step: int in [5, 6]:
		var pos: Vector3i = at + Vector3i.UP * step
		var section: Vector3i = world._terrain.voxel_to_data_block(Vector3(pos))
		var buffer := VoxelBuffer.new()
		buffer.create(WorldAccess.SECTION, WorldAccess.SECTION, WorldAccess.SECTION)
		stream.load_voxel_block(buffer, section, 0)
		assert_bool(buffer.get_voxel_v(pos - section * WorldAccess.SECTION, VoxelBuffer.CHANNEL_TYPE) != BlockLibrary.AIR_ID).is_equal(step == 5)
	world._terrain.stream.artificial_save_latency_usec = 0
	world.free()


## Jedes Spiel hat eine Kennung, die beim Laden bleibt: Ein neues auf demselben Platz verdrängt das alte deshalb nie ganz.
func test_a_new_game_leaves_the_old_one_on_the_slot() -> void:
	var games: Array[int] = []
	for load_save: bool in [false, true, false]:
		GameSession.load_save = load_save
		SaveGame.remember(1)
		var world: Node = WORLD.instantiate()
		add_child(world)
		games.append(world._game)
		assert_bool(await world.save_game()).is_true()
		assert_int(SaveGame.read_header(1)["game"]).is_equal(world._game)
		world.free()
	assert_int(games[1]).is_equal(games[0])
	assert_int(games[2]).is_not_equal(games[0])
	assert_int(SaveGame.read_header(1, SaveGame.OTHER_GAME)["game"]).is_equal(games[0])


## Scheitert das Speichern an einem Fehler im Skript, bleibt das Spiel bedienbar: Das nächste Speichern wartet nicht ewig.
func test_an_error_while_saving_does_not_lock_the_game() -> void:
	GameSession.load_save = false
	var world: Node = WORLD.instantiate()
	add_child(world)
	var hero: Hero = world._player.hero
	world._player.hero = null
	await assert_error(func() -> void: await world.save_game()).is_runtime_error("Invalid access to property or key 'class_id' on a base object of type 'Nil'.")
	world._player.hero = hero
	assert_bool(world._saving).is_false()
	assert_bool(world._player._hud._village_panel._unsaved.visible).is_true()
	assert_bool(await world.save_game()).is_true()
	world.free()


func test_failed_save_does_not_leave_the_game() -> void:
	GameSession.load_save = false
	var world: Node = WORLD.instantiate()
	add_child(world)
	DirAccess.make_dir_recursive_absolute(SaveGame.path(1) + ".tmp")  # so scheitert das Schreiben
	world._saving = true  # als liefe gerade ein Speichern, das gleich scheitert
	get_tree().create_timer(0.05).timeout.connect(func() -> void: world._saving = false)
	assert_bool(await world.save_game()).is_false()  # der wartende Aufruf meldet das Ergebnis des laufenden
	await world._leave(true)
	DirAccess.remove_absolute(SaveGame.path(1) + ".tmp")
	assert_bool(world.is_inside_tree()).is_true()
	assert_bool(world._leave_unsaved).is_true()  # die zweite Wahl geht dann ohne Speichern
	assert_bool(world._player._hud._village_panel._unsaved.visible).is_true()
	world._player._build_mode.active = true
	world._player.show_message("Bau-Hinweis", 99.0)
	get_tree().paused = true  # sonst schreibt der Bau-Modus gleich seinen eigenen Hinweis darüber
	assert_bool(await world.save_game()).is_true()
	get_tree().paused = false
	assert_bool(world._leave_unsaved).is_false()  # nach gelungenem Speichern warnt der nächste Fehlschlag wieder
	assert_bool(world._player._hud._village_panel._unsaved.visible).is_false()
	assert_str(world._player._hud._hint.text).is_equal("Bau-Hinweis")  # „Gespeichert“ überschreibt ihn nicht
	world._player._build_mode.active = false
	world.free()


class FlatWorld extends WorldAccess:
	func _init() -> void:
		pass

	func block_at(pos: Vector3i) -> String:
		return "stone" if pos.y < 20 else ""

	func is_solid(pos: Vector3i) -> bool:
		return pos.y < 20


## Läuft die Figur schneller, als das Gelände lädt, wartet sie: Sonst fiele sie endlos durch die Welt.
func test_player_waits_for_the_terrain() -> void:
	GameSession.load_save = false
	var world: Node = auto_free(WORLD.instantiate())
	add_child(world)
	var player: Player = world._player
	for loaded: bool in [false, true]:
		if loaded:
			player._interaction.world = null  # nichts, worauf sie warten müsste
		player._ground_loaded = true
		player._physics_process(0.5)
		assert_bool(player.velocity.y < 0.0).is_equal(loaded)


## Beim Gegner erscheint niemand direkt vor der Figur, sondern auf der abgewandten Seite des Gebäudes.
func test_enemy_units_appear_on_the_far_side() -> void:
	GameSession.load_save = false
	var world: Node = auto_free(WORLD.instantiate())
	add_child(world)
	var enemy: Village = world._village.enemies[0]
	var store: Building = _place(world, enemy, "storehouse", Vector3i(20, 20, 0), true)
	var middle: float = store.get_aabb().get_center().x
	world._world_access = FlatWorld.new()
	for x: float in [18.0, 28.0]:
		world._player.global_position = Vector3(x, 20, 2)
		world._spawn_unit(store, "clubman", "")
		var at: float = (enemy.units.back() as Villager).global_position.x
		assert_float(signf(at - middle)).is_equal(signf(middle - x))
