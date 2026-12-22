extends GdUnitTestSuite
## Schusswaffen: Auslösen, Streuung, freier Schuss der Figur, Explosion mit Krater, Munition und die Daten dazu.

const TARGET: Dictionary = {"health": 100.0, "jobs": {"wood": {"method": "trees"}}}
const BULLET: Dictionary = {"range": 30, "projectile_speed": 20.0}
const ROCKET: Dictionary = {"range": 30, "projectile_speed": 20.0, "explosion": {"radius": 4.0, "edge_damage": 0.25, "crater": 1.6}}

var _own: Village
var _enemy: Village


## Welt aus einer Liste fester Blöcke; Strahlen treffen darin nichts.
class CellWorld extends WorldAccess:
	var solid: Dictionary = {}

	func _init(terrain: VoxelTerrain) -> void:
		super(terrain, null, {}, null)

	func is_solid(pos: Vector3i) -> bool:
		return solid.has(pos)

	func is_loaded(_pos: Vector3i, _radius: int = 2) -> bool:
		return true

	func remove(pos: Vector3i) -> void:
		solid.erase(pos)

	func raycast(_from: Vector3, _direction: Vector3, _max_distance: float) -> VoxelRaycastResult:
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
		if child is Arrow or child is Explosion:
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
	Explosion.blast(self, Vector3(0.5, 0.0, 0.5), 10.0, ROCKET["explosion"], null, world, _own)
	assert_bool(world.solid.has(Vector3i(0, -1, 0))).is_false()
	assert_bool(world.solid.has(Vector3i(-1, -1, 0))).is_false()
	assert_bool(world.solid.has(Vector3i(1, -1, 0))).is_true()  # trägt das Gebäude
	assert_bool(world.solid.has(Vector3i(0, -3, 0))).is_true()  # tiefer als der Krater
	assert_int(before - world.solid.size()).is_between(3, 12)
	assert_array(Explosion.crater_cells(Vector3.ZERO, 0.0)).is_empty()


func test_ammo_text() -> void:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var inventory := Inventory.new(items, 3, 3)
	assert_str(Hud.ammo_text(inventory, items)).is_empty()
	inventory.add("pistol", 1)
	assert_str(Hud.ammo_text(inventory, items)).is_equal("Kugeln: 0")
	inventory.add("bullets", 34)
	assert_str(Hud.ammo_text(inventory, items)).is_equal("Kugeln: 34")
	inventory.select(1)
	assert_str(Hud.ammo_text(inventory, items)).is_empty()


func test_figure_carries_the_weapon() -> void:
	var figure: Figure = auto_free(Figure.create("character-k", 1.8, Color.WHITE))
	assert_bool(figure.is_armed()).is_false()
	figure.hold("pistol")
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
	research.age = 4
	research.researched["iron_tools"] = true
	for item_id: String in needs:
		assert_bool(WorkPlanner.gatherable(jobs, blocks, research).has(item_id)).override_failure_message("'%s' holt keiner" % item_id).is_true()
