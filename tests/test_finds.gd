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
	GameSession.nation = GameSession.DEFAULT_NATION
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
	var tell: Callable = func(text: String, _sound: String = "") -> bool:
		if _listens:
			_told.append(text)
		return _listens
	finds.setup(_config, _items, WorldAccess.new(auto_free(VoxelTerrain.new()), _library, _blocks, land), village, auto_free(Player.new()), tell, Callable())
	return finds


## Lässt die Uhr stehen, bis so viele Funde da sind.
func _run(finds: Finds, count: int, minute: float = 1000.0) -> void:
	for i: int in 2000:
		if finds.state.size() >= count:
			return
		finds.tick(Finds.PAUSE, minute * 60.0)


func test_every_find_has_a_good_place_in_twenty_worlds() -> void:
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
			var size: Vector3i = Building.size_of(finds._site_of(id))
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
		finds.tick(1.0, 100 * 60)
		if _told.size() > times.size():
			times.append(i)
	assert_array(_told).is_equal(texts)
	assert_int(times[0]).is_greater_equal(int(Finds.REST))  # nach dem Laden steht dort erst, worum es geht
	for i: int in range(1, times.size()):
		assert_int(times[i] - times[i - 1]).is_greater_equal(int(Finds.PAUSE))
	assert_dict(finds.state["band"]["left"]).is_equal(_config["finds"]["band"]["guards"])


## Ein eben gemeldetes Lager geht auf dem Kompass vor, auch wenn ein früheres näher liegt: Sonst erführe man nicht, wo es ist. Danach zählt wieder das nächste.
func test_a_new_find_is_shown_first() -> void:
	var finds: Finds = _finds_in(_land(7))
	_run(finds, 2)
	var camps: Array = finds._camps.values()
	assert_object(finds.nearest(camps[0].position)).is_same(camps[1])
	finds.state[finds.state.keys()[1]]["open"] = true
	assert_object(finds.nearest(camps[1].position)).is_same(camps[0])  # schon geholt
	finds.state[finds.state.keys()[1]]["open"] = false
	finds.tick(Finds.PAUSE - Finds.REST, 0.0)
	assert_object(finds.nearest(camps[0].position)).is_same(camps[0])


## Ohne Gegner gibt es dieselben Funde, aber keine Räuber, und davon ist auch nicht die Rede.
func test_a_peaceful_world_has_no_robbers() -> void:
	var finds: Finds = _finds_in(_land(7), _village(true))
	_run(finds, _config["finds"].size())
	assert_int(_told.size()).is_equal(5)
	for id: String in finds.state:
		assert_bool(finds.state[id].has("at")).is_true()
		assert_dict(finds.state[id]["left"]).is_empty()
	assert_str(_told[1]).is_equal(_config["finds"]["robbers"]["calm_text"])
	assert_str(_told[3]).is_equal(_config["finds"]["band"]["calm_text"])
	assert_str(_told[4]).is_equal(_config["finds"]["relic"]["calm_text"])


func test_the_same_number_leads_to_the_same_places() -> void:
	var places: Array = []
	for i: int in 2:
		var finds: Finds = _finds_in(_land(7))
		_run(finds, _config["finds"].size())
		places.append(finds.state)
	assert_dict(places[0]).is_equal(places[1])
	var other: Finds = _finds_in(_land(8))
	_run(other, _config["finds"].size())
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
	var hint: HintBand = world._player._hud._interact_hint
	assert_bool(hint.visible).is_true()
	assert_str(hint.text).is_equal("E: Kiste öffnen")
	world._player._hud._process(0.0)
	var signs := func() -> Array: return world._player._hud._compass.marks.map(func(mark: Dictionary) -> String: return mark["name"])
	assert_array(signs.call()).contains(["Verlassenes Lager"])
	assert_bool(world._finds._smokes["camp"].emitting).is_true()

	assert_bool(world._finds.open_chest()).is_true()
	assert_bool(world._finds.open_chest()).is_false()  # zweimal E im selben Bild
	assert_dict(village.stock).is_equal({"bronze": 16, "flint": 10})
	assert_str(world._player._hud._hint.text).is_equal("Gefunden: 16 Bronze, 10 Feuerstein. Alles liegt jetzt im Vorrat.")
	assert_bool(village.research.reached.has("first_find")).is_true()
	assert_bool(village.research.reached.has("first_bronze")).is_false()  # gefunden ist nicht gemacht
	assert_bool(world._finds._smokes["camp"].emitting).is_false()
	world._finds.tick(0.0, 0.0)
	world._player._hud._process(0.0)
	assert_bool(hint.visible).is_false()
	assert_array(signs.call()).not_contains(["Verlassenes Lager"])
	assert_bool(world._finds.open_chest()).is_false()
	assert_dict(village.stock).is_equal({"bronze": 16, "flint": 10})
	await get_tree().create_timer(0.8).timeout
	assert_float((world._finds._camps["camp"].find_child("lid", true, false) as Node3D).rotation_degrees.x).is_equal_approx(Finds.LID_OPEN, 0.1)


## Ist gerade ein Fenster offen, kommen Meldung und Ton zusammen, sobald es zu ist.
func test_the_sound_waits_for_its_message() -> void:
	var world: Node = _world_with("camp", {"open": true})
	var finds: Finds = world._finds
	var hud: Hud = world._player._hud
	var sound: Array = ["find", Sounds._get_node().get_instance_id()]
	finds._wait = 0.0
	for i: int in 2000:
		if finds._spot != null and finds._columns.is_empty():
			break
		finds.tick(0.0, 3000.0)
	var id: String = finds._due
	hud._waiting.clear()
	hud.show_hint("")
	world._player._set_window(hud.stock_window)
	Sounds._get_node()._last.erase(sound)
	finds.tick(0.0, 3000.0)
	assert_bool(finds.state.has(id)).is_true()
	assert_array(hud._waiting.map(func(news: Dictionary) -> String: return news["sound"])).is_equal(["find"])
	assert_bool(Sounds._get_node()._last.has(sound)).is_false()
	world._player._set_window(null)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_str(hud._hint.text).is_equal(finds._finds[id]["text"])
	assert_bool(Sounds._get_node()._last.has(sound)).is_true()


## Punkte stehen mit in der Meldung, und eine offene Kiste bleibt nach dem Laden offen.
func test_points_and_an_open_chest() -> void:
	var world: Node = _world_with("band")
	var before: float = world._village.research.points
	world._finds.open_chest()
	assert_str(world._player._hud._hint.text).is_equal("Gefunden: 20 Eisen, 20 Schießpulver, 30 Forschungspunkte. Alles liegt jetzt im Vorrat.")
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


## Am Tag dunkel vor dem Himmel, nachts von der Glut beleuchtet. Mit der Kiste ist es vorbei.
func test_the_fire_lights_its_smoke_at_night() -> void:
	var world: Node = _world_with("camp")
	var finds: Finds = world._finds
	var camp: Building = finds._camps["camp"]
	var half: int = finds._colors.size() / 2
	for night: int in 2:
		finds.shine(night)
		assert_str(finds._ramp.colors[half].to_html()).is_equal((finds._colors[half][1 + night] as String).trim_prefix("#"))
		assert_bool(camp._light.visible).is_equal(night == 1)
	finds.open_chest()
	finds.shine(1.0)
	assert_bool(camp._light.visible).is_false()


## Das Lager gehört niemandem, steht aber allen im Weg: beim Bauen, für die Wegsuche und für die Figur. Zwischen Zelt und Feuer kommt man durch.
func test_the_camp_stands_in_the_way() -> void:
	var world: Node = _world_with("camp")
	var camp: Building = world._finds._camps["camp"]
	for village: Village in world._villages:
		assert_array(village.all_buildings()).contains_same([camp])
	assert_array(Combat.targets_of(world._villages)).not_contains_same([camp])
	assert_str(BuildMode.site_problem(camp.origin, Vector3i(3, 3, 3), world._village, null)).is_equal("Hier steht schon etwas")
	var blocked: Dictionary = Building.blocked_columns([camp])
	var column: Callable = func(x: float, z: float) -> Vector2i:  # ab der Mitte des Lagers, vorn ist +z
		var at: Vector3 = camp.to_global(Vector3(x, 0, z))
		return Vector2i(floori(at.x), floori(at.z))
	for place: Vector2 in [Vector2(-1, -1), Vector2(-2, 0), Vector2(1, 0), Vector2(0, 1)]:  # Zelt, Zelt, Kiste, Feuer
		assert_bool(blocked.has(column.call(place.x, place.y))).override_failure_message("%s ist frei" % place).is_true()
	for place: Vector2 in [Vector2(1, -2), Vector2(1, 1), Vector2(1, 2), Vector2(-1, 2), Vector2(2, 1)]:
		assert_bool(blocked.has(column.call(place.x, place.y))).override_failure_message("%s ist zu" % place).is_false()


## Es verdeckt, was dahinter liegt: Durch Zelt und Kiste zielt und gräbt man nicht, zwischen ihnen schon. Angreifen kann man es nicht.
func test_the_camp_hides_the_ground_behind_it() -> void:
	var world: Node = _world_with("camp")
	await _ground(world, "camp")
	var camp: Building = world._finds._camps["camp"]
	var interaction: BlockInteraction = world._player._interaction
	assert_object(interaction.pointed_voxel()).is_not_null()
	assert_object(interaction.pointed_thing(interaction.pointed_voxel())).is_same(camp)
	assert_bool(interaction._in_attack_reach(camp)).is_false()
	world._player._camera.look_at(camp.to_global(Vector3(1.6, -camp.size.y / 2.0, 1.6)))
	assert_object(interaction.pointed_voxel()).is_not_null()
	assert_object(interaction.pointed_thing(interaction.pointed_voxel())).is_null()


## Der fünfte Fund bringt sein eigenes Lager mit ("site"): Es steht unter einem zerbrochenen Steinring. Die Kiste geht auf wie überall.
func test_the_old_portal_has_a_chest_too() -> void:
	var world: Node = _world_with("relic")
	var portal: Building = world._finds._camps["relic"]
	assert_float(Models.bounds_of(portal._model).end.y).is_greater(5.0)
	assert_str(world._player._hud._interact_hint.text).is_equal("E: Kiste öffnen")
	var before: float = world._village.research.points
	assert_bool(world._finds.open_chest()).is_true()
	assert_str(world._player._hud._hint.text).is_equal("Gefunden: 12 Kristalle, 60 Mana, 100 Forschungspunkte. Alles liegt jetzt im Vorrat.")
	assert_dict(world._village.stock).is_equal({"crystal": 12, "mana": 60})
	assert_float(world._village.research.points - before).is_equal(100.0 + 10.0)  # dazu das Ziel „Erster Fund“
	await get_tree().create_timer(0.8).timeout
	assert_float((portal.find_child("lid", true, false) as Node3D).rotation_degrees.x).is_equal_approx(Finds.LID_OPEN, 0.1)


## Ring, Zelt, Kiste, Feuer und das große Bruchstück stehen im Weg. Alles andere erreicht man von außen: Zwischen den Trümmern ist niemand gefangen.
func test_nobody_is_trapped_in_the_rubble() -> void:
	var world: Node = _world_with("relic")
	var portal: Building = world._finds._camps["relic"]
	var blocked: Dictionary = Building.blocked_columns([portal])
	var column: Callable = func(x: float, z: float) -> Vector2i:  # ab der Mitte, vorn ist +z
		var at: Vector3 = portal.to_global(Vector3(x, 0, z))
		return Vector2i(floori(at.x), floori(at.z))
	for place: Vector2 in [Vector2(-3, -2), Vector2(3, -2), Vector2(0, -2), Vector2(3, -1), Vector2(1, 0), Vector2(-2, 2)]:
		assert_bool(blocked.has(column.call(place.x, place.y))).override_failure_message("%s ist frei" % place).is_true()
	var reached: Dictionary = {}
	var open: Array[Vector2] = [Vector2(0, 4)]
	while not open.is_empty():
		var at: Vector2 = open.pop_back()
		if reached.has(at) or maxf(absf(at.x), absf(at.y)) > 4.0 or blocked.has(column.call(at.x, at.y)):
			continue
		reached[at] = true
		for step: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			open.append(at + step)
	assert_int(reached.size() + blocked.size()).is_equal(9 * 9)
	assert_bool(reached.has(Vector2(2, 0))).is_true()  # vor der Kiste


## Für alle fünf Wachen ist rund um den großen Platz etwas frei, und jede steht woanders.
func test_five_guards_stand_around_the_old_portal() -> void:
	var left: Dictionary = _config["finds"]["relic"]["guards"].duplicate()
	var world: Node = await _world_with_guards(left, "relic")
	var portal: Building = world._finds._camps["relic"]
	var fire: Vector3 = portal.to_global(Finds._on_site(portal, "fire"))
	var places: Dictionary = {}
	for guard: Villager in world._finds._robbers.units:
		places[guard.home] = guard.unit_id
		assert_float(guard.home.distance_to(fire)).is_less(6.0)
		assert_bool(portal.get_aabb().intersects(guard.get_body_aabb())).is_false()
	assert_array(places.values()).contains_exactly_in_any_order(["knight", "knight", "crossbowman", "crossbowman", "crossbowman"])


## Eine Welt mit dem Räuberlager gleich neben dem Start: Das Gelände ist da, die Wachen stehen.
func _world_with_guards(left: Dictionary, id: String = "robbers") -> Node:
	var world: Node = _world_with(id, {"left": left})
	world._ai.set_process(false)
	await _ground(world, id)
	_think(world)
	for guard: Villager in world._finds._robbers.units:
		guard.set_physics_process(false)  # sie stehen dort, wo der Test sie hinstellt, und tun nur, was er sagt
		guard.order_stop()
	return world


## Wartet, bis das Gelände um das Lager da ist.
func _ground(world: Node, id: String) -> void:
	for i: int in 900:
		if world._world_access.is_area_loaded(world._finds._camps[id].get_aabb().grow(2.0)):
			break
		await get_tree().process_frame


func _think(world: Node) -> void:
	world._finds._think_left = 0.0
	world._finds.tick(0.0, 0.0)


## Gemerkt wird nur, wie viele noch leben. Ist das Gelände weg, sind sie es auch, und wer zurückkommt, trifft auf den Rest.
func test_guards_are_there_while_the_ground_is() -> void:
	var world: Node = await _world_with_guards({"clubman": 3.0})
	var finds: Finds = world._finds
	var camp: Building = finds._camps["robbers"]
	assert_array(finds._robbers.units).has_size(3)
	assert_float(finds._robbers.units[0]._health_bar.get_instance_shader_parameter("foe")).is_equal(1.0)
	for guard: Villager in finds._robbers.units:
		assert_float(guard.global_position.distance_to(camp.position)).is_less(6.0)
		assert_bool(camp.get_aabb().intersects(guard.get_body_aabb())).is_false()
	var near: Vector3 = world._player.position
	(finds._robbers.units[0] as Villager).take_damage(999.0)
	assert_dict(finds.state["robbers"]["left"]).is_equal({"clubman": 2.0})
	world._player.position = camp.position + Vector3(100, 0, 0)  # so weit weg wohnt man, und in der Karte schaut man hin
	_think(world)
	assert_array(finds._robbers.units).has_size(2)
	world._player.position = camp.position + Vector3(400, 0, 0)
	for i: int in 900:
		if not world._world_access.is_area_loaded(camp.get_aabb()):
			break
		await get_tree().process_frame
	_think(world)
	assert_array(finds._robbers.units).is_empty()
	assert_dict(finds.state["robbers"]["left"]).is_equal({"clubman": 2.0})
	world._player.position = near
	await _ground(world, "robbers")
	_think(world)
	assert_array(finds._robbers.units).has_size(2)


## Wie weit sie jemandem nachlaufen, zählt vom Feuer aus und nicht von dort, wo er sie zuletzt traf: Sonst lockte man sie Stück für Stück davon.
## Ist der Kampf vorbei, gehen sie zurück ans Feuer. Unterwegs greifen sie an, wen sie sehen, und auch dann gilt die Grenze.
func test_guards_turn_back_and_return_to_the_fire() -> void:
	var world: Node = await _world_with_guards({"clubman": 1.0})
	var guard: Villager = world._finds._robbers.units[0]
	var player: Player = world._player
	var limit: float = Unit.CHASE * guard.sight()
	for i: int in 900:
		if world._world_access.has_collision(Vector3i((guard.home + Vector3(limit + 1.0, 0, 0)).floor())):
			break
		await get_tree().process_frame
	var chase := func(x: float) -> void:
		guard.global_position = guard.home + Vector3(x, 0, 0)
		player.global_position = guard.home + Vector3(x + 8.0, 0, 0)
		guard._physics_process(0.01)
	player.global_position = guard.home + Vector3(8, 0, 0)
	guard._look_out()
	chase.call(limit - 1.0)
	assert_object(guard.foe()).is_same(player)
	chase.call(limit + 1.0)
	assert_object(guard.foe()).is_null()
	assert_vector(guard._goal).is_equal(guard.home)
	guard._look_out()
	assert_object(guard.foe()).is_null()  # acht Blöcke weg, trotzdem dreht er nicht wieder um …
	guard.global_position = guard.home + Vector3(limit - 5.0, 0, 0)
	guard.take_damage(1.0, player)
	assert_object(guard.foe()).is_same(player)  # … außer er wird getroffen
	chase.call(limit + 1.0)
	assert_object(guard.foe()).is_null()
	assert_vector(guard._goal).is_equal(guard.home)
	guard.order_stop()
	guard.global_position = guard.home + Vector3(9, 0, 0)
	player.global_position = guard.home + Vector3(50, 0, 0)
	_think(world)
	assert_bool(guard.is_idle()).is_false()
	assert_vector(guard._goal).is_equal(guard.home)
	player.global_position = guard.global_position + Vector3(5, 0, 0)
	guard._look_out()
	assert_object(guard.foe()).is_same(player)
	chase.call(limit + 1.0)
	assert_object(guard.foe()).is_null()


func test_the_chest_waits_until_the_guards_are_beaten() -> void:
	var world: Node = await _world_with_guards({"clubman": 2.0})
	var village: Village = world._village
	var guards: Array = world._finds._robbers.units.duplicate()
	assert_bool(world._finds.open_chest()).is_true()  # E war gemeint, darum kommt kein zweiter Ton
	assert_str(world._player._hud._hint.text).is_equal("Erst die Räuber besiegen")
	assert_dict(village.stock).is_empty()
	(guards[0] as Villager).take_damage(999.0)
	world._finds.open_chest()
	assert_dict(village.stock).is_empty()
	(guards[1] as Villager).global_position.x += 25.0  # weggelockt
	world._finds.open_chest()
	assert_dict(village.stock).is_equal({"bronze": 16, "iron": 6})


## Jede Stelle, die bisher nur zwei Völker kannte. Die Räuber stehen nicht in _villages: kein Vorrat, keine Punkte, nicht im Spielstand, und die
## Leistungs-Probe findet an zweiter Stelle weiter den Gegner.
func test_robbers_are_a_third_people() -> void:
	GameSession.class_id = "warrior"
	var world: Node = await _world_with_guards({"clubman": 3.0})
	var own: Village = world._village
	var robbers: Village = world._finds._robbers
	var enemy: Village = world._ai.village
	assert_array(world._villages).is_equal([own, enemy])
	assert_array(own.enemies).is_equal([enemy, robbers])
	assert_array(enemy.enemies).is_equal([own])
	assert_array(robbers.enemies).is_equal([own])
	# Gesicht: grimmig wie jeder Feind
	var head := (robbers.units[0] as Villager)._figure.find_child("head", true, false) as MeshInstance3D
	assert_str((head.material_override as ShaderMaterial).get_shader_parameter("picture").resource_path).is_equal(Figure.FOE_DIR + "clubman.png")
	# Anzeige: ein Angriff der Räuber ist kein Überfall auf das Dorf
	var hud: Hud = world._player._hud
	for guard: Villager in robbers.units:
		guard.order_attack(world._player)
	hud._process(0.0)
	assert_bool(hud._raid_cloth.visible).is_false()
	# Fähigkeit, Erfahrung, Zähler, Spielende
	var hero: Hero = world._player.hero
	hero.researched["whirl"] = true
	world._player.abilities.energy = 999.0
	var before: float = hero.xp
	var first: Villager = robbers.units[0]
	first.health = 1.0
	first.global_position = world._player.global_position + Vector3(2, 0, 0)
	world._player.abilities.use(2)
	assert_array(robbers.units).not_contains_same([first])
	assert_float(hero.xp - before).is_equal(first.max_health * float(hero._config["experience"]["enemy"]))
	assert_int(own.counts["enemy"]).is_equal(1)
	# Kampfmusik
	var sounds: Sounds = Sounds._get_node()
	sounds._battle_left = 0.0
	(robbers.units[0] as Villager).take_damage(1.0, world._player)
	assert_float(sounds._battle_left).is_greater(0.0)
	# Turm
	var data: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)["watchtower"].duplicate()
	data.erase("cost")
	var foe: Villager = robbers.units[0]
	var tower: Building = BuildMode.place("watchtower", data, Vector3i(foe.global_position) + Vector3i(5, 4, 0), own, null, null, world.get_node("Buildings"), false)
	tower.tick_tower(1.0, world._world_access)
	var arrows: Array = world.get_node("Buildings").get_children().filter(func(node: Node) -> bool: return node is Arrow)
	assert_array(arrows).has_size(1)
	assert_bool((arrows[0] as Arrow)._target in robbers.units).is_true()
	for guard: Node3D in robbers.units.duplicate():
		(guard as Villager).take_damage(999.0)
	assert_str(world._reported).is_empty()  # alle Räuber besiegt ist kein Sieg
	GameSession.class_id = ""


## Soldaten schickt man gegen sie wie gegen jeden Gegner: mit dem Rechtsklick in der Karte und mit dem Blick der Figur.
func test_soldiers_are_sent_against_robbers() -> void:
	var world: Node = await _world_with_guards({"clubman": 1.0})
	var guard: Villager = world._finds._robbers.units[0]
	var player: Player = world._player
	player._camera.look_at(guard.global_position + Vector3.UP * 0.9)
	assert_object(player._interaction.pointed_foe(40.0)).is_same(guard)
	var soldier: Villager = world._add_unit(world._village, "clubman", "", player.global_position)
	soldier.set_physics_process(false)  # sonst sieht er den Räuber beim Warten von selbst
	for i: int in 900:
		if [0, 2].all(func(east: int) -> bool: return world._world_access.has_collision(Vector3i(soldier.global_position.floor()) + Vector3i(east, 0, 0))):
			break  # vorher heißt es „zu weit weg“
		await get_tree().process_frame
	var map: MapView = player._map_view
	player._set_map_view(true)
	map._place_camera()
	map._select([soldier] as Array[Villager])
	var send_to: Callable = func(place: Vector3) -> void:
		guard.global_position = place
		map._camera.global_position = place + Vector3.UP * 0.9 - map._camera.project_ray_normal(get_viewport().get_mouse_position()) * 3.0
		map._command()
	send_to.call(soldier.global_position + Vector3(500, 0, 0))  # dorthin trägt der Boden nicht
	assert_object(soldier.foe()).is_null()
	assert_str(player._hud._hint.text).is_equal(MapView.TOO_FAR)
	send_to.call(soldier.global_position + Vector3(2, 0, 0))
	assert_object(soldier.foe()).is_same(guard)


## Ein Haus neben ihrem Lager lassen sie stehen, auch wenn sonst niemand da ist. Die Leute daraus nicht.
func test_robbers_leave_houses_alone() -> void:
	var world: Node = await _world_with_guards({"clubman": 1.0})
	var guard: Villager = world._finds._robbers.units[0]
	world._player.global_position = guard.global_position + Vector3(50, 0, 0)
	BuildMode.place("hut", {"size": [3, 2, 3], "health": 100.0}, Vector3i(guard.global_position) + Vector3i(5, 0, 0), world._village, null, null,
		world.get_node("Buildings"), false)
	guard._look_out()
	assert_object(guard.foe()).is_null()
	var worker: Villager = world._add_unit(world._village, "gatherer", "", guard.global_position + Vector3(8, 0, 0))
	guard._look_out()
	assert_object(guard.foe()).is_same(worker)
	var raider: Villager = world._add_unit(world._ai.village, "clubman", "", guard.global_position + Vector3(60, 0, 0))
	raider.global_position = guard.global_position + Vector3(6, 0, 3)
	worker.take_damage(999.0)
	raider._look_out()
	assert_bool(raider.foe() is Building).is_true()  # die Soldaten des Gegners greifen Häuser weiter an


## Mitten im Kampf gespeichert und geladen: Es fehlt, wer schon besiegt ist. Die Räuber selbst stehen nicht im Spielstand.
func test_a_fight_survives_saving() -> void:
	var world: Node = await _world_with_guards({"clubman": 3.0})
	(world._finds._robbers.units[0] as Villager).take_damage(999.0)
	assert_bool(await world.save_game()).is_true()
	world.free()
	GameSession.load_save = true
	world = auto_free(WORLD.instantiate())
	add_child(world)
	assert_array(world._village.units + world._ai.village.units).is_empty()
	assert_dict(world._finds.state["robbers"]["left"]).is_equal({"clubman": 2.0})
	assert_bool(world._finds.state["robbers"]["open"]).is_false()
	GameSession.load_save = false
