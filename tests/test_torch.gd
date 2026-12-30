extends GdUnitTestSuite
## Die Fackel: setzen, zielen, Licht, Wegsuche, Rezept, Speichern und Laden. Dazu Gras und Blumen, durch die man ebenso hindurchgeht. Dass neben
## beiden ein Baum nachwächst, steht in test_forest.gd.

const WORLD: PackedScene = preload("res://scenes/world.tscn")


## Kein Himmel, nirgends.
class Cave extends SkyMap:
	func openness(_place: Vector3) -> float:
		return 0.0


var _world: Node  ## eine ganze Welt mit Figur, für alle Tests hier
var _access: WorldAccess
var _feet: Vector3i  ## hier steht die Figur, ringsum ist ebener Boden. Sie schaut waagerecht nach -z


func before() -> void:
	SaveGame.dir = "user://test_torch"
	GameSession.slot = 1
	GameSession.mode_id = "endless_peaceful"
	_world = await _start(false)
	_access = _world._world_access
	_feet = Vector3i(_world._player.global_position.floor())
	for x: int in range(-3, 4):
		for z: int in range(-6, 4):
			_access.set_block(_feet + Vector3i(x, -1, z), "dirt")
			for y: int in 5:
				_access.remove(_feet + Vector3i(x, y, z))


func after() -> void:
	_world.free()
	for file: String in DirAccess.get_files_at(SaveGame.dir):
		DirAccess.remove_absolute(SaveGame.dir.path_join(file))
	DirAccess.remove_absolute(SaveGame.dir)
	SaveGame.dir = "user://saves"
	GameSession.slot = 0
	GameSession.load_save = false
	GameSession.mode_id = "normal"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func before_test() -> void:
	_look(0.0)


func after_test() -> void:
	for cell: Vector3i in _world._lights.torches.keys():
		_access.remove(cell)


func _start(load_save: bool) -> Node:
	GameSession.load_save = load_save
	var world: Node = WORLD.instantiate()
	add_child(world)
	world._player.set_physics_process(false)
	var feet := Vector3i(world._player.global_position.floor())
	for i: int in 600:  # das Gelände lädt im Hintergrund
		await get_tree().process_frame
		if world._world_access.is_loaded(feet, 7):
			break
	return world


## Die Figur in die Mitte ihrer Zelle oder so weit daneben, der Blick so viele Grad nach unten.
func _look(down: float, aside: Vector3 = Vector3.ZERO) -> void:
	var player: Player = _world._player
	player.global_position = Vector3(_feet) + Vector3(0.5, 0.0, 0.5) + aside
	player.rotation.y = 0.0  # in einer neuen Welt dreht sie sich am Anfang dorthin, wo das Land offen ist
	player._place_head(player.global_position)
	player._head.rotation_degrees.x = -down


func _hold(item: String) -> void:
	var inventory: Inventory = _world._player.inventory
	inventory.add(item, 1)
	inventory.select(range(inventory.size()).filter(func(i: int) -> bool: return inventory.get_slot(i).get("item", "") == item)[0])


## Setzt den Gegenstand in Blickrichtung. Zurück kommt, was dazu auf dem Bildschirm steht.
func _place(item: String) -> String:
	_hold(item)
	var hints: Array[String] = [""]
	var note := func(text: String) -> void: hints.append(text)
	_world._player._interaction.hint.connect(note)
	_world._player._interaction._place_selected()
	_world._player._interaction.hint.disconnect(note)
	return hints[-1]


func _lamps() -> Array:
	return _world._lights.find_children("*", "OmniLight3D", true, false)


func test_the_light_follows_the_block() -> void:
	var cell: Vector3i = _feet + Vector3i(2, 0, -2)
	assert_array(_lamps()).is_empty()
	_access.place(cell, "torch")
	assert_dict(_world._lights.torches).is_equal({cell: "torch"})
	assert_array(_lamps()).has_size(1)
	assert_bool(_lamps()[0].visible).is_true()  # auch am Tag
	assert_vector(_lamps()[0].global_position).is_equal_approx(Vector3(cell) + Vector3(0.5, 1.15, 0.5), Vector3.ONE * 0.001)
	_access.remove(cell)
	assert_array(_lamps()).is_empty()
	_access.place(cell, "torch")
	_access.remove(cell + Vector3i.DOWN)  # wer ihr den Boden nimmt, verliert sie
	assert_str(_access.block_at(cell)).is_empty()
	assert_dict(_world._lights.torches).is_empty()
	assert_array(_lamps()).is_empty()
	_access.set_block(cell + Vector3i.DOWN, "dirt")


func test_a_house_replaces_the_torch() -> void:
	var inside: Vector3i = _feet + Vector3i(-1, 0, -4)
	var data: Dictionary = _world._buildings_data["workbench"].duplicate()
	data.erase("cost")
	var cells: Array[Vector3i] = BuildMode._cells(inside, Building.size_of(data))
	for cell: Vector3i in cells:
		if cell.y == inside.y:
			_access.set_block(cell, "flower_blue")
	for cell: Vector3i in [inside, inside + Vector3i(4, 0, 0)]:
		_access.place(cell, "torch")
	var house: Building = BuildMode.place("workbench", data, inside, _world._village, null, _access, _world.get_node("Buildings"))
	assert_array(cells.filter(_access.is_flora)).is_empty()  # auch keine Blume ragt durch den Boden
	assert_dict(_world._village.stock).is_equal({"torch": 1})  # was man selbst gesetzt hat, geht nicht verloren
	_world._village.stock.clear()
	assert_dict(_world._lights.torches).is_equal({inside + Vector3i(4, 0, 0): "torch"})
	assert_array(_lamps()).has_size(1)
	_world._village.buildings.erase(house)
	house.free()


func test_nobody_bumps_into_a_torch() -> void:
	var cell: Vector3i = _feet + Vector3i(0, 0, -2)
	for z: int in range(-5, 2):  # ein Gang mit der Fackel mittendrin
		for x: int in [-1, 1]:
			for y: int in 2:
				_access.set_block(_feet + Vector3i(x, y, z), "stone")
	_access.place(cell, "torch")
	assert_bool(_access.is_solid(cell)).is_false()
	assert_bool(_access.is_ground(cell)).is_false()
	assert_int(_access.ground_y(cell.x, cell.z, cell.y + 3)).is_equal(cell.y)
	var goal := AABB(Vector3(_feet + Vector3i(0, 0, -5)), Vector3.ONE)
	assert_array(Pathfinder.find_path(_feet, goal, 0.5, _access.is_solid)).contains([cell])
	var from: Vector3 = Vector3(_feet) + Vector3(0.5, 0.5, 0.5)
	assert_bool(Combat.has_sight(_access, from, from + Vector3.FORWARD * 4.0)).is_true()  # Pfeile und Klicks in der Karte gehen hindurch
	for z: int in range(-5, 2):
		for x: int in [-1, 1]:
			for y: int in 2:
				_access.remove(_feet + Vector3i(x, y, z))


func test_it_stands_at_the_foot_of_the_wall() -> void:
	for y: int in 5:
		_access.set_block(_feet + Vector3i(0, y, -4), "stone")
	assert_str(_place("torch")).is_empty()  # in Augenhöhe auf die Wand gezeigt
	assert_dict(_world._lights.torches).is_equal({_feet + Vector3i(0, 0, -3): "torch"})
	assert_int(_world._player.inventory.count("torch")).is_equal(0)
	assert_str(_place("torch")).is_equal("Hier steht schon etwas")
	assert_int(_world._player.inventory.count("torch")).is_equal(1)
	var high: Vector3i = _feet + Vector3i(0, 9, -3)  # freie Luft darunter
	assert_that(BlockInteraction.foot_below(high, _access, _world._player._interaction._items)).is_null()
	_access.set_block(high + Vector3i.DOWN * 4, "dirt")
	assert_that(BlockInteraction.foot_below(high, _access, _world._player._interaction._items)).is_equal(high + Vector3i.DOWN * 3)
	_access.set_block(high + Vector3i.DOWN * 3, "leaves")
	assert_that(BlockInteraction.foot_below(high, _access, _world._player._interaction._items)).is_null()
	_access.set_block(high + Vector3i.DOWN * 3, "log")  # ein Boden aus Holz trägt sie
	assert_that(BlockInteraction.foot_below(high, _access, _world._player._interaction._items)).is_equal(high + Vector3i.DOWN * 2)
	_world._player.inventory.remove_item("torch", 1)
	for cell: Vector3i in [high + Vector3i.DOWN * 3, high + Vector3i.DOWN * 4]:
		_access.remove(cell)
	for y: int in 5:
		_access.remove(_feet + Vector3i(0, y, -4))


## An eine Hauswand passt keine Fackel. Wer es versucht, liest warum.
func test_a_house_wall_carries_no_torch() -> void:
	var data: Dictionary = _world._buildings_data["workbench"].duplicate()
	data.erase("cost")
	var house: Building = BuildMode.place("workbench", data, _feet + Vector3i(0, 0, -4), _world._village, null, _access, _world.get_node("Buildings"))
	_look(20.0)
	assert_object(_world._player._interaction.pointed_thing(null)).is_same(house)
	assert_str(_place("torch")).is_equal("Fackel braucht festen Boden unter sich")
	assert_dict(_world._lights.torches).is_empty()
	assert_int(_world._player.inventory.count("torch")).is_equal(1)
	_world._player.inventory.remove_item("torch", 1)
	assert_str(_place("stone")).is_equal("Hier steht schon etwas")  # ein Block genauso wenig
	_world._player.inventory.remove_item("stone", 1)
	var label: HintBand = _world._player._hud._interact_hint
	_world._player._interaction._set_usable(house)
	assert_array([label.visible, label.text]).is_equal([true, "E: Werkbank benutzen"])
	_world._village.buildings.erase(house)
	house.free()
	_world._player._interaction._process(0.0)  # wird es zerstört, während man darauf zielt, ist auch der Hinweis weg
	assert_bool(label.visible).is_false()


## Eine Laterne ist die schönere Fackel: Sie steht und leuchtet genauso, nur weiter, und Meldungen nennen ihren Namen.
func test_a_lantern_is_a_brighter_torch() -> void:
	var leaves: Vector3i = _feet + Vector3i(0, 0, -2)
	_access.set_block(leaves, "leaves")
	_look(19.0)  # oben auf das Laub
	assert_str(_place("lantern")).is_equal("Laterne braucht festen Boden unter sich")
	_access.remove(leaves)
	_look(45.0)
	assert_str(_place("lantern")).is_empty()
	assert_array(_world._lights.torches.values()).is_equal(["lantern"])
	assert_float((_lamps()[0] as OmniLight3D).omni_range).is_greater(float(_access.blocks["torch"]["light"]["range"]))
	_world._player.inventory.remove_item("lantern", 1)


## Eine Fackel passt auch dorthin, wo jemand steht. Danach zielt man auf sie nur mit ihrem schmalen Kasten, und kein Block kommt an ihre Stelle.
func test_a_torch_keeps_its_place() -> void:
	var interaction: BlockInteraction = _world._player._interaction
	_look(90.0)
	assert_str(_place("torch")).is_empty()
	assert_dict(_world._lights.torches).is_equal({_feet: "torch"})
	assert_that(interaction.pointed_voxel(-1.0, true).position).is_equal(_feet)
	assert_that(interaction.pointed_voxel().position).is_equal(_feet + Vector3i.DOWN)
	_look(45.0, Vector3(0.0, 0.0, 1.0))  # steht dahinter, damit nur die Fackel im Weg ist
	assert_that(interaction.pointed_voxel(-1.0, true).position).is_equal(_feet)
	_place("stone")
	_look(50.0, Vector3(0.3, 0.0, 1.0))  # an ihr vorbei auf den Boden, auf dem sie steht
	assert_that(interaction.pointed_voxel(-1.0, true).previous_position).is_equal(_feet)
	_place("stone")
	assert_int(_world._player.inventory.count("stone")).is_equal(2)
	assert_dict(_world._lights.torches).is_equal({_feet: "torch"})
	_world._player.inventory.remove_item("stone", 2)


## Wer in der Zelle einer Fackel steht, wird getroffen und nicht sie.
func test_an_enemy_in_front_of_the_torch_comes_first() -> void:
	var foe := Village.new(5)
	_world._village.enemies.append(foe)
	var cell: Vector3i = _feet + Vector3i(0, 0, -2)
	_access.place(cell, "torch")
	var unit: Villager = _world._add_unit(foe, "clubman", "", Vector3(cell) + Vector3(0.5, 0.0, 0.5))
	unit.set_physics_process(false)
	_look(30.0)
	var interaction: BlockInteraction = _world._player._interaction
	var hit: VoxelRaycastResult = interaction.pointed_voxel(-1.0, true)
	assert_that(hit.position).is_equal(cell)
	assert_object(interaction.pointed_thing(hit)).is_same(unit)
	_world._village.enemies.erase(foe)
	unit.free()


func test_a_block_cracks_but_a_torch_is_gone_at_once() -> void:
	var cell: Vector3i = _feet + Vector3i(0, 1, -2)
	var mining: BlockInteraction = _world._player._interaction
	_access.set_block(cell, "dirt")
	mining._mine_step(cell, 0.06)
	assert_float(mining._mining_progress).is_between(BlockInteraction.CRACKS_FROM, 0.9)
	assert_bool(mining._cracks.visible).is_true()
	mining._process(0.02)
	assert_bool(mining._cracks.visible).is_true()  # so lange braucht das Gelände, den Block neu zu zeichnen
	mining._set_progress(0.0)
	mining._process(BlockInteraction.CRACKS_STAY + 0.01)
	assert_bool(mining._cracks.visible).is_false()
	_access.set_block(cell, "torch")
	mining._mine_step(cell, 0.001)  # der kürzeste Klick: ein einziges Bild
	assert_str(_access.block_at(cell)).is_empty()
	assert_int(_world._player.inventory.count("torch")).is_equal(1)
	assert_bool(mining._cracks.visible).is_false()  # um ihren Stiel hingen sie in der Luft
	assert_bool(mining._mine_locked).is_true()  # ein längerer nimmt nicht gleich noch den Block dahinter mit
	mining._mine_locked = false
	_world._player.inventory.remove_item("torch", 1)


## Wer die Taste gedrückt hält, ist sofort beim nächsten Block. Die Risse bleiben am alten, bis das Gelände ihn neu gezeichnet hat, sonst stünde er noch einmal heil da.
func test_cracks_stay_on_the_last_block() -> void:
	var cell: Vector3i = _feet + Vector3i(0, 1, -2)
	var mining: BlockInteraction = _world._player._interaction
	for at: Vector3i in [cell, cell + Vector3i.RIGHT]:
		_access.set_block(at, "dirt")
	mining._mine_step(cell, 0.45)
	mining._mine_step(cell, 0.1)
	assert_bool(_access.is_solid(cell)).is_false()
	mining._mine_step(cell + Vector3i.RIGHT, 0.01)
	assert_vector(mining._cracks.position).is_equal(Vector3(cell) + Vector3.ONE * 0.5)
	mining._mine_step(cell + Vector3i.RIGHT, 0.06)
	assert_vector(mining._cracks.position).is_equal(Vector3(cell + Vector3i.RIGHT) + Vector3.ONE * 0.5)
	mining._set_progress(0.0)
	_access.remove(cell + Vector3i.RIGHT)


## Die Blattballen stehen über den Würfel hinaus: Der Rahmen um den angezielten Block geht außen herum, sonst sähe man ihn nicht. Ohne sie liegt er an.
func test_the_frame_goes_around_the_foliage() -> void:
	var cell: Vector3i = _feet + Vector3i(0, 1, -2)
	for case: Array in [["dirt", 1.0], ["leaves", 1.3], ["leaves", 1.0]]:
		BlockLibrary.set_twigs(case[1] > 1.0)
		_access.set_block(cell, case[0])
		assert_vector(_world._player._interaction._frame_of(cell).size).override_failure_message(case[0]).is_equal_approx(Vector3.ONE * float(case[1]), Vector3.ONE * 0.001)
	BlockLibrary.set_twigs(true)
	_access.remove(cell)


## Gras hält niemanden auf: weder wer geht, noch wer schießt, noch wer auf einen Gegner dahinter zielt.
func test_grass_is_in_nobodys_way() -> void:
	var cell: Vector3i = _feet + Vector3i(0, 0, -2)
	_access.set_block(cell, "tall_grass")
	assert_bool(_access.is_solid(cell)).is_false()
	assert_bool(_access.is_ground(cell)).is_false()
	var from: Vector3 = Vector3(_feet) + Vector3(0.5, 0.3, 0.5)
	assert_bool(Combat.has_sight(_access, from, from + Vector3.FORWARD * 4.0)).is_true()
	var foe := Village.new(5)
	_world._village.enemies.append(foe)
	var unit: Villager = _world._add_unit(foe, "clubman", "", Vector3(cell) + Vector3(0.5, 0.0, -0.5))
	unit.set_physics_process(false)
	_look(25.0)
	var interaction: BlockInteraction = _world._player._interaction
	var hit: VoxelRaycastResult = interaction.pointed_voxel(-1.0, true)
	assert_that(hit.position).is_equal(cell)
	assert_object(interaction.pointed_thing(hit)).is_same(unit)
	_world._village.enemies.erase(foe)
	unit.free()
	_access.remove(cell)


## Von hinten gesehen zählt erst, was vor der Figur liegt: weder das Gras zwischen ihr und der Kamera noch ein Gegner in ihrem Rücken.
func test_from_behind_aims_past_the_own_back() -> void:
	var player: Player = _world._player
	var interaction: BlockInteraction = player._interaction
	var foe := Village.new(5)
	_world._village.enemies.append(foe)
	_look(-20.0)  # leicht nach oben: So tief geht die Kamera hinunter bis ins Gras
	player._set_third_person(true)
	player._put_at(player.global_position)
	var camera: Vector3 = player._camera.global_position
	var ahead: Vector3 = -player._camera.global_basis.z
	assert_float(camera.distance_to(player._head.global_position)).is_greater(2.0)
	var grass := Vector3i((camera + ahead * 0.6).floor())
	var before: String = _access.block_at(grass)
	_access.set_block(grass, "tall_grass")
	var behind: Villager = _world._add_unit(foe, "clubman", "", camera + ahead * 1.4 - Vector3(0.0, 0.9, 0.0))
	behind.set_physics_process(false)
	assert_float(Combat.ray_distance(behind, camera, ahead)).is_less(2.0)  # er steht wirklich im Fadenkreuz
	assert_object(interaction.pointed_voxel(-1.0, true)).is_null()
	assert_object(interaction.pointed_thing(null)).is_null()
	assert_object(interaction.pointed_foe(20.0)).is_null()
	behind.global_position = interaction._sight_start() + ahead * 1.5 - Vector3(0.0, 0.9, 0.0)
	assert_object(interaction.pointed_thing(null)).is_same(behind)
	assert_bool(interaction._in_attack_reach(behind)).is_true()
	player._set_third_person(false)
	player._put_at(player.global_position)
	assert_vector(interaction._sight_start()).is_equal_approx(player._head.global_position, Vector3.ONE * 0.01)
	_world._village.enemies.erase(foe)
	behind.free()
	if before.is_empty():
		_access.remove(grass)
	else:
		_access.set_block(grass, before)


## Was man auf eine Pflanze setzt, ersetzt sie. Ein Schlag genügt für sie, und ohne Boden steht sie nicht.
func test_flowers_give_way() -> void:
	var cell: Vector3i = _feet + Vector3i(0, 0, -2)
	var mining: BlockInteraction = _world._player._interaction
	_look(35.0)
	for item: String in ["stone", "torch"]:
		_access.set_block(cell, "flower_red")
		assert_that(mining.pointed_voxel(-1.0, true).position).is_equal(cell)
		assert_str(_place(item)).is_empty()
		assert_str(_access.block_at(cell)).is_equal(item)
		_access.remove(cell)
	_access.set_block(cell, "fern")
	mining._cracks.visible = false
	mining._mine_step(cell, 0.06)
	assert_str(_access.block_at(cell)).is_empty()
	assert_bool(mining._cracks.visible).is_false()
	_access.set_block(cell, "pebbles")
	_access.remove(cell + Vector3i.DOWN)
	assert_str(_access.block_at(cell)).is_empty()
	_access.set_block(cell + Vector3i.DOWN, "dirt")


func test_torches_need_fire() -> void:
	var recipes: Dictionary = GameData.load_json(GameData.RECIPES_PATH)
	var research := Research.new(GameData.load_json(GameData.TECHS_PATH), GameData.load_json(GameData.AGES_PATH), GameData.load_json(GameData.ITEMS_PATH))
	assert_str(Crafting.find(["wood", "", "stick", ""], 2, recipes)).is_equal("torch")
	assert_str(Crafting.problem(recipes["torch"], "", research, _world._buildings_data)).contains("Feuer")
	research.researched["fire"] = true
	assert_str(Crafting.problem(recipes["torch"], "", research, _world._buildings_data)).is_empty()


## Am Tag unter freiem Himmel leuchtet sie schwächer. Wird es dunkel oder verschwindet der Himmel über ihr, gleich wieder voll.
func test_it_shines_less_in_daylight() -> void:
	var cell: Vector3i = _feet + Vector3i(0, 0, -3)
	_world._daylight.hold(0.35)
	_world._process(0.0)
	_access.place(cell, "torch")
	var light: Dictionary = _access.blocks["torch"]["light"]
	var lamp: OmniLight3D = _lamps()[0]
	assert_float(lamp.light_energy).is_equal_approx(light["energy"] * light["day"], 0.001)
	_world._daylight.hold(0.86)
	_world._process(0.0)
	assert_float(lamp.light_energy).is_equal_approx(light["energy"], 0.001)
	_world._daylight.hold(0.35)
	_world._process(0.0)
	assert_float(lamp.light_energy).is_equal_approx(light["energy"] * light["day"], 0.001)
	var sky: SkyMap = _world._lights._sky
	_world._lights._sky = auto_free(Cave.new())
	sky.redrawn.emit()
	assert_float(lamp.light_energy).is_equal_approx(light["energy"], 0.001)
	_world._lights._sky = sky


## Was aus dem Krater in den Rucksack kommt, gilt auch für sie: Sie darf nicht vorher umfallen, weil ihr Boden schon weg ist. Auch nicht am Rand:
## Von der zweiten liegt nur der Boden im Krater.
func test_a_blast_brings_the_torch_back() -> void:
	var cell: Vector3i = _feet + Vector3i(2, 0, -2)
	_access.place(cell, "torch")
	_access.place(cell + Vector3i.LEFT, "torch")
	var player: Player = _world._player
	Explosion.blast(Vector3(cell) + Vector3(0.5, -0.5, 0.5), 0.0, {"crater": 1.1, "take": player._interaction.harvest}, player, _access, _world._village)
	assert_dict(_world._lights.torches).is_empty()
	assert_str(_access.block_at(cell + Vector3i.DOWN)).is_empty()
	assert_int(player.inventory.count("torch")).is_equal(2)
	player.inventory.remove_item("torch", 2)
	player.inventory.remove_item("dirt", player.inventory.count("dirt"))
	for offset: Vector3i in [Vector3i.ZERO, Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK, Vector3i.DOWN]:
		_access.set_block(cell + Vector3i.DOWN + offset, "dirt")


## Wer ihr den Boden wegnimmt, bekommt sie mit. Passt sie nicht mehr ins Inventar, bleiben sie und ihr Boden stehen.
func test_digging_below_brings_the_torch_back() -> void:
	var cell: Vector3i = _feet + Vector3i(2, 0, -2)
	var player: Player = _world._player
	var bag: Inventory = player.inventory
	_access.place(cell, "torch")
	bag.add("dirt", 1)
	bag.add("stone", bag.free_space_for("stone"))
	Explosion.blast(Vector3(cell) + Vector3(0.5, -0.5, 0.5), 0.0, {"crater": 0.6, "take": player._interaction.harvest}, player, _access, _world._village)
	for i: int in 3:
		player._interaction._mine_step(cell + Vector3i.DOWN, 100.0)
	assert_str(_access.block_at(cell)).is_equal("torch")
	assert_str(_access.block_at(cell + Vector3i.DOWN)).is_equal("dirt")
	bag.remove_item("stone", bag.count("stone"))
	for i: int in 2:  # erst sie, dann der Boden
		player._interaction._mine_step(cell + Vector3i.DOWN, 100.0)
	assert_str(_access.block_at(cell)).is_empty()
	assert_str(_access.block_at(cell + Vector3i.DOWN)).is_empty()
	assert_array([bag.count("torch"), bag.count("dirt")]).is_equal([1, 2])
	bag.remove_item("torch", 1)
	bag.remove_item("dirt", 2)
	_access.set_block(cell + Vector3i.DOWN, "dirt")


## Der Hinweis am Abend kommt einmal je Spielstart, und nur, solange keine Fackel steht.
func test_the_evening_tells_about_torches() -> void:
	var research: Research = _world._village.research
	var hud: Hud = _world._player._hud
	var hint: HintBand = hud._hint
	var evening := func() -> String:
		hint.say("")
		hud._waiting.clear()  # sonst wartet die Meldung noch und kommt kein zweites Mal
		for time: float in [0.6, 0.7, 0.86]:
			_world._daylight.hold(time)
			_world._process(0.0)
		return hint.text
	_access.place(_feet, "torch")
	assert_str(evening.call()).is_empty()
	_access.remove(_feet)
	assert_str(evening.call()).is_equal("Es wird dunkel. Fackeln brauchen die Forschung „Feuer“. Freie Leute bleiben nachts lieber nahe am Lager.")
	assert_str(evening.call()).is_empty()
	_world._told_dusk = false
	_world._daylight.hold(0.6)
	_world._process(0.0)
	for step: Array in [[0.7, true, ""], [0.72, false, "Es wird dunkel. Fackeln brauchen die Forschung „Feuer“. Freie Leute bleiben nachts lieber nahe am Lager."]]:  # der Bau-Hinweis geht vor, dann kommt er nach
		hint.say("")
		hud._waiting.clear()
		_world._player._build_mode.active = step[1]
		_world._daylight.hold(step[0])
		_world._process(0.0)
		assert_str(hint.text).is_equal(step[2])
	_world._told_dusk = false
	research.researched["fire"] = true
	assert_str(evening.call()).is_equal("Es wird dunkel. Fackeln (Holz über Stock) machen Licht. Freie Leute bleiben nachts lieber nahe am Lager.")
	research.researched.erase("fire")


## Auch tief im Boden weiß die Welt, was die Figur gesetzt hat, z. B. die Mauer im Graben: Ihre Leute graben es nicht weg. Eine Fackel ist keine Mauer.
## Beides gilt nach dem Laden weiter.
func test_torches_and_walls_come_back_after_loading() -> void:
	var cell: Vector3i = _feet + Vector3i(1, 0, -2)
	var wall: Vector3i = _feet + Vector3i(-1, -1, -2)
	assert_int(_access.generator.get_height(wall.x, wall.z)).is_greater_equal(wall.y)
	assert_bool(_access.is_built(wall)).is_false()
	_access.place(cell, "torch")
	_access.place(wall, "stone")
	_access.place(wall + Vector3i.LEFT, "stone")
	_access.set_block(wall + Vector3i.LEFT, "dirt")  # nicht mehr der Stein der Figur
	var built: Callable = func(access: WorldAccess) -> Array:
		return [cell, wall, wall + Vector3i.LEFT].map(access.is_built)
	assert_array(built.call(_access)).is_equal([false, true, false])
	assert_bool(await _world.save_game()).is_true()
	var loaded: Node = await _start(true)
	assert_array(built.call(loaded._world_access)).is_equal([false, true, false])
	assert_dict(loaded._world_access.by_hand).is_equal({cell: true, wall: true})
	assert_dict(loaded._lights.torches).is_equal({cell: "torch"})
	assert_array(loaded._lights.find_children("*", "OmniLight3D", true, false)).has_size(1)
	assert_str(loaded._world_access.block_at(cell)).is_equal("torch")
	loaded._world_access.remove(cell)
	assert_dict(loaded._lights.torches).is_empty()
	assert_dict(loaded._world_access.by_hand).is_equal({wall: true})
	loaded.free()
