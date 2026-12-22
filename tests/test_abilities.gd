extends GdUnitTestSuite
## Fähigkeiten der Figur (Tasten Q, C, T): Energie, Wartezeit, Umkreis, Wirkungen auf Zeit und die Felder in der Anzeige.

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
		if child is Arrow or child is Explosion or child is AbilityRing:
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
	assert_float(abilities.energy).is_equal(100.0)
	assert_str(abilities.use(2)).is_equal("Schutzsegen: erst im Klassenbaum lernen (K)")
	player.health = 50.0
	assert_str(abilities.use(1)).is_empty()
	assert_float(player.health).is_equal(68.0)
	assert_float(abilities.energy).is_equal(75.0)
	assert_float(abilities.wait_share("healing_ring")).is_equal(1.0)
	abilities.use(1)  # noch nicht wieder bereit: kostet auch nichts
	assert_float(player.health).is_equal(68.0)
	assert_float(abilities.energy).is_equal(75.0)
	abilities.tick(2.5)
	assert_float(abilities.wait_left("healing_ring")).is_equal(2.5)
	assert_float(abilities.wait_share("healing_ring")).is_equal(0.5)
	assert_float(abilities.energy).is_equal(87.5)  # 5 je Sekunde
	abilities.tick(2.5)
	assert_float(abilities.wait_left("healing_ring")).is_equal(0.0)
	abilities.energy = 24.0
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
	assert_float(near.health).is_equal(78.0)
	assert_float(near.mining_duration(2.5)).is_equal_approx(2.0, 0.001)  # arbeitet 25 % schneller
	assert_float(player.stat("move_speed", 5.0)).is_equal_approx(5.75, 0.001)
	assert_float(far.health).is_equal(60.0)
	assert_float(far.mining_duration(2.5)).is_equal(2.5)
	assert_float(foe.health).is_equal(60.0)
	assert_float(foe.mining_duration(2.5)).is_equal(2.5)
	assert_float(hut.health).is_equal(60.0)  # Gebäude erst mit der Großen Heilung
	near.buffs.tick(30.0)
	assert_float(near.mining_duration(2.5)).is_equal(2.5)
	near.take_damage(9999.0)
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


func test_whirl_hits_everyone_around() -> void:
	var player: Player = _player("warrior", false)
	player.hero.researched["whirl"] = true
	var foes: Array[Villager] = []
	for at: Vector3 in [Vector3(3, 0, 0), Vector3(-3, 0, 0), Vector3(0, 0, 3), Vector3(6, 0, 0)]:
		foes.append(_unit(_enemy, at, {"health": 10.0}))
	player.abilities.energy = 25.0
	player.abilities.use(2)  # drei fallen auf einmal: die Liste des Dorfes wird dabei kürzer
	assert_array(_enemy.units).contains_exactly([foes[3]])
	assert_float(player.abilities.energy).is_equal(0.0)  # Energie gibt es nur für Schläge mit der Hand oder Waffe


func test_upgrades_change_abilities() -> void:
	var player: Player = _player("warrior")
	player.health = 40.0
	assert_str(player.abilities.use(1)).is_empty()
	assert_float(player.abilities.energy).is_equal(85.0)  # 25 − 10 (Leichte Beine)
	assert_float(player.stat("move_speed", 5.0)).is_equal_approx(8.5, 0.001)
	player.abilities.use(3)
	assert_float(player.health).is_equal(65.0)  # Weiter Ruf heilt
	var builder: Player = _player("builder")
	var helper: Villager = _unit(_own, Vector3(8, 0, 0))
	builder.abilities.use(1)
	assert_float(helper.mining_duration(3.0)).is_equal(1.5)  # Vorarbeiter: der Arbeitsrausch reicht bis zu den Leuten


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
	assert_that(slots[0]._style.border_color).is_equal(slots[0]._color)
	player.buffs.tick(60.0)
	player.abilities.tick(60.0)
	player.abilities.energy = 20.0
	slots[0]._process(0.0)
	assert_str(slots[0]._seconds.text).is_empty()
	assert_float(slots[0]._icon.modulate.a).is_less(0.5)  # 25 Energie nötig
	assert_that(slots[0]._style.border_color).is_equal(ItemSlot.BORDER_NORMAL)
	for class_id: String in GameData.load_json(GameData.CLASSES_PATH)["classes"]:
		var other: Player = _player(class_id)
		for i: int in 3:
			var slot: AbilitySlot = auto_free(AbilitySlot.new())
			slot.setup(other, i + 1)
			assert_object(slot._icon.texture).override_failure_message("Bild fehlt: %s, Taste %d" % [class_id, i + 1]).is_not_null()
