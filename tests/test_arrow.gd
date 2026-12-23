extends GdUnitTestSuite
## Fernkampf: Pfeil (Flug, Treffer, Ausweichen), Schussbahn und der Bogenschütze.

const ARCHER: Dictionary = {"health": 45.0, "damage": 6.0, "attack_range": 12.0, "attack_cooldown": 1.8, "sight": 14.0,
	"ranged": {"projectile_speed": 20.0, "hit_radius": 0.8}}
const THROWER: Dictionary = {"health": 45.0, "damage": 6.0, "attack_range": 12.0, "attack_cooldown": 1.8, "sight": 14.0, "weapon": "spear",
	"ranged": {"projectile_speed": 20.0, "hit_radius": 0.8, "model": "spear"}}
const TARGET: Dictionary = {"health": 25.0, "armor": 1.0, "jobs": {"wood": {"method": "trees"}}}


## Welt ohne Gelände; mit wall = true steht überall ein Block in der Schussbahn.
class WallWorld extends WorldAccess:
	var wall: bool = false

	func _init(terrain: VoxelTerrain) -> void:
		super(terrain, null, {}, null)

	func has_collision(_pos: Vector3i) -> bool:
		return true

	func block_at(_pos: Vector3i) -> String:
		return ""

	func is_solid(_pos: Vector3i) -> bool:
		return false

	func raycast(_from: Vector3, _direction: Vector3, _max_distance: float) -> VoxelRaycastResult:
		return VoxelRaycastResult.new() if wall else null


func _unit(village: Village, data: Dictionary, at: Vector3, world: WorldAccess = null) -> Villager:
	var unit: Villager = auto_free(load("res://scenes/units/villager.tscn").instantiate())
	add_child(unit)
	unit.global_position = at
	unit.setup(data, "", world, village)
	village.units.append(unit)
	return unit


func test_arrow_hits_only_what_is_still_there() -> void:
	var box := AABB(Vector3(10, 0, 0), Vector3(0.6, 1.7, 0.6))
	assert_bool(Arrow.hits(box.get_center(), box, 0.8)).is_true()
	assert_bool(Arrow.hits(box.get_center() + Vector3(1.0, 0, 0), box, 0.8)).is_true()  # knapp daneben zählt noch
	assert_bool(Arrow.hits(box.get_center() + Vector3(3.0, 0, 0), box, 0.8)).is_false()


func test_arrow_flies_then_damages() -> void:
	var target: Villager = _unit(Village.new(5), TARGET, Vector3(10, 0, 0))
	var arrow: Arrow = Arrow.shoot(self, Vector3(0, 0.85, 0), target, 6.0, ARCHER["ranged"], null)
	arrow._process(0.25)  # 5 von 10 Blöcken
	assert_float(target.health).is_equal(25.0)
	assert_float(arrow.global_position.x).is_equal_approx(5.0, 0.01)
	arrow._process(0.3)
	assert_float(target.health).is_equal(20.0)  # 6 Schaden minus 1 Rüstung
	assert_bool(arrow.is_queued_for_deletion()).is_true()


func test_moving_target_dodges_building_does_not() -> void:
	var target: Villager = _unit(Village.new(5), TARGET, Vector3(10, 0, 0))
	var arrow: Arrow = Arrow.shoot(self, Vector3(0, 0.85, 0), target, 6.0, ARCHER["ranged"], null)
	target.global_position = Vector3(10, 0, 4)  # läuft weiter
	arrow._process(1.0)
	assert_float(target.health).is_equal(25.0)
	assert_bool(arrow.is_queued_for_deletion()).is_true()
	var building: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	add_child(building)
	building.setup("hut", {"size": [3, 2, 3], "health": 200.0}, Vector3i(20, 0, 0))
	Arrow.shoot(self, Vector3(0, 1, 0), building, 6.0, ARCHER["ranged"], null)._process(5.0)
	assert_float(building.health).is_equal(194.0)


func test_archer_shoots_only_with_free_line() -> void:
	var world := WallWorld.new(auto_free(VoxelTerrain.new()))
	var village := Village.new(5)
	var enemy := Village.new(5)
	village.enemies = [enemy]
	var target: Villager = _unit(enemy, TARGET, Vector3(8, 0, 0))
	var archer: Villager = _unit(village, ARCHER, Vector3.ZERO, world)
	var arrows := func() -> int: return get_children().filter(func(child: Node) -> bool: return child is Arrow and not child.is_queued_for_deletion()).size()
	assert_bool(Combat.has_sight(world, Vector3.ZERO, Vector3(8, 0, 0))).is_true()
	world.wall = true
	assert_bool(Combat.has_sight(world, Vector3.ZERO, Vector3(8, 0, 0))).is_false()
	archer.order_attack(target)
	archer._physics_process(0.1)
	assert_int(arrows.call()).is_equal(0)  # Block in der Schussbahn: nicht schießen, näher heran
	assert_bool(archer._sight_blocked).is_true()
	archer.global_position = Vector3(-20, 0, 0)  # beim Umgehen aus der Reichweite geraten: verdeckt bleibt verdeckt, sonst kehrte er um
	archer._physics_process(Villager.SCAN_SECONDS)
	assert_bool(archer._sight_blocked).is_true()
	archer.global_position = Vector3.ZERO
	world.wall = false
	archer._physics_process(Villager.SCAN_SECONDS)  # wer verdeckt steht, sieht nur ab und zu nach
	assert_int(arrows.call()).is_equal(1)
	assert_float(target.health).is_equal(25.0)  # der Pfeil ist erst unterwegs
	archer._physics_process(0.5)
	assert_int(arrows.call()).is_equal(1)  # Pause zwischen zwei Schüssen
	village.enemies.clear()
	for child: Node in get_children():
		if child is Arrow:
			child.queue_free()


func _hut(village: Village, corner: Vector3i) -> Building:
	var hut: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	add_child(hut)
	hut.setup("hut", {"size": [3, 3, 3], "health": 200.0}, corner, false, village)
	village.buildings.append(hut)
	return hut


func test_building_stops_a_throw_unless_the_target_stands_above() -> void:
	var village := Village.new(5)
	var enemy := Village.new(5)
	village.enemies = [enemy]
	var target: Villager = _unit(enemy, TARGET, Vector3(8, 0, 0))
	var world := WallWorld.new(auto_free(VoxelTerrain.new()))
	var thrower: Villager = _unit(village, THROWER, Vector3.ZERO, world)
	var arrows := func() -> int: return get_children().filter(func(child: Node) -> bool: return child is Arrow and not child.is_queued_for_deletion()).size()
	_hut(village, Vector3i(3, 0, -1))  # sein eigenes Haus steht zwischen beiden
	thrower.order_attack(target)
	thrower._physics_process(0.1)
	assert_bool(thrower._sight_blocked).is_true()
	assert_int(arrows.call()).is_equal(0)
	thrower.global_position = Vector3.ZERO  # der erste Schritt hat ihn angehoben, dann sähe er sowieso übers Haus
	target.global_position = Vector3(5, 3, 0)  # steht auf dem Dach
	thrower._physics_process(Villager.SCAN_SECONDS)
	assert_int(arrows.call()).is_equal(1)
	target.global_position = Vector3(8, 0, 0)
	var archer: Villager = _unit(village, ARCHER, Vector3.ZERO, world)
	archer.order_attack(target)
	archer._physics_process(0.1)
	assert_int(arrows.call()).is_equal(2)  # Pfeile und Kugeln fliegen am eigenen Haus vorbei: sonst verlören Schützen ihr Dorf
	village.enemies.clear()
	for child: Node in get_children():
		if child is Arrow:
			child.queue_free()


## Aus der Nähe trifft ein Werfer auch durch die Wand, wie Nahkämpfer: Sonst wäre man eingemauert neben seinem Lager sicher.
func test_thrower_reaches_a_walled_in_target() -> void:
	var world := WallWorld.new(auto_free(VoxelTerrain.new()))
	world.wall = true
	var village := Village.new(5)
	var enemy := Village.new(5)
	village.enemies = [enemy]
	var target: Villager = _unit(enemy, TARGET, Vector3(2, 0, 0))
	for data: Dictionary in [ARCHER, THROWER]:
		var unit: Villager = _unit(village, data, Vector3.ZERO, world)
		unit.order_attack(target)
		unit._physics_process(0.1)
		var shots: int = get_children().filter(func(child: Node) -> bool: return child is Arrow and not child.is_queued_for_deletion()).size()
		assert_int(shots).is_equal(1 if data == THROWER else 0)
	village.enemies.clear()
	for child: Node in get_children():
		if child is Arrow:
			child.queue_free()


## Wer ein Gebäude angreift, wendet sich zuerst Kämpfern in Sichtweite zu und macht danach dort weiter.
func test_soldier_at_a_building_fights_back_first() -> void:
	var village := Village.new(5)
	var enemy := Village.new(5)
	village.enemies = [enemy]
	var hut: Building = _hut(enemy, Vector3i(3, 0, 0))
	var soldier: Villager = _unit(village, ARCHER, Vector3.ZERO, WallWorld.new(auto_free(VoxelTerrain.new())))
	soldier.order_attack(hut)
	_unit(enemy, TARGET, Vector3(0, 0, 3))
	soldier._look_out()
	assert_object(soldier.foe()).is_same(hut)  # ein Sammler stört ihn nicht
	soldier._physics_process(0.1)
	assert_bool(soldier._sight_blocked).is_false()  # das Haus, das er angreift, verdeckt sich nicht selbst
	var guard: Villager = _unit(enemy, ARCHER, Vector3(0, 0, 6))
	village.raid.append(soldier)
	soldier._look_out()
	assert_object(soldier.foe()).is_same(hut)  # im Angriff des Gegner-Volks entscheidet AiVillage
	village.raid.clear()
	soldier._look_out()
	assert_object(soldier.foe()).is_same(guard)
	guard.take_damage(999.0)
	soldier._physics_process(0.1)
	assert_object(soldier.foe()).is_same(hut)
	village.enemies.clear()
