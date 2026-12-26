extends GdUnitTestSuite
## Wachturm: Er schießt auf den nächsten Angreifer, den er sieht, nie auf Häuser, und sein Wächter braucht einen Platz im Dorf.
## Geschützturm: Er trifft mehrere auf einmal, aber niemanden dicht vor sich, und lässt alles Eigene heil.

const TOWER: Dictionary = {"size": [2, 5, 2], "health": 400.0, "build_time": 15.0, "population": -1, "damage": 5.0, "attack_range": 14.0,
	"attack_cooldown": 2.0, "ranged": {"at": [-0.3, 4.0, 1.2], "projectile_speed": 24.0, "hit_radius": 0.8}}
const SOLDIER: Dictionary = {"health": 40.0, "damage": 4.0, "sight": 12.0}
const FRAME: float = 1.0 / 60.0


## Ebene Erde unter Höhe 0, sonst nur eine Wand (mit leafy aus Laub). Merkt sich, wie oft jemand Ausschau hält und welche Blöcke fehlen.
class WallWorld extends WorldAccess:
	var wall := AABB()
	var leafy: bool = false
	var looks: int = 0
	var dug: Array[Vector3i] = []

	func _init(terrain: VoxelTerrain) -> void:
		super(terrain, null, {}, WorldGenerator.new())

	func raycast(from: Vector3, direction: Vector3, max_distance: float, through_trees: bool = false) -> VoxelRaycastResult:
		looks += 1
		if leafy and through_trees:
			return null
		return VoxelRaycastResult.new() if wall.has_volume() and wall.intersects_segment(from, from + direction * max_distance) != null else null

	func block_at(pos: Vector3i) -> String:
		return "dirt" if is_solid(pos) else ""

	func is_solid(pos: Vector3i) -> bool:
		return pos.y < 0

	func is_loaded(_pos: Vector3i, _radius: int = 2) -> bool:
		return true

	func remove(pos: Vector3i) -> void:
		dug.append(pos)


var _world: WallWorld
var _village: Village
var _enemy: Village


func before_test() -> void:
	_world = WallWorld.new(auto_free(VoxelTerrain.new()))
	_village = Village.new(50)
	_enemy = Village.new(50)
	_village.enemies = [_enemy]


func after_test() -> void:
	_arrows()


func _building(village: Village, id: String, data: Dictionary, corner: Vector3i, as_site: bool = false, turn: int = 0) -> Building:
	var building: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	add_child(building)
	building.setup(id, data, corner, as_site, village, turn)
	village.buildings.append(building)
	return building


func _tower(corner: Vector3i = Vector3i.ZERO, as_site: bool = false, turn: int = 0) -> Building:
	return _building(_village, "watchtower", TOWER, corner, as_site, turn)


func _attacker(at: Vector3, village: Village = _enemy) -> Villager:
	var unit: Villager = auto_free(load("res://scenes/units/villager.tscn").instantiate())
	add_child(unit)
	unit.global_position = at
	unit.setup(SOLDIER, "", null, village)
	village.units.append(unit)
	return unit


## Der Geschützturm aus dem Spiel, seine Mitte steht auf (0,5 | 0,5).
func _cannon(turn: int = 0) -> Building:
	return _building(_village, "cannon_tower", GameData.load_json(GameData.BUILDINGS_PATH)["cannon_tower"], Vector3i(-1, 0, -1), false, turn)


## Lässt den Turm seconds lang Ausschau halten. Jeder Pfeil kommt sofort an. Gibt zurück, von wo sie losflogen.
func _watch(tower: Building, seconds: float, step: float = FRAME) -> Array[Vector3]:
	var starts: Array[Vector3] = []
	for i: int in roundi(seconds / step):
		tower.tick_tower(step, _world)
		starts.append_array(_arrows())
	return starts


## Bringt alle Pfeile ans Ziel und räumt sie weg.
func _arrows() -> Array[Vector3]:
	var starts: Array[Vector3] = []
	for child: Node in get_children():
		if child is Arrow:
			starts.append((child as Arrow).global_position)
			(child as Arrow)._process(9.0)
			child.free()
	return starts


func test_the_tower_hits_the_nearest_attacker_and_no_house() -> void:
	var tower: Building = _tower()
	var house: Building = _building(_enemy, "hut", {"size": [3, 2, 3], "health": 200.0}, Vector3i(3, 0, 0))
	var far: Villager = _attacker(Vector3(12, 0, 1))
	var near: Villager = _attacker(Vector3(-8, 0, 1))
	assert_int(_watch(tower, 4.0).size()).is_equal(2)  # der erste nach höchstens einer halben Sekunde, dann alle zwei
	assert_float(near.health).is_equal(30.0)
	assert_float(far.health).is_equal(40.0)
	near.take_damage(999.0)
	_watch(tower, 2.0)
	assert_float(far.health).is_equal(35.0)
	assert_float(house.health).is_equal(200.0)
	assert_float(tower.health).is_equal(400.0)


func test_the_tower_shoots_neither_through_blocks_nor_out_of_range_nor_as_a_site() -> void:
	var tower: Building = _tower(Vector3i.ZERO, true)
	var near: Villager = _attacker(Vector3(5, 0, 1))
	assert_array(_watch(tower, 5.0)).is_empty()
	tower.add_work(99.0)
	_world.wall = AABB(Vector3(3, 0, -9), Vector3(1, 4, 18))  # ein Hügel vor dem Nächsten, höchstens so hoch wie die Krone
	assert_array(_watch(tower, 5.0)).is_empty()
	var behind: Villager = _attacker(Vector3(-13, 0, 1))
	_watch(tower, 1.0)
	assert_float(near.health).is_equal(40.0)
	assert_float(behind.health).is_equal(35.0)  # den Nächsten sieht er nicht, also nimmt er den, den er sieht
	behind.global_position.x = -14.0
	assert_array(_watch(tower, 5.0)).is_empty()
	near.global_position.x = 2.5  # vor den Hügel gekommen
	_watch(tower, 1.0)
	assert_float(near.health).is_equal(35.0)


## Vorher schlug ein Mann unter einem einzigen Laubblock die ganze Burg ein, und sie schoss nie auf ihn.
func test_leaves_do_not_hide_an_attacker_from_the_tower() -> void:
	_world.wall = AABB(Vector3(-4, 0, -9), Vector3(1, 9, 18))
	_world.leafy = true
	var foe: Villager = _attacker(Vector3(-8, 0, 1))
	_watch(_tower(), 1.0)
	assert_float(foe.health).is_equal(35.0)


## Der Pfeil kommt vom Wächter in der Krone, egal wie der Turm steht. Ein Block vor der Krone macht den Turm nicht blind.
func test_the_arrow_starts_at_the_guard() -> void:
	_attacker(Vector3(-8, 0, 1))
	var starts: Array[Vector3] = [Vector3(0.7, 4.0, 2.2), Vector3(2.2, 4.0, 1.3), Vector3(1.3, 4.0, -0.2), Vector3(-0.2, 4.0, 0.7)]
	for turn: int in 4:
		var tower: Building = _tower(Vector3i.ZERO, false, turn)
		_world.wall = AABB(starts[turn], Vector3.ZERO).grow(0.1)
		assert_vector(_watch(tower, 1.0)[0]).is_equal_approx(starts[turn], Vector3.ONE * 0.001)


## Zwei Türme, im selben Augenblick fertig: Schössen sie im selben Bild, klänge es wie einer. Auch bei wenigen Bildern je Sekunde
## schießt jeder alle zwei Sekunden.
func test_two_towers_never_shoot_at_once() -> void:
	var towers: Array[Building] = [_tower(), _tower(Vector3i(0, 0, 4))]
	var foe: Villager = _attacker(Vector3(-8, 0, 1))
	for step: float in [FRAME, 0.15]:
		var shots: Array[int] = [0, 0]
		for i: int in roundi(60.0 / step):
			foe.health = 40.0
			var fired: Array = towers.map(func(tower: Building) -> int: return _watch(tower, step, step).size())
			assert_int(fired[0] + fired[1]).is_less_equal(1)
			shots[0] += fired[0]
			shots[1] += fired[1]
		assert_array(shots).is_equal([30, 30])


## Ohne Ziel sieht er nur zweimal je Sekunde nach: Sonst kosteten zwölf Türme in einem großen Dorf in jedem Bild Zeit.
func test_an_idle_tower_looks_twice_a_second() -> void:
	var tower: Building = _tower()
	_attacker(Vector3(-8, 0, 1))
	_world.wall = AABB(Vector3(-4, 0, -9), Vector3(1, 9, 18))
	assert_array(_watch(tower, 10.0)).is_empty()
	assert_int(_world.looks).is_equal(20)


## „Wächter“ gilt sofort, auch für Türme, die schon stehen, und für den Gegner genauso. Wer es nicht erforscht hat, schießt wie immer.
func test_guards_make_towers_hit_harder() -> void:
	_enemy.enemies = [_village]
	for side: Array in [[_village, _enemy], [_enemy, _village]]:
		var tower: Building = _building(side[0], "watchtower", TOWER, Vector3i.ZERO)
		var foe: Villager = _attacker(Vector3(-8, 0, 1), side[1])
		(side[0] as Village).research = Research.new(GameData.load_json(GameData.TECHS_PATH), GameData.load_json(GameData.AGES_PATH), {})
		_watch(tower, 1.0)
		assert_float(foe.health).is_equal(35.0)
		(side[0] as Village).research.researched["guards"] = true
		_watch(tower, 2.0)
		assert_float(foe.health).is_equal(27.5)


## Die Burg schießt wie ein Turm, nur weiter und öfter, und braucht dafür keinen Platz im Dorf. Eine zweite geht nicht.
func test_the_castle_guards_the_village_without_taking_a_place() -> void:
	var data: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)["castle"]
	var castle: Building = _building(_village, "castle", data, Vector3i(-3, 0, -2), true)
	var foe: Villager = _attacker(Vector3(15.5, 0, 0))
	foe.health = 100.0
	assert_array(_watch(castle, 3.0)).is_empty()  # die Baustelle noch nicht
	castle.add_work(999.0)
	assert_int(_watch(castle, 8.0).size()).is_equal(10)
	assert_float(foe.health).is_equal(20.0)
	assert_bool(castle.covers(foe)).is_true()
	foe.global_position.x = 17.0
	assert_array(_watch(castle, 3.0)).is_empty()
	assert_int(int(data.get("population", 0))).is_equal(0)
	assert_str(BuildMode.limit_problem("castle", data, _village)).is_equal("Steht schon")


## Der Wächter braucht seinen Platz ab der Baustelle, die Hütte bringt ihren erst, wenn sie steht. Ist das Dorf voll, geht kein Turm.
func test_the_guard_needs_a_place() -> void:
	const HUT: Dictionary = {"size": [3, 2, 3], "build_time": 10.0, "population": 2}
	var village := Village.new(50)
	village.research = Research.new({}, {"stone": {"number": 1, "population": 2}}, {})
	village.units.append(auto_free(Node3D.new()))
	assert_str(BuildMode.limit_problem("watchtower", TOWER, village)).is_empty()
	var tower: Building = _building(village, "watchtower", TOWER, Vector3i.ZERO, true)
	assert_int(village.population_limit()).is_equal(1)
	for problem: String in [BuildMode.limit_problem("watchtower", TOWER, village), village.room_problem()]:
		assert_str(problem).is_equal("Kein Platz (1 von 1) – bau eine Hütte")
	var mode: BuildMode = auto_free(BuildMode.new())  # wer ihn noch im Bau-Modus hat, liest es dort
	mode._village = village
	mode.building_id = "watchtower"
	assert_str(mode._find_problem(TOWER, Vector3i(2, 5, 2))).is_equal("Kein Platz (1 von 1) – bau eine Hütte")
	assert_str(BuildMode.limit_problem("hut", HUT, village)).is_empty()  # die hilft ja
	var hut: Building = _building(village, "hut", HUT, Vector3i(9, 0, 0), true)
	assert_int(village.population_limit()).is_equal(1)
	hut.add_work(99.0)
	assert_int(village.population_limit()).is_equal(3)
	assert_str(BuildMode.limit_problem("watchtower", TOWER, village)).is_empty()
	tower.demolish()
	assert_int(village.population_limit()).is_equal(4)


## Eine Kugel trifft alle Gegner ringsum. Was dem eigenen Dorf gehört, bleibt heil: Leute, Häuser und der Boden, auf dem es steht.
func test_the_cannon_hits_a_crowd_and_harms_nothing_of_its_own() -> void:
	var tower: Building = _cannon()
	var foes: Array = [Vector3(0.5, 0, 12), Vector3(1.7, 0, 12.5), Vector3(-0.8, 0, 13)].map(_attacker)
	var away: Villager = _attacker(Vector3(0.5, 0, 17))
	var friend: Villager = _attacker(Vector3(0.5, 0, 11), _village)
	var hut: Building = _building(_village, "hut", {"size": [3, 2, 3], "health": 200.0}, Vector3i(2, 0, 11))
	assert_int(_watch(tower, 1.0).size()).is_equal(1)
	for foe: Villager in foes:
		assert_float(foe.health).is_less(25.0)
	assert_float(away.health).is_equal(40.0)
	assert_float(friend.health).is_equal(40.0)
	assert_float(hut.health).is_equal(200.0)
	assert_array(_world.dug).is_empty()


## Wer dicht vor ihm steht, ist ihm zu nah: Er nimmt den Nächsten dahinter, und ist dort keiner, wartet er.
func test_the_cannon_leaves_out_whoever_stands_too_close() -> void:
	var tower: Building = _cannon()
	var near: Villager = _attacker(Vector3(0.5, 0, 4.5))
	assert_array(_watch(tower, 5.0)).is_empty()
	var far: Villager = _attacker(Vector3(0.5, 0, 12))
	assert_int(_watch(tower, 1.0).size()).is_equal(1)
	assert_float(near.health).is_equal(40.0)
	assert_float(far.health).is_less(25.0)


## Steht die eigene Burg davor, schießt er lieber auf den, der frei steht, auch wenn er weiter weg ist. Ist sonst keiner da, schießt er trotzdem.
func test_the_cannon_prefers_whoever_is_not_behind_an_own_house() -> void:
	var tower: Building = _cannon()
	_building(_village, "castle", {"size": [6, 5, 5], "health": 2500.0}, Vector3i(-2, 0, 4))
	var behind: Villager = _attacker(Vector3(0.5, 0, 12))
	var open: Villager = _attacker(Vector3(-15, 0, 0.5))
	assert_int(_watch(tower, 3.0).size()).is_equal(1)
	assert_float(behind.health).is_equal(40.0)
	assert_float(open.health).is_less(40.0)
	open.take_damage(999.0)
	_watch(tower, 5.0)
	assert_float(behind.health).is_less(40.0)


## Laufen zwei um den Turm, ist ständig ein anderer der Nächste. Das Rohr bleibt bei dem, zu dem es sich dreht, statt nur hin und her zu schwenken.
func test_the_barrel_keeps_its_target_while_it_turns() -> void:
	var tower: Building = _cannon()
	var pair: Array = [Vector3(12, 0, 0.5), Vector3(-11, 0, 0.5)].map(_attacker)
	var shots: int = 0
	for i: int in 40:
		for k: int in 2:  # wohin es sich dreht, der läuft weiter weg, der andere kommt näher
			(pair[k] as Villager).health = 40.0
			(pair[k] as Villager).global_position.x = (1.0 - 2.0 * k) * (11.0 if (tower._aim > 0.0) == (k == 0) else 10.0)
		shots += _watch(tower, 0.25).size()
	assert_int(shots).is_greater_equal(2)


## Das Rohr dreht sich erst zum Ziel, dann schießt es. Kugel und Mündungsfeuer kommen also immer auf der Seite des Ziels heraus, nie durch den eigenen Turm.
func test_the_barrel_turns_to_the_target_before_it_shoots() -> void:
	for turn: int in 4:
		var tower: Building = _cannon(turn)
		for side: Vector3 in [Vector3.BACK, Vector3.FORWARD, Vector3.RIGHT, Vector3(-1, 0, 0.3).normalized()]:
			var foe: Villager = _attacker(Vector3(0.5, 0, 0.5) + side * 12.0)
			tower._shot_left = 0.0  # sonst hinge es am Rest der letzten Pause, ob er in fünf Sekunden noch schießt
			var start: Vector3 = _watch(tower, 5.0)[0] - Vector3(0.5, 0, 0.5)
			assert_float(rad_to_deg(Vector2(start.x, start.z).angle_to(Vector2(side.x, side.z)))).is_equal_approx(0.0, 6.0)
			assert_float(tower._barrel.global_basis.z.dot(side)).is_greater(0.99)  # vorn am Modell ist +Z …
			assert_float((-tower._muzzle.global_basis.z).dot(side)).is_greater(0.99)  # … das Feuer schlägt nach -Z heraus
			assert_object(tower._muzzle.get_node_or_null(^"Shine")).is_not_null()
			assert_float(foe.health).is_less(40.0)
			foe.take_damage(999.0)


## Seine Besatzung braucht zwei Plätze.
func test_the_cannon_needs_two_places() -> void:
	var data: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)["cannon_tower"]
	_village.research = Research.new({}, {"stone": {"number": 1, "population": 3}}, {})
	_village.units.append(auto_free(Node3D.new()))
	assert_str(BuildMode.limit_problem("cannon_tower", data, _village)).is_empty()
	_village.units.append(auto_free(Node3D.new()))
	assert_str(BuildMode.limit_problem("cannon_tower", data, _village)).is_equal("Kein Platz (2 von 3) – bau eine Hütte")
	_cannon()
	assert_int(_village.population_limit()).is_equal(1)
