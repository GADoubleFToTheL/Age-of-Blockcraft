extends GdUnitTestSuite
## Fähigkeiten der Figur (Tasten Q, C, T): Energie, Wartezeit, Umkreis, Wirkungen auf Zeit und die Felder in der Anzeige.

const CellWorld = preload("res://tests/test_firearms.gd").CellWorld
const TARGET: Dictionary = {"health": 100.0, "damage": 5.0, "speed": 4.0, "attack_cooldown": 1.0, "carry_capacity": 10}

var _own: Village
var _enemy: Village


func before_test() -> void:
	_own = Village.new(5)
	_enemy = Village.new(5)
	_own.enemies = [_enemy]
	_enemy.enemies = [_own]


func after_test() -> void:
	_own.enemies.clear()
	_enemy.enemies.clear()
	for child: Node in get_children():
		if child is Arrow or child is AbilityRing or child is ArrowRain:
			child.free()


## Figur mit dieser Klasse und allen Feldern gelernt (all = false: nur die ersten), im Nullpunkt.
func _player(class_id: String, all: bool = true) -> Player:
	var player: Player = auto_free(load("res://scenes/player.tscn").instantiate())
	add_child(player)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE  # die Figur fängt die Maus ein; andere Tests brauchen sie frei
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	player.village = _own
	player._items = items
	player.inventory = Inventory.new(items, 9, 18)
	player.hero = Hero.new(GameData.load_json(GameData.CLASSES_PATH), class_id, items)
	if all:
		for id: String in player.hero.get_techs():
			player.hero.researched[id] = true
	player.max_health = 100.0
	player.health = 100.0
	player._update_held()
	player.abilities.setup(player)
	var act: BlockInteraction = player._interaction
	act.world = CellWorld.new(auto_free(VoxelTerrain.new()), GameData.load_json(GameData.BLOCKS_PATH))
	act._village = _own
	act._items = items
	act._inventory = player.inventory
	return player


func _unit(village: Village, at: Vector3, data: Dictionary = TARGET) -> Villager:
	var unit: Villager = auto_free(load("res://scenes/units/villager.tscn").instantiate())
	add_child(unit)
	unit.global_position = at
	unit.setup(data, "", null, village)
	village.units.append(unit)
	return unit


func _building(village: Village, corner: Vector3i) -> Building:
	var building: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	add_child(building)
	building.setup("hut", {"size": [3, 2, 3], "health": 200.0}, corner, false, village)
	village.buildings.append(building)
	return building


func test_buffs_run_out_and_do_not_add_up() -> void:
	var buffs := Buffs.new()
	var faster: Array = [{"stat": "unit_speed", "op": "mul", "value": 1.5}]
	assert_float(buffs.apply("unit_speed", 4.0)).is_equal(4.0)
	buffs.add("a", faster, 2.0)
	buffs.tick(1.5)
	buffs.add("a", faster, 2.0)  # noch einmal: beginnt neu, wirkt aber nicht doppelt
	buffs.tick(1.0)
	assert_float(buffs.apply("unit_speed", 4.0)).is_equal(6.0)
	assert_float(buffs.apply("damage", 4.0)).is_equal(4.0)
	buffs.add("b", faster, 5.0)
	assert_float(buffs.apply("unit_speed", 4.0)).is_equal(9.0)  # verschiedene wirken zusammen
	buffs.tick(1.0)
	assert_bool(buffs.has("a")).is_false()
	assert_float(buffs.apply("unit_speed", 4.0)).is_equal(6.0)
	buffs.add("c", faster, 0.0)
	buffs.add("d", [], 5.0)
	assert_bool(buffs.has("c") or buffs.has("d")).is_false()


func test_ability_costs_energy_and_has_to_wait() -> void:
	var player: Player = _player("healer", false)
	var abilities: Abilities = player.abilities
	var ring: Dictionary = player.hero.ability("healing_ring")
	assert_float(abilities.energy).is_equal(100.0)
	assert_str(abilities.use(2)).is_equal("Schutzsegen: erst im Klassenbaum lernen ({class_tree})")
	player.health = 50.0
	assert_str(abilities.use(1)).is_empty()
	assert_float(player.health).is_equal(50.0 + ring["heal"])
	assert_float(abilities.energy).is_equal(100.0 - ring["energy"])
	assert_float(abilities.wait_share("healing_ring")).is_equal(1.0)
	abilities.use(1)  # noch nicht wieder bereit: kostet auch nichts
	assert_float(player.health).is_equal(50.0 + ring["heal"])
	assert_float(abilities.energy).is_equal(100.0 - ring["energy"])
	var half: float = ring["cooldown"] / 2.0
	abilities.tick(half)
	assert_float(abilities.wait_left("healing_ring")).is_equal(half)
	assert_float(abilities.wait_share("healing_ring")).is_equal(0.5)
	assert_float(abilities.energy).is_equal(100.0 - ring["energy"] + half * player.hero.base("energy_regen"))
	abilities.tick(half)
	assert_float(abilities.wait_left("healing_ring")).is_equal(0.0)
	abilities.energy = ring["energy"] - 1.0
	assert_str(abilities.use(1)).is_equal("Zu wenig Energie")
	assert_float(abilities.wait_left("healing_ring")).is_equal(0.0)
	abilities.tick(60.0)
	assert_float(abilities.energy).is_equal(100.0)  # mehr als voll geht nicht
	abilities.use(1)
	abilities.refill()  # nach dem Laden
	assert_float(abilities.energy).is_equal(100.0)
	assert_float(abilities.wait_left("healing_ring")).is_equal(0.0)


func test_without_a_class_nothing_happens() -> void:
	var player: Player = _player("")
	for slot: int in [1, 2, 3]:
		assert_str(player.abilities.use(slot)).is_empty()
	assert_float(player.abilities.energy).is_equal(player.abilities.max_energy)
	assert_float(player.stat("damage", 3.0)).is_equal(3.0)


func test_healing_ring_reaches_own_people_only_nearby() -> void:
	var player: Player = _player("healer", false)
	var near: Villager = _unit(_own, Vector3(5, 0, 0))
	var far: Villager = _unit(_own, Vector3(9, 0, 0))
	var foe: Villager = _unit(_enemy, Vector3(0, 0, 3))
	var hut: Building = _building(_own, Vector3i(-4, 0, -1))
	for target: Node3D in [near, far, foe, hut]:
		target.set("health", 60.0)
	player.abilities.use(1)
	assert_float(near.health).is_equal(60.0 + player.hero.ability("healing_ring")["heal"])
	assert_float(near.mining_duration(2.5)).is_equal_approx(2.0, 0.001)  # arbeitet 25 % schneller
	assert_float(near._stat("build_speed", 1.0)).is_equal(1.25)
	assert_float(player.stat("move_speed", 5.0)).is_equal_approx(5.75, 0.001)
	assert_float(far.health).is_equal(60.0)
	assert_float(far.mining_duration(2.5)).is_equal(2.5)
	assert_float(foe.health).is_equal(60.0)
	assert_float(foe.mining_duration(2.5)).is_equal(2.5)
	assert_float(hut.health).is_equal(60.0)  # Gebäude erst mit der Großen Heilung
	near.buffs.tick(30.0)
	assert_float(near.mining_duration(2.5)).is_equal(2.5)
	near.take_damage(near.health + 1.0)
	near.heal(50.0)  # Besiegte stehen nicht wieder auf
	assert_float(near.health).is_less_equal(0.0)


func test_great_healing_repairs_and_blessing_protects() -> void:
	var player: Player = _player("healer")
	var unit: Villager = _unit(_own, Vector3(5, 0, 0), {"health": 100.0, "armor": 1.0, "carry_capacity": 10})
	var hut: Building = _building(_own, Vector3i(8, 0, 0))
	hut.take_damage(190.0)
	assert_int(unit._carry_limit()).is_equal(10)
	player.abilities.use(3)
	assert_float(hut.health).is_equal(160.0)  # 10 + 60 + 90 (Neuer Morgen)
	hut.heal(9999.0)
	assert_float(hut.health).is_equal(200.0)  # nie mehr als neu
	assert_int(unit._carry_limit()).is_equal(15)
	player.abilities.energy = 100.0
	player.abilities.use(2)
	unit.take_damage(10.0)
	assert_float(unit.health).is_equal(93.0)  # 1 Rüstung + 2 Segen
	player.take_damage(10.0)
	assert_float(player.health).is_equal(92.0)
	unit.buffs.tick(20.0)
	unit.take_damage(10.0)
	assert_float(unit.health).is_equal(84.0)


func test_frost_slows_enemies_and_wears_off() -> void:
	var player: Player = _player("mage", false)
	player.hero.researched["frost_ring"] = true
	var foe: Villager = _unit(_enemy, Vector3(4, 0, 0))
	var own: Villager = _unit(_own, Vector3(0, 0, 4))
	var wall: Building = _building(_enemy, Vector3i(-4, 0, 0))  # friert nicht, darf aber nichts durcheinanderbringen
	player.abilities.use(2)
	assert_float(foe._stat("unit_speed", 4.0)).is_equal_approx(1.6, 0.001)
	assert_float(foe._stat("attack_cooldown", 1.0)).is_equal(2.0)
	assert_float(own._stat("unit_speed", 4.0)).is_equal(4.0)
	assert_float(foe.health).is_equal(100.0)
	assert_float(wall.health).is_equal(200.0)
	foe.buffs.tick(4.0)
	assert_float(foe._stat("unit_speed", 4.0)).is_equal(4.0)


## Wer friert, schlägt im Kampf auch nur halb so oft zu.
func test_frozen_enemy_strikes_half_as_often() -> void:
	var player: Player = _player("mage", false)
	var foe: Villager = _unit(_enemy, Vector3(1, 0, 0))
	foe._world = player._interaction.world
	foe._gravity = 0.0
	player.hero.researched["frost_ring"] = true
	player.abilities.use(2)
	foe.order_attack(player)
	for i: int in 30:  # 3 Sekunden: Schläge nach 0 und 2 statt nach 0, 1 und 2
		foe._physics_process(0.1)
	assert_float(player.health).is_equal(90.0)


func test_whirl_hits_everyone_around() -> void:
	var player: Player = _player("warrior", false)
	player.hero.researched["whirl"] = true
	var foes: Array[Villager] = []
	for at: Vector3 in [Vector3(3, 0, 0), Vector3(-3, 0, 0), Vector3(0, 0, 3), Vector3(6, 0, 0)]:
		foes.append(_unit(_enemy, at, {"health": player.hero.ability("whirl")["damage"]}))
	player.abilities.energy = player.hero.ability("whirl")["energy"]
	player.abilities.use(2)  # drei fallen auf einmal: die Liste des Dorfes wird dabei kürzer
	assert_array(_enemy.units).contains_exactly([foes[3]])
	assert_float(player.abilities.energy).is_equal(0.0)  # Energie gibt es nur für Schläge mit der Hand oder Waffe


## Es leuchtet nur auf, wem die Fähigkeit hilft oder schadet: Sonst sähe es aus, als hätte man den Gegner geheilt.
func test_only_who_is_touched_lights_up() -> void:
	for case: Array in [["healer", 1, "healing_ring", [true, false]], ["warrior", 2, "whirl", [false, true]]]:
		var player: Player = _player(case[0], false)
		player.hero.researched[case[2]] = true
		player.abilities.refill()
		var people: Array[Villager] = []
		for village: Village in [_own, _enemy]:
			people.append(_unit(village, Vector3(0, 0, 3), TARGET.merged({"model": "gatherer"})))
		player.abilities.use(case[1])
		assert_array(people.map(func(one: Villager) -> bool: return one._figure._glow != null)).override_failure_message(case[0]).is_equal(case[3])


## Die Geschosse, die gerade fliegen.
func _shots() -> Array[Node]:
	return get_children().filter(func(n: Node) -> bool: return n is Arrow and not n.is_queued_for_deletion())


func _shot() -> Arrow:
	return _shots()[0]


## Die Figur blickt nach -Z, das Auge ist 1,6 Blöcke über dem Boden.
func test_fireball_bursts_on_the_first_enemy() -> void:
	var player: Player = _player("mage", false)
	var foes: Array[Villager] = []
	for at: Vector3 in [Vector3(0, 0, -6), Vector3(1.6, 0, -6), Vector3(5, 0, -6), Vector3(0, 0, -12)]:
		foes.append(_unit(_enemy, at))
	var friend: Villager = _unit(_own, Vector3(-1.5, 0, -6))
	player.inventory.add("iron_sword", 1)  # die Waffe in der Hand macht die Kugel nicht stärker
	assert_str(player.abilities.use(1)).is_empty()
	assert_float(player.abilities.energy).is_equal(80.0)
	_shot()._process(1.0)
	assert_float(foes[0].health).is_equal_approx(92.0, 0.01)
	assert_float(foes[1].health).is_between(92.1, 96.0)  # am Rand noch die Hälfte
	assert_float(foes[2].health).is_equal(100.0)
	assert_float(foes[3].health).is_equal(100.0)
	assert_float(friend.health).is_equal(100.0)
	assert_float(player.health).is_equal(100.0)


## Aus einem Krater kommt in den Rucksack, was die Figur auch von Hand bekäme. Alles andere bleibt stehen.
func test_blast_only_takes_what_the_hand_could_get() -> void:
	var player: Player = _player("builder", false)
	player.hero.researched["blast_charge"] = true
	_own.research = Research.new(GameData.load_json(GameData.TECHS_PATH), GameData.load_json(GameData.AGES_PATH), {})
	var solid: Dictionary = player._interaction.world.solid
	assert_str(player.abilities.use(2)).is_equal("Kein Block in Reichweite")
	assert_float(player.abilities.energy).is_equal(100.0)
	_building(_own, Vector3i(-1, 0, -5))
	assert_str(player.abilities.use(2)).is_equal("Kein Block in Reichweite")  # das eigene Gebäude bleibt heil
	_own.buildings.clear()
	var foe: Villager = _unit(_enemy, Vector3(0, 0, -3.5))
	var cells: Dictionary = {Vector3i(0, -1, -4): "stone", Vector3i(1, -1, -4): "dirt", Vector3i(0, -2, -4): "copper_ore",
		Vector3i(-1, 0, -4): "leaves", Vector3i(0, -4, -4): "dirt"}
	solid.merge(cells)
	assert_str(player.abilities.use(2)).is_empty()
	assert_float(foe.health).is_equal(85.0)
	assert_int(player.inventory.count("dirt")).is_equal(1)
	assert_int(player.inventory.count("stone")).is_equal(0)  # ohne Spitzhacke gibt Stein nichts her
	assert_array(solid.keys()).contains_exactly_in_any_order([Vector3i(0, -1, -4), Vector3i(0, -2, -4), Vector3i(0, -4, -4)])
	assert_float(player.hero.xp).is_equal(0.0)
	assert_float(player.abilities.energy).is_equal(60.0)
	player.inventory.add("bronze_pickaxe", 1)
	player.inventory.select(5)  # irgendwo im Rucksack genügt
	player.abilities.refill()
	player.abilities.use(2)
	assert_int(player.inventory.count("stone")).is_equal(1)
	assert_bool(solid.has(Vector3i(0, -2, -4))).is_true()  # Kupfer erst ab der Bronzezeit
	_own.research.age = 2
	player.inventory.add("dirt", player.inventory.free_space_for("dirt"))
	player.abilities.refill()
	player.abilities.use(2)
	assert_bool(solid.has(Vector3i(0, -2, -4))).is_true()  # Rucksack voll
	player.inventory.remove_from_slot(7, 99)
	player.abilities.refill()
	player.abilities.use(2)
	assert_bool(solid.has(Vector3i(0, -2, -4))).is_false()
	assert_int(player.inventory.count("copper_ore")).is_equal(1)


## Hier trifft das Fadenkreuz immer den Block im Nullpunkt.
class PointedWorld extends CellWorld:
	func raycast(_from: Vector3, _direction: Vector3, _max_distance: float, _through_trees: bool = false) -> VoxelRaycastResult:
		return VoxelRaycastResult.new()


func _pointed_world(player: Player, cells: Dictionary) -> void:
	player._interaction.world = PointedWorld.new(auto_free(VoxelTerrain.new()), GameData.load_json(GameData.BLOCKS_PATH))
	player._interaction.world.solid = cells


## Der Boden unter einem Gebäude bleibt stehen: Zielt man darauf, kostet es nichts, und der Grund steht da.
func test_blast_under_a_building_costs_nothing() -> void:
	var player: Player = _player("builder")
	_pointed_world(player, {Vector3i.ZERO: "dirt"})
	_building(_own, Vector3i(-1, 5, -1))  # weit genug oben, um nicht selbst im Fadenkreuz zu stehen
	assert_str(player.abilities.use(2)).is_equal("Der Boden unter Gebäuden und Bäumen bleibt stehen")
	assert_float(player.abilities.energy).is_equal(100.0)
	_own.buildings.clear()
	assert_str(player.abilities.use(2)).is_empty()
	assert_int(player.inventory.count("dirt")).is_equal(1)


## Pfeilregen auf einen Baum: Die Pfeile fallen durch das Laub, getroffen wird also am Boden darunter.
func test_arrow_rain_lands_on_the_ground() -> void:
	var player: Player = _player("archer")
	_pointed_world(player, {Vector3i.ZERO: "leaves", Vector3i(0, -4, 0): "dirt"})
	assert_str(player.abilities.use(3)).is_empty()
	var rain: Array[Node] = get_children().filter(func(n: Node) -> bool: return n is ArrowRain)
	assert_vector((rain[0] as Node3D).global_position).is_equal(Vector3(0.5, -3.0, 0.5))


## Warum ein Block nicht in den Rucksack kommt, steht im selben Wortlaut da wie beim Abbauen von Hand.
func test_harvest_problem_names_the_reason() -> void:
	var player: Player = _player("builder")
	_own.research = Research.new(GameData.load_json(GameData.TECHS_PATH), GameData.load_json(GameData.AGES_PATH), {})
	var act: BlockInteraction = player._interaction
	(act.world as CellWorld).solid = {Vector3i.ZERO: "stone", Vector3i.UP: "copper_ore", Vector3i.DOWN: "dirt"}
	assert_str(act.harvest_problem(Vector3i.ZERO)).contains("gibt nur mit")
	assert_str(act.harvest_problem(Vector3i.UP)).contains("Ab Bronzezeit")
	assert_str(act.harvest_problem(Vector3i.DOWN)).is_empty()
	player.inventory.add("wood", 9999)
	assert_str(act.harvest_problem(Vector3i.DOWN)).is_equal("Inventar voll")


## Mit Glück gibt ein gewachsener Block doppelt. Ein gesetzter nicht, sonst baute man ihn hin und her und hätte jedes Mal einen mehr.
func test_luck_does_not_multiply_what_is_built() -> void:
	var player: Player = _player("archer")
	player.buffs.add("test", [{"stat": "luck", "op": "add", "value": 1.0}], 100.0)
	var act: BlockInteraction = player._interaction
	var top := Vector3i(0, act.world.generator.get_height(0, 0), 0)
	(act.world as CellWorld).solid = {top: "dirt", top + Vector3i.UP: "dirt", top + Vector3i.DOWN: "thatch"}
	assert_bool(act._is_lucky(top, 1, true)).is_true()
	assert_bool(act._is_lucky(top + Vector3i.UP, 1, true)).is_false()
	assert_bool(act._is_lucky(top + Vector3i.DOWN, 1, true)).is_false()
	var torch: Vector3i = top + Vector3i.RIGHT  # nicht fest, also keine Mauer
	assert_bool(act._is_lucky(torch, 1, true)).is_true()
	for pos: Vector3i in [top, torch]:
		act.world.by_hand[pos] = true  # von der Figur gesetzt
		assert_bool(act._is_lucky(pos, 1, true)).is_false()


## „20 % mehr Schaden“ aus der Forschung des Dorfes gilt auch für die Fähigkeiten, nicht aber für ihre Heilung.
func test_research_of_the_village_makes_abilities_stronger() -> void:
	for case: Array in [["mage", "fireball", "damage", 1.2], ["healer", "healing_ring", "heal", 1.0]]:
		var player: Player = _player(case[0], false)
		_own.research = null
		var before: float = player.hero.ability(case[1])[case[2]]
		_own.research = Research.new(GameData.load_json(GameData.TECHS_PATH), GameData.load_json(GameData.AGES_PATH), {})
		_own.research.researched["warlords"] = true
		assert_float(before).is_greater(0.0)
		assert_float(player.hero.ability(case[1])[case[2]]).is_equal_approx(before * case[3], 0.001)


## Gesteinsglut: Die Feuerkugel holt Blöcke heraus, ohne die Verbesserung bleibt die Welt heil.
func test_molten_rock_breaks_blocks() -> void:
	var player: Player = _player("mage", false)
	var solid: Dictionary = player._interaction.world.solid
	_unit(_enemy, Vector3(0, 0, -6))
	for x: int in range(-3, 4):
		solid[Vector3i(x, 1, -7)] = "dirt"
	player.abilities.use(1)
	_shot()._process(1.0)
	assert_int(solid.size()).is_equal(7)
	player.hero.researched["molten_rock"] = true
	player.abilities.refill()
	player.abilities.use(1)
	_shot()._process(1.0)
	assert_int(solid.size()).is_less(7)
	assert_int(player.inventory.count("dirt")).is_equal(7 - solid.size())


## Treffer mit Bogen oder Schusswaffe geben dem Schützen Energie, die Pfeile seiner Fähigkeiten nicht.
func test_archer_gets_energy_for_hits_with_the_bow() -> void:
	var player: Player = _player("archer", false)
	var foe: Villager = _unit(_enemy, Vector3(0, 0, -6))
	player.inventory.add("bow", 1)
	player.inventory.add("arrow", 2)
	player.abilities.energy = 50.0
	var bow: Dictionary = Equipment.ranged_of(player.inventory.get_selected(), player._items)
	player._interaction._shoot(bow)
	_shot()._process(1.0)
	assert_float(foe.health).is_equal_approx(100.0 - 6.0 * 1.2, 0.01)
	assert_float(player.abilities.energy).is_equal(54.0)
	assert_int(player.inventory.count("arrow")).is_equal(1)
	player.rotation.y = PI  # daneben
	player._place_head()
	player._interaction._charge = 1000.0
	player._interaction._shoot(bow)
	_shot()._process(2.0)
	assert_float(player.abilities.energy).is_equal(54.0)
	player.rotation.y = 0.0
	player._place_head()
	player.hero.researched["arrow_fan"] = true
	player.abilities.use(2)
	for arrow: Node in _shots():
		(arrow as Arrow)._process(1.0)
	assert_float(player.abilities.energy).is_equal(24.0)


func test_arrow_fan_spreads_evenly() -> void:
	var player: Player = _player("archer", false)
	player.hero.researched["arrow_fan"] = true
	var foe: Villager = _unit(_enemy, Vector3(0, 0, -12))
	assert_str(player.abilities.use(2)).is_empty()
	var arrows: Array[Node] = _shots()
	assert_int(arrows.size()).is_equal(5)
	var sides: Array = arrows.map(func(arrow: Node) -> float: return rad_to_deg((-(arrow as Node3D).global_basis.z).signed_angle_to(Vector3.FORWARD, Vector3.UP)))
	sides.sort()
	for i: int in 5:
		assert_float(sides[i]).is_equal_approx((i - 2) * 6.0, 2.0)  # die Mündung liegt etwas neben dem Auge
	for arrow: Node in arrows:
		(arrow as Arrow)._process(1.0)
	assert_float(foe.health).is_equal(92.0)  # nur der mittlere trifft so weit weg
	player.hero.researched["dense_fan"] = true
	player.abilities.refill()
	player.abilities.use(2)
	assert_int(_shots().size()).is_equal(8)
	for arrow: Node in _shots():
		(arrow as Arrow)._process(1.0)
	assert_float(foe.health).is_equal(84.0)  # auch bei acht Pfeilen fliegt einer genau in die Mitte


## An Gebäuden richtet der Fächer nur die Hälfte an: Sonst zerschösse ein Schütze, der ums Lager des Gegners kreist, es in zehn Minuten.
func test_arrow_fan_is_weak_against_buildings() -> void:
	var player: Player = _player("archer", false)
	player.hero.researched["arrow_fan"] = true
	var house: Building = _building(_enemy, Vector3i(-1, 0, -6))
	player.abilities.use(2)
	for arrow: Node in _shots():
		(arrow as Arrow)._process(1.0)
	assert_float(house.health).is_equal(180.0)  # 5 Treffer zu je 4 statt 8


## Im Stehen geht der Satz nach hinten, sonst in Laufrichtung.
func test_leap_covers_its_distance() -> void:
	var player: Player = _player("archer", false)
	player._ground_loaded = true
	player.abilities.use(1)
	for i: int in 40:
		await get_tree().physics_frame
	assert_float(player.global_position.z).is_between(6.7, 7.6)
	assert_float(player.global_position.x).is_equal_approx(0.0, 0.01)
	player.abilities.refill()
	Input.action_press("move_left")
	player.abilities.use(1)
	Input.action_release("move_left")
	assert_float(player._leap.x).is_equal_approx(-7.0 / Player.LEAP_SECONDS, 0.01)
	assert_float(player._leap.z).is_equal_approx(0.0, 0.01)


func test_arrow_rain_hits_everyone_there_wave_by_wave() -> void:
	var player: Player = _player("archer", false)
	player.hero.researched["arrow_rain"] = true
	assert_str(player.abilities.use(3)).is_equal("Zu weit weg")
	assert_float(player.abilities.energy).is_equal(100.0)
	var target: Villager = _unit(_enemy, Vector3(0, 0, -20))
	var beside: Villager = _unit(_enemy, Vector3(3, 0, -20))
	var weak: Villager = _unit(_enemy, Vector3(-2, 0, -20), {"health": 10.0})
	var away: Villager = _unit(_enemy, Vector3(6, 0, -20))
	var friend: Villager = _unit(_own, Vector3(0, 0, -19))
	assert_str(player.abilities.use(3)).is_empty()
	var rain: ArrowRain = get_children().filter(func(n: Node) -> bool: return n is ArrowRain)[0]
	rain._physics_process(0.02)
	assert_float(target.health).is_equal(100.0)  # die ersten Pfeile sind noch in der Luft
	rain._physics_process(0.5)
	assert_float(target.health).is_equal(92.0)
	for i: int in 10:
		if not rain.is_queued_for_deletion():
			rain._physics_process(0.5)
	assert_float(target.health).is_equal(52.0)  # sechs Wellen
	assert_float(beside.health).is_equal(52.0)
	assert_bool(_enemy.units.has(weak)).is_false()
	assert_float(away.health).is_equal(100.0)
	assert_float(friend.health).is_equal(100.0)
	assert_bool(rain.is_queued_for_deletion()).is_true()


func test_upgrades_change_abilities() -> void:
	var player: Player = _player("warrior")
	player.health = 40.0
	var bystander: Villager = _unit(_own, Vector3.ZERO)
	assert_str(player.abilities.use(1)).is_empty()
	assert_bool(bystander.buffs.has(player.hero.ability_on(1))).is_false()  # der Sturmlauf gilt nur der Figur
	assert_float(player.abilities.energy).is_equal(85.0)  # 25 − 10 (Leichte Beine)
	assert_float(player.stat("move_speed", 5.0)).is_equal_approx(8.5, 0.001)
	player.abilities.use(3)
	assert_float(player.health).is_equal(65.0)  # Weiter Ruf heilt
	var builder: Player = _player("builder")
	var helper: Villager = _unit(_own, Vector3(8, 0, 0))
	builder.abilities.use(1)
	assert_float(helper.mining_duration(3.0)).is_equal(1.5)  # Vorbild: der Arbeitsrausch reicht bis zu den Leuten


## Sparsam und Werkzeugpflege entscheiden jedes Mal neu: über viele Schüsse und Schläge nachgezählt.
func test_thrifty_and_tool_care_save_in_the_long_run() -> void:
	seed(7)
	var archer: Player = _player("archer")
	archer.inventory.add("bow", 1)
	archer.inventory.add("arrow", 64)
	for i: int in 50:
		archer._interaction._charge = 1000.0
		archer._interaction._shoot(Equipment.ranged_of(archer.inventory.get_selected(), archer._items))
	assert_int(64 - archer.inventory.count("arrow")).is_between(20, 40)  # im Schnitt 30
	var builder: Player = _player("builder")
	builder.inventory.add("stone_pickaxe", 1)
	for i: int in 50:
		builder._interaction._wear_held()
	assert_int(int(builder.inventory.get_selected()["durability"])).is_between(90, 120)  # 130 − im Schnitt 25


## Felder neben der Schnellleiste: blass ohne Energie, Vorhang und Sekunden in der Wartezeit, leuchtender Rand bei Wirkung.
func test_slot_shows_state() -> void:
	var player: Player = _player("healer", false)
	var slots: Array[AbilitySlot] = []
	for i: int in 3:
		var slot: AbilitySlot = auto_free(AbilitySlot.new())
		slot.setup(player, i + 1)
		add_child(slot)
		slot._process(0.0)
		slots.append(slot)
	assert_float(slots[0]._icon.modulate.a).is_equal(1.0)
	assert_float(slots[1]._icon.modulate.a).is_less(0.5)  # nicht gelernt
	assert_str(slots[0]._key.text + slots[1]._key.text + slots[2]._key.text).is_equal("QCT")
	player.abilities.use(1)
	player.abilities.tick(1.0)
	slots[0]._process(0.0)
	assert_float(slots[0]._wait.value).is_equal_approx(0.8, 0.001)
	assert_str(slots[0]._seconds.text).is_equal("4")
	assert_bool(slots[0]._glow.visible).is_true()  # sie wirkt: Rand in ihrer Farbe
	assert_that(slots[0]._glow.border_color).is_equal(slots[0]._color)
	player.hero.researched["blessing"] = true
	assert_str(player.abilities.use(2)).is_empty()
	player.hero.researched.erase("blessing")  # umgelernt, während sie noch wartet
	slots[1]._process(0.0)
	assert_float(slots[1]._key.modulate.a).is_equal(0.0)  # dort stehen die Sekunden
	assert_str(player.abilities.use(2)).contains("erst im Klassenbaum lernen")
	player.buffs.tick(60.0)
	player.abilities.tick(60.0)
	player.abilities.energy = 20.0
	slots[0]._process(0.0)
	assert_str(slots[0]._seconds.text).is_empty()
	assert_float(slots[0]._icon.modulate.a).is_less(0.5)  # 25 Energie nötig
	assert_bool(slots[0]._glow.visible).is_false()
	for class_id: String in GameData.load_json(GameData.CLASSES_PATH)["classes"]:
		var other: Player = _player(class_id)
		for i: int in 3:
			var slot: AbilitySlot = auto_free(AbilitySlot.new())
			slot.setup(other, i + 1)
			assert_object(slot._icon.texture).override_failure_message("Bild fehlt: %s, Taste %d" % [class_id, i + 1]).is_not_null()


## Nach einer Niederlage steht die Figur vor dem Lager und sieht es an, auch wenn es gedreht ist. Ist die Stelle zugebaut, nimmt sie die nächste.
func test_defeated_player_wakes_in_front_of_the_camp() -> void:
	var player: Player = _player("warrior", false)
	var solid: Dictionary = (player._interaction.world as CellWorld).solid
	for x: int in 24:
		for z: int in 24:
			solid[Vector3i(x, -1, z)] = "dirt"
	var camp: Building = _building(_own, Vector3i(10, 0, 10))
	_own.main_building = camp
	for case: Array in [[0, Vector3(11.5, 0, 16.5)], [1, Vector3(16.5, 0, 11.5)], [2, Vector3(11.5, 0, 6.5)], [3, Vector3(6.5, 0, 11.5)]]:
		camp.setup("hut", camp.data, camp.origin, false, _own, case[0])
		player.rotation.y = 1.0
		player._head.rotation.x = 1.0
		player._die(null)
		assert_vector(player.global_position).is_equal_approx(case[1], Vector3.ONE * 0.01)
		assert_vector(-player._camera.global_basis.z).is_equal_approx((Vector3(11.5, 0, 11.5) - (case[1] as Vector3)).normalized(), Vector3.ONE * 0.01)
	for y: int in 3:
		solid[Vector3i(6, y, 11)] = "stone"
	player._die(null)
	assert_float(player.global_position.distance_to(Vector3(6.5, 0, 11.5))).is_equal_approx(1.0, 0.01)


## Ist rund um das Lager kein Platz, steht sie auf seinem Dach. Liegt dort Laub (Lager unter einem Baum), kommt sie darüber heraus:
## Den Block, in dem der eigene Kopf steckt, könnte man nicht abbauen.
func test_defeated_player_is_never_stuck_in_leaves() -> void:
	var player: Player = _player("warrior", false)
	_own.main_building = _building(_own, Vector3i(10, 0, 10))
	for height: float in [2.1, 5.1]:
		player._die(null)
		player._physics_process(0.0)
		assert_vector(player.global_position).is_equal_approx(Vector3(11.5, height, 11.5), Vector3.ONE * 0.01)
		for y: int in [3, 4]:  # beim Bauen wird nur eine Lage über dem Dach frei, ab der zweiten steht noch die Krone
			(player._interaction.world as CellWorld).solid[Vector3i(11, y, 11)] = "leaves"
