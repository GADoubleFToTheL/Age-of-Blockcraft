extends GdUnitTestSuite
## Ziele (data/milestones.json): Jede Art wird hier durch das ausgelöst, was im Spiel wirklich passiert, nicht durch Research.notice.

const WORLD: PackedScene = preload("res://scenes/world.tscn")

var _world: Node
var _own: Village
var _foe: Village
var _houses: int = 0  ## so viele stehen schon: Jedes neue bekommt seinen eigenen Platz


func before() -> void:
	SaveGame.dir = "user://test_milestones"
	GameSession.slot = 1
	GameSession.mode_id = "normal"
	GameSession.world_seed = 7  # nur in einer Welt mit Zahl gibt es Funde


func after() -> void:
	for file: String in DirAccess.get_files_at(SaveGame.dir):
		DirAccess.remove_absolute(SaveGame.dir.path_join(file))
	DirAccess.remove_absolute(SaveGame.dir)
	SaveGame.dir = "user://saves"
	GameSession.slot = 0
	GameSession.world_seed = 0
	GameSession.nation = GameSession.DEFAULT_NATION
	GameSession.load_save = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _start(load_save: bool) -> void:
	GameSession.load_save = load_save
	_world = WORLD.instantiate()
	add_child(_world)
	_world._player.set_physics_process(false)
	_own = _world._village
	_foe = _own.enemies[0]


func _reached(id: String) -> bool:
	return _own.research.reached.has(id)


func _place(id: String) -> Building:
	var data: Dictionary = (_world._buildings_data[id] as Dictionary).duplicate()
	data.erase("cost")
	_houses += 1
	var building: Building = BuildMode.place(id, data, Vector3i(10 * _houses, 20, 10), _own, null, null, _world.get_node("Buildings"), true)
	_world._on_building_placed(building)
	building.add_work(9999.0)
	return building


## Je Art ein Fall. Er bringt es bis kurz vor das Ziel, prüft, dass es noch offen ist, und tut dann den letzten Schritt.
func test_every_goal_is_reached_by_playing() -> void:
	_start(false)
	var feet := Vector3i(_world._player.global_position.floor())
	for i: int in 600:  # abgebaut wird echtes Gelände, das lädt im Hintergrund
		await get_tree().process_frame
		if _world._world_access.is_loaded(feet, 3):
			break
	_world._ai.set_process(false)  # hier denkt der Gegner nur, wenn er soll
	_world._ai.raid_over.emit()
	assert_dict(_own.counts).is_empty()  # wer kein Lager hat, hat auch keinen Angriff abgewehrt
	var cases: Dictionary = {"item": _bring, "building": _build, "age": _advance, "enchant": _enchant, "unit": _train, "craft": _craft,
		"people": _settle, "block": _mine.bind(feet), "raid": _survive, "leader": _fell_leader, "enemy": _fell, "find": _discover, "portal": _hold}
	var goals: Dictionary = GameData.load_json(GameData.MILESTONES_PATH)
	for id: String in goals:
		var trigger: Dictionary = goals[id]["trigger"]
		assert_bool(cases.has(trigger["type"])).override_failure_message("'%s': Die Art '%s' löst hier noch niemand aus" % [id, trigger["type"]]).is_true()
		if cases.has(trigger["type"]):
			assert_bool(_reached(id)).override_failure_message(id + " war schon vorher erreicht").is_false()
			(cases[trigger["type"]] as Callable).call(id, trigger)
			assert_bool(_reached(id)).override_failure_message(id + " kam nicht").is_true()
	_world.free()


func _bring(_id: String, trigger: Dictionary) -> void:
	_own.add_stock(trigger["id"], 1)


func _build(_id: String, trigger: Dictionary) -> void:
	_place(trigger["id"])


func _advance(_id: String, _trigger: Dictionary) -> void:
	var next: Dictionary = _own.research.next_age()
	for tech: String in next.get("required_techs", []):
		_own.research.researched[tech] = true
	_own.stock.merge(next["advance_cost"], true)
	_own.research.advance(_own, null)


func _enchant(id: String, trigger: Dictionary) -> void:
	for tech: String in _own.research.get_techs():
		_own.research.researched[tech] = true
	_own.stock.merge({"mana": 999, "crystal": 999}, true)
	var inventory: Inventory = _world._player.inventory
	inventory.add("iron_pickaxe", 1)
	var slot: int = range(inventory.size()).filter(func(i: int) -> bool:
		return inventory.get_slot(i).get("item", "") == "iron_pickaxe" and not inventory.get_slot(i).has("enchantments"))[0]
	for level: int in int(trigger.get("count", 1)):
		assert_bool(_reached(id)).is_false()
		assert_bool(Enchanting.enchant(slot, "efficiency", _world._player._items, GameData.load_json(GameData.ENCHANTMENTS_PATH), _own, inventory)).is_true()


func _train(id: String, _trigger: Dictionary) -> void:
	var barracks: Building = _place("workbench")  # keine Kaserne: Die ist selbst ein Ziel
	barracks.train_queue.assign(["gatherer", "clubman"])
	for unit: int in 2:
		assert_bool(_reached(id)).is_false()  # ein Sammler ist kein Soldat
		_world._process(60.0)


## Das Muster liegt im Raster der Schmiede, dann ein Klick auf das Ergebnis.
func _craft(_id: String, trigger: Dictionary) -> void:
	var recipe: Dictionary = GameData.load_json(GameData.RECIPES_PATH)[trigger["id"]]
	_own.research.researched[recipe["requires_tech"]] = true
	var grid: Array[Dictionary] = _world._player.inventory.grid
	for cell: int in grid.size():
		var part: String = recipe["pattern"][cell / 3][cell % 3]
		grid[cell] = {} if part == " " else {"item": recipe["key"][part], "count": 1}
	var window: InventoryWindow = _world._player._hud.inventory_window
	window.show_station(recipe["at"])
	window.click_slot(InventoryWindow.RESULT)


## Ein Lager ist aufgetaucht, die Figur schaut auf die Kiste und drückt E.
func _discover(_id: String, _trigger: Dictionary) -> void:
	_world._finds.state["camp"] = {"at": Vector3i(40, 20, 40), "open": false, "left": {}}
	_world._finds.tick(0.0, 0.0)
	_world._finds._aimed = "camp"
	assert_bool(_world._finds.open_chest()).is_true()


## Fünf Minuten nach dem Einschalten steht es noch.
func _hold(id: String, _trigger: Dictionary) -> void:
	var portal: Portal = _place("great_portal").portal
	portal.start()
	portal._process(299.0)
	assert_bool(_reached(id)).is_false()
	portal._process(1.0)


func _settle(id: String, trigger: Dictionary) -> void:
	while _own.head_count() < trigger["count"]:
		assert_bool(_reached(id)).is_false()
		_world._spawn_unit(_own.main_building, "gatherer", "")


## Den vorletzten Block mit der Hand, den letzten mit einer Sprengung.
func _mine(id: String, trigger: Dictionary, feet: Vector3i) -> void:
	_own.counts["block"] = int(trigger["count"]) - 2
	var hand: BlockInteraction = _world._player._interaction
	hand._mine_step(feet + Vector3i.DOWN, 99.0)
	assert_int(_own.counts["block"]).is_equal(int(trigger["count"]) - 1)
	assert_bool(_reached(id)).is_false()
	Explosion.blast(Vector3(feet) + Vector3(1.5, -0.5, 0.5), 0.0, {"crater": 0.6, "take": hand.harvest}, _world._player, _world._world_access, _own)


func _survive(id: String, _trigger: Dictionary) -> void:
	var soldier: Villager = _world._add_unit(_foe, "clubman", "", Vector3(100, 20, 0))
	_foe.raid.assign([soldier])
	_world._ai._raiding = true
	_world._ai._command_soldiers(false)
	assert_bool(_reached(id)).is_false()  # er ist noch unterwegs
	soldier.take_damage(9999.0)
	_world._ai._command_soldiers(false)


func _fell_leader(_id: String, _trigger: Dictionary) -> void:
	(_world._add_unit(_foe, "leader", "", Vector3(100, 20, 0)) as Villager).take_damage(9999.0)
	assert_str(_world._player._hud._hint.text).starts_with("Anführer des Gegners besiegt!")  # dass er wiederkommt, bleibt stehen


func _fell(id: String, trigger: Dictionary) -> void:
	_own.counts["enemy"] = int(trigger["count"]) - 2
	for soldier: int in 2:
		assert_bool(_reached(id)).is_false()
		(_world._add_unit(_foe, "clubman", "", Vector3(100, 20, 0)) as Villager).take_damage(9999.0)
	assert_int(_foe.counts["lost"]).is_greater_equal(2)


## Ein Stand von früher mit zwölf Leuten: „Zehn Leute“ kommt einmal nach dem Laden, beim nächsten Mal nicht noch einmal.
## Fehlt beim Laden etwas, steht das da, und das Ziel zählt trotzdem.
func test_an_old_save_counts_who_is_already_there() -> void:
	_start(false)
	_place("storehouse")
	for i: int in 10:
		_world._spawn_unit(_own.main_building, "gatherer", "")
	assert_bool(await _world.save_game()).is_true()
	_world.free()
	var header: Dictionary = SaveGame.read_header(1)
	var state: Dictionary = SaveGame.read(1)
	var village: Dictionary = state["villages"][0]
	village["research"]["reached"].erase("people_10")
	village["research"]["points"] = 0.0
	village.erase("counts")
	assert_bool(SaveGame.write(1, header, state)).is_true()
	for text: String in ["Ziel geschafft: Zehn Leute! +15 Forschungspunkte", GameData.load_json(GameData.MODES_PATH)["normal"]["goal_text"]]:
		_start(true)
		assert_str(_world._player._hud._hint.text).is_equal(text)
		assert_bool(_reached("people_10")).is_true()
		assert_float(_own.research.points).is_equal(15.0)
		_own.counts["block"] = 7
		assert_bool(await _world.save_game()).is_true()
		_world.free()
	assert_dict(SaveGame.read(1)["villages"][0]["counts"]).is_equal({"block": 7, "incomplete": 1})  # das merkt sich der Stand (Bilanz)
	state["player"]["inventory"]["slots"][10] = {"item": "future_sword", "count": 1}
	assert_bool(SaveGame.write(1, header, state)).is_true()
	_start(true)
	assert_str(_world._player._hud._hint.text).contains("neueren Spielversion")
	assert_bool(_reached("people_10")).is_true()
	_world.free()
