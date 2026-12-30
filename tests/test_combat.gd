extends GdUnitTestSuite
## Kampf-Grundlagen: Schadensregel, Lebenspunkte, Tod von Einheiten und Gebäuden, Verlust beim Tod der Figur.

const ITEMS: Dictionary = {
	"wood": {"stack_size": 64}, "stone": {"stack_size": 64},
	"sword": {"stack_size": 1, "equipment": {"slot": "weapon"}}, "armor": {"stack_size": 1, "equipment": {"slot": "armor"}},
}


func _unit(village: Village, data: Dictionary = {"health": 25.0}) -> Villager:
	var unit: Villager = auto_free(load("res://scenes/units/villager.tscn").instantiate())
	add_child(unit)
	unit.setup(data, "", null, village)
	village.units.append(unit)
	return unit


func _building(village: Village, id: String, corner: Vector3i, as_site: bool = false) -> Building:
	var building: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	add_child(building)
	building.setup(id, GameData.load_json(GameData.BUILDINGS_PATH)[id], corner, as_site, village)
	village.buildings.append(building)
	return building


func test_damage_after_armor() -> void:
	assert_float(Combat.damage_after_armor(7.0, 2.0)).is_equal(5.0)
	assert_float(Combat.damage_after_armor(4.0, 4.0)).is_equal(1.0)  # jeder Treffer zählt mindestens 1
	assert_float(Combat.damage_after_armor(2.0, 9.0)).is_equal(1.0)
	assert_float(Combat.damage_after_armor(4.0, 0.0, 0.5)).is_equal(2.0)  # halb aufgeladener Schlag: halber Schaden
	assert_float(Combat.damage_after_armor(4.0, 3.0, 0.5)).is_equal(0.5)  # die Rüstung zählt zuerst, dann die Aufladung
	assert_float(Combat.damage_after_armor(2.0, 9.0, 0.1)).is_equal(0.1)  # auch der Mindest-Treffer wird nicht voll gewertet
	assert_float(Combat.damage_after_armor(0.0, 0.0)).is_equal(0.0)  # wer keinen Schaden macht (Sammler), macht auch nicht 1


func test_unit_loses_health_and_dies() -> void:
	var village := Village.new(5)
	var unit: Villager = _unit(village)
	var deaths: Array[int] = [0]
	unit.died.connect(func() -> void: deaths[0] += 1)
	unit.take_damage(10.0)
	assert_float(unit.health).is_equal(15.0)
	assert_bool(unit._health_bar.visible).is_true()  # Balken erst nach dem ersten Treffer
	assert_array(village.units).contains_exactly([unit])
	unit.take_damage(15.0)
	assert_array(village.units).is_empty()  # sofort ausgetragen, nicht erst am Bildende
	assert_bool(unit.is_queued_for_deletion()).is_true()
	unit.take_damage(5.0)  # Treffer auf einen schon Besiegten zählt nicht doppelt
	assert_int(deaths[0]).is_equal(1)


## Gegner erkennt man auch ohne Farbe: Über ihnen steht immer ein Dreieck in der Farbe ihres Volks, der Balken dazu kommt erst mit dem ersten
## Treffer. Über eigenen Leuten und über Häusern ist nichts, solange sie heil sind.
func test_unhurt_only_foes_wear_a_mark() -> void:
	for foe: bool in [true, false]:
		var village := Village.new(5)
		village.is_foe = foe
		village.tint = Color.YELLOW
		var unit: Villager = _unit(village)
		for target: Node3D in [unit, _building(village, "hut", Vector3i.ZERO)]:
			assert_bool(target._health_bar.visible).is_equal(foe and target == unit)
			assert_that(target._health_bar.get_instance_shader_parameter("foe_color")).is_equal(Color.YELLOW if foe else null)
			target.take_damage(5.0)
			target.heal(5.0)
			assert_bool(target._health_bar.visible).is_equal(foe and target == unit)
			target.take_damage(5.0)
			assert_bool(target._health_bar.visible).is_true()


func test_unit_armor_reduces_damage() -> void:
	var unit: Villager = _unit(Village.new(5), {"health": 60.0, "armor": 3.0})
	unit.take_damage(7.0)
	assert_float(unit.health).is_equal(56.0)
	unit.take_damage(2.0)
	assert_float(unit.health).is_equal(55.0)


func test_destroyed_building_no_longer_counts() -> void:
	var village := Village.new(50)
	village.research = Research.new({}, {"stone": {"number": 1, "population": 2}}, {})
	var storehouse: Building = _building(village, "storehouse", Vector3i.ZERO)
	var second: Building = _building(village, "storehouse", Vector3i(10, 0, 0))
	var hut: Building = _building(village, "hut", Vector3i(20, 0, 0))
	village.main_building = storehouse
	var with_hut: int = village.population_limit()
	assert_float(hut.health).is_equal(float(hut.data["health"]))
	hut.take_damage(hut.max_health - 1.0)
	assert_array(village.buildings).contains([hut])  # 1 Leben übrig
	assert_bool(hut._health_bar.visible).is_true()
	hut.take_damage(1.0)
	assert_array(village.buildings).contains_exactly([storehouse, second])
	assert_int(village.population_limit()).is_equal(with_hut - int(hut.data["population"]))
	assert_bool(hut.is_queued_for_deletion()).is_true()
	storehouse.take_damage(9999.0)
	assert_object(village.main_building).is_same(second)  # das nächste Lager rückt nach
	second.take_damage(9999.0)
	assert_object(village.main_building).is_null()
	assert_array(village.buildings).is_empty()


func test_site_can_be_destroyed_and_is_no_main_building() -> void:
	var village := Village.new(5)
	var main: Building = _building(village, "storehouse", Vector3i.ZERO)
	var site: Building = _building(village, "storehouse", Vector3i(10, 0, 0), true)
	village.main_building = main
	main.take_damage(9999.0)
	assert_object(village.main_building).is_null()  # eine Baustelle ist noch kein Lager
	site.take_damage(9999.0)
	assert_array(village.buildings).is_empty()


func test_pick_nearest_target_on_ray() -> void:
	var village := Village.new(5)
	var near: Villager = _unit(village)
	near.global_position = Vector3(5.0, 0.0, 0.0)
	var far: Building = _building(village, "storehouse", Vector3i(9, 0, -1))
	var villages: Array[Village] = [village]
	var targets: Array[Node3D] = Combat.targets_of(villages)
	assert_array(targets).contains_exactly([near, far])
	var from := Vector3(0.0, 1.0, 0.0)
	assert_object(Combat.pick(targets, from, Vector3.RIGHT, 20.0)).is_same(near)
	assert_object(Combat.pick(targets, from, Vector3.RIGHT, 3.0)).is_null()  # außer Reichweite
	assert_object(Combat.pick(targets, from, Vector3.LEFT, 20.0)).is_null()
	near.global_position = Vector3(5.0, 0.0, 3.0)  # zur Seite getreten: jetzt trifft der Strahl das Gebäude
	assert_object(Combat.pick(targets, from, Vector3.RIGHT, 20.0)).is_same(far)
	assert_float(Combat.ray_distance(far, from, Vector3.RIGHT)).is_equal(9.0)


func test_player_death_keeps_only_equipment() -> void:
	var inventory := Inventory.new(ITEMS, 3, 3)
	inventory.add("wood", 70)
	inventory.add("sword", 1)
	inventory.add("stone", 5)
	inventory.add("armor", 1)
	inventory.swap_armor(inventory._slots.find({"item": "armor", "count": 1}))
	inventory.add("armor", 1)
	inventory.grid[0] = {"item": "wood", "count": 2}  # auch was im Raster und am Mauszeiger liegt, geht verloren
	inventory.grid[1] = {"item": "sword", "count": 1}
	inventory.hand = {"item": "stone", "count": 1}
	inventory.drop_resources()
	assert_array(inventory.grid_items().slice(0, 2)).is_equal(["", "sword"])
	assert_dict(inventory.hand).is_empty()
	assert_int(inventory.count("wood")).is_equal(0)
	assert_int(inventory.count("stone")).is_equal(0)
	assert_int(inventory.count("sword")).is_equal(1)
	assert_int(inventory.count("armor")).is_equal(1)  # die zweite Rüstung im Rucksack
	assert_str(String(inventory.armor.get("item", ""))).is_equal("armor")  # die getragene bleibt


func test_regeneration_starts_after_delay() -> void:
	assert_float(Player.regenerated(50.0, 100.0, 3.0, 8.0, 1.0, 0.5)).is_equal(50.0)  # Treffer ist erst 3 s her
	assert_float(Player.regenerated(50.0, 100.0, 8.0, 8.0, 1.0, 0.5)).is_equal(50.5)
	assert_float(Player.regenerated(99.8, 100.0, 20.0, 8.0, 1.0, 0.5)).is_equal(100.0)  # nie über das Höchstmaß


## Die Figur (leader) ist für Gegner ein Ziel, außer kurz nach ihrem Tod.
class Leader extends Node3D:
	var health: float = 100.0
	var untargetable: bool = false

	func get_body_aabb() -> AABB:
		return AABB(global_position, Vector3(0.6, 1.8, 0.6))


func test_leader_is_a_target_unless_protected() -> void:
	var village := Village.new(5)
	var leader: Leader = auto_free(Leader.new())
	add_child(leader)
	village.leader = leader
	var unit: Villager = _unit(village)
	assert_array(Combat.targets_of([village])).contains_exactly([unit, leader])
	assert_array(Combat.targets_of([village], false)).contains_exactly([unit, leader])
	unit.global_position = Vector3(50, 0, 0)
	assert_object(Combat.nearest(Combat.targets_of([village]), Vector3(1, 0, 0), 10.0)).is_same(leader)
	leader.untargetable = true  # gerade besiegt: Angreifer lassen ab
	assert_bool(Combat.is_alive(leader)).is_false()
	assert_object(Combat.nearest(Combat.targets_of([village]), Vector3(1, 0, 0), 10.0)).is_null()
	assert_bool(Combat.is_alive(unit)).is_true()  # Einheiten kennen den Schutz nicht
	village.leader = null


func test_attack_strength_grows_with_the_pause() -> void:
	assert_float(BlockInteraction.attack_strength(0.0, 0.6, 0.2)).is_equal_approx(0.2, 0.0001)  # sofort wieder: schwach
	assert_float(BlockInteraction.attack_strength(0.3, 0.6, 0.2)).is_equal_approx(0.4, 0.0001)  # halbe Pause: erst ein Viertel des Zuwachses
	assert_float(BlockInteraction.attack_strength(0.6, 0.6, 0.2)).is_equal_approx(1.0, 0.0001)
	assert_float(BlockInteraction.attack_strength(5.0, 0.6, 0.2)).is_equal_approx(1.0, 0.0001)  # mehr als voll gibt es nicht
	assert_float(BlockInteraction.attack_strength(0.0, 0.0, 0.2)).is_equal_approx(1.0, 0.0001)  # ohne Pause in den Daten: immer voll


## Mit den echten Werten: wer schneller klickt als die Pause, macht in derselben Zeit nie mehr Schaden als mit vollen Schlägen.
func test_fast_clicking_never_beats_full_hits() -> void:
	var player: Dictionary = GameData.load_json(GameData.PLAYER_PATH)
	var pause: float = float(player["attack_cooldown"])
	for clicks_per_second: int in [2, 3, 5, 8, 10]:
		var gap: float = 1.0 / clicks_per_second
		if gap >= pause:
			continue
		var per_second: float = BlockInteraction.attack_strength(gap, pause, float(player["attack_min_strength"])) / gap
		assert_float(per_second).override_failure_message("%d Klicks je Sekunde bringen mehr als volle Schläge" % clicks_per_second) \
			.is_less(1.0 / pause)
