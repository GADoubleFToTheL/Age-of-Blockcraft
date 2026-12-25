extends GdUnitTestSuite
## Fernkampf: Pfeil (Flug, Treffer, Ausweichen), Schussbahn und der Bogenschütze.

const ARCHER: Dictionary = {"health": 45.0, "damage": 6.0, "attack_range": 12.0, "attack_cooldown": 1.8, "sight": 14.0,
	"ranged": {"projectile_speed": 20.0, "hit_radius": 0.8}}
const THROWER: Dictionary = {"health": 45.0, "damage": 6.0, "attack_range": 12.0, "attack_cooldown": 1.8, "sight": 14.0, "weapon": "spear",
	"ranged": {"projectile_speed": 20.0, "hit_radius": 0.8, "model": "spear"}}
const FIGHTER: Dictionary = {"health": 40.0, "damage": 4.0, "attack_range": 1.6, "attack_cooldown": 1.0, "sight": 12.0}
const TARGET: Dictionary = {"health": 25.0, "armor": 1.0, "jobs": {"wood": {"method": "trees"}}}


## Welt ohne Gelände; mit wall = true steht überall ein Block in der Schussbahn.
class WallWorld extends WorldAccess:
	var wall: bool = false

	func _init(terrain: VoxelTerrain) -> void:
		super(terrain, null, {}, WorldGenerator.new())

	func has_collision(_pos: Vector3i) -> bool:
		return true

	func block_at(_pos: Vector3i) -> String:
		return ""

	func is_solid(_pos: Vector3i) -> bool:
		return false

	func raycast(_from: Vector3, _direction: Vector3, _max_distance: float, _through_trees: bool = false) -> VoxelRaycastResult:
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
	_hut(village, Vector3i(3, 0, -1))  # Häuser zählen nicht als Hindernis: Müssten Schützen um die eigenen herum, verlören sie ihr Dorf (gemessen)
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


## Einen Werfer halten weder Wände noch Höhe oder Tiefe auf, nur die Entfernung am Boden: Sonst wäre man neben dem Lager des
## Gegners eingemauert, auf einem Turm oder in einer Grube vor dessen Anführer sicher.
func test_thrower_reaches_walled_in_high_and_deep_targets() -> void:
	var world := WallWorld.new(auto_free(VoxelTerrain.new()))
	var village := Village.new(5)
	var enemy := Village.new(5)
	village.enemies = [enemy]
	var target: Villager = _unit(enemy, TARGET, Vector3.ZERO)
	var shots: Callable = func(data: Dictionary, at: Vector3, wall: bool) -> int:
		target.global_position = at
		world.wall = wall
		var unit: Villager = _unit(village, data, Vector3.ZERO, world)
		unit.rotation.y = -PI / 2.0  # schaut schon zum Ziel, sonst dreht er sich erst um
		unit._heading = unit.rotation.y
		unit.order_attack(target)
		unit._physics_process(0.1)
		var arrows: Array[Node] = get_children().filter(func(child: Node) -> bool: return child is Arrow and not child.is_queued_for_deletion())
		arrows.map(func(arrow: Node) -> void: arrow.free())
		return arrows.size()
	assert_int(shots.call(ARCHER, Vector3(8, 0, 0), true)).is_equal(0)
	assert_int(shots.call(THROWER, Vector3(8, 0, 0), true)).is_equal(1)
	for height: float in [30.0, -30.0]:
		assert_int(shots.call(ARCHER, Vector3(8, height, 0), false)).is_equal(0)
		assert_int(shots.call(THROWER, Vector3(8, height, 0), false)).is_equal(1)
	assert_int(shots.call(THROWER, Vector3(14, 0, 0), false)).is_equal(0)  # zu weit weg
	village.enemies.clear()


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


## Läuft jemand weg, den er von selbst angriff, kehrt er nach zwei Sichtweiten um und greift unterwegs nur an, wer ihn trifft.
## Schickt ihn der Spieler, gibt es keine Grenze.
func test_a_guard_does_not_chase_across_the_whole_land() -> void:
	var village := Village.new(5)
	var enemy := Village.new(5)
	village.enemies = [enemy]
	var guard: Villager = _unit(village, FIGHTER, Vector3(2, 0, 0), WallWorld.new(auto_free(VoxelTerrain.new())))
	var runaway: Villager = _unit(enemy, ARCHER, Vector3(12, 0, 0))
	var chase := func(x: float) -> void:
		guard.global_position = Vector3(x, 0, 0)
		runaway.global_position = Vector3(x + 5.0, 0, 0)
		guard._physics_process(0.01)
	guard._look_out()
	chase.call(25.0)
	assert_object(guard.foe()).is_same(runaway)
	chase.call(27.0)
	assert_object(guard.foe()).is_null()
	assert_vector(guard._goal).is_equal(Vector3(2, 0, 0))
	guard._look_out()
	assert_object(guard.foe()).is_null()
	guard.take_damage(1.0, runaway)
	assert_object(guard.foe()).is_same(runaway)
	runaway.take_damage(999.0)
	guard._physics_process(0.01)
	assert_bool(guard.is_idle()).is_true()
	var hut: Building = _hut(enemy, Vector3i(30, 0, 0))  # von einem Haus weggelockt: Er geht dorthin zurück
	var lure: Villager = _unit(enemy, ARCHER, Vector3(36, 0, 0))
	guard.order_attack(hut)
	guard._look_out()
	assert_object(guard.foe()).is_same(lure)
	guard.global_position.x = 60.0
	lure.global_position.x = 66.0
	guard._physics_process(0.01)
	assert_object(guard.foe()).is_same(hut)
	guard.order_attack(lure)
	guard.global_position.x = 200.0
	guard._physics_process(0.01)
	assert_object(guard.foe()).is_same(lure)
	village.enemies.clear()


## Wer ohne Fernwaffe auf ein Haus einschlägt, kommt auch an eines auf einem Sockel heran, aber nicht an jemanden, der dort oben steht.
func test_a_house_on_a_mound_is_within_reach() -> void:
	var village := Village.new(5)
	var enemy := Village.new(5)
	village.enemies = [enemy]
	var world := WallWorld.new(auto_free(VoxelTerrain.new()))
	var hut: Building = _hut(enemy, Vector3i(1, 6, -1))
	var fighter: Villager = _unit(village, FIGHTER, Vector3.ZERO, world)
	fighter.rotation.y = -PI / 2.0  # schaut schon hin
	fighter._heading = fighter.rotation.y
	fighter.order_attack(hut)
	fighter._physics_process(0.01)
	assert_float(hut.health).is_equal(196.0)
	fighter.order_attack(_unit(enemy, ARCHER, Vector3(1, 6, 0)))
	assert_float(fighter._distance_to_foe(Vector3.ZERO, Combat.box_of(fighter.foe()))).is_greater(4.0)
	village.enemies.clear()


## Mit "min_range" (Rakete) schießt er auf niemanden, der näher ist. Er nimmt den nächsten weiter weg, und ist da keiner, wartet er.
## An einem Gebäude darf er auch direkt danebenstehen.
func test_too_close_to_shoot() -> void:
	var village := Village.new(5)
	var enemy := Village.new(5)
	village.enemies = [enemy]
	var shooter: Villager = _unit(village, ARCHER.merged({"min_range": 6.0}), Vector3.ZERO, WallWorld.new(auto_free(VoxelTerrain.new())))
	var arrows := func() -> Array[Node]: return get_children().filter(func(child: Node) -> bool: return child is Arrow)
	var shots := func() -> int:  # erst hindrehen, dann schießen; auf wen, entscheidet er alle SCAN_SECONDS neu
		arrows.call().map(func(arrow: Node) -> void: arrow.free())
		for i: int in 2:
			shooter.global_position = Vector3.ZERO
			shooter._attack_left = 0.0
			shooter._physics_process(Villager.SCAN_SECONDS)
		return arrows.call().size()
	var near: Villager = _unit(enemy, ARCHER, Vector3(4, 0, 0))
	assert_int(shots.call()).is_equal(0)
	assert_bool(shooter.is_idle()).is_true()
	shooter.order_attack(near)  # auch auf Befehl nicht
	assert_int(shots.call()).is_equal(0)
	assert_object(shooter.foe()).is_same(near)
	near.global_position = Vector3(7, 0, 0)  # geht er ein Stück weg, trifft es ihn
	assert_int(shots.call()).is_equal(2)
	near.global_position = Vector3(4, 0, 0)
	var far: Villager = _unit(enemy, ARCHER, Vector3(0, 0, -9))
	assert_int(shots.call()).is_greater_equal(1)
	assert_object(shooter.foe()).is_same(far)
	far.global_position = Vector3(0, 0, -4)
	var hut: Building = _hut(enemy, Vector3i(-4, 0, -1))
	assert_int(shots.call()).is_greater_equal(1)
	assert_object(shooter.foe()).is_same(hut)
	enemy.buildings.erase(hut)
	var camp: Building = _hut(enemy, Vector3i(-40, 0, -1))  # weiter weg, als er sieht: Nach zwei Kämpfern macht er dort weiter
	shooter.order_attack(camp)
	near.global_position = Vector3(8, 0, 0)
	shots.call()
	assert_object(shooter.foe()).is_same(near)
	near.global_position = Vector3(4, 0, 0)
	far.global_position = Vector3(0, 0, -9)
	shots.call()
	assert_object(shooter.foe()).is_same(far)
	near.health = 0.0
	far.health = 0.0
	shots.call()
	assert_object(shooter.foe()).is_same(camp)
	village.enemies.clear()
