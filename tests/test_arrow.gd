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


## Ebener Boden bei y = 0, darauf eine Mauer: vier hoch, zwei dick (z = 0 und 1).
class Rampart extends WallWorld:
	func is_solid(pos: Vector3i) -> bool:
		return pos.y < (4 if pos.z in [0, 1] else 0)

	func raycast(from: Vector3, direction: Vector3, max_distance: float, _through_trees: bool = false) -> VoxelRaycastResult:
		for i: int in ceili(max_distance * 20.0):
			if is_solid(Vector3i((from + direction * i / 20.0).floor())):
				return VoxelRaycastResult.new()
		return null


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


## Dicht vor der Kamera ist ein fremdes Geschoss unsichtbar: Nachts füllte es für ein Bild den halben Schirm. Treffen kann es trotzdem.
func test_a_shot_vanishes_right_before_the_eye() -> void:
	var camera: Camera3D = auto_free(Camera3D.new())
	add_child(camera)
	camera.make_current()
	camera.global_position = Vector3(10, 0.85, 0)
	var target: Villager = _unit(Village.new(5), TARGET, Vector3(10, 0, 0))
	var arrow: Arrow = Arrow.shoot(self, Vector3(0, 0.85, 0), target, 6.0, ARCHER["ranged"], null)
	arrow._process(0.25)
	assert_bool(arrow.visible).is_true()
	arrow._process(0.2)
	assert_bool(arrow.visible).is_false()
	arrow._process(0.1)
	assert_float(target.health).is_equal(20.0)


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


## Von einer Mauer springt er nicht hinunter: Er tritt an den Rand und beugt sich darüber. Steht dort schon jemand, wartet er. Nur wen von
## oben keiner treffen kann, zu dem muss er hinab.
func test_an_archer_stays_on_the_wall() -> void:
	var world := Rampart.new(auto_free(VoxelTerrain.new()))
	var village := Village.new(5)
	var enemy := Village.new(5)
	village.enemies = [enemy]
	var target: Villager = _unit(enemy, TARGET, Vector3(6.5, 0, 2.5))  # am Fuß der Mauer, ein Stück weiter
	var archer: Villager = _unit(village, ARCHER, Vector3(0.5, 4, 0.5), world)
	archer.order_attack(target)
	archer._physics_process(0.1)
	assert_bool(archer._sight_blocked).is_true()
	assert_bool(archer._stays_up).is_true()
	assert_vector(archer._spot).is_equal(Vector3(0.5, 4, 1.5))
	for x: int in 5:
		_unit(village, FIGHTER, Vector3(x - 1.5, 4, 1.5), world)  # der Rand ist voll
	archer._physics_process(Villager.SCAN_SECONDS)
	assert_bool(archer._stays_up).is_true()
	assert_object(archer._spot).is_null()
	archer.global_position = Vector3(0.5, 4, 1.5)
	archer._physics_process(Villager.SCAN_SECONDS)
	assert_bool(archer._sight_blocked).is_false()
	target.global_position = Vector3(0.5, 0, 1.0)  # er steckt in einem Loch in der Mauer
	archer._physics_process(Villager.SCAN_SECONDS)
	assert_bool(archer._sight_blocked).is_true()
	assert_bool(archer._stays_up).is_false()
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


## Läuft jemand weg, den er von selbst angriff, kehrt er nach zwei Sichtweiten um. Derselbe lockt ihn nicht gleich noch einmal, außer er trifft
## ihn. Auch nach einem Sieg geht er auf seinen Platz zurück: Sonst zögen ihn fünf nacheinander Stück für Stück davon.
func test_a_guard_does_not_chase_across_the_whole_land() -> void:
	var village := Village.new(5)
	var enemy := Village.new(5)
	village.enemies = [enemy]
	var guard: Villager = _unit(village, FIGHTER, Vector3(2, 0, 0), WallWorld.new(auto_free(VoxelTerrain.new())))
	var runaway: Villager = _unit(enemy, ARCHER, Vector3(12, 0, 0))
	guard._look_out()
	_run_to(guard, runaway, Vector3(25, 0, 0))
	assert_object(guard.foe()).is_same(runaway)
	_run_to(guard, runaway, Vector3(27, 0, 0))
	assert_object(guard.foe()).is_null()
	assert_vector(guard._goal).is_equal(Vector3(2, 0, 0))
	guard._look_out()
	assert_object(guard.foe()).is_null()
	guard.global_position.x = 20.0
	guard.take_damage(1.0, runaway)
	assert_object(guard.foe()).is_same(runaway)
	runaway.take_damage(999.0)
	guard._physics_process(0.01)
	assert_vector(guard._goal).is_equal(Vector3(2, 0, 0))
	assert_bool(guard.is_idle()).is_false()
	var next: Villager = _unit(enemy, ARCHER, Vector3(25, 0, 0))
	guard._look_out()
	assert_object(guard.foe()).is_same(next)  # auf dem Rückweg hält er Ausschau, die Grenze zählt weiter von seinem Platz
	_run_to(guard, next, Vector3(27, 0, 0))
	assert_object(guard.foe()).is_null()
	guard.global_position = Vector3(2.2, 0, 0)
	guard._physics_process(0.01)
	assert_bool(guard.is_idle()).is_true()
	village.enemies.clear()


## Beide laufen nach x, der Flüchtende ein Stück voraus. Dann denkt der Verfolger.
func _run_to(soldier: Villager, runaway: Villager, to: Vector3) -> void:
	soldier.global_position = to
	runaway.global_position = to + Vector3(5, 0, 0)
	soldier._physics_process(0.01)


## Wer vorrückt, folgt, baut oder ein Haus angreift, läuft genauso wenig hinterher und macht danach dort weiter. Schickt ihn der Spieler auf
## jemanden, gibt es keine Grenze.
func test_whoever_lets_go_carries_on_with_his_task() -> void:
	var village := Village.new(5)
	var enemy := Village.new(5)
	village.enemies = [enemy]
	var world := WallWorld.new(auto_free(VoxelTerrain.new()))
	var runaway: Villager = _unit(enemy, ARCHER, Vector3(8, 0, 0))
	var lured := func(order: Callable) -> Villager:  # schickt einen los, lockt ihn fort, bis er umkehrt, und sieht nach, ob derselbe noch einmal lockt
		runaway.global_position = Vector3(8, 0, 0)
		var soldier: Villager = _unit(village, FIGHTER, Vector3.ZERO, world)
		order.call(soldier)
		if soldier.building_site() == null:
			soldier._look_out()
		else:
			soldier.take_damage(1.0, runaway)  # wer baut, hält keine Ausschau
		assert_object(soldier.foe()).is_same(runaway)
		_run_to(soldier, runaway, Vector3(23, 0, 0))
		assert_object(soldier.foe()).is_same(runaway)
		_run_to(soldier, runaway, Vector3(25, 0, 0))
		assert_object(soldier.foe()).is_not_same(runaway)
		soldier._look_out()
		assert_object(soldier.foe()).is_not_same(runaway)
		return soldier
	var ahead := Vector3(0, 0, 9)
	assert_vector(lured.call(func(soldier: Villager) -> void: soldier.order_advance(ahead))._goal).is_equal(ahead)
	assert_bool(lured.call(func(soldier: Villager) -> void: soldier.order_follow(auto_free(Node3D.new()))).is_following()).is_true()
	var hut: Building = _hut(enemy, Vector3i(1, 0, 2))
	assert_object(lured.call(func(soldier: Villager) -> void: soldier.order_attack(hut)).foe()).is_same(hut)
	enemy.buildings.clear()
	var site: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	add_child(site)
	site.setup("hut", {"size": [3, 3, 3], "health": 200.0, "build_time": 5.0}, Vector3i(1, 0, -4), true, village)
	var builder: Villager = lured.call(func(soldier: Villager) -> void: soldier.order_build(site))
	assert_object(builder.building_site()).is_same(site)
	assert_vector(builder._goal).is_equal(site.get_aabb().get_center())
	builder.order_attack(runaway)
	_run_to(builder, runaway, Vector3(200, 0, 0))
	assert_object(builder.foe()).is_same(runaway)
	var scout: Villager = _unit(village, FIGHTER, Vector3.ZERO, world)  # flieht jemand in seine Richtung, geht er ohnehin dorthin
	scout.order_advance(Vector3(90, 0, 0))
	runaway.global_position = Vector3(8, 0, 0)
	for x: float in range(0, 60, 5):
		scout._look_out()
		_run_to(scout, runaway, Vector3(x, 0, 0))
	assert_object(scout.foe()).is_same(runaway)
	village.enemies.clear()


## Wer nicht zu seinem Gegner kommt (z. B. oben auf einer Mauer), behält ihn nur, solange er ihn sieht. Sonst wartete er auf ihn, während andere
## neben ihm angreifen. Ein Befehl gilt weiter.
func test_whoever_is_stuck_forgets_a_foe_out_of_sight() -> void:
	var village := Village.new(5)
	var enemy := Village.new(5)
	village.enemies = [enemy]
	var guard: Villager = _unit(village, FIGHTER, Vector3.ZERO, WallWorld.new(auto_free(VoxelTerrain.new())))
	var runaway: Villager = _unit(enemy, ARCHER, Vector3(8, 0, 0))
	guard._look_out()
	guard._give_up()
	assert_object(guard.foe()).is_same(runaway)
	runaway.global_position.x = 20.0
	guard._give_up()
	assert_object(guard.foe()).is_null()
	guard.order_attack(runaway)
	guard._give_up()
	assert_object(guard.foe()).is_same(runaway)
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


## Zwischen zwei Schlägen steht ein Kämpfer mit erhobener Waffe da. Er holt erst kurz vor dem nächsten aus: Jeder Hieb, den man sieht, trifft auch.
func test_a_fighter_stands_ready_between_two_blows() -> void:
	var village := Village.new(5)
	var enemy := Village.new(5)
	village.enemies = [enemy]
	var hut: Building = _hut(enemy, Vector3i(1, 0, -1))
	var fighter: Villager = _unit(village, FIGHTER.merged({"model": "swordsman"}), Vector3.ZERO, WallWorld.new(auto_free(VoxelTerrain.new())))
	fighter._gravity = 0.0  # hier gibt es keinen Boden
	fighter.rotation.y = -PI / 2.0  # schaut schon hin
	fighter._heading = fighter.rotation.y
	fighter.order_attack(hut)
	var seen: Array[String] = []
	for i: int in 65:  # zwei Schläge, einer je Sekunde
		fighter._physics_process(0.02)
		if seen.is_empty() or seen.back() != fighter._figure._shown:
			seen.append(fighter._figure._shown)
	assert_array(seen).is_equal([Figure.STRIKE, "guard", Figure.STRIKE, "guard"] as Array[String])
	assert_float(hut.health).is_equal(192.0)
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
