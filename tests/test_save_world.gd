extends GdUnitTestSuite
## Die ganze Welt speichern und in einer frischen Welt wieder laden: nichts fehlt, nichts entsteht doppelt.

const WORLD: PackedScene = preload("res://scenes/world.tscn")


func before() -> void:
	SaveGame.dir = "user://test_saves_world"
	GameSession.slot = 1
	GameSession.mode_id = "normal"


func after() -> void:
	DirAccess.remove_absolute(SaveGame.path(1))
	DirAccess.remove_absolute(SaveGame.dir)
	SaveGame.dir = "user://saves"
	GameSession.slot = 0
	GameSession.load_save = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _place(world: Node, village: Village, id: String, origin: Vector3i, finish: bool) -> Building:
	var data: Dictionary = (world._buildings_data[id] as Dictionary).duplicate()
	data.erase("cost")
	var building: Building = BuildMode.place(id, data, origin, village, null, null, world.get_node("Buildings"))
	world._on_building_placed(building)
	if finish:
		building.add_work(9999.0)
	return building


func _snapshot(world: Node) -> Dictionary:
	return {"villages": world._villages.map(world._village_state), "player": world._player.save_state(),
		"ai": world._ai.save_state(), "forest": world._forest.save_state()}


func test_world_comes_back_as_it_was() -> void:
	GameSession.load_save = false
	var world: Node = WORLD.instantiate()
	add_child(world)
	var village: Village = world._village
	var enemy: Village = village.enemies[0]
	_place(world, village, "storehouse", Vector3i(10, 20, 10), true)  # bringt zwei Dorfbewohner mit
	var site: Building = _place(world, village, "storehouse", Vector3i(20, 20, 10), false)
	site.add_work(5.0)
	var barracks: Building = _place(world, village, "barracks", Vector3i(30, 20, 10), true)
	barracks.train_queue.append("clubman")
	_place(world, enemy, "storehouse", Vector3i(160, 20, 0), true)
	world._ai._started = true
	world._ai._time = 700.0
	village.stock = {"wood": 77, "stone": 31}
	enemy.stock = {"wood": 5}
	village.research.points = 12.5
	village.research.researched["stone_tools"] = true
	(village.units[0] as Villager).order_follow(world._player)
	(village.units[1] as Villager).carried = {"stone": 4}
	world._player.inventory.add("wood", 9)
	world._player.global_position = Vector3(12.5, 23.0, 14.5)
	world._play_time = 321.0
	assert_bool(await world.save_game()).is_true()
	var before_state: Dictionary = _snapshot(world)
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
	assert_int(village.buildings.size()).is_equal(3)
	assert_int(enemy.buildings.size()).is_equal(1)
	assert_dict(village.stock).is_equal({"wood": 77, "stone": 31})  # nichts bezahlt, nichts geschenkt
	assert_float(village.research.points).is_equal(12.5)  # keine Meilenstein-Punkte ein zweites Mal
	assert_str(village.main_building.building_id).is_equal("storehouse")
	assert_bool(enemy.main_building != null).is_true()
	assert_bool(loaded._had_storehouse).is_true()
	assert_float(loaded._play_time).is_equal(321.0)
	assert_bool((village.units[0] as Villager).is_following()).is_true()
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


func test_lost_game_is_not_reported_again() -> void:
	GameSession.load_save = false
	var world: Node = WORLD.instantiate()
	add_child(world)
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


func test_unreadable_save_starts_a_new_game() -> void:
	DirAccess.remove_absolute(SaveGame.path(1))
	GameSession.load_save = true
	var world: Node = auto_free(WORLD.instantiate())
	add_child(world)
	assert_int(world._village.buildings.size()).is_equal(0)
	assert_float(world._play_time).is_equal(0.0)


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
	world._player._build_mode.active = true
	world._player.show_message("Bau-Hinweis", 99.0)
	assert_bool(await world.save_game()).is_true()
	assert_bool(world._leave_unsaved).is_false()  # nach gelungenem Speichern warnt der nächste Fehlschlag wieder
	assert_str(world._player._hud._hint.text).is_equal("Bau-Hinweis")  # „Gespeichert“ überschreibt ihn nicht
	world._player._build_mode.active = false
	world.free()
