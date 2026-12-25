extends GdUnitTestSuite
## Funde (scripts/world/finds.gd): Ort, Uhr und Spielstand. Verlassene Lager gibt es in jeder Welt mit Zahl.

const WORLD: PackedScene = preload("res://scenes/world.tscn")

var _config: Dictionary = GameData.load_json(GameData.WORLD_PATH)
var _items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
var _blocks: Dictionary = GameData.load_json(GameData.BLOCKS_PATH)
var _library := VoxelBlockyLibrary.new()
var _told: Array = []  ## Meldungen in dieser Reihenfolge
var _listens: bool = true  ## false = der Spieler baut gerade, eine Meldung ginge unter


## Blöcke unter denselben Nummern wie im Spiel, aber ohne Bilder: Die dauern Sekunden.
func before() -> void:
	SaveGame.dir = "user://test_finds"
	DirAccess.make_dir_recursive_absolute(SaveGame.dir)
	for block_name: String in ["air"] + WorldAccess.block_names(_blocks):
		var model := VoxelBlockyModelEmpty.new()
		model.resource_name = block_name
		_library.add_model(model)


func before_test() -> void:
	_told.clear()
	_listens = true
	GameSession.mode_id = "normal"
	GameSession.slot = 1
	GameSession.load_save = false
	GameSession.world_seed = 7


func after() -> void:
	for file: String in DirAccess.get_files_at(SaveGame.dir):
		DirAccess.remove_absolute(SaveGame.dir.path_join(file))
	DirAccess.remove_absolute(SaveGame.dir)
	SaveGame.dir = "user://saves"
	GameSession.mode_id = "normal"
	GameSession.slot = 0
	GameSession.load_save = false
	GameSession.world_seed = 0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _land(number: int) -> LandGenerator:
	var land := LandGenerator.new()
	land.use_blocks(_blocks, _library)
	land.configure({"seed": number, "distance": 160.0, "enemy": 37.0 * number, "land": _config["land"]}, _library)
	return land


## Das Dorf des Spielers, ohne Haus.
func _village(peaceful: bool = false) -> Village:
	var village := Village.new(50)
	if not peaceful:
		village.enemies = [Village.new(50)]
	return village


## Funde in einer Welt ohne Szene. Die Figur steht am Start.
func _finds_in(land: LandGenerator, village: Village = _village()) -> Finds:
	var finds: Finds = auto_free(Finds.new())
	add_child(finds)
	finds.setup(_config, _items, WorldAccess.new(auto_free(VoxelTerrain.new()), _library, _blocks, land), village, auto_free(Player.new()),
		func(text: String) -> bool:
			if _listens:
				_told.append(text)
			return _listens)
	return finds


## Lässt die Uhr stehen, bis so viele Funde da sind.
func _run(finds: Finds, count: int, minute: float = 1000.0) -> void:
	for i: int in 2000:
		if finds.state.size() >= count:
			return
		finds.tick(Finds.PAUSE, minute * 60.0)


func test_every_find_has_a_good_place_in_twenty_worlds() -> void:
	var size: Vector3i = Building.size_of(_config["find_site"])
	var wished: Dictionary = {}  # Fund -> in so vielen Welten in einer der genannten Landschaften
	for number: int in range(1, 21):
		var land: LandGenerator = _land(number)
		var finds: Finds = _finds_in(land)
		_run(finds, _config["finds"].size())
		var middles: Array[Vector2] = []
		for id: String in _config["finds"]:
			var name: String = "Welt %d, %s: " % [number, id]
			var place: Dictionary = finds.state.get(id, {})
			assert_bool(place.has("at")).override_failure_message(name + "kein Platz").is_true()
			if not place.has("at"):
				continue
			var at: Vector3i = place["at"]
			var middle := Vector2(at.x + size.x / 2.0, at.z + size.z / 2.0)
			for x: int in range(at.x, at.x + size.x):
				for z: int in range(at.z, at.z + size.z):
					assert_int(land.get_height(x, z)).override_failure_message(name + "nicht eben").is_equal(at.y - 1)
					assert_bool(land.is_wet(x, z)).override_failure_message(name + "nass").is_false()
					var tree: Dictionary = Forest.tree_of(land, Vector3i(x, at.y, z))
					assert_bool(tree.is_empty() or maxi(absi(x - tree["base"].x), absi(z - tree["base"].z)) > tree["reach"]) \
						.override_failure_message(name + "unter einem Baum").is_true()
			assert_float(middle.length()).override_failure_message(name + "falsche Entfernung") \
				.is_between(_config["finds"][id]["distance"][0], _config["finds"][id]["distance"][1])
			for other: Vector2 in middles + [Vector2(land.sites[1])]:
				assert_float(middle.distance_to(other)).override_failure_message(name + "zu nah").is_greater_equal(Finds.APART)
			middles.append(middle)
			wished[id] = int(wished.get(id, 0)) + int(land.land_name(floori(middle.x), floori(middle.y)) in _config["finds"][id]["lands"])
	for id: String in wished:  # sonst steht es irgendwo: Das ist besser als gar nicht, darf aber nicht die Regel sein
		assert_int(wished[id]).override_failure_message("%s: nur in %d von 20 Welten in seiner Landschaft" % [id, wished[id]]).is_greater_equal(18)


func test_they_appear_on_time_and_never_two_at_once() -> void:
	var finds: Finds = _finds_in(_land(7))
	var texts: Array = _config["finds"].values().map(func(find: Dictionary) -> String: return find["text"])
	for i: int in 600:
		finds.tick(1.0, 5 * 60 - 0.1)
	assert_array(_told).is_empty()
	for i: int in 600:
		finds.tick(1.0, 5 * 60)
	assert_array(_told).is_equal([texts[0]])
	# Ein Stand von früher mitten in der Partie: Alles ist fällig und kommt nacheinander.
	finds = _finds_in(_land(7))
	_told.clear()
	var times: Array[int] = []
	for i: int in 1500:
		finds.tick(1.0, 60 * 60)
		if _told.size() > times.size():
			times.append(i)
	assert_array(_told).is_equal(texts)
	assert_int(times[0]).is_greater_equal(int(Finds.REST))  # nach dem Laden steht dort erst, worum es geht
	for i: int in range(1, times.size()):
		assert_int(times[i] - times[i - 1]).is_greater_equal(int(Finds.PAUSE))
	assert_dict(finds.state["band"]["left"]).is_equal(_config["finds"]["band"]["guards"])


## Ohne Gegner gibt es dieselben Funde, aber keine Räuber, und davon ist auch nicht die Rede.
func test_a_peaceful_world_has_no_robbers() -> void:
	var finds: Finds = _finds_in(_land(7), _village(true))
	_run(finds, 4)
	assert_int(_told.size()).is_equal(4)
	for id: String in finds.state:
		assert_bool(finds.state[id].has("at")).is_true()
		assert_dict(finds.state[id]["left"]).is_empty()
	assert_str(_told[1]).is_equal(_config["finds"]["robbers"]["calm_text"])
	assert_str(_told[3]).is_equal(_config["finds"]["band"]["calm_text"])


func test_the_same_number_leads_to_the_same_places() -> void:
	var places: Array = []
	for i: int in 2:
		var finds: Finds = _finds_in(_land(7))
		_run(finds, 4)
		places.append(finds.state)
	assert_dict(places[0]).is_equal(places[1])
	var other: Finds = _finds_in(_land(8))
	_run(other, 4)
	assert_dict(other.state).is_not_equal(places[0])


## Wer gerade baut, übersähe die Meldung. Der Fund wartet, und wo inzwischen jemand gegraben oder gebaut hat, taucht er nicht auf.
func test_a_taken_place_is_never_used() -> void:
	var village: Village = _village()
	var finds: Finds = _finds_in(_land(7), village)
	_listens = false
	for i: int in 600:
		finds.tick(1.0, 5 * 60)
	assert_dict(finds.state).is_empty()
	var first: Vector3i = finds._spot
	finds._world.saved_sections[Vector3i(first.x >> 4, first.y - 1 >> 4, first.z >> 4)] = PackedByteArray()
	_listens = true
	_run(finds, 1, 5.0)
	var second: Vector3i = finds.state["camp"]["at"]
	assert_bool(second.x >> 4 == first.x >> 4 and second.z >> 4 == first.z >> 4).is_false()

	finds = _finds_in(_land(7), village)
	var house: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	add_child(house)
	house.setup("hut", GameData.load_json(GameData.BUILDINGS_PATH)["hut"], first, false, village)
	village.buildings.append(house)
	_run(finds, 1, 5.0)
	assert_float(Vector2(finds.state["camp"]["at"].x - first.x, finds.state["camp"]["at"].z - first.z).length()).is_greater(Finds.APART - 8.0)


## Zählt vom Hauptlager aus, nicht vom Start: Wer umzieht, soll nicht quer durch die Welt laufen.
func test_the_distance_counts_from_the_main_building() -> void:
	var village: Village = _village()
	var house: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	add_child(house)
	house.setup("storehouse", GameData.load_json(GameData.BUILDINGS_PATH)["storehouse"], Vector3i(300, 5, 0), false, village)
	village.buildings.append(house)
	village.main_building = house
	var finds: Finds = _finds_in(_land(7), village)
	_run(finds, 1, 5.0)
	var at: Vector3i = finds.state["camp"]["at"]
	assert_float(Vector2(at.x + 2.5 - house.get_aabb().get_center().x, at.z + 2.5 - house.get_aabb().get_center().z).length()).is_between(55.0, 85.0)


## In „Schnell“ kommt alles früher und bringt mehr Punkte, in „Lang“ später.
func test_the_mode_sets_the_pace() -> void:
	for case: Array in [["fast", 0.5, 2.0], ["long", 1.5, 0.67], ["normal", 1.0, 1.0], ["endless_peaceful", 1.0, 1.0]]:
		var finds: Dictionary = GameData.load_game(GameData.WORLD_PATH, case[0])["finds"]
		for id: String in finds:
			var plain: Dictionary = _config["finds"][id]
			assert_float(finds[id]["minute"]).is_equal_approx(plain["minute"] * case[1], 0.001)
			assert_float(finds[id].get("points", 0.0)).is_equal_approx(plain.get("points", 0.0) * case[2], 0.001)
			assert_array(finds[id]["distance"]).is_equal(plain["distance"])


## Speichern und Laden mitten im Fund. Ein Stand aus der Zeit vor den Funden holt sie nach.
func test_a_find_survives_saving_and_loading() -> void:
	var world: Node = WORLD.instantiate()
	add_child(world)
	world._play_time = 5 * 60.0
	world._finds._wait = 0.0
	for i: int in 300:
		if world._finds.state.has("camp"):
			break
		await get_tree().process_frame
	var state: Dictionary = world._finds.state.duplicate(true)
	assert_bool(state["camp"].has("at")).is_true()
	assert_bool(state["camp"]["open"]).is_false()
	assert_str(world._player._hud._hint.text).is_equal(_config["finds"]["camp"]["text"])
	get_tree().paused = true  # sonst läuft die Welt weiter, bis der Stand auf der Platte liegt
	assert_bool(await world.save_game()).is_true()
	get_tree().paused = false
	world.free()

	GameSession.load_save = true
	var loaded: Node = WORLD.instantiate()
	add_child(loaded)
	assert_dict(loaded._finds.state).is_equal(state)
	loaded.free()

	var saved: Dictionary = SaveGame.read(1)
	saved.erase("finds")
	assert_bool(SaveGame.write(1, SaveGame.read_header(1), saved)).is_true()
	var older: Node = auto_free(WORLD.instantiate())
	add_child(older)
	assert_dict(older._finds.state).is_empty()
	older._finds._wait = 0.0
	for i: int in 300:
		if older._finds.state.has("camp"):
			break
		await get_tree().process_frame
	assert_dict(older._finds.state).is_equal(state)


## Die Welt von früher hat keine Zahl. Dort darf niemand etwas davon merken.
func test_the_world_of_old_has_no_finds() -> void:
	GameSession.world_seed = 0
	var world: Node = auto_free(WORLD.instantiate())
	add_child(world)
	world._play_time = 1e6
	await get_tree().process_frame
	assert_object(world._finds).is_null()
	get_tree().paused = true
	assert_bool(await world.save_game()).is_true()
	get_tree().paused = false
	assert_dict(SaveGame.read(1)["finds"]).is_empty()


## Eine Welt, in der dieser Fund schon da ist, gleich neben dem Start. Die Figur steht davor und schaut auf die Kiste.
func _world_with(id: String, state: Dictionary = {}) -> Node:
	var world: Node = auto_free(WORLD.instantiate())
	add_child(world)
	world._player.set_physics_process(false)
	var corner := Vector3i(14, world._world_access.generator.get_height(16, 16) + 1, 14)
	world._finds.state[id] = {"at": corner, "open": false, "left": {}}.merged(state, true)
	world._finds.tick(0.0, 0.0)
	_look_at_chest(world, id, 2.0)
	return world


func _look_at_chest(world: Node, id: String, distance: float) -> void:
	var camp: Building = world._finds._camps[id]
	var chest: Vector3 = camp.to_global(Finds._on_site(camp, "chest"))
	world._player._put_at(Vector3(chest.x, camp.origin.y, chest.z) + camp.global_basis.z * distance)
	world._player._camera.look_at(chest)
	world._finds.tick(0.0, 0.0)


func test_the_chest_gives_its_loot_once() -> void:
	var world: Node = _world_with("camp")
	var village: Village = world._village
	var hint: Label = world._player._hud._interact_hint
	assert_bool(hint.visible).is_true()
	assert_str(hint.text).is_equal("E: Kiste öffnen")
	world._player._hud._process(0.0)
	assert_bool(world._player._hud._find_label.visible).is_true()
	assert_str(world._player._hud._find_label.text).starts_with("Verlassenes Lager: ")
	assert_bool(world._finds._smokes["camp"].emitting).is_true()

	assert_bool(world._finds.open_chest()).is_true()
	assert_bool(world._finds.open_chest()).is_false()  # zweimal E im selben Bild
	assert_dict(village.stock).is_equal({"bronze": 10, "flint": 10})
	assert_str(world._player._hud._hint.text).is_equal("Gefunden: 10 Bronze, 10 Feuerstein. Alles liegt jetzt im Lager.")
	assert_bool(village.research.reached.has("first_find")).is_true()
	assert_bool(village.research.reached.has("first_bronze")).is_false()  # gefunden ist nicht gemacht
	assert_bool(world._finds._smokes["camp"].emitting).is_false()
	world._finds.tick(0.0, 0.0)
	world._player._hud._process(0.0)
	assert_bool(hint.visible).is_false()
	assert_bool(world._player._hud._find_label.visible).is_false()
	assert_bool(world._finds.open_chest()).is_false()
	assert_dict(village.stock).is_equal({"bronze": 10, "flint": 10})
	await get_tree().create_timer(0.8).timeout
	assert_float((world._finds._camps["camp"].find_child("lid", true, false) as Node3D).rotation_degrees.x).is_equal_approx(Finds.LID_OPEN, 0.1)


## Punkte stehen mit in der Meldung, und eine offene Kiste bleibt nach dem Laden offen.
func test_points_and_an_open_chest() -> void:
	var world: Node = _world_with("band")
	var before: float = world._village.research.points
	world._finds.open_chest()
	assert_str(world._player._hud._hint.text).is_equal("Gefunden: 20 Eisen, 20 Schießpulver, 30 Forschungspunkte. Alles liegt jetzt im Lager.")
	assert_float(world._village.research.points - before).is_equal(30.0 + 10.0)  # dazu das Ziel „Erster Fund“
	world.free()
	world = _world_with("camp", {"open": true})
	assert_float((world._finds._camps["camp"].find_child("lid", true, false) as Node3D).rotation_degrees.x).is_equal_approx(Finds.LID_OPEN, 0.1)
	assert_bool(world._player._hud._interact_hint.visible).is_false()
	assert_object(world._finds.nearest(Vector3.ZERO)).is_null()


func test_the_chest_is_only_for_who_stands_near_and_looks_at_it() -> void:
	var world: Node = _world_with("camp")
	_look_at_chest(world, "camp", Finds.REACH + 0.5)
	assert_bool(world._finds.open_chest()).is_false()
	_look_at_chest(world, "camp", 2.0)
	world._player._camera.rotate_y(PI)
	world._finds.tick(0.0, 0.0)
	assert_bool(world._finds.open_chest()).is_false()
	assert_dict(world._village.stock).is_empty()


## Das Lager gehört niemandem, steht aber allen im Weg: beim Bauen, für die Wegsuche und für die Figur. Zwischen Zelt und Feuer kommt man durch.
func test_the_camp_stands_in_the_way() -> void:
	var world: Node = _world_with("camp")
	var camp: Building = world._finds._camps["camp"]
	for village: Village in world._villages:
		assert_array(village.all_buildings()).contains([camp])
	assert_array(Combat.targets_of(world._villages)).not_contains([camp])
	assert_str(BuildMode.site_problem(camp.origin, Vector3i(3, 3, 3), world._village, null)).is_equal("Hier steht schon etwas")
	var blocked: Dictionary = Building.blocked_columns([camp])
	var column: Callable = func(x: float, z: float) -> Vector2i:  # ab der Mitte des Lagers, vorn ist +z
		var at: Vector3 = camp.to_global(Vector3(x, 0, z))
		return Vector2i(floori(at.x), floori(at.z))
	for place: Vector2 in [Vector2(-1, -1), Vector2(-2, 0), Vector2(1, 0), Vector2(0, 1)]:  # Zelt, Zelt, Kiste, Feuer
		assert_bool(blocked.has(column.call(place.x, place.y))).override_failure_message("%s ist frei" % place).is_true()
	for place: Vector2 in [Vector2(1, -2), Vector2(1, 1), Vector2(1, 2), Vector2(-1, 2), Vector2(2, 1)]:
		assert_bool(blocked.has(column.call(place.x, place.y))).override_failure_message("%s ist zu" % place).is_false()


## Der fünfte Fund (Altes Portal) soll nur ein Eintrag in den Daten sein: eigenes Aussehen, größerer Platz, andere Beute.
func test_a_new_find_is_only_data() -> void:
	var config: Dictionary = _config.duplicate(true)
	config["finds"] = {"relic": {"name": "Altes Portal", "minute": 78, "distance": [110, 170], "lands": ["snow", "rock", "sand"], "text": "…",
		"loot": {"crystal": 12, "mana": 60}, "points": 100, "site": {"size": [9, 2, 9], "fire": [0, 0.2, 3], "chest": [1.62, 0.35, 0.3],
			"model": [{"part": "camp"}, {"part": "great_portal", "at": [0, -2, -3], "turn": 12}], "solid": [[0, -3, 7, 3, 6]]}}}
	var finds: Finds = auto_free(Finds.new())
	add_child(finds)
	var land: LandGenerator = _land(7)
	finds.setup(config, _items, WorldAccess.new(auto_free(VoxelTerrain.new()), _library, _blocks, land), _village(), auto_free(Player.new()),
		func(_text: String) -> bool: return true)
	_run(finds, 1)
	var at: Vector3i = finds.state["relic"]["at"]
	for x: int in 9:
		for z: int in 9:
			assert_int(land.get_height(at.x + x, at.z + z)).is_equal(at.y - 1)
	assert_that(finds._camps["relic"].size).is_equal(Vector3i(9, 2, 9))
	assert_float(Models.bounds_of(finds._camps["relic"]._model).size.x).is_greater(6.0)
