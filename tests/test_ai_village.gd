extends GdUnitTestSuite
## Gegner-Volk: Lage des Dorfes und Wahl eines ebenen Bauplatzes.


func test_start_cell_uses_compass_directions() -> void:
	var from := Vector3(0.5, 40.0, 0.5)
	assert_that(AiVillage.start_cell(from, 160.0, 90.0)).is_equal(Vector2i(160, 0))  # Osten = +x
	assert_that(AiVillage.start_cell(from, 160.0, 0.0)).is_equal(Vector2i(0, -160))  # Norden = −z
	assert_that(AiVillage.start_cell(from, 100.0, 180.0)).is_equal(Vector2i(0, 100))
	assert_that(AiVillage.start_cell(from, 100.0, 270.0)).is_equal(Vector2i(-100, 0))


func test_flattest_origin_prefers_level_ground_then_nearest() -> void:
	var size := Vector3i(3, 2, 3)
	# überall eben auf Höhe 5: der Wunschort selbst, Gebäude mittig darauf, eine Lage über dem Boden
	assert_that(AiVillage.flattest_origin(func(_x: int, _z: int) -> int: return 5, Vector2i(10, 20), size, 4)) \
		.is_equal(Vector3i(9, 6, 19))
	# Hang (steigt mit x), nur der Streifen x 20..22 ist eben: dorthin ausweichen
	var slope := func(x: int, _z: int) -> int: return 7 if x >= 20 and x <= 22 else x
	assert_that(AiVillage.flattest_origin(slope, Vector2i(16, 0), size, 6)).is_equal(Vector3i(20, 8, -1))
	# nichts Ebenes in Reichweite: der Platz mit dem kleinsten Höhenunterschied, Gebäude auf dem höchsten Block
	var origin: Vector3i = AiVillage.flattest_origin(func(x: int, _z: int) -> int: return x * 2, Vector2i(0, 0), size, 1)
	assert_int(origin.y).is_equal((origin.x + 2) * 2 + 1)


const PLAN: Array = [{"build": "hut"}, {"research": "stone_tools"}, {"build": "barracks"}, {"train": "clubman", "count": 2}, {"advance": 2}]


func test_open_steps_are_in_plan_order() -> void:
	var first := func(state: Dictionary) -> Dictionary: return AiVillage.open_steps(PLAN, state).front()
	var state: Dictionary = {"buildings": {}, "units": {}, "researched": {}, "age": 1}
	assert_array(AiVillage.open_steps(PLAN, state)).is_equal(PLAN)
	state["buildings"] = {"hut": 1}
	assert_dict(first.call(state)).is_equal({"research": "stone_tools"})
	state["researched"] = {"stone_tools": true}
	state["buildings"] = {"hut": 1, "barracks": 1}
	assert_dict(first.call(state)).is_equal({"train": "clubman", "count": 2})
	state["units"] = {"clubman": 1, "gatherer": 5}
	assert_array(AiVillage.open_steps(PLAN, state)).is_equal([{"train": "clubman", "count": 2}, {"advance": 2}])  # einer reicht nicht
	state["units"] = {"clubman": 2}
	assert_dict(first.call(state)).is_equal({"advance": 2})
	state["age"] = 2
	assert_array(AiVillage.open_steps(PLAN, state)).is_empty()  # alles erledigt
	state["units"] = {"clubman": 1}  # einer ist gefallen: nachbilden geht vor
	assert_dict(first.call(state)).is_equal({"train": "clubman", "count": 2})
	state["buildings"] = {"hut": 1}  # Kaserne zerstört: erst wieder bauen
	assert_dict(first.call(state)).is_equal({"build": "barracks"})
	assert_bool(AiVillage.step_done({"build": "hut", "count": 2}, {"buildings": {"hut": 1}})).is_false()
	assert_bool(AiVillage.step_done({"train": "clubman", "count": 4.5}, {"units": {"clubman": 4}})).is_false()  # halber Soldat aus einem Faktor: aufrunden
	# "after": vorher ist der Schritt noch nicht dran
	assert_bool(AiVillage.step_done({"advance": 2, "after": 900}, {"age": 1, "time": 899.0})).is_true()
	assert_bool(AiVillage.step_done({"advance": 2, "after": 900}, {"age": 1, "time": 900.0})).is_false()


func test_affordable_leaves_what_is_put_aside() -> void:
	var stock: Dictionary = {"wood": 50, "stone": 5}
	assert_bool(AiVillage.affordable({"wood": 50}, {}, stock)).is_true()
	assert_bool(AiVillage.affordable({"wood": 25}, {"wood": 30}, stock)).is_false()  # 30 liegen für Früheres bereit
	assert_bool(AiVillage.affordable({"wood": 20}, {"wood": 30, "stone": 60}, stock)).is_true()  # Stein braucht er nicht
	assert_bool(AiVillage.affordable({"tin_ore": 1}, {}, stock)).is_false()
	assert_bool(AiVillage.affordable({}, {"wood": 99}, stock)).is_true()


func test_raw_needs_replace_crafted_items_by_ingredients() -> void:
	var buildings: Dictionary = {"smelter": {"recipe": {"input": {"copper_ore": 1, "tin_ore": 1, "wood": 1}, "output": {"bronze": 2}}}}
	assert_dict(AiVillage.raw_needs({"wood": 20, "stone": 5}, buildings)).is_equal({"wood": 20, "stone": 5})
	# 5 Bronze = 3 Durchgänge (je 2): 3 Kupfererz, 3 Zinnerz, 3 Holz dazu
	assert_dict(AiVillage.raw_needs({"wood": 20, "bronze": 5}, buildings)).is_equal({"wood": 23, "copper_ore": 3, "tin_ore": 3})
	assert_dict(AiVillage.raw_needs({}, buildings)).is_empty()
	# Kupfererz liegt schon genug im Vorrat: nur noch Zinn (und das fehlende Holz) holen
	assert_dict(AiVillage.raw_needs({"bronze": 5}, buildings, {"copper_ore": 40, "wood": 1})).is_equal({"tin_ore": 3, "wood": 2})
	# Der Markt macht aus Stein Holz. Fehlt dem Gegner Holz, holen seine Sammler trotzdem Holz und nicht 80 Stein.
	assert_dict(AiVillage.raw_needs({"wood": 20}, GameData.load_json(GameData.BUILDINGS_PATH))).is_equal({"wood": 20})


func test_help_due_gives_whole_pieces_over_time() -> void:
	var help: Dictionary = {"wood": 30, "clay": 1}
	assert_dict(AiVillage.help_due(help, 0.0, 2.0)).is_equal({"wood": 1})  # 30 pro Minute = alle 2 s eins
	assert_dict(AiVillage.help_due(help, 58.0, 60.0)).is_equal({"wood": 1, "clay": 1})
	assert_dict(AiVillage.help_due({}, 0.0, 600.0)).is_empty()  # leer = fair
	var total: int = 0
	for i: int in 300:  # 10 Minuten in Denk-Schritten: es darf nichts verloren gehen oder doppelt kommen
		total += int(AiVillage.help_due(help, i * 2.0, i * 2.0 + 2.0).get("wood", 0))
	assert_int(total).is_equal(300)


func test_site_wishes_are_a_grid_nearest_first() -> void:
	var wishes: Array[Vector2i] = AiVillage.site_wishes(Vector2i(100, 50), 10, 5)
	assert_int(wishes.size()).is_equal(12)  # 5x5-Raster ohne Mitte, ohne die Ecken (weiter als 10) ... 24 - 4 Ecken - 8 Randfelder
	assert_bool(wishes.has(Vector2i(100, 50))).is_false()
	assert_int((wishes[0] - Vector2i(100, 50)).length_squared()).is_equal(25)
	assert_int((wishes[-1] - Vector2i(100, 50)).length_squared()).is_equal(100)
	for wish: Vector2i in wishes:
		assert_float(Vector2(wish - Vector2i(100, 50)).length()).is_less_equal(10.0)


func test_raid_size_waits_for_soldiers_in_training() -> void:
	assert_int(AiVillage.raid_size(5, 3, false)).is_equal(3)  # der Rest bleibt zur Verteidigung
	assert_int(AiVillage.raid_size(2, 3, true)).is_equal(0)  # es kommen noch welche: warten
	assert_int(AiVillage.raid_size(2, 3, false)).is_equal(2)  # mehr werden es gerade nicht: mit dem angreifen, was da ist
	assert_int(AiVillage.raid_size(0, 3, false)).is_equal(0)


const BUILDINGS: Dictionary = {
	"storehouse": {"size": [3, 2, 3], "dropoff": true, "build_time": 10.0},
	"hut": {"size": [3, 2, 3], "cost": {"wood": 30}, "population": 5},
	"barracks": {"size": [4, 2, 3], "opens": "training"},
}
const TOWER: Dictionary = {"size": [2, 5, 2], "attack_range": 14.0, "ranged": {}}
const UNITS: Dictionary = {"clubman": {"trained_in": "barracks", "cost": {"wood": 25}, "train_time": 15.0, "health": 40.0, "damage": 4.0, "sight": 12.0}}
const ITEMS: Dictionary = {"wood": {"name": "Holz"}, "stone": {"name": "Stein"}, "flint": {"name": "Feuerstein"}}


func _brain(plan: Array, attack: Dictionary = {}) -> AiVillage:
	var village := Village.new(40)
	village.research = Research.new(GameData.load_json(GameData.TECHS_PATH), GameData.load_json(GameData.AGES_PATH), ITEMS)
	village.planner = WorkPlanner.new({})
	var ai: AiVillage = auto_free(AiVillage.new())
	ai.configure(village, {"plan": plan, "attack": attack, "think_seconds": 2.0}, BUILDINGS, UNITS, ITEMS)
	_building(village, "storehouse", Vector3i(0, 0, 0))
	village.main_building = village.buildings[0]
	ai.center = Vector3(1.5, 0, 1.5)
	return ai


func _building(village: Village, id: String, corner: Vector3i, as_site: bool = false) -> Building:
	var building: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	add_child(building)
	building.setup(id, BUILDINGS[id], corner, as_site, village)
	village.buildings.append(building)
	return building


func _soldier(village: Village, at: Vector3) -> Villager:
	var unit: Villager = auto_free(load("res://scenes/units/villager.tscn").instantiate())
	add_child(unit)
	unit.global_position = at
	unit.unit_id = "clubman"
	unit.setup(UNITS["clubman"], "", null, village)
	village.units.append(unit)
	return unit


func test_brain_says_what_is_missing_then_pays_and_moves_on() -> void:
	var ai: AiVillage = _brain([{"research": "stone_tools"}, {"advance": 2}])
	var village: Village = ai.village
	village.research.points = 100.0
	village.add_stock("wood", 4)
	ai.think()
	assert_dict(village.planner.needs).is_equal({"wood": 6, "stone": 5})  # Steinwerkzeug: 10 Holz, 5 Stein
	assert_bool(village.research.researched.has("stone_tools")).is_false()
	village.add_stock("wood", 6)
	village.add_stock("stone", 5)
	ai.think()
	assert_bool(village.research.researched.has("stone_tools")).is_true()
	assert_int(village.get_stock("wood")).is_equal(0)  # bezahlt wie der Spieler
	assert_dict(village.planner.needs).is_empty()
	ai.think()
	assert_dict(village.planner.needs).is_equal({"wood": 100, "stone": 60, "flint": 5})  # Aufstieg in die Bronzezeit
	village.main_building = null  # besiegt: plant nicht mehr
	village.planner.needs = {}
	ai.think()
	assert_dict(village.planner.needs).is_empty()


func test_brain_does_the_next_affordable_step_while_something_is_missing() -> void:
	# Für den Aufstieg (100 Holz, 60 Stein, 5 Feuerstein) fehlt nur der Feuerstein: das Holz dafür bleibt liegen.
	var ai: AiVillage = _brain([{"advance": 2}, {"train": "clubman", "count": 5}, {"research": "stone_tools"}])
	var village: Village = ai.village
	var barracks: Building = _building(village, "barracks", Vector3i(10, 0, 0))
	village.research.points = 100.0
	village.add_stock("stone", 60)
	village.add_stock("wood", 124)
	ai.think()
	assert_array(barracks.train_queue).is_empty()  # 25 Holz für einen Keulenkämpfer sind nicht übrig
	assert_int(village.get_stock("wood")).is_equal(124)
	village.add_stock("wood", 1)
	ai.think()
	assert_array(barracks.train_queue).contains_exactly(["clubman"])
	assert_int(village.get_stock("wood")).is_equal(100)
	assert_dict(village.planner.needs).is_equal({"flint": 5})  # geholt wird, was dem ersten Schritt fehlt
	village.add_stock("wood", 20)
	village.add_stock("stone", 5)
	ai.think()
	assert_bool(village.research.researched.has("stone_tools")).is_false()  # was übrig ist, spart der nächste Keulenkämpfer an


## Punkte für die frühere Forschung bleiben liegen, auch wenn ihr noch ein Rohstoff fehlt: Sonst kaufte er Billiges und stiege nie auf.
func test_brain_puts_points_aside_for_the_earlier_research() -> void:
	var ai: AiVillage = _brain([{"research": "stone_tools"}, {"research": "fire"}, {"train": "clubman"}])
	var village: Village = ai.village
	var barracks: Building = _building(village, "barracks", Vector3i(10, 0, 0))
	village.stock = {"wood": 20, "flint": 3}  # für Steinwerkzeug (10 Punkte) fehlt der Stein
	village.research.points = 19.0
	ai.think()
	assert_dict(village.research.researched).is_empty()
	village.research.points = 20.0
	ai.think()
	assert_array(village.research.researched.keys()).is_equal(["fire"])
	assert_float(village.research.points).is_equal(10.0)
	village.stock = {"wood": 35}
	ai.think()
	assert_array(barracks.train_queue).is_equal(["clubman"])  # was keine Punkte kostet, wartet nicht


## Er hält sich an dieselbe Obergrenze wie der Spieler.
func test_brain_builds_only_one_study() -> void:
	var ai: PaperVillage = _paper_brain([{"build": "study", "count": 2}], GameData.load_json(GameData.BUILDINGS_PATH))
	ai.village.add_stock("stone", 100)
	ai.think()
	assert_array(ai.built).is_equal(["study"])
	var study: Building = _building(ai.village, "hut", Vector3i(20, 0, 0), true)
	study.building_id = "study"
	ai.think()
	assert_array(ai.built).is_equal(["study"])


func test_brain_advances_one_age_at_a_time_and_not_too_early() -> void:
	# Der Aufstieg in die Eisenzeit steht offen im Plan, darf aber nicht den in die Bronzezeit vorwegnehmen.
	var ai: AiVillage = _brain([{"advance": 2, "after": 100}, {"advance": 3}])
	for tech: String in ["stone_tools", "fire"]:
		ai.village.research.researched[tech] = true
	ai.village.add_stock("wood", 100)
	ai.village.add_stock("stone", 60)
	ai.village.add_stock("flint", 5)
	ai._time = 99.0
	ai.think()
	assert_int(ai.village.research.age).is_equal(1)
	ai._time = 100.0
	ai.think()
	assert_int(ai.village.research.age).is_equal(2)


func test_brain_trains_soldiers_and_asks_for_a_house_when_full() -> void:
	var ai: AiVillage = _brain([{"train": "clubman", "count": 2}])
	var village: Village = ai.village
	var barracks: Building = _building(village, "barracks", Vector3i(10, 0, 0))
	village.add_stock("wood", 60)
	ai.think()
	ai.think()
	assert_array(barracks.train_queue).contains_exactly(["clubman", "clubman"])
	assert_int(village.get_stock("wood")).is_equal(10)
	ai.think()
	assert_array(barracks.train_queue).has_size(2)  # die zwei in Ausbildung zählen schon: kein dritter
	var full: AiVillage = _brain([{"train": "clubman", "count": 5}, {"advance": 2}])
	_building(full.village, "barracks", Vector3i(10, 0, 0))
	full.village.add_stock("wood", 25)
	for i: int in 4:  # Steinzeit: Platz für 4
		_soldier(full.village, Vector3(5 + i, 0, 5))
	full.think()
	assert_dict(full.village.planner.needs).is_equal({"wood": 5})  # kein Platz: erst eine Hütte (30 Holz, 25 sind da)
	assert_int(full.village.get_stock("wood")).is_equal(25)  # und kein Soldat, für den kein Platz wäre
	_building(full.village, "hut", Vector3i(20, 0, 0)).progress = 0.0
	full.think()  # Hütte im Bau: Dafür ist nichts mehr zu holen, also holen sie schon, was der nächste Schritt braucht
	assert_dict(full.village.planner.needs).is_equal({"wood": 75, "stone": 60, "flint": 5})


func test_brain_attacks_after_the_grace_period_and_grows() -> void:
	var ai: AiVillage = _brain([], {"first_after": 100.0, "size": 2, "growth": 1, "pause": 50.0, "defend_radius": 30.0})
	var village: Village = ai.village
	var player_village := Village.new(10)
	village.enemies = [player_village]
	var target: Building = _building(player_village, "hut", Vector3i(200, 0, 0))
	var soldiers: Array[Villager] = []
	for i: int in 3:
		soldiers.append(_soldier(village, Vector3(5 + i, 0, 5)))
	ai._time = 99.0
	ai.think()
	assert_bool(soldiers[0].is_attacking()).is_false()  # Schonfrist
	ai._time = 100.0
	ai.think()
	assert_object(soldiers[0].foe()).is_same(target)
	assert_object(soldiers[1].foe()).is_same(target)
	assert_bool(soldiers[2].is_attacking()).is_false()  # nur zwei ziehen los, einer bleibt daheim
	soldiers[0].take_damage(999.0)
	soldiers[1].take_damage(999.0)
	await get_tree().process_frame  # im Spiel sind Gefallene bis zur nächsten Denk-Runde schon gelöscht
	ai._time = 130.0
	ai.think()  # Angriff vorbei: 50 s Pause, der nächste braucht 3
	assert_float(ai._next_attack).is_equal(180.0)
	assert_int(ai._attack_size).is_equal(3)
	ai._time = 181.0
	ai.think()
	assert_object(soldiers[2].foe()).is_same(target)  # mehr werden es nicht: der eine zieht allein los
	village.enemies.clear()


func test_brain_ends_a_raid_that_never_arrives() -> void:
	var ai: AiVillage = _brain([], {"first_after": 100.0, "size": 1, "growth": 1, "pause": 50.0, "defend_radius": 30.0})
	var player_village := Village.new(10)
	ai.village.enemies = [player_village]
	var target: Building = _building(player_village, "hut", Vector3i(200, 0, 0))
	var soldiers: Array[Villager] = []
	for i: int in 3:
		soldiers.append(_soldier(ai.village, Vector3(5 + i, 0, 5)))
	ai._time = 100.0
	ai.think()
	assert_object(soldiers[0].foe()).is_same(target)  # zieht los, kommt aber nie an und stirbt nicht
	ai._time = 250.0
	ai.think()
	assert_object(soldiers[0].foe()).is_same(target)
	assert_bool(soldiers[1].is_attacking()).is_false()  # der Angriff läuft noch
	ai._time = 251.0
	ai.think()  # nach drei Pausen ist Schluss: zurück ins Dorf
	assert_bool(soldiers[0].is_attacking()).is_false()
	ai._time = 301.0
	ai.think()  # und nach der Pause der nächste, wie sonst auch mit einem mehr
	assert_int(soldiers.filter(func(s: Villager) -> bool: return s.foe() == target).size()).is_equal(2)
	ai.village.enemies.clear()


## Wer auf ein Haus losgeht, nimmt sich zuerst den Turm vor, der ihn erreicht. Ein ferner und eine Baustelle zählen nicht.
func test_raiders_turn_on_the_tower_that_covers_them() -> void:
	var ai: AiVillage = _brain([], {"first_after": 100.0, "size": 1, "defend_radius": 30.0})
	var player_village := Village.new(10)
	ai.village.enemies = [player_village]
	var hut: Building = _building(player_village, "hut", Vector3i(40, 0, 0))
	_building(player_village, "hut", Vector3i(60, 0, 0)).data = TOWER
	_building(player_village, "storehouse", Vector3i(44, 0, 0), true).data = TOWER
	var soldier: Villager = _soldier(ai.village, Vector3(38, 0, 0))
	ai._time = 100.0
	for i: int in 2:
		ai.think()
		assert_object(soldier.foe()).is_same(hut)
	var tower: Building = _building(player_village, "hut", Vector3i(40, 0, 6))
	tower.data = TOWER
	for i: int in 2:
		ai.think()
		assert_object(soldier.foe()).is_same(tower)
	ai.village.enemies.clear()


## Vom Losziehen bis zum letzten Gefallenen: ein Tuch mit Zahl und Entfernung, auf dem Kompass die Richtung, die Alarmglocke nur einmal.
func test_player_is_warned_while_a_raid_is_on() -> void:
	var ai: AiVillage = _brain([], {"first_after": 100.0, "size": 2, "defend_radius": 30.0})
	var player_village := Village.new(10)
	ai.village.enemies = [player_village]
	player_village.enemies = [ai.village]
	_building(player_village, "hut", Vector3i(200, 0, 0))
	var far: Villager = _soldier(ai.village, Vector3(60, 0, 0))
	var near: Villager = _soldier(ai.village, Vector3(80, 0, 0))
	var focus: Node3D = auto_free(Node3D.new())
	add_child(focus)
	focus.global_position = Vector3(200, 0, 0)  # Blick nach −z: der Gegner kommt von links
	var camera := Camera3D.new()
	focus.add_child(camera)
	camera.position.z = 40.0  # wie in der Karte: Gemessen wird ab der Bildmitte, nicht ab der Kamera
	camera.make_current()
	var hud: Hud = auto_free((load("res://scenes/ui/hud.tscn") as PackedScene).instantiate())
	add_child(hud)
	hud._village = player_village
	var warning: WarningCloth = hud._raid_cloth
	var says := func() -> String: return "%s, %s" % [warning.text, warning.number.text]
	var signs := func() -> Array: return hud._compass.marks.map(func(mark: Dictionary) -> String: return mark["name"])
	var bell: Array = ["raid", Sounds._get_node().get_instance_id()]
	await get_tree().process_frame  # der Ton-Knoten hängt erst dann im Baum
	Sounds._get_node()._last.erase(bell)
	ai._time = 99.0
	ai.think()
	hud._process(0.0)
	assert_bool(warning.visible).is_false()  # Schonfrist
	ai._time = 100.0
	ai.think()
	hud._process(0.0)
	assert_bool(warning.visible).is_true()
	assert_str(says.call()).is_equal("Angriff! 2 Soldaten, 120 Blöcke")
	assert_array(signs.call()).is_equal(["Angriff", ai.village.name])
	assert_float(hud._compass.turn(hud._compass.marks[0]["at"] - focus.global_position)).is_equal_approx(-PI / 2.0, 0.01)  # links
	assert_bool(Sounds._get_node()._last.erase(bell)).is_true()
	near.take_damage(999.0)
	hud._process(0.0)
	assert_str(says.call()).is_equal("Angriff! 1 Soldat, 140 Blöcke")
	await get_tree().process_frame  # der Gefallene ist gelöscht, steht aber bis zum nächsten Denk-Schritt noch im Trupp
	hud._process(0.0)
	assert_bool(warning.visible).is_true()
	assert_bool(Sounds._get_node()._last.has(bell)).is_false()  # kein zweites Läuten im selben Angriff
	var camp: Building = player_village.buildings[0]
	camp.data = camp.data.merged({"name": "Lager"})
	player_village.main_building = camp
	for hit: bool in [true, false, true]:  # Sie schlagen auf das Hauptlager ein: Das steht da, solange es Treffer gibt, und die Glocke läutet dazu einmal
		camp.calm = 99.0
		if hit:
			camp.take_damage(1.0)
		hud._process(0.0)
		assert_str(says.call()).is_equal("Hauptlager in Gefahr!, 140 Blöcke" if hit else "Angriff! 1 Soldat, 140 Blöcke")
		assert_bool(Sounds._get_node()._last.erase(bell)).is_equal(hit and camp.max_health - camp.health < 1.5)
	# Nach dem Laden mitten im Angriff: Der letzte Treffer ist lange her, also läutet erst der nächste.
	for calm: Variant in [20.0, null, 1.0]:
		camp.calm = calm if calm != null else 0.0
		var state: Dictionary = camp.save_state()
		if calm == null:
			state.erase("calm")  # Stand von früher
		camp.calm = 0.0
		camp.load_state(state)
		hud._camp_was_hit = false
		hud._process(0.0)
		assert_bool(warning.text == "Hauptlager in Gefahr!").is_equal(calm == 1.0)
	for away: int in [10, 9]:  # Sind sie da, steht keine Entfernung mehr dabei
		focus.global_position = far.global_position + Vector3(away, 0, 0)
		hud._process(0.0)
		assert_bool(warning.number.visible).is_equal(away == 10)
	focus.global_position = Vector3(200, 0, 0)
	far.take_damage(999.0)
	hud._process(0.0)
	assert_bool(warning.visible).is_false()
	assert_array(signs.call()).is_equal([ai.village.name])
	focus.global_position.x += Hud.HOME + 5.0  # von weiter weg zeigt er auch nach Hause
	hud._process(0.0)
	assert_array(signs.call()).is_equal([ai.village.name, "Lager"])
	assert_that(hud._compass.marks[1]["cloth"]).is_equal(player_village.cloth)
	player_village.enemies.clear()
	ai.village.enemies.clear()


## Schwierigkeitsgrad mitten im Spiel: Trupp und Wartezeit sind danach so, als wäre er von Anfang an gewählt gewesen.
func test_change_of_difficulty_converts_the_next_raid() -> void:
	var medium: Dictionary = {"tree_radius": 48, "attack": {"first_after": 100.0, "size": 4, "growth": 2, "pause": 60.0}}
	var hard: Dictionary = {"tree_radius": 72.0, "attack": {"first_after": 80.0, "size": 6.0, "growth": 3.0, "pause": 90.0}}
	var ai: AiVillage = _brain([], medium["attack"])
	ai._time = 70.0
	ai.change_difficulty(hard)  # noch kein Angriff: die neue Schonfrist gilt vom Spielbeginn an
	assert_array([ai._attack_size, ai._next_attack, ai.village.tree_radius]).is_equal([6, 80.0, 72])
	ai.change_difficulty(medium)
	assert_array([ai._attack_size, ai._next_attack, ai.village.tree_radius]).is_equal([4, 100.0, 48])
	ai._attack_size = 8  # zwei Angriffe sind vorbei, der nächste kommt bei 400
	ai._next_attack = 400.0
	ai.change_difficulty(hard)
	assert_array([ai._attack_size, ai._next_attack]).is_equal([12, 430.0])
	ai.change_difficulty(medium)  # hin und zurück ändert nichts
	assert_array([ai._attack_size, ai._next_attack]).is_equal([8, 400.0])
	ai._attack_size = 4  # mitten im ersten Angriff: sein spätestes Ende bleibt
	ai._raiding = true
	ai.change_difficulty(hard)
	assert_array([ai._attack_size, ai._next_attack]).is_equal([6, 400.0])


## Ohne Lager denkt das Volk nicht mehr: Wer noch unterwegs ist, kehrt um. Sonst bliebe die Warnung für immer stehen.
func test_brain_turns_back_when_its_last_storehouse_falls() -> void:
	var ai: AiVillage = _brain([], {"first_after": 100.0, "size": 2, "defend_radius": 30.0})
	var player_village := Village.new(10)
	ai.village.enemies = [player_village]
	_building(player_village, "hut", Vector3i(200, 0, 0))
	var soldiers: Array[Villager] = [_soldier(ai.village, Vector3(5, 0, 5)), _soldier(ai.village, Vector3(6, 0, 5))]
	ai._time = 100.0
	ai.think()
	assert_array(ai.village.raid).has_size(2)
	soldiers[1].take_damage(999.0)
	await get_tree().process_frame
	ai.village.remove_building(ai.village.buildings[0])
	ai.think()
	assert_array(ai.village.raid).is_empty()
	assert_bool(soldiers[0].is_attacking()).is_false()
	ai.village.enemies.clear()


const LEADER: Dictionary = {"name": "Anführer", "leader": true, "health": 50.0, "damage": 6.0, "sight": 14.0, "carry_capacity": 10,
	"jobs": {"wood": {"name": "Holzfäller", "method": "trees", "blocks": ["log"]}}}
const GATHERER: Dictionary = {"health": 25.0, "carry_capacity": 10, "jobs": {"wood": {"name": "Holzfäller", "method": "trees", "blocks": ["log"]}}}


func _unit(village: Village, data: Dictionary, at: Vector3) -> Villager:
	var unit: Villager = auto_free(load("res://scenes/units/villager.tscn").instantiate())
	add_child(unit)
	unit.global_position = at
	unit.setup(data, "", null, village)
	return unit


## Gegner-Volk mit Anführer (Rückkehr nach fünf Sekunden, gedacht wird alle zwei) und einem Sammler.
func _brain_with_leader(attack: Dictionary = {}) -> AiVillage:
	var ai: AiVillage = _brain([], attack)
	add_child(ai)
	ai._leader = {"unit": "leader", "return_seconds": 5.0}
	ai.leader_due.connect(func(id: String) -> void:
		assert_str(id).is_equal("leader")
		ai.village.leader = _unit(ai.village, LEADER, Vector3(5, 0, 5)))
	ai.village.units.append(_unit(ai.village, GATHERER, Vector3(8, 0, 5)))
	return ai


func test_leader_returns_some_time_after_his_defeat() -> void:
	var ai: AiVillage = _brain_with_leader()
	ai.think()
	var leader := ai.village.leader as Villager
	assert_object(leader).is_not_null()  # gleich beim Start des Dorfes
	assert_array(ai.village.units).has_size(1)  # er nimmt niemandem den Platz weg und zieht nicht mit in den Angriff
	assert_int(ai.leader_returns_in()).is_equal(5)
	ai.think()
	assert_object(ai.village.leader).is_same(leader)  # nur einer
	leader.take_damage(999.0)
	assert_object(ai.village.leader).is_null()
	ai.think()
	ai.think()
	assert_object(ai.village.leader).is_null()  # erst vier Sekunden vorbei
	var copy: AiVillage = _brain_with_leader()
	copy.load_state(ai.save_state())  # die Wartezeit steht im Spielstand
	assert_int(copy.leader_returns_in()).is_equal(ai.leader_returns_in())
	for brain: AiVillage in [ai, copy]:
		brain.think()
		assert_object(brain.village.leader).is_not_null()
	(ai.village.leader as Villager).take_damage(999.0)
	ai.village.remove_building(ai.village.buildings[0])
	assert_int(ai.leader_returns_in()).is_equal(0)  # ohne Lager kommt er nicht wieder
	for i: int in 5:
		ai.think()
	assert_object(ai.village.leader).is_null()


func test_leader_defends_and_works_only_when_no_gatherer_is_left() -> void:
	var ai: AiVillage = _brain_with_leader({"first_after": 1000.0, "size": 3, "defend_radius": 30.0})
	var village: Village = ai.village
	var player_village := Village.new(10)
	village.enemies = [player_village]
	ai.think()
	var leader := village.leader as Villager
	assert_bool(leader.is_ordered()).is_true()  # steht am Lager bereit
	var foe: Villager = _soldier(player_village, Vector3(25, 0, 0))
	ai.think()
	assert_object(leader.foe()).is_same(foe)
	foe.global_position = Vector3(60, 0, 0)
	ai.think()
	assert_bool(leader.is_attacking()).is_false()  # der Feind ist weg: zurück ans Lager
	assert_bool(leader.is_ordered()).is_true()
	(village.units[0] as Villager).take_damage(999.0)
	ai.think()
	assert_bool(leader.is_ordered()).is_false()  # kein Sammler mehr: er geht selbst ins Holz
	foe.global_position = Vector3(25, 0, 0)
	ai.think()
	assert_object(leader.foe()).is_same(foe)  # auch dann geht das Dorf vor
	foe.global_position = Vector3(60, 0, 0)
	ai.think()
	assert_bool(leader.is_ordered()).is_false()
	village.units.append(_unit(village, GATHERER, Vector3(8, 0, 5)))
	ai.think()
	assert_bool(leader.is_ordered()).is_true()  # ein Sammler ist wieder da: zurück ans Lager
	village.enemies.clear()


## Leere Welt, in der der Boden überall trägt.
class FirmLand extends WorldAccess:
	func has_collision(_pos: Vector3i) -> bool:
		return true


## Ohne Sammler geht sein Holz ins neue Lager, nicht seine Zeit ins alte: Der Anführer repariert nicht.
func test_leader_builds_but_does_not_repair() -> void:
	var ai: AiVillage = _brain_with_leader()
	var village: Village = ai.village
	village.planner.config = {"repair": {"calm_seconds": 10, "health_per_second": 10, "cost_share": 0.5}}
	ai.think()
	var leader := village.leader as Villager
	leader._world = FirmLand.new(auto_free(VoxelTerrain.new()), null, {}, WorldGenerator.new())
	(village.units[0] as Villager)._world = leader._world
	leader.release()
	var house: Building = village.buildings[0]
	house.health *= 0.5
	house.calm = 10.0
	assert_bool(house.needs_work()).is_true()
	leader._find_work()
	assert_object(leader.building_site()).is_null()
	(village.units[0] as Villager)._find_work()
	assert_object((village.units[0] as Villager).building_site()).is_same(house)
	var site: Building = _building(village, "storehouse", Vector3i(20, 0, 0), true)
	leader._find_work()
	assert_object(leader.building_site()).is_same(site)


## Er lässt sich nicht binden: Personen gehen vor Gebäuden, und es zählt immer der Nächste. Zu weit läuft er niemandem nach.
func test_leader_takes_the_nearest_foe_and_does_not_run_far() -> void:
	var ai: AiVillage = _brain_with_leader({"first_after": 1000.0, "size": 3, "defend_radius": 30.0})
	var village: Village = ai.village
	var player_village := Village.new(10)
	village.enemies = [player_village]
	ai.think()
	var leader := village.leader as Villager
	var bait: Building = _building(player_village, "hut", Vector3i(12, 0, 0))
	leader.order_attack(bait)
	ai.think()
	assert_object(leader.foe()).is_same(bait)  # nur ein Gebäude da: er bleibt daran
	var far: Villager = _soldier(player_village, Vector3(28, 0, 0))
	ai.think()
	assert_object(leader.foe()).is_same(far)
	var near: Villager = _soldier(player_village, Vector3(8, 0, 0))
	ai.think()
	assert_object(leader.foe()).is_same(near)
	leader.global_position = Vector3(village.tree_radius + 5.0, 0, 0)
	near.global_position = Vector3(village.tree_radius + 10.0, 0, 0)
	ai.think()
	assert_object(leader.foe()).is_same(far)  # der Nahe ist zu weit draußen, der andere steht noch im Dorf
	far.global_position = Vector3(200, 0, 0)
	ai.think()
	assert_bool(leader.is_attacking()).is_false()
	leader.global_position = Vector3(38, 0, 0)
	near.global_position = Vector3(42, 0, 0)
	ai.think()
	assert_object(leader.foe()).is_same(near)  # draußen beim Holzholen wehrt er sich auch
	# Nach dem Kampf geht er auf seinen Posten zurück: Weiter draußen könnte ihn ein Bogenschütze ohne Gegenwehr erschießen.
	near.global_position = Vector3(200, 0, 0)
	leader.order_stop()
	leader.global_position = Vector3(20, 0, 0)
	ai.think()
	assert_bool(leader.is_idle()).is_false()
	leader.order_stop()
	leader.global_position = Vector3(5, 0, 1)
	ai.think()
	assert_bool(leader.is_idle()).is_true()
	assert_bool(Combat.soldier_near([village], leader.global_position, 5.0)).is_true()  # Sammler fliehen auch vor ihm
	village.enemies.clear()


## Kein Sammler mehr: Ein neues Lager bringt welche und geht allem vor; ist das Dorf voll, kommt erst eine Hütte.
func test_brain_without_gatherers_builds_a_storehouse_first() -> void:
	var ai: PaperVillage = _paper_brain([{"train": "clubman", "count": 9}], BUILDINGS)
	_building(ai.village, "barracks", Vector3i(10, 0, 0))
	ai._leader = {"unit": "leader", "return_seconds": 5.0}
	ai.think()
	assert_array(ai.built).contains_exactly(["storehouse"])
	ai.built.clear()
	var site: Building = _building(ai.village, "storehouse", Vector3i(20, 0, 0), true)
	ai.think()
	assert_array(ai.built).is_empty()  # eine Baustelle reicht, sonst baute er mit vollem Vorrat ein Lager nach dem anderen
	ai.village.buildings.erase(site)
	for i: int in 5:
		_soldier(ai.village, Vector3(i, 0, 5))
	ai.think()
	assert_bool(ai.village.has_room_for_unit()).is_false()
	assert_array(ai.built).contains_exactly(["hut"])


## Zwei Lager, also vier Sammler: Wer darüber hinaus auf einen Platz wartet, käme nur den Soldaten in die Quere.
func test_brain_waits_only_for_gatherers_it_lacks() -> void:
	var ai: AiVillage = _brain([])
	var gatherer: Dictionary = GameData.load_json(GameData.UNITS_PATH)["gatherer"]
	var rebuilt: Building = _building(ai.village, "storehouse", Vector3i(20, 0, 0))
	for building: Building in ai.village.buildings:
		building.data = GameData.load_json(GameData.BUILDINGS_PATH)["storehouse"]
	for i: int in 3:
		_soldier(ai.village, Vector3(i, 0, 5)).setup(gatherer, "wood", null, ai.village)
	_soldier(ai.village, Vector3(5, 0, 5))
	rebuilt.waiting = 2
	ai.think()
	assert_int(rebuilt.waiting).is_equal(2)  # einer fehlt: Ersatz darf warten
	_soldier(ai.village, Vector3(6, 0, 5)).setup(gatherer, "wood", null, ai.village)
	ai.think()
	assert_int(rebuilt.waiting).is_equal(0)


## Vier von sechs Sammlern fallen: Die Hütte bildet genau vier nach, vor allem anderen im Plan, und kein Angriff wartet auf sie.
func test_brain_replaces_lost_gatherers() -> void:
	var buildings: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)
	var units: Dictionary = GameData.load_json(GameData.UNITS_PATH)
	var ai: PaperVillage = _paper_brain([], buildings)  # mit 200 Holz und einem Lager
	var village: Village = ai.village
	ai.configure(village, {"plan": [{"advance": 2}], "attack": {"first_after": 100.0, "size": 2, "defend_radius": 30.0}, "think_seconds": 2.0},
		buildings, units, ITEMS)
	var last: Building
	for x: int in [20, 30]:
		last = _building(village, "storehouse", Vector3i(x, 0, 0))
	var hut: Building = _building(village, "hut", Vector3i(40, 0, 0))
	hut.progress = 0.5
	for building: Building in village.buildings:
		building.data = buildings[building.building_id]
	for i: int in 6:
		var gatherer: Villager = _unit(village, units["gatherer"], Vector3(i, 0, 5))
		gatherer.unit_id = "gatherer"
		village.units.append(gatherer)
	var soldier: Villager = _soldier(village, Vector3(0, 0, 8))
	var player_village := Village.new(10)
	village.enemies = [player_village]
	_building(player_village, "hut", Vector3i(200, 0, 0))
	var think := func(times: int) -> void:
		for i: int in times:
			ai.think()
	think.call(2)
	for gatherer: Villager in village.people().slice(0, 4):
		gatherer.take_damage(999.0)
	think.call(2)
	assert_int(village.get_stock("wood")).is_equal(200)
	assert_str(ai._lost_gatherer(ai.plan_state()["units"])).is_empty()  # keine fertige Hütte: Er legt dafür auch nichts zurück
	hut.progress = 1.0
	think.call(2)
	assert_int(village.get_stock("wood")).is_equal(170)
	assert_bool(soldier.is_attacking()).is_false()
	ai._time = 100.0
	think.call(1)
	assert_bool(soldier.is_attacking()).is_true()  # zwei sollten es sein, aber auf Sammler wartet der Angriff nicht
	think.call(9)
	assert_int(village.get_stock("wood")).is_equal(140)
	assert_array(hut.train_queue).is_equal(["gatherer", "gatherer", "gatherer", "gatherer"])
	# Wer noch auf einen Platz wartet, kommt von selbst. Ist das Dorf voll, geht eine Hütte vor.
	hut.train_queue.clear()
	last.waiting = 2
	think.call(9)
	assert_array(hut.train_queue).is_equal(["gatherer", "gatherer"])
	assert_array(ai.built).is_empty()
	last.waiting = 0
	while village.has_room_for_unit():
		_soldier(village, Vector3(9, 0, 8))
	think.call(1)
	assert_int(hut.train_queue.size()).is_equal(2)
	assert_array(ai.built).contains_exactly(["hut"])
	# Lebt keiner mehr, geht ein neues Lager allem vor.
	ai.built.clear()
	hut.train_queue.clear()
	ai._leader = {"unit": "leader", "return_seconds": 5.0}
	for unit: Villager in village.people():
		if not unit.can_fight():
			unit.take_damage(999.0)
	think.call(1)
	assert_array(ai.built).contains_exactly(["storehouse"])
	assert_array(hut.train_queue).is_empty()
	village.enemies.clear()


## Es ziehen die Ältesten los, ab dem Zeitalter "newest_from_age" die Neuesten. Die anderen halten Wache.
func test_brain_keeps_a_guard_at_home() -> void:
	for attack: Dictionary in [{}, {"newest_from_age": 2.0}, {"newest_from_age": 1.0}]:  # das Dorf ist in Zeitalter 1
		var newest: bool = attack.get("newest_from_age", 0.0) == 1.0
		attack.merge({"first_after": 100.0, "size": 3, "guard": 2, "defend_radius": 30.0})
		var ai: AiVillage = _brain([], attack)
		var player_village := Village.new(10)
		ai.village.enemies = [player_village]
		_building(player_village, "hut", Vector3i(200, 0, 0))
		var soldiers: Array[Villager] = []
		for i: int in 2:
			soldiers.append(_soldier(ai.village, Vector3(5 + i, 0, 5)))
		ai._time = 100.0
		ai.think()
		assert_array(ai.village.raid).is_empty()  # nur die Wache ist da: niemand zieht los
		for i: int in 2:
			soldiers.append(_soldier(ai.village, Vector3(5 + i, 0, 8)))
		ai.think()
		assert_array(soldiers.map(func(s: Villager) -> bool: return s.is_attacking())).is_equal([not newest, not newest, newest, newest])
		ai.village.enemies.clear()


func test_brain_waits_one_pause_for_more_soldiers_then_goes_anyway() -> void:
	# Der Plan will fünf Keulenkämpfer, aber es fehlt das Holz dafür (und es kommt keins).
	var ai: AiVillage = _brain([{"train": "clubman", "count": 5}], {"first_after": 100.0, "size": 2, "pause": 50.0, "defend_radius": 30.0})
	var player_village := Village.new(10)
	ai.village.enemies = [player_village]
	var target: Building = _building(player_village, "hut", Vector3i(200, 0, 0))
	var soldier: Villager = _soldier(ai.village, Vector3(5, 0, 5))
	ai._time = 149.0
	ai.think()
	assert_bool(soldier.is_attacking()).is_false()  # einer von zweien: er wartet noch auf den zweiten
	ai._time = 150.0
	ai.think()
	assert_object(soldier.foe()).is_same(target)  # eine Pause lang gewartet: jetzt zieht er allein los
	ai.village.enemies.clear()


func test_brain_defends_its_village() -> void:
	var ai: AiVillage = _brain([], {"first_after": 1000.0, "size": 3, "defend_radius": 30.0})
	var village: Village = ai.village
	var player_village := Village.new(10)
	village.enemies = [player_village]
	var guard: Villager = _soldier(village, Vector3(5, 0, 5))
	var far: Villager = _soldier(player_village, Vector3(60, 0, 0))
	ai.think()
	assert_bool(guard.is_attacking()).is_false()  # weit weg: kein Grund
	far.global_position = Vector3(25, 0, 0)
	ai.think()
	assert_object(guard.foe()).is_same(far)  # weiter weg als seine Sichtweite, aber im Schutzkreis des Dorfes
	village.enemies.clear()


## Lockt man sie vom Dorf weg, kehren sie um, statt bis vor fremde Türme mitzulaufen. Wer sie dabei trifft, den greifen sie wieder an.
func test_guards_let_an_intruder_go() -> void:
	var ai: AiVillage = _brain([], {"first_after": 1000.0, "size": 3, "defend_radius": 30.0})
	var village: Village = ai.village
	var player_village := Village.new(10)
	village.enemies = [player_village]
	var guard: Villager = _soldier(village, Vector3(5, 0, 5))
	var lure: Villager = _soldier(player_village, Vector3(25, 0, 0))
	ai.think()
	var run_to := func(x: float, ahead: float) -> void:
		guard.global_position = Vector3(ai.center.x + x, 0, 1.5)
		lure.global_position = guard.global_position + Vector3(ahead, 0, 0)
		ai.think()
	run_to.call(44.0, 8.0)
	assert_object(guard.foe()).is_same(lure)
	run_to.call(46.0, 1.0)
	assert_object(guard.foe()).is_same(lure)  # er hat ihn erreicht: zu Ende kämpfen
	run_to.call(46.0, 8.0)
	assert_object(guard.foe()).is_null()
	assert_float(guard._goal.distance_to(ai.center)).is_less(5.0)
	guard._look_out()
	assert_object(guard.foe()).is_null()
	guard.take_damage(1.0, lure)
	assert_object(guard.foe()).is_same(lure)
	village.enemies.clear()


## Kehrt ein Angriff um, geht der Trupp heim und lässt sich dabei nicht einer nach dem anderen erschlagen: Wer getroffen wird, wehrt sich.
## Ebenso, wer nach einem Kampf noch draußen stand.
func test_raiders_on_their_way_home_hit_back() -> void:
	for raids: bool in [true, false]:
		var ai: AiVillage = _brain([], {"first_after": 1000.0, "size": 3, "defend_radius": 30.0})
		var player_village := Village.new(10)
		ai.village.enemies = [player_village]
		var soldier: Villager = _soldier(ai.village, Vector3(55, 0, 0))
		var foe: Villager = _soldier(player_village, Vector3(56, 0, 0))
		if raids:
			ai.village.raid.append(soldier)
			ai._turn_back()
		else:
			ai.think()
		assert_float(soldier._goal.distance_to(ai.center)).is_less(5.0)
		soldier._look_out()
		assert_object(soldier.foe()).is_null()  # von selbst fängt er unterwegs nichts an
		soldier.take_damage(1.0, foe)
		assert_object(soldier.foe()).is_same(foe)
		ai.village.enemies.clear()


## Merkt sich nur, was es bauen würde: ohne Welt gibt es keine Bauplätze.
class PaperVillage extends AiVillage:
	var built: Array[String] = []

	func _build(id: String) -> bool:
		built.append(id)
		return true


func _paper_brain(plan: Array, buildings: Dictionary) -> PaperVillage:
	var village: Village = _brain([]).village
	var ai: PaperVillage = auto_free(PaperVillage.new())
	ai.configure(village, {"plan": plan, "think_seconds": 2.0}, buildings, UNITS, ITEMS)
	village.add_stock("wood", 200)
	return ai


func test_brain_skips_buildings_of_a_later_age() -> void:
	var ai: PaperVillage = _paper_brain([{"build": "smelter"}, {"build": "hut"}], {"smelter": {"age": 2, "cost": {"wood": 5}}, "hut": BUILDINGS["hut"]})
	ai.think()
	assert_array(ai.built).contains_exactly(["hut"])


## Auch er braucht für den Wächter im Turm einen Platz im Dorf. Ist es voll, kommt erst eine Hütte.
func test_brain_makes_room_for_the_guard_of_a_tower() -> void:
	var ai: PaperVillage = _paper_brain([{"build": "watchtower"}], {"hut": BUILDINGS["hut"], "watchtower": {"cost": {"wood": 20}, "population": -1}})
	for i: int in 3:
		_soldier(ai.village, Vector3(i, 0, 5))
	ai.think()
	assert_array(ai.built).contains_exactly(["watchtower"])
	_soldier(ai.village, Vector3(3, 0, 5))  # Steinzeit: Platz für 4
	ai.think()
	assert_array(ai.built).contains_exactly(["watchtower", "hut"])


func test_brain_builds_no_house_when_the_unit_limit_is_reached() -> void:
	var ai: PaperVillage = _paper_brain([{"train": "clubman", "count": 9}], BUILDINGS)
	ai.village.unit_limit = 4
	_building(ai.village, "barracks", Vector3i(10, 0, 0))
	for i: int in 3:
		_soldier(ai.village, Vector3(i, 0, 5))
	ai.think()
	assert_int(ai.village.queued_units()).is_equal(1)  # der Vierte ist in Ausbildung: voll
	ai.think()
	assert_array(ai.built).is_empty()


## Ohne Lager und nach dem Sieg hielte ihn nichts mehr in seinem Dorf: Dann ist er weg, statt der Figur bis nach Hause nachzulaufen.
func test_leader_is_gone_without_a_storehouse_and_after_the_end() -> void:
	for won: bool in [false, true]:
		var ai: AiVillage = _brain_with_leader()
		ai.think()
		var leader: Node3D = ai.village.leader
		if won:
			ai.give_up()
		else:
			ai.village.remove_building(ai.village.buildings[0])
			ai.think()
		assert_object(ai.village.leader).is_null()
		assert_bool(leader.is_queued_for_deletion()).is_true()


## Mana gräbt niemand aus dem Berg: Die Sammler holen Kristall, und vor dem Bezahlen macht der Schrein gerade so viel daraus, wie fehlt.
func test_brain_makes_mana_from_crystal() -> void:
	var shrine: Dictionary = {"size": [2, 2, 2], "convert": {"input": {"crystal": 1}, "output": {"mana": 10}}}
	assert_dict(AiVillage.raw_needs({"mana": 45, "stone": 5}, {"shrine": shrine}, {"crystal": 2})).is_equal({"crystal": 3, "stone": 5})
	var ai: AiVillage = _brain([{"research": "portal_lore"}])  # 10 Kristall und 40 Mana
	var village: Village = ai.village
	village.research.age = 5
	village.research.researched["rune_mastery"] = true
	village.research.points = 250.0
	_building(village, "hut", Vector3i(10, 0, 0)).data = shrine
	village.add_stock("crystal", 13)
	ai.think()
	assert_dict(village.stock).is_equal({"crystal": 9, "mana": 40})
	assert_dict(village.planner.needs).is_equal({"crystal": 1})
	village.add_stock("crystal", 3)
	ai.think()
	assert_bool(village.research.researched.has("portal_lore")).is_true()
	assert_dict(village.stock).is_equal({"crystal": 2})
	# Was für Früheres zurückliegt, wird nicht zu Mana: Für die Runenkunde (3 Kristalle) fehlen noch die Punkte.
	village.research.researched.erase("portal_lore")
	ai._plan = [{"research": "rune_lore"}, {"research": "portal_lore"}]
	village.add_stock("crystal", 3)
	ai.think()
	assert_dict(village.stock).is_equal({"crystal": 3, "mana": 20})
	# Auf das Portal spart er, ehe er es bauen darf: Darum steht es im Plan schon ab Minute 75, nicht erst nach der Portalkunde.
	ai._buildings = GameData.load_json(GameData.BUILDINGS_PATH)
	ai._plan = [{"build": "great_portal"}]
	ai.think()
	assert_dict(village.stock).is_equal({"mana": 50})
	assert_int(village.planner.needs["crystal"]).is_equal(15)


## Ein fertiges Großes Portal dieses Volkes, noch aus.
func _portal(village: Village, corner: Vector3i) -> Portal:
	var building: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	add_child(building)
	building.setup("great_portal", GameData.load_json(GameData.BUILDINGS_PATH)["great_portal"], corner, false, village)
	village.buildings.append(building)
	return building.portal


## Wer weit vom Dorf weg ist, hält sein Gelände selbst geladen: Sonst bliebe er stehen, wo weder ein Hauptlager noch die Figur es hält.
func test_soldiers_far_from_home_take_their_ground_along() -> void:
	var ai: AiVillage = _brain([])
	var soldiers: Array = [Vector3(60, 0, 0), Vector3(70, 0, 0)].map(func(at: Vector3) -> Villager: return _soldier(ai.village, at))
	ai.village.raid.assign(soldiers)
	for round: int in 2:
		ai.think()
	assert_array(soldiers.map(func(soldier: Villager) -> int: return soldier.find_children("*", "VoxelViewer", false, false).size())).is_equal([0, 1])


## Läuft das Portal des Spielers, zieht sofort jeder los, auch die Wache, und Neue folgen zu dritt. Häuser am Weg zählen dann nicht, wer
## kämpft schon, aber nur, solange er in Sicht ist: Sonst lockte die Figur alle fort.
func test_brain_storms_a_running_portal_with_everyone() -> void:
	var ai: AiVillage = _brain([], {"first_after": 1000.0, "size": 2, "guard": 2, "growth": 1, "pause": 50.0, "defend_radius": 30.0})
	var player_village := Village.new(10)
	ai.village.enemies = [player_village]
	_building(player_village, "hut", Vector3i(100, 0, 0))
	var portal: Portal = _portal(player_village, Vector3i(200, 0, 0))
	var soldiers: Array[Villager] = []
	var foes := func(joining: int) -> Array:
		for i: int in joining:
			soldiers.append(_soldier(ai.village, Vector3(5 + i, 0, 5)))
		ai.think()
		return soldiers.map(func(soldier: Villager) -> int: return [null, portal.building].find(soldier.foe()))
	assert_array(foes.call(3)).is_equal([0, 0, 0])  # aus ist aus
	portal.start()
	assert_array(foes.call(0)).is_equal([1, 1, 1])
	assert_array(foes.call(2)).is_equal([1, 1, 1, 0, 0])
	assert_array(foes.call(1)).is_equal([1, 1, 1, 1, 1, 1])
	soldiers[0].global_position = Vector3(97, 0, 0)
	assert_array(foes.call(0)).is_equal([1, 1, 1, 1, 1, 1])
	var guard: Villager = _soldier(player_village, Vector3(105, 0, 0))
	assert_array(foes.call(0)).is_equal([-1, 1, 1, 1, 1, 1])
	assert_object(soldiers[0].foe()).is_same(guard)
	guard.global_position.x = 140.0
	assert_array(foes.call(0)).is_equal([1, 1, 1, 1, 1, 1])
	for soldier: Villager in soldiers.slice(0, 5):
		soldier.take_damage(999.0)
	soldiers.assign([soldiers[5]])
	await get_tree().process_frame
	ai._time = 290.0  # kein Angriff dauert so lange, dieser schon
	assert_array(foes.call(0)).is_equal([1])
	assert_int(ai._attack_size).is_equal(2)
	portal.building.take_damage(99999.0)
	await get_tree().process_frame
	ai.think()
	assert_bool(soldiers[0].is_attacking()).is_false()  # geschafft: heim
	assert_array([ai._next_attack, ai._attack_size]).is_equal([340.0, 3])  # wie nach jedem Angriff
	ai.village.enemies.clear()


## Sein eigenes schaltet er ein, sobald es steht. Dann bleiben alle daheim, und wer unterwegs ist, kehrt um. Laufen beide, zählt für ihn das,
## welches zuerst fertig wäre.
func test_brain_switches_its_portal_on_and_stays_at_home() -> void:
	var ai: AiVillage = _brain([], {"first_after": 100.0, "size": 2, "pause": 50.0, "defend_radius": 30.0})
	var player_village := Village.new(10)
	ai.village.enemies = [player_village]
	var hut: Building = _building(player_village, "hut", Vector3i(200, 0, 0))
	var soldiers: Array[Villager] = [_soldier(ai.village, Vector3(5, 0, 5)), _soldier(ai.village, Vector3(6, 0, 5))]
	var foes := func(time: float) -> Array:
		ai._time = time
		ai.think()
		return soldiers.map(func(soldier: Villager) -> Node3D: return soldier.foe())
	assert_array(foes.call(100.0)).is_equal([hut, hut])
	var own: Portal = _portal(ai.village, Vector3i(10, 0, 0))
	assert_array(foes.call(102.0)).is_equal([null, null])
	assert_float(own.left).is_greater(299.0)
	assert_array(foes.call(500.0)).is_equal([null, null])  # auch kein neuer Angriff
	var theirs: Portal = _portal(player_village, Vector3i(220, 0, 0))
	theirs.start()
	theirs.left = own.left + 5.0
	assert_array(foes.call(502.0)).is_equal([null, null])
	theirs.left = own.left - 5.0
	assert_array(foes.call(504.0)).is_equal([theirs.building, theirs.building])
	ai.village.enemies.clear()
