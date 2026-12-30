extends GdUnitTestSuite
## Dorfbewohner: Entscheidung an Hindernissen und Baumsuche.


## Kleine Mine: unter y = 0 ist alles Stein, außer was in dug steht.
class Mine extends WorldAccess:
	var dug: Dictionary = {}
	var hole := Vector2i(1000, 1000)  ## von hier bis dort (x) ist der Boden nicht geladen
	var torches: Array[Vector3i] = []

	func _init(terrain: VoxelTerrain) -> void:
		super(terrain, null, {}, WorldGenerator.new())

	func is_solid(pos: Vector3i) -> bool:
		return pos.y < 0 and not dug.has(pos)

	func block_at(pos: Vector3i) -> String:
		return "stone" if is_solid(pos) else ""

	func is_torch(pos: Vector3i) -> bool:
		return pos in torches

	func has_collision(pos: Vector3i) -> bool:
		return pos.x < hole.x or pos.x >= hole.y


## Überall Stämme.
class Grove extends Mine:
	func block_at(_pos: Vector3i) -> String:
		return "log"


func test_step_action() -> void:
	# Eingaben: vorne Fuß, vorne Kopf, vorne darüber, über dem eigenen Kopf
	assert_int(Villager.step_action(false, false, false, false)).is_equal(Villager.Step.NONE)  # frei
	assert_int(Villager.step_action(true, false, false, false)).is_equal(Villager.Step.JUMP)  # Stufe
	assert_int(Villager.step_action(true, true, false, false)).is_equal(Villager.Step.MINE_FRONT_HEAD)  # Wand
	assert_int(Villager.step_action(false, true, false, false)).is_equal(Villager.Step.MINE_FRONT_HEAD)  # Laub auf Kopfhöhe
	assert_int(Villager.step_action(true, false, true, false)).is_equal(Villager.Step.MINE_FRONT_ABOVE)  # Stufe mit Decke
	assert_int(Villager.step_action(true, false, false, true)).is_equal(Villager.Step.MINE_CEILING)  # kein Platz zum Springen


func test_emergency_digging_takes_the_cell_nearest_to_the_goal() -> void:
	var mine := Mine.new(auto_free(VoxelTerrain.new()))
	var goal := AABB(Vector3(9.5, 0, 0.5), Vector3.ZERO)
	var house: Dictionary = {Vector2i(1, 0): Vector2i(0, 2)}  # Gebäude direkt östlich
	var top := Vector3i.ZERO
	assert_that(Villager.dig_cell(top, goal, mine.is_solid, {}, {})).is_equal(Vector3i(1, 0, 0))  # nichts im Weg: geradeaus
	assert_that(Villager.dig_cell(top, goal, mine.is_solid, house, {})).is_equal(Vector3i(0, 0, 1))  # sonst an der Wand entlang
	assert_that(Villager.dig_cell(top, goal, mine.is_solid, house, {Vector3i(0, 0, 1): 1})).is_equal(Vector3i(0, 0, -1))  # dort war er schon
	var deep := Vector3i(0, -5, 0)
	assert_that(Villager.dig_cell(deep, goal, mine.is_solid, {}, {})).is_equal(Vector3i(1, -4, 0))  # im Stein: eine Stufe hinauf
	for y: int in range(-9, -4):
		mine.dug[Vector3i(1, y, 0)] = true
	assert_that(Villager.dig_cell(deep, goal, mine.is_solid, {}, {})).is_equal(Vector3i(0, -4, 1))  # nicht ins Loch hinunter
	var seen: Dictionary = {}
	Villager.dig_cell(deep, goal, mine.is_solid, {}, seen)
	assert_dict(seen).is_equal({deep: 1, Vector3i(0, -4, 1): 1})


## Gräbt wie im Spiel Feld für Feld. Ergebnis: nach so vielen Feldern ist er am Ziel; -1 = er kommt nicht an.
func _dig_route(mine: Mine, from: Vector3i, goal: AABB, blocked: Dictionary) -> int:
	var seen: Dictionary = {}
	for steps: int in 60:
		if Pathfinder.is_arrived(from, goal, 1.0):
			return steps
		var to: Vector3i = Villager.dig_cell(from, goal, mine.is_solid, blocked, seen)
		for cell: Vector3i in [to, to + Vector3i.UP] + ([from + Vector3i.UP * 2] if to.y > from.y else []):
			mine.dug[cell] = true
		from = to
	return -1


func test_emergency_digging_always_gets_out() -> void:
	var mine := Mine.new(auto_free(VoxelTerrain.new()))
	var house := Building.new()
	house.origin = Vector3i.ZERO
	house.size = Vector3i(3, 2, 3)
	var blocked: Dictionary = Building.blocked_columns([house])
	for way: Array in [[Vector3i(-1, 0, 0), Vector3(5.5, 0, 4.5)],  # Ziel schräg hinter dem Haus
			[Vector3i(-1, 0, 1), Vector3(5.5, 0, 1.5)],  # Ziel genau dahinter
			[Vector3i(1, 0, 5), Vector3(1.5, 0, -2.5)]]:
		assert_int(_dig_route(mine, way[0], AABB(way[1], Vector3.ZERO), blocked)).is_between(1, 14)
	# Das Haus selbst ist das Ziel, und er ist tief darunter: Er muss zur Seite hinaus und rundherum nach oben.
	for size: Vector3i in [Vector3i(3, 2, 3), Vector3i(5, 2, 3), Vector3i(5, 2, 5)]:
		house.size = size
		mine.dug.clear()
		assert_int(_dig_route(mine, Vector3i(1, -9, 1), house.get_aabb(), Building.blocked_columns([house]))).is_between(8, 20)
	# Gasse zwischen zwei Häusern, der Boden links und rechts von ihm ist schon weg: Er muss erst ein Stück hinunter und weiter.
	var street: Dictionary = {}
	for x: int in range(-4, 5):
		street[Vector2i(x, 0)] = Vector2i(0, 2)
		street[Vector2i(x, -2)] = Vector2i(0, 2)
		for y: int in range(-5, -2):
			if x != 0 or y > -5:
				mine.dug[Vector3i(x, y, -1)] = true
	assert_int(_dig_route(mine, Vector3i(0, -4, -1), AABB(Vector3.ZERO, Vector3(3, 2, 3)), street)).is_between(4, 40)
	house.free()


func test_goal_inside_a_building_moves_to_its_wall() -> void:
	var house := Building.new()
	house.size = Vector3i(3, 2, 3)
	assert_vector(Building.beside(Vector3(0.4, 1, 1.5), [house])).is_equal(Vector3(-0.5, 1, 1.5))
	assert_vector(Building.beside(Vector3(1.5, 1, 2.8), [house])).is_equal(Vector3(1.5, 1, 3.5))
	assert_vector(Building.beside(Vector3(5, 1, 5), [house])).is_equal(Vector3(5, 1, 5))
	house.free()


## Sammler ohne Weg zum Ziel in dieser Mine.
func _digger(mine: Mine, at: Vector3, goal: Vector3) -> Villager:
	var villager: Villager = auto_free(load("res://scenes/units/villager.tscn").instantiate())
	add_child(villager)
	villager.setup(GameData.load_json(GameData.UNITS_PATH)["gatherer"], "wood", mine, Village.new(5))
	villager.global_position = at
	villager._start_walk(Villager.State.MOVE)
	villager._goal = goal
	return villager


func test_emergency_digging_does_not_return_to_a_dead_end() -> void:
	var mine := Mine.new(auto_free(VoxelTerrain.new()))
	var villager: Villager = _digger(mine, Vector3(0.5, 0, 0.5), Vector3(6.5, -9, 0.5))  # das Ziel liegt tief im Stein
	villager._plan_path()
	assert_bool(villager._path_complete).is_false()
	var nearest: Vector3i = villager._path[-1]
	villager._dig_seen[nearest] = 1  # dort war er schon und kam nicht weiter
	villager._plan_path()
	assert_array(villager._path).is_empty()
	villager._dig_from = Vector3i.ZERO
	villager._plan_path()
	assert_that(villager._dig_from).is_equal(Vector3i.ZERO)  # gleiches Ziel: die angefangene Stufe fertig graben
	villager._goal = Vector3(-6.5, -9, 0.5)
	villager._plan_path()
	assert_that(villager._dig_from).is_null()  # neuer Befehl: sofort neu entscheiden
	villager._dig_seen[nearest] = 1
	villager._goal = Vector3(6.5, 0, 0.5)  # dieses Ziel ist frei: normal laufen, alles vergessen
	villager._plan_path()
	assert_bool(villager._path_complete).is_true()
	assert_array(villager._path).is_not_empty()
	assert_dict(villager._dig_seen).is_empty()


func test_emergency_digging_goes_straight_and_through_the_middle() -> void:
	var mine := Mine.new(auto_free(VoxelTerrain.new()))
	for cell: Vector3i in [Vector3i(0, -5, 0), Vector3i(0, -4, 0), Vector3i(0, -3, 0), Vector3i(-1, -4, -1), Vector3i(-1, -3, -1)]:
		mine.dug[cell] = true  # enger Schacht, nur über Eck liegt eine freie Stufe: da passt er nicht durch
	var villager: Villager = _digger(mine, Vector3(0.3, -5.0, 0.3), Vector3(-13.0, 0.0, -13.2))
	villager._path_planned = true
	villager._path_complete = false  # kein Weg: graben
	villager._replan_left = 10.0
	villager._walk(0.1)
	assert_int(villager._state).is_equal(Villager.State.MINE)  # gräbt geradeaus, statt über Eck auf der Stelle zu springen
	assert_that(villager._mine_cell).is_equal(Vector3i(0, -4, -1))
	mine.dug[Vector3i(0, -4, -1)] = true
	mine.dug[Vector3i(0, -3, -1)] = true
	villager._state = Villager.State.MOVE
	villager.global_position = Vector3(0.04, -5.0, 0.3)  # am Rand stieße er beim Springen an die Decke des Nachbarfelds
	villager._walk(0.1)
	assert_int(villager._state).is_equal(Villager.State.MOVE)
	assert_float(villager.velocity.x).is_greater(0.0)  # erst zur Mitte ...
	assert_float(villager.velocity.z).is_less(0.0)  # ... und dabei auf die Stufe
	villager.global_position = Vector3(0.5, -3.9, -0.4)  # im Sprung schon über der Stufe: erst landen, nicht gleich weitergraben
	villager._walk(0.1)
	assert_int(villager._state).is_equal(Villager.State.MOVE)


## Er gräbt sich frei, ohne einer Fackel den Boden zu nehmen, und kommt trotzdem hinaus: aus dem Schacht, neben dem eine steht, und aus dem Gang,
## über oder hinter dessen Ende eine steht. Nur wenn auf allen Seiten eine steht, nimmt er eine mit, sonst säße er für immer fest.
func test_emergency_digging_spares_torches() -> void:
	for case: Array in [[[Vector3i(1, 0, 0)], 0], [[Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)], 0], [[Vector3i(0, 0, 0)], 3],
			[[Vector3i(1, 0, 0)], 3], [[Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1), Vector3i(-1, 0, 0)], 0]]:  # Fackeln, Länge des Gangs hinter ihm
		var mine := Mine.new(auto_free(VoxelTerrain.new()))
		mine.torches.assign(case[0])
		var deep: int = -3 if case[1] > 0 else -2
		for x: int in range(-case[1], 1):
			mine.dug[Vector3i(x, deep, 0)] = true
			mine.dug[Vector3i(x, deep + 1, 0)] = true
		var villager: Villager = _digger(mine, Vector3(0.5, deep, 0.5), Vector3(9.5, 0, 0.5))
		for i: int in 60:
			if villager.global_position.y > -0.5:
				break
			villager._state = Villager.State.MOVE
			villager._path_planned = true
			villager._path_complete = false  # kein Weg: graben
			villager._replan_left = 10.0
			villager.velocity = Vector3.ZERO
			villager._walk(0.1)
			if villager._state == Villager.State.MINE:
				mine.dug[villager._mine_cell] = true
			else:
				villager.global_position = Vector3(villager._dig_to) + Vector3(0.5, 0.0, 0.5)
				villager._dig_from = null  # gelandet
		assert_float(villager.global_position.y).override_failure_message("sitzt fest: %s" % [case]).is_equal(0.0)
		var fallen: int = mine.torches.filter(func(torch: Vector3i) -> bool: return not mine.is_solid(torch + Vector3i.DOWN)).size()
		assert_int(fallen).override_failure_message("Fackeln weg: %s" % [case]).is_equal(1 if mine.torches.size() == 4 else 0)


## Durch die Figur des Spielers gehen seine Leute hindurch, aber keiner bleibt in ihr stehen, sobald sie steht: Er rückt heraus,
## bei der Arbeit nur so weit, dass er von dort weitermachen kann (sonst liefe er hin und her).
func test_nobody_stays_inside_the_player() -> void:
	var at := Vector3(2.5, 0, 0.5)  # mitten vor der Wand der Baustelle
	var player: Player = _player_at(at - Vector3(0.45, 0, 0))  # ragt ins Feld links: dorthin auszuweichen hilft nicht
	player.rotation.y = PI  # schaut zur Wand
	var villager: Villager = _digger(Mine.new(auto_free(VoxelTerrain.new())), at, at)
	var site: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	site.setup("storehouse", GameData.load_json(GameData.BUILDINGS_PATH)["storehouse"], Vector3i(1, 0, 1), true)
	villager.village.buildings.append(site)
	villager._site = site
	villager._mine_cell = Vector3i(3, -1, 4)
	villager._wait_left = 9.0
	var behind: Vector3 = at + Vector3(0, 0, -1)  # von hier aus reicht er weder ans Gebäude noch an den Block
	var right: Vector3 = at + Vector3(1, 0, 0)
	villager._goal = site.get_aabb().get_center()
	for case: Array in [[Villager.State.IDLE, behind], [Villager.State.WAIT, behind], [Villager.State.MINE, right],
			[Villager.State.BUILD, right], [Villager.State.FLEE, right]]:
		site.progress = 1.0 if case[0] == Villager.State.FLEE else 0.0  # fliehen kann er nur zu einem fertigen Lager
		for figure: String in ["anderes Volk", "läuft hindurch", "steht"]:
			villager.village.leader = null if figure == "anderes Volk" else player
			player.velocity = Vector3(4, 0, 0) if figure == "läuft hindurch" else Vector3.ZERO
			villager._state = case[0]
			villager._room_left = 0.0
			villager._spot = null
			villager.global_position = at
			villager._physics_process(0.01)
			assert_that(villager._spot).override_failure_message("%s, Figur %s" % [Villager.State.keys()[case[0]], figure]) \
				.is_equal(case[1] if figure == "steht" else null)
	player.rotation.y = 0.0  # schaut dorthin, wohin er sonst auswiche: Dort stünde er ihr beim Graben vor der Nase
	villager._state = Villager.State.IDLE
	villager._room_left = 0.0
	villager._spot = null
	villager.global_position = at
	villager._physics_process(0.01)
	assert_that(villager._spot).is_equal(right)


## Zwei auf demselben Fleck gehen auseinander, auch direkt vor den Augen der Figur. Ist rundum jedes Feld besetzt, bleibt eine Lücke dazwischen.
func test_two_on_the_same_spot_part_even_in_plain_view() -> void:
	var flat := Mine.new(auto_free(VoxelTerrain.new()))
	for away: float in [2.0, 6.0, 20.0]:  # so weit vor der Figur
		for crowded: bool in [false, true]:
			var at := Vector3(0.5, 0, 0.5)
			var player: Player = _player_at(at + Vector3(0, 0, away))
			var first: Villager = _digger(flat, at, at)
			var second: Villager = _digger(flat, at, at)
			var village: Village = first.village
			second.village = village
			village.leader = player
			village.units.assign([first, second])
			for x: int in range(-2, 3):
				for z: int in range(-2, 3):
					if crowded and (x != 0 or z != 0):
						var other: Villager = _digger(flat, at + Vector3(x, 0, z), at)
						other.village = village
						village.units.append(other)
			for unit: Villager in [first, second]:
				unit._state = Villager.State.IDLE
				unit._room_left = 0.0
				unit._physics_process(0.01)
			assert_that(first._spot).is_null()
			assert_that(second._spot).override_failure_message("%.0f Blöcke vor der Figur, %s" % [away, "Gedränge" if crowded else "Platz"]).is_not_null()
			for unit: Villager in village.units:
				if unit != second:
					assert_float(unit.global_position.distance_to(second._spot)).is_greater(0.54)
			village.units.clear()


## Steckt die Kamera in einem der eigenen Leute (praktisch nur in der Ich-Sicht), ist er samt Lebensbalken und Ring nicht zu sehen:
## Sein Gesicht füllte das ganze Bild. Von der Schulter oder von der Karte aus verschwindet niemand, ein Gegner nie.
func test_own_people_vanish_only_with_the_camera_inside_them() -> void:
	var at := Vector3(2.5, 0, 0.5)
	var player: Player = _player_at(at + Vector3(0.5, 0, 0))  # die Figur steckt jedes Mal in ihm
	var villager: Villager = _digger(Mine.new(auto_free(VoxelTerrain.new())), at, at)
	villager.set_selected(true)
	villager.take_damage(1.0)
	var camera: Camera3D = auto_free(Camera3D.new())
	add_child(camera)
	camera.make_current()
	for case: Array in [["am Kopf der Figur", Vector3(0.5, 1.6, 0), true, false], ["am Kopf der Figur", Vector3(0.5, 1.6, 0), false, true],
			["einen Schritt weiter", Vector3(0.7, 1.6, 0), true, true], ["hinter der Schulter", Vector3(1.2, 1.6, 4), true, true],
			["über der Karte", Vector3(0, 40, 0), true, true]]:
		villager._state = Villager.State.IDLE
		villager.global_position = at
		villager.village.leader = player if case[2] else null
		camera.global_position = at + case[1]
		villager._physics_process(0.01)
		for part: Node3D in [villager._figure, villager._health_bar, villager.get_node("SelectionRing")]:
			assert_bool(part.is_visible_in_tree()).override_failure_message("Kamera %s: %s" % [case[0], part.name]).is_equal(case[3])


## Niemand dreht sich auf einen Schlag um, auch wer steht und nur jeden sechsten Schritt rechnet.
func test_people_turn_around_smoothly() -> void:
	var at := Vector3(0.5, 0.02, 0.5)
	var villager: Villager = _digger(Mine.new(auto_free(VoxelTerrain.new())), at, at)
	villager.set_physics_process(false)
	villager._state = Villager.State.IDLE
	villager._heading = PI
	for i: int in 12:
		var before: float = villager.rotation.y
		villager._physics_process(1.0 / 60.0)
		assert_float(absf(rad_to_deg(angle_difference(before, villager.rotation.y)))).is_between(1.0, 15.1)
	assert_float(absf(rad_to_deg(angle_difference(villager.rotation.y, PI)))).is_less(1.0)


## Eine Treppe hinunter fällt er Stufe um Stufe gerade nach unten. Dabei schaut er weiter nach vorn, statt sich jedes Mal umzudrehen.
func test_people_keep_looking_ahead_on_stairs() -> void:
	var villager: Villager = _digger(Mine.new(auto_free(VoxelTerrain.new())), Vector3(0.5, 0, 0.5), Vector3(6.5, -3, 0.5))
	villager._plan_path()
	villager._path = [Vector3i(0, -2, 0)]  # genau unter ihm
	villager._path_planned = true
	villager._heading = 1.0
	villager._walk(1.0 / 60.0)
	assert_float(villager._heading).is_equal(1.0)


## Wer steht oder abbaut, rechnet nur jeden sechsten Schritt: Die Zeit zählt trotzdem voll, und einen Befehl befolgt er sofort.
func test_resting_people_think_less_often_but_lose_no_time() -> void:
	var floor_body: StaticBody3D = auto_free(StaticBody3D.new())
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(20, 1, 20)
	shape.position.y = -0.5
	floor_body.add_child(shape)
	add_child(floor_body)
	var at := Vector3(0.5, 0.02, 0.5)
	var villager: Villager = _digger(Mine.new(auto_free(VoxelTerrain.new())), at, at)
	villager.set_physics_process(false)
	await get_tree().physics_frame
	villager.order_stop()
	for i: int in 30:
		villager._physics_process(1.0 / 60.0)
	assert_bool(villager.is_on_floor()).is_true()
	for state: Villager.State in [Villager.State.IDLE, Villager.State.MINE]:
		villager._state = state
		villager._mine_cell = Vector3i(1, -1, 0)
		villager._mine_progress = -1000.0  # wird in dieser Zeit nicht fertig
		villager._attack_left = 100.0
		var changes: int = 0
		for i: int in 60:
			var before: float = villager._attack_left
			villager._physics_process(1.0 / 60.0)
			changes += int(villager._attack_left != before)
		assert_int(changes).is_equal(10)
		assert_float(villager._attack_left).is_equal_approx(99.0, 0.001)
	villager.order_move(Vector3(6.5, 0, 0.5))
	villager._physics_process(1.0 / 60.0)
	assert_float(villager.velocity.x).is_greater(1.0)


## Die Baustelle fällt, während er sich zu ihr durchgräbt und dabei in der Figur steckt: Danach sucht er sich neue Arbeit.
func test_a_site_destroyed_while_digging_to_it_does_no_harm() -> void:
	var at := Vector3(2.5, 0, 0.5)
	var villager: Villager = _digger(Mine.new(auto_free(VoxelTerrain.new())), at, at)
	villager.village.leader = _player_at(at)
	var site: Building = BuildMode.BUILDING_SCENE.instantiate()
	add_child(site)
	site.setup("storehouse", GameData.load_json(GameData.BUILDINGS_PATH)["storehouse"], Vector3i(6, 0, 0), true, villager.village)
	villager.village.buildings.append(site)
	villager.order_build(site)
	villager._begin_mining(Vector3i(3, 1, 0), Villager.State.BUILD)  # diesen Block gibt es schon nicht mehr
	villager.set_physics_process(false)
	site.take_damage(100000.0)
	await await_idle_frame()
	assert_bool(is_instance_valid(site)).is_false()
	villager._room_left = 0.0
	villager._physics_process(0.01)
	villager._physics_process(0.01)
	assert_int(villager._state).is_equal(Villager.State.FIND)


func _player_at(at: Vector3) -> Player:
	var player: Player = auto_free(load("res://scenes/player.tscn").instantiate())
	add_child(player)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE  # die Figur fängt die Maus ein; andere Tests brauchen sie frei
	player.global_position = at
	return player


func _trees_near_origin(g: WorldGenerator) -> Array[Dictionary]:
	var trees: Array[Dictionary] = []
	for cz: int in range(-6, 7):
		for cx: int in range(-6, 7):
			var t: Dictionary = g.tree_in_cell(cx, cz)
			if not t.is_empty():
				t["distance"] = Vector2(t["base"].x + 0.5, t["base"].z + 0.5).length()
				trees.append(t)
	trees.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["distance"] < b["distance"])
	return trees


func test_find_tree_returns_nearest_standing_trunk() -> void:
	var g := WorldGenerator.new()
	var trees: Array[Dictionary] = _trees_near_origin(g)
	assert_int(trees.size()).is_greater(1)
	var all_logs: Callable = func(_pos: Vector3i) -> bool: return true
	assert_that(Villager.find_tree(g, Vector3.ZERO, 48, all_logs, {})).is_equal(trees[0]["base"])


func test_find_tree_skips_felled_and_ignored_trees() -> void:
	var g := WorldGenerator.new()
	var trees: Array[Dictionary] = _trees_near_origin(g)
	var nearest: Vector3i = trees[0]["base"]
	# Vom nächsten Baum stehen nur noch die oberen Stämme: der unterste verbliebene wird gefunden.
	var lower_felled: Callable = func(pos: Vector3i) -> bool: return not (pos.x == nearest.x and pos.z == nearest.z and pos.y < nearest.y + 2)
	assert_that(Villager.find_tree(g, Vector3.ZERO, 48, lower_felled, {})).is_equal(nearest + Vector3i(0, 2, 0))
	# Ganz gefällt: der zweitnächste Baum.
	var felled: Callable = func(pos: Vector3i) -> bool: return not (pos.x == nearest.x and pos.z == nearest.z)
	assert_that(Villager.find_tree(g, Vector3.ZERO, 48, felled, {})).is_equal(trees[1]["base"])
	# Übersprungen (kam nicht hin): ebenfalls der zweitnächste.
	var all_logs: Callable = func(_pos: Vector3i) -> bool: return true
	assert_that(Villager.find_tree(g, Vector3.ZERO, 48, all_logs, {nearest: true})).is_equal(trees[1]["base"])


## Ein Stamm, den die Figur gesetzt hat, gehört zu ihrem Bau. Er bleibt stehen, auch dort, wo früher ein Baum war.
func test_placed_logs_are_no_trees() -> void:
	var grove := Grove.new(auto_free(VoxelTerrain.new()))
	var villager: Villager = _digger(grove, Vector3.ZERO, Vector3.ZERO)
	villager._method = "trees"
	var nearest: Vector3i = villager._find_target()
	for y: int in range(-10, 20):
		grove.by_hand[nearest + Vector3i(0, y, 0)] = true
	var next: Vector3i = villager._find_target()
	assert_that(Vector2i(next.x, next.z)).is_not_equal(Vector2i(nearest.x, nearest.z))


## Weit weg vom Dorf ist der Boden nicht geladen, und wer hinausläuft, bleibt dort stehen, bis die Figur kommt. Bäume und Baustellen
## dort lässt er aus, auch wenn nur der Weg dahin über solchen Boden führt.
func test_nobody_walks_off_the_loaded_ground() -> void:
	var grove := Grove.new(auto_free(VoxelTerrain.new()))
	var villager: Villager = _digger(grove, Vector3.ZERO, Vector3.ZERO)
	villager._method = "trees"
	var nearest: Vector3i = villager._find_target()
	grove.hole = Vector2i(nearest.x, nearest.x + 1)
	assert_int((villager._find_target() as Vector3i).x).is_not_equal(nearest.x)
	villager.village.planner = WorkPlanner.new(GameData.load_json(GameData.WORK_PATH))
	var site: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	site.setup("storehouse", GameData.load_json(GameData.BUILDINGS_PATH)["storehouse"], Vector3i(80, 0, 0), true)
	villager.village.buildings.append(site)
	for hole: Vector2i in [Vector2i(60, 1000), Vector2i(20, 60), Vector2i(1000, 1000)]:
		grove.hole = hole
		villager._site = null
		villager._find_work()
		assert_object(villager._site).override_failure_message("%s" % hole).is_same(site if hole.x == 1000 else null)


func test_find_tree_none_in_range() -> void:
	var g := WorldGenerator.new()
	var no_logs: Callable = func(_pos: Vector3i) -> bool: return false
	assert_that(Villager.find_tree(g, Vector3.ZERO, 48, no_logs, {})).is_null()


func test_quarry_steps_go_one_further_and_one_deeper() -> void:
	var origin := Vector3i(10, 5, 0)
	var direction := Vector3i(1, 0, 0)
	assert_array(Villager.quarry_step_blocks(origin, direction, 1)).is_equal(
		[Vector3i(11, 6, 0), Vector3i(11, 5, 0), Vector3i(11, 4, 0)])
	var seen: Dictionary = {}
	for step: int in range(1, Villager.QUARRY_MAX_STEPS + 1):
		var cells: Array[Vector3i] = Villager.quarry_step_blocks(origin, direction, step)
		assert_int(cells.size()).is_equal(3)
		assert_int(cells[2].y).is_equal(origin.y - step)  # Boden der Stufe
		assert_int(cells[0].x).is_equal(origin.x + step)
		for cell: Vector3i in cells:
			assert_bool(seen.has(cell)).override_failure_message("Block %s doppelt" % cell).is_false()
			seen[cell] = true


## Ein Stollen: Am Fuß der Treppe geht es auf derselben Höhe geradeaus weiter.
func test_a_tunnel_goes_on_level_at_the_foot_of_the_stairs() -> void:
	var at := func(step: int) -> Vector3i: return Villager.quarry_step_blocks(Vector3i(5, 0, 2), Vector3i(1, 0, 0), step, 3)[2]
	assert_array([2, 3, 4, 9].map(at)).is_equal([Vector3i(7, -2, 2), Vector3i(8, -3, 2), Vector3i(9, -3, 2), Vector3i(14, -3, 2)])


func test_quarry_steps_leave_room_to_walk_up() -> void:
	# Auf Stufe k stehend: vorne (Stufe k-1) Fußblock fest, darüber 2 frei, über dem Kopf frei -> springen.
	var origin := Vector3i(0, 0, 0)
	var direction := Vector3i(0, 0, 1)
	var cleared: Dictionary = {}
	for step: int in range(1, 6):
		for cell: Vector3i in Villager.quarry_step_blocks(origin, direction, step):
			cleared[cell] = true
	var is_solid: Callable = func(cell: Vector3i) -> bool: return not cleared.has(cell) and cell.y < origin.y
	for k: int in range(2, 6):
		var feet := Vector3i(0, origin.y - k, k)
		var front: Vector3i = feet - direction  # Richtung Lager = Treppe hoch
		var action: Villager.Step = Villager.step_action(is_solid.call(front), is_solid.call(front + Vector3i.UP),
			is_solid.call(front + Vector3i.UP * 2), is_solid.call(feet + Vector3i.UP * 2))
		assert_int(action).override_failure_message("Stufe %d: %s" % [k, Villager.Step.keys()[action]]).is_equal(Villager.Step.JUMP)


func test_quarry_area_covers_whole_staircase() -> void:
	var origin := Vector3i(10, 5, 0)
	var direction := Vector3i(1, 0, 0)
	var area: AABB = Villager.quarry_area(origin, direction)
	for step: int in range(1, Villager.QUARRY_MAX_STEPS + 1):
		for cell: Vector3i in Villager.quarry_step_blocks(origin, direction, step):
			assert_bool(area.has_point(Vector3(cell) + Vector3.ONE * 0.5)).override_failure_message("%s fehlt" % cell).is_true()
	# Ein Gebäude am Treppenanfang wird erkannt, eines daneben nicht.
	assert_bool(area.intersects(BuildMode.edit_area(Vector3i(12, 3, -1), Vector3i(3, 2, 3)))).is_true()
	assert_bool(area.intersects(BuildMode.edit_area(Vector3i(12, 3, 1), Vector3i(3, 2, 3)))).is_false()


func _villager() -> Villager:
	var villager: Villager = auto_free(load("res://scenes/units/villager.tscn").instantiate())
	villager.setup(GameData.load_json(GameData.UNITS_PATH)["gatherer"], "wood", null, Village.new(5))
	return villager


func test_job_for_block_uses_units_json() -> void:
	var jobs: Dictionary = GameData.load_json(GameData.UNITS_PATH)["gatherer"]["jobs"]
	assert_str(Villager.job_for_block(jobs, "log")).is_equal("wood")
	assert_str(Villager.job_for_block(jobs, "leaves")).is_equal("wood")  # von oben klickt man aufs Laub
	assert_str(Villager.job_for_block(jobs, "stone")).is_equal("stone")
	assert_str(Villager.job_for_block(jobs, "dirt")).is_equal("stone")
	for ground: String in ["grass", "forest_floor"]:  # Boden von Wiese und Nadelwald = hingehen
		assert_str(Villager.job_for_block(jobs, ground)).is_empty()
	assert_str(Villager.job_for_block(jobs, "")).is_empty()


func test_axis_direction() -> void:
	assert_that(Villager.axis_direction(Vector3.ZERO, Vector3(5, 0, 1))).is_equal(Vector3i(1, 0, 0))
	assert_that(Villager.axis_direction(Vector3.ZERO, Vector3(-5, 3, 1))).is_equal(Vector3i(-1, 0, 0))
	assert_that(Villager.axis_direction(Vector3.ZERO, Vector3(1, 0, 4))).is_equal(Vector3i(0, 0, 1))
	assert_that(Villager.axis_direction(Vector3.ZERO, Vector3(1, 0, -4))).is_equal(Vector3i(0, 0, -1))
	assert_that(Villager.axis_direction(Vector3.ONE, Vector3(1, 7, 1))).is_equal(Vector3i(1, 0, 0))


func test_ordered_quarry_starts_at_clicked_block() -> void:
	var cell := Vector3i(4, -2, 7)
	for direction: Vector3i in Villager.QUARRY_DIRECTIONS:
		var origin: Vector3i = cell + Vector3i.UP - direction  # so legt order_work den Treppenanfang fest
		assert_that(Villager.quarry_step_blocks(origin, direction, 1)[2]).is_equal(cell)


func test_orders_set_state() -> void:
	var villager: Villager = _villager()
	villager.order_move(Vector3(3, 0, 3))
	assert_int(villager._state).is_equal(Villager.State.MOVE)
	var leader: Node3D = auto_free(Node3D.new())
	villager.order_follow(leader)
	assert_bool(villager.is_following()).is_true()
	villager.order_stop()
	assert_int(villager._state).is_equal(Villager.State.IDLE)
	assert_bool(villager.order_work("stone", Vector3i(5, 0, 0))).is_true()
	assert_str(villager.job).is_equal("stone")
	assert_int(villager._state).is_equal(Villager.State.FIND)
	villager.set_selected(true)
	assert_bool(villager.get_node("SelectionRing").visible).is_true()


func test_mined_obstacle_keeps_order() -> void:
	# Ein Befehl darf nicht verloren gehen, nur weil das abgebaute Hindernis zufällig das alte Arbeitsziel war.
	var villager: Villager = _villager()
	villager.order_move(Vector3(9, 0, 9))
	villager._target = Vector3i(1, 1, 1)
	villager._begin_mining(Vector3i(1, 1, 1), Villager.State.MOVE)
	villager._after_mining()
	assert_int(villager._state).is_equal(Villager.State.MOVE)


func test_build_order_and_no_delivery_to_site() -> void:
	var village := Village.new(5)
	var villager: Villager = auto_free(load("res://scenes/units/villager.tscn").instantiate())
	villager.setup(GameData.load_json(GameData.UNITS_PATH)["gatherer"], "wood", null, village)
	var site: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	site.setup("storehouse", GameData.load_json(GameData.BUILDINGS_PATH)["storehouse"], Vector3i.ZERO, true)
	village.buildings.append(site)
	assert_object(villager._nearest_dropoff()).is_null()  # an eine Baustelle wird nichts geliefert
	villager.order_build(site)
	assert_int(villager._state).is_equal(Villager.State.BUILD)
	site.add_work(site.build_time())
	assert_object(villager._nearest_dropoff()).is_same(site)


## Wer nur folgen oder dort warten sollte, ist nach dem Bauen wieder frei: Er arbeitet ja auch. Sonst stand er nach dem Laden und nach jeder
## Flucht still. Wer an einer befohlenen Stelle arbeitete, macht dort weiter.
func test_a_build_order_ends_an_order_to_wait() -> void:
	var village := Village.new(5)
	var site: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	site.setup("storehouse", GameData.load_json(GameData.BUILDINGS_PATH)["storehouse"], Vector3i.ZERO, true)
	for order: String in ["move", "follow", "work"]:
		var villager: Villager = auto_free(load("res://scenes/units/villager.tscn").instantiate())
		villager.setup(GameData.load_json(GameData.UNITS_PATH)["gatherer"], "wood", null, village)
		if order == "move":
			villager.order_move(Vector3(3, 0, 3))
		elif order == "follow":
			villager.order_follow(auto_free(Node3D.new()))
		else:
			villager.order_work("wood", Vector3i(20, 0, 20))
		villager.order_build(site)
		assert_str(villager.save_state()["order"]).is_equal("work" if order == "work" else "")
		assert_bool(villager.is_ordered()).is_equal(order == "work")


func test_follower_clearing_obstacle_still_follows() -> void:
	# Sonst hält ein F-Druck, während einer ein Hindernis wegräumt, die Gruppe nicht an.
	var villager: Villager = _villager()
	villager.order_follow(auto_free(Node3D.new()))
	villager._begin_mining(Vector3i(1, 1, 1), villager._state)
	assert_bool(villager.is_following()).is_true()
	villager._begin_mining(Vector3i(1, 1, 1), Villager.State.MOVE)
	assert_bool(villager.is_following()).is_false()


func test_stuck_builder_keeps_build_order() -> void:
	var village := Village.new(5)
	var villager: Villager = auto_free(load("res://scenes/units/villager.tscn").instantiate())
	villager.setup(GameData.load_json(GameData.UNITS_PATH)["gatherer"], "wood", null, village)
	var site: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	site.setup("storehouse", GameData.load_json(GameData.BUILDINGS_PATH)["storehouse"], Vector3i.ZERO, true)
	villager.order_build(site)
	villager._give_up()
	assert_int(villager._state).is_equal(Villager.State.BUILD)
	assert_object(villager._site).is_same(site)


func test_obstacles_on_orders_respect_capacity() -> void:
	for resume: Villager.State in [Villager.State.WALK, Villager.State.RETURN]:
		assert_bool(Villager.picks_up(resume, 30, 10)).is_true()  # Arbeit und Rückweg: wie bisher
	for resume: Villager.State in [Villager.State.MOVE, Villager.State.FOLLOW, Villager.State.BUILD]:
		assert_bool(Villager.picks_up(resume, 9, 10)).is_true()
		assert_bool(Villager.picks_up(resume, 10, 10)).is_false()


func test_path_target_depends_on_order() -> void:
	var villager: Villager = _villager()
	villager.order_move(Vector3(3, 1, 3))
	assert_that(villager._path_target()).is_equal([AABB(Vector3(3, 1, 3), Vector3.ZERO), 0.8])
	var site: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	site.setup("storehouse", GameData.load_json(GameData.BUILDINGS_PATH)["storehouse"], Vector3i(8, 0, 8), true)
	villager.order_build(site)
	assert_that(villager._path_target()).is_equal([site.get_aabb(), 1.0])  # bis an den Rand der Baustelle
	assert_bool(villager._path_complete).is_true()  # ohne geplanten Weg wird nicht gegraben
