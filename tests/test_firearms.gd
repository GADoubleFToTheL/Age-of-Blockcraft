extends GdUnitTestSuite
## Schusswaffen: Auslösen, Streuung, freier Schuss der Figur, Explosion mit Krater, Munition und die Daten dazu.

const TARGET: Dictionary = {"health": 100.0, "jobs": {"wood": {"method": "trees"}}}
const BULLET: Dictionary = {"range": 30, "projectile_speed": 20.0}
const ROCKET: Dictionary = {"range": 30, "projectile_speed": 20.0, "explosion": {"radius": 4.0, "edge_damage": 0.25, "crater": 1.6}}

var _own: Village
var _enemy: Village


## Welt aus einer Liste fester Blöcke (Zelle -> Name, wo er zählt); Strahlen treffen darin nichts.
class CellWorld extends WorldAccess:
	var solid: Dictionary = {}

	func _init(terrain: VoxelTerrain, block_data: Dictionary = {}) -> void:
		super(terrain, null, block_data, WorldGenerator.new())

	func block_at(pos: Vector3i) -> String:
		return str(solid.get(pos, ""))

	func is_solid(pos: Vector3i) -> bool:
		return solid.has(pos)

	func is_water(pos: Vector3i) -> bool:
		return block_at(pos) == "water"

	func is_loaded(_pos: Vector3i, _radius: int = 2) -> bool:
		return true

	func has_collision(_pos: Vector3i) -> bool:
		return true

	func remove(pos: Vector3i) -> void:
		solid.erase(pos)

	func raycast(_from: Vector3, _direction: Vector3, _max_distance: float, _through_trees: bool = false) -> VoxelRaycastResult:
		return null


func before_test() -> void:
	_own = Village.new(5)
	_enemy = Village.new(5)
	_own.enemies = [_enemy]
	_enemy.enemies = [_own]


func after_test() -> void:
	_own.enemies.clear()
	_enemy.enemies.clear()
	for child: Node in get_children():
		if child is Arrow:
			child.free()


func _unit(village: Village, at: Vector3) -> Villager:
	var unit: Villager = auto_free(load("res://scenes/units/villager.tscn").instantiate())
	add_child(unit)
	unit.global_position = at
	unit.setup(TARGET, "", null, village)
	village.units.append(unit)
	return unit


func _building(village: Village, corner: Vector3i) -> Building:
	var building: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	add_child(building)
	building.setup("hut", {"size": [3, 2, 3], "health": 200.0}, corner, false, village)
	village.buildings.append(building)
	return building


func test_trigger_single_and_automatic() -> void:
	var pistol: Dictionary = {"cooldown": 0.5}
	var machine_gun: Dictionary = {"cooldown": 0.1, "automatic": true}
	assert_bool(BlockInteraction.can_shoot(pistol, 0.4, false)).is_false()  # noch nicht bereit
	assert_bool(BlockInteraction.can_shoot(pistol, 0.5, false)).is_true()
	assert_bool(BlockInteraction.can_shoot(pistol, 9.0, true)).is_false()  # erst loslassen
	assert_bool(BlockInteraction.can_shoot(machine_gun, 0.1, true)).is_true()
	assert_bool(BlockInteraction.can_shoot(machine_gun, 0.05, true)).is_false()


func test_spread_stays_in_its_cone() -> void:
	for direction: Vector3 in [Vector3.FORWARD, Vector3.DOWN, Vector3(1, 1, 0).normalized()]:
		assert_vector(BlockInteraction.spread(direction, 0.0, 1.0, 0.3)).is_equal_approx(direction, Vector3.ONE * 0.001)
		for turn: float in [0.0, 0.25, 0.6]:
			assert_float(rad_to_deg(direction.angle_to(BlockInteraction.spread(direction, 2.0, 1.0, turn)))).is_equal_approx(2.0, 0.05)


func test_free_shot_hits_first_enemy_only() -> void:
	var friend: Villager = _unit(_own, Vector3(4, 0, 0))
	var near: Villager = _unit(_enemy, Vector3(8, 0, 0))
	var far: Villager = _unit(_enemy, Vector3(12, 0, 0))
	var shot: Arrow = Arrow.fire(self, Vector3(0, 0.85, 0), Vector3(5, 0.85, 0), 14.0, BULLET, null, null, _own)
	shot._process(0.3)  # 6 Blöcke: vorbei an den eigenen Leuten
	assert_float(near.health).is_equal(100.0)
	shot._process(0.3)
	assert_float(friend.health).is_equal(100.0)
	assert_float(near.health).is_equal(86.0)
	assert_float(far.health).is_equal(100.0)
	assert_bool(shot.is_queued_for_deletion()).is_true()


func test_free_shot_ends_at_range_and_at_own_building() -> void:
	var foe: Villager = _unit(_enemy, Vector3(20, 0, 0))
	var short: Arrow = Arrow.fire(self, Vector3(0, 0.85, 0), Vector3(5, 0.85, 0), 14.0, {"range": 10, "projectile_speed": 20.0}, null, null, _own)
	short._process(0.6)
	assert_float(short.global_position.x).is_equal_approx(10.0, 0.01)
	assert_bool(short.is_queued_for_deletion()).is_true()
	var wall: Building = _building(_own, Vector3i(10, 0, -1))
	Arrow.fire(self, Vector3(0, 0.85, 0), Vector3(5, 0.85, 0), 14.0, BULLET, null, null, _own)._process(1.4)
	assert_float(wall.health).is_equal(200.0)  # hält die Kugel auf, nimmt aber keinen Schaden
	assert_float(foe.health).is_equal(100.0)


func test_explosion_damage_falls_off() -> void:
	assert_float(Explosion.damage_at(80.0, 0.0, 4.0, 0.25)).is_equal(80.0)
	assert_float(Explosion.damage_at(80.0, 2.0, 4.0, 0.25)).is_equal(50.0)
	assert_float(Explosion.damage_at(80.0, 4.0, 4.0, 0.25)).is_equal(20.0)
	assert_float(Explosion.damage_at(80.0, 4.1, 4.0, 0.25)).is_equal(0.0)


func test_rocket_hurts_all_enemies_around_but_not_own() -> void:
	var hit: Villager = _unit(_enemy, Vector3(8, 0, 0))
	var beside: Villager = _unit(_enemy, Vector3(8, 0, 2.5))
	var away: Villager = _unit(_enemy, Vector3(8, 0, 9))
	var friend: Villager = _unit(_own, Vector3(8, 0, -2))
	Arrow.fire(self, Vector3(0, 0.85, 0), Vector3(5, 0.85, 0), 40.0, ROCKET, null, null, _own)._process(0.5)
	assert_float(hit.health).is_equal_approx(60.0, 0.5)  # genau einmal, nicht Treffer und Explosion
	assert_float(beside.health).is_between(61.0, 89.0)
	assert_float(away.health).is_equal(100.0)
	assert_float(friend.health).is_equal(100.0)


## Auch die Rakete einer Einheit platzt – selbst wenn das Ziel ausgewichen ist und der Schütze inzwischen besiegt ist.
func test_unit_rocket_explodes_where_it_aimed() -> void:
	var target: Villager = _unit(_enemy, Vector3(10, 0, 0))
	var shooter: Villager = _unit(_own, Vector3.ZERO)
	var shot: Arrow = Arrow.shoot(self, Vector3(0, 0.85, 0), target, 40.0, ROCKET, shooter)
	target.global_position = Vector3(10, 0, 2)
	_own.units.erase(shooter)
	shooter.free()
	shot._process(1.0)
	assert_float(target.health).is_between(61.0, 95.0)


func test_crater_keeps_ground_under_buildings() -> void:
	var world := CellWorld.new(auto_free(VoxelTerrain.new()))
	for x: int in range(-5, 6):
		for y: int in range(-4, 0):
			for z: int in range(-5, 6):
				world.solid[Vector3i(x, y, z)] = true
	var before: int = world.solid.size()
	_building(_enemy, Vector3i(1, 0, -1))
	Explosion.blast(Vector3(0.5, 0.0, 0.5), 10.0, ROCKET["explosion"], null, world, _own)
	assert_bool(world.solid.has(Vector3i(0, -1, 0))).is_false()
	assert_bool(world.solid.has(Vector3i(-1, -1, 0))).is_false()
	assert_bool(world.solid.has(Vector3i(1, -1, 0))).is_true()  # trägt das Gebäude
	assert_bool(world.solid.has(Vector3i(0, -3, 0))).is_true()  # tiefer als der Krater
	assert_int(before - world.solid.size()).is_between(3, 12)
	assert_array(Explosion.crater_cells(Vector3.ZERO, 0.0)).is_empty()


## Neben den Fähigkeiten steht, wie viele Schüsse die Waffe in der Hand noch hat.
func test_ammo_shows_for_the_weapon_in_hand() -> void:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var inventory := Inventory.new(items, 3, 3)
	var bar: HeroBar = auto_free(HeroBar.new())
	add_child(bar)
	bar.setup(inventory, items)
	assert_bool(bar._ammo.visible).is_false()
	inventory.add("pistol", 1)
	assert_array([bar._ammo.visible, bar._ammo_count.text]).is_equal([true, "0"])
	assert_object(bar._ammo_picture.texture).is_same(ItemSlot.icon_of(items["bullets"]))
	inventory.add("bullets", 34)
	assert_str(bar._ammo_count.text).is_equal("34")
	inventory.select(1)
	assert_bool(bar._ammo.visible).is_false()


func test_figure_carries_the_weapon() -> void:
	var figure: Figure = auto_free(Figure.create("gatherer", 1.8, Color.WHITE))
	assert_bool(figure.is_armed()).is_false()
	figure.hold("iron_pickaxe")
	assert_object(figure._weapon).is_not_null()
	assert_bool(figure.is_armed()).is_false()  # Werkzeug und Schwert werden geschwungen, nicht angelegt
	figure.hold("pistol", true)
	assert_bool(figure.is_armed()).is_true()
	figure.hold("")
	assert_bool(figure.is_armed()).is_false()
	assert_str(Figure.animation_for(false, false, false, true)).is_equal("holding-right")
	assert_str(Figure.animation_for(false, false, true, true)).is_equal("holding-right-shoot")
	assert_str(Figure.animation_for(false, false, true, false)).is_equal("attack-melee-right")


## Jede Schusswaffe braucht brauchbare Werte, ein Modell, und ihre Munition muss man herstellen können.
func test_firearm_data() -> void:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var craftable: Array = GameData.load_json(GameData.RECIPES_PATH).values().map(func(recipe: Dictionary) -> String: return recipe["result"]["item"])
	var guns: int = 0
	for item_id: String in items:
		var gun: Dictionary = Equipment.ranged_of({"item": item_id, "count": 1}, items)
		if gun.is_empty():
			continue
		guns += 1
		for key: String in ["damage", "cooldown", "range", "projectile_speed"]:
			assert_float(float(gun.get(key, 0.0))).override_failure_message("'%s': '%s' fehlt" % [item_id, key]).is_greater(0.0)
		assert_bool(craftable.has(gun.get("ammo", ""))).override_failure_message("'%s': Munition ist nicht herstellbar" % item_id).is_true()
		assert_bool(craftable.has(item_id)).override_failure_message("'%s' ist nicht herstellbar" % item_id).is_true()
		_check_models(item_id, String(items[item_id]["equipment"].get("model", "")), gun)
	assert_int(guns).is_greater_equal(3)
	var units: Dictionary = GameData.load_json(GameData.UNITS_PATH)
	for unit_id: String in units:
		if units[unit_id].has("weapon"):
			_check_models(unit_id, String(units[unit_id]["weapon"]), units[unit_id].get("ranged", {}))


func _check_models(id: String, model: String, ranged: Dictionary) -> void:
	assert_bool(ResourceLoader.exists(Models.WEAPON_DIR + model + ".glb")).override_failure_message("'%s': Modell '%s' fehlt" % [id, model]).is_true()
	if ranged.has("model"):
		assert_bool(ResourceLoader.exists(Models.WEAPON_DIR + String(ranged["model"]) + ".glb")).override_failure_message("'%s': Geschoss-Modell fehlt" % id).is_true()
	if ranged.has("explosion"):
		assert_float(float(ranged["explosion"].get("radius", 0.0))).override_failure_message("'%s': radius fehlt" % id).is_greater(0.0)


## Das Gegner-Volk kann sich Schießpulver besorgen: es kennt den Weg bis zum Schwefel im Boden.
func test_enemy_can_get_gunpowder() -> void:
	var needs: Dictionary = AiVillage.raw_needs({"gunpowder": 5}, GameData.load_json(GameData.BUILDINGS_PATH))
	var research := Research.new(GameData.load_json(GameData.TECHS_PATH), GameData.load_json(GameData.AGES_PATH), {})
	var jobs: Dictionary = GameData.load_json(GameData.UNITS_PATH)["gatherer"]["jobs"]
	var blocks: Dictionary = GameData.load_json(GameData.BLOCKS_PATH)
	assert_bool(needs.has("sulfur")).is_true()
	assert_bool(WorkPlanner.gatherable(jobs, blocks, research).has("sulfur")).is_false()  # nicht vor der Pulverzeit
	research.age = 5
	research.researched["iron_tools"] = true
	for item_id: String in needs:
		assert_bool(WorkPlanner.gatherable(jobs, blocks, research).has(item_id)).override_failure_message("'%s' holt keiner" % item_id).is_true()


## Ein Schuss kostet Munition und Haltbarkeit, die Pause beginnt neu; ohne Munition passiert nichts davon.
func test_shot_costs_ammo_and_wear() -> void:
	var act: BlockInteraction = _armed_player()
	var inventory: Inventory = act._inventory
	var gun: Dictionary = Equipment.ranged_of(inventory.get_selected(), act._items)
	var full: int = Equipment.durability_of(inventory.get_selected(), act._items)
	act._shoot(gun)
	act._shoot(gun)  # noch nicht wieder bereit
	assert_int(inventory.count("bullets")).is_equal(1)
	assert_int(int(inventory.get_slot(0).get("durability", full))).is_equal(full - 1)
	for i: int in 2:
		act._charge = 1000.0
		act._trigger_used = false
		act._shoot(gun)
	assert_int(inventory.count("bullets")).is_equal(0)
	assert_int(int(inventory.get_slot(0).get("durability", full))).is_equal(full - 2)  # der dritte ging ohne Munition nicht


## Steht ein Gebäude nur der Mündung im Weg, nicht dem Fadenkreuz, startet der Schuss am Auge.
func test_shot_does_not_stick_to_a_building_corner() -> void:
	var act: BlockInteraction = _armed_player()
	var eye: Vector3 = act._head.global_position
	var gun: Dictionary = Equipment.ranged_of(act._inventory.get_selected(), act._items).duplicate()
	gun["spread_degrees"] = 0.0
	act._shoot(gun)
	assert_float(_last_shot().global_position.distance_to(eye)).is_greater(0.2)  # frei: aus der Mündung
	var hut: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	add_child(hut)
	hut.setup("hut", GameData.load_json(GameData.BUILDINGS_PATH)["hut"], Vector3i(0, 0, -4), false, _own)
	hut.global_position += eye + Vector3(0.1, -1.0, -4.0) - hut.get_aabb().position  # linke Wand 0,1 rechts vom Fadenkreuz
	_own.buildings.append(hut)
	act._charge = 1000.0
	act._shoot(gun)
	assert_float(_last_shot().global_position.distance_to(eye)).is_less(0.01)
	assert_float(_last_shot().hidden).is_greater(2.0)  # sonst läge er groß genau auf dem Fadenkreuz


func _last_shot() -> Arrow:
	return get_children().filter(func(n: Node) -> bool: return n is Arrow).back()


## Figur mit Maschinengewehr und zwei Kugeln in einer leeren Welt; sie blickt nach -Z.
func _armed_player() -> BlockInteraction:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var player: Player = auto_free(load("res://scenes/player.tscn").instantiate())
	add_child(player)
	player.set_process(false)
	player.set_physics_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var inventory := Inventory.new(items, 3, 3)
	inventory.add("machine_gun", 1)
	inventory.add("bullets", 2)
	player.inventory = inventory
	player.village = _own
	player._items = items
	var act: BlockInteraction = player._interaction
	act.world = CellWorld.new(auto_free(VoxelTerrain.new()))
	act._inventory = inventory
	act._items = items
	act._village = _own
	return act


## Rundungsfehler dürfen kein Geschoss am Ende seiner Reichweite vorbeifliegen lassen (bei schnellen Bildern am häufigsten).
func test_free_shot_never_flies_past_its_range() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	for i: int in 150:
		var from := Vector3(random.randf_range(-60, 60), random.randf_range(-20, 40), random.randf_range(-60, 60))
		var direction := Vector3(random.randf_range(-1, 1), random.randf_range(-1, 1), random.randf_range(-1, 1)).normalized()
		var shot: Arrow = Arrow.fire(self, from, from + direction * 5.0, 1.0, {"range": 30, "projectile_speed": 90.0}, null, null, _own)
		for frame: int in 60:  # 30 Blöcke brauchen 48 Bilder
			if not shot.is_queued_for_deletion():
				shot._process(1.0 / 144.0)
		assert_bool(shot.is_queued_for_deletion()).is_true()
		assert_float(shot.global_position.distance_to(from)).is_less_equal(30.01)
		shot.free()


func test_crater_keeps_ground_under_trees() -> void:
	var generator := WorldGenerator.new()
	var tree: Dictionary = {}
	for cell: int in 100:
		tree = generator.tree_in_cell(cell, 0)
		if not tree.is_empty():
			break
	var base: Vector3i = tree["base"]
	assert_bool(Explosion.carries_tree(base + Vector3i.DOWN, generator)).is_true()
	assert_bool(Explosion.carries_tree(base + Vector3i.DOWN * 2, generator)).is_true()
	assert_bool(Explosion.carries_tree(base, generator)).is_false()  # der Stamm selbst fliegt weg
	assert_bool(Explosion.carries_tree(base + Vector3i(1, -1, 0), generator)).is_false()
	var world := CellWorld.new(auto_free(VoxelTerrain.new()))
	world.generator = generator
	for cell: Vector3i in [base, base + Vector3i.DOWN, base + Vector3i(1, -1, 0)]:
		world.solid[cell] = true
	Explosion.blast(Vector3(base) + Vector3(0.5, 0.0, 0.5), 10.0, ROCKET["explosion"], null, world, _own)
	assert_array(world.solid.keys()).is_equal([base + Vector3i.DOWN])


## Ein Treffer aufs Dach, das über den Platz des Gebäudes hinausragt, zählt voll.
func test_rocket_on_the_roof_does_full_damage() -> void:
	var mill: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	add_child(mill)
	mill.setup("powder_mill", GameData.load_json(GameData.BUILDINGS_PATH)["powder_mill"], Vector3i(0, 0, 0), false, _enemy)
	_enemy.buildings.append(mill)
	assert_float(mill.get_aim_aabb().end.y).is_greater(mill.get_aabb().end.y)
	Explosion.blast(Vector3(1.5, mill.get_aim_aabb().end.y, 1.5), 80.0, ROCKET["explosion"], null, null, _own)
	assert_float(mill.health).is_equal_approx(mill.max_health - 80.0, 0.01)


## "building_factor" bei "explosion": An Gebäuden richtet sie mehr an, an Leuten nicht.
func test_rocket_hits_buildings_harder() -> void:
	var house: Building = _building(_enemy, Vector3i(1, 0, -1))
	var foe: Villager = _unit(_enemy, Vector3(-1.3, 0, 0))
	Explosion.blast(Vector3(0, 0.5, 0), 40.0, ROCKET["explosion"].merged({"building_factor": 2.0}), null, null, _own)
	var one: float = Explosion.damage_at(40.0, 1.0, 4.0, 0.25)
	assert_float(house.max_health - house.health).is_equal_approx(2.0 * one, 0.01)
	assert_float(foe.max_health - foe.health).is_equal_approx(one, 0.01)


## Im Spiel angeschlossen: der Schütze legt an und sein Schuss blitzt, der Schwertkämpfer hält sein Schwert.
func test_soldiers_hold_and_fire_their_weapon() -> void:
	var units: Dictionary = GameData.load_json(GameData.UNITS_PATH)
	var world: CellWorld = CellWorld.new(auto_free(VoxelTerrain.new()))
	var shooter: Villager = _unit(_own, Vector3.ZERO)
	var foe: Villager = _unit(_enemy, Vector3(0, 0, -5))
	shooter.setup(units["pistoleer"], "", world, _own)
	assert_bool(shooter._figure.is_armed()).is_true()
	shooter._foe = foe
	shooter._state = Villager.State.ATTACK
	shooter._physics_process(0.1)
	assert_int(shooter.find_children("*", "MuzzleFlash", true, false).size()).is_equal(1)
	foe.setup(units["swordsman"], "", world, _enemy)
	assert_object(foe._figure._weapon).is_not_null()
	assert_bool(foe._figure.is_armed()).is_false()


## Steht der Gegner hinter ihm, dreht er sich erst um: Sonst flöge das Geschoss aus seinem Rücken.
func test_soldiers_turn_around_before_they_fire() -> void:
	var shooter: Villager = _unit(_own, Vector3.ZERO)
	shooter.setup(GameData.load_json(GameData.UNITS_PATH)["pistoleer"], "", CellWorld.new(auto_free(VoxelTerrain.new())), _own)
	shooter._foe = _unit(_enemy, Vector3(0, 0, 5))
	shooter._state = Villager.State.ATTACK
	var steps: int = 0
	while steps < 60 and not get_children().any(func(child: Node) -> bool: return child is Arrow):
		shooter._physics_process(1.0 / 60.0)
		steps += 1
	assert_int(steps).is_between(2, 12)
	assert_float(absf(rad_to_deg(angle_difference(shooter.rotation.y, PI)))).is_less(31.0)


## Spielfigur mit diesem Gegenstand in der Hand.
func _player_with(item: String) -> Player:
	var player: Player = auto_free(load("res://scenes/player.tscn").instantiate())
	add_child(player)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player._items = GameData.load_json(GameData.ITEMS_PATH)
	player._figure = Figure.create("gatherer", 1.7, Color.WHITE)
	player._body.add_child(player._figure)
	player.inventory = Inventory.new(player._items, 3, 3)
	player.inventory.add(item, 1)
	player._update_held()
	return player


func test_player_holds_the_selected_item() -> void:
	var player: Player = _player_with("pistol")
	assert_object(player._held).is_not_null()
	assert_bool(player._figure.is_armed()).is_true()  # auch von außen gesehen
	player.flash(0.4)
	assert_int(player.find_children("*", "MuzzleFlash", true, false).size()).is_equal(1)


## Der eigene Schuss wird erst ein Stück vor der Waffe sichtbar.
func test_own_shot_appears_in_front_of_the_gun() -> void:
	var shot: Arrow = auto_free(Arrow.fire(self, Vector3.ZERO, Vector3.FORWARD, 1.0, {"range": 30, "projectile_speed": 20.0}, null, null, _own))
	assert_bool(shot.visible).is_false()
	shot._process(0.03)
	assert_bool(shot.visible).is_false()
	shot._process(0.03)
	assert_bool(shot.visible).is_true()


## Ein Hieb: das Werkzeug geht nach vorn zum Fadenkreuz und kommt genau in die Ruhelage zurück; Halten schwingt im Takt.
func test_tool_swings_forward_and_back() -> void:
	var player: Player = _player_with("stone_pickaxe")
	var camera: Node3D = player._hand.get_parent()
	var top := Vector3(0.0, Models.bounds_of(player._held).size.y, 0.0)  # der Kopf der Spitzhacke
	var head: Callable = func() -> Vector3: return camera.to_local(player._held.to_global(top))
	var rest: Vector3 = head.call()
	player.swing()
	var first: Tween = player._swing
	first.custom_step(Player.SWING_SECONDS / 3.0)
	assert_float(head.call().z).is_less(rest.z - 0.1)  # nach vorn
	assert_float(head.call().x).is_less(rest.x - 0.2)  # von rechts zur Bildmitte
	player.swing()
	assert_object(player._swing).is_same(first)  # der laufende Hieb wird nicht abgebrochen
	first.custom_step(Player.SWING_SECONDS)
	assert_vector(head.call()).is_equal_approx(rest, Vector3.ONE * 0.001)
	player.swing()
	assert_object(player._swing).is_not_same(first)
