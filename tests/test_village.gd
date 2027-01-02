extends GdUnitTestSuite
## Dorf-Vorrat: Abgeben, Bezahlen (erst Vorrat, dann Inventar), Obergrenze für Dorfbewohner.

const ITEMS: Dictionary = {"wood": {"stack_size": 64}, "stone": {"stack_size": 64}}

var _inventory: Inventory
var _village: Village


func before_test() -> void:
	_inventory = Inventory.new(ITEMS, 3, 3)
	_village = Village.new(2)


func test_add_stock() -> void:
	_village.add_stock("wood", 5)
	_village.add_stock("wood", 3)
	_village.add_stock("stone", 0)  # nichts
	assert_dict(_village.stock).is_equal({"wood": 8})


func test_pay_from_stock_only() -> void:
	_village.add_stock("wood", 30)
	_inventory.add("wood", 10)
	assert_bool(_village.pay({"wood": 20}, _inventory)).is_true()
	assert_int(_village.get_stock("wood")).is_equal(10)
	assert_int(_inventory.count("wood")).is_equal(10)  # Inventar unberührt


func test_pay_mixed_stock_and_inventory() -> void:
	_village.add_stock("wood", 5)
	_inventory.add("wood", 70)  # zwei Stapel
	assert_bool(_village.pay({"wood": 20}, _inventory)).is_true()
	assert_bool(_village.stock.has("wood")).is_false()  # Vorrat leer, Eintrag weg
	assert_int(_inventory.count("wood")).is_equal(55)


func test_pay_refused_when_short() -> void:
	_village.add_stock("wood", 5)
	_inventory.add("wood", 10)
	assert_dict(_village.missing({"wood": 20, "stone": 2}, _inventory)).is_equal({"wood": 5, "stone": 2})
	assert_bool(_village.pay({"wood": 20}, _inventory)).is_false()
	assert_int(_village.get_stock("wood")).is_equal(5)  # nichts bezahlt
	assert_int(_inventory.count("wood")).is_equal(10)


func test_unit_limit() -> void:
	assert_bool(_village.has_room_for_unit()).is_true()
	_village.units.append(auto_free(Node3D.new()))
	_village.units.append(auto_free(Node3D.new()))
	assert_bool(_village.has_room_for_unit()).is_false()


## Wer ausgebildet wird, hat seinen Platz schon; wer noch auf einen wartet, steht dahinter.
func test_who_waits_for_a_place() -> void:
	assert_str(VillagePanel.waiting_text(_village)).is_empty()
	var store: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	store.setup("storehouse", GameData.load_json(GameData.BUILDINGS_PATH)["storehouse"], Vector3i.ZERO, false, _village)
	_village.buildings.append(store)
	_village.units.append(auto_free(Node3D.new()))
	store.train_queue.append("clubman")
	store.waiting = 1
	assert_int(_village.head_count()).is_equal(2)
	assert_str(VillagePanel.waiting_text(_village)).is_equal("1 wartet auf Platz")  # Leistungsgrenze: eine Hütte hilft nicht mehr
	store.waiting = 2
	assert_str(VillagePanel.waiting_text(_village)).is_equal("2 warten auf Platz")


func test_village_without_inventory_pays_from_stock_only() -> void:
	_village.add_stock("wood", 25)  # Gegner-Volk: keine Figur, kein Inventar
	assert_dict(_village.missing({"wood": 30, "stone": 2}, null)).is_equal({"wood": 5, "stone": 2})
	assert_bool(_village.pay({"wood": 30}, null)).is_false()
	assert_bool(_village.pay({"wood": 20}, null)).is_true()
	assert_int(_village.get_stock("wood")).is_equal(5)


func test_villages_keep_separate_stock_but_see_each_others_buildings() -> void:
	var enemy := Village.new(2)
	_village.enemies = [enemy]
	enemy.enemies = [_village]
	enemy.add_stock("wood", 50)
	assert_int(_village.get_stock("wood")).is_equal(0)
	assert_bool(_village.pay({"wood": 10}, _inventory)).is_false()  # fremder Vorrat zählt nicht
	var own: Node3D = auto_free(Node3D.new())
	var foreign: Node3D = auto_free(Node3D.new())
	_village.buildings.append(own)
	enemy.buildings.append(foreign)
	assert_array(_village.all_buildings()).contains_exactly([own, foreign])
	assert_array(enemy.all_buildings()).contains_exactly([foreign, own])
	assert_array(_village.buildings).contains_exactly([own])  # die eigene Liste bleibt unverändert
	_village.enemies.clear()
	enemy.enemies.clear()


## Auf dem Kompass steht rechts, was rechts liegt. Was hinter einem ist, klebt mit Pfeil am näheren Rand, und benannt ist nur das wichtigste in der
## Mitte. Bei der Entfernung zählt die Höhe nicht.
func test_the_compass_points_where_you_look() -> void:
	var compass: Compass = auto_free(Compass.new())
	add_child(compass)
	var at := func(from: Vector3, view: Vector3, goals: Array) -> Array:
		compass.marks.assign(goals.map(func(goal: Vector3) -> Dictionary: return {"name": "Ziel", "at": goal, "picture": Compass.FLAG}))
		compass.show_from(from, view)
		return compass.places().map(func(place: Dictionary) -> Array:
			return [signf(roundf(place["x"] - compass.size.x / 2.0)), place["side"], place["named"], compass.distance(place["mark"])])
	var north := Vector3(0, 0, -1)  # Blick nach −z
	assert_array(at.call(Vector3.ZERO, north, [Vector3(0, 0, -152), Vector3(1, 0, -90)])).is_equal([[0.0, 0, true, 152], [1.0, 0, false, 90]])
	assert_float(compass.places()[1]["x"] - compass.places()[0]["x"]).is_equal(Compass.BESIDE_IT)  # fast dieselbe Richtung: Das zweite rückt daneben
	assert_array(at.call(Vector3.ZERO, north, [Vector3(30, 9, -40), Vector3(-50, 0, -1)])).is_equal([[1.0, 0, false, 50], [-1.0, 0, false, 50]])
	assert_array(at.call(Vector3.ZERO, north, [Vector3(3, 0, 80), Vector3(-3, 0, 80)])).is_equal([[1.0, 1, false, 80], [-1.0, -1, false, 80]])
	assert_array(at.call(Vector3(10, 5, 10), Vector3(1, -0.5, 0), [Vector3(10.4, 0, 30)])).is_equal([[1.0, 0, false, 20]])
	at.call(Vector3.ZERO, north, [Vector3(80, 0, -9), Vector3(3, 0, 80), Vector3(9, 0, 80), Vector3(80, 0, -8)])  # am Rand drängeln sich vier
	var places: Array = compass.places().map(func(place: Dictionary) -> float: return place["x"])
	assert_float(places.max() + Compass.SIGN / 2.0).is_less_equal(compass.size.x)
	var last: Dictionary = compass.places().filter(func(place: Dictionary) -> bool: return place["side"] == 1)[0]  # Ein Buchstabe unter seinem Pfeil fehlt, gleich daneben steht er
	assert_array([0.0, 30.0, 39.0, 41.0, -23.0, -25.0].map(func(beside: float) -> bool: return Compass.covers(last, last["x"] + beside))) \
		.is_equal([true, true, true, false, true, false])
	places.sort()
	for i: int in 3:
		assert_float(places[i + 1] - places[i]).is_greater(Compass.SIGN)
	for i: int in 720:  # einmal rundherum: Der Platz rechts daneben findet sich überall, auch wo beim Rechnen gerundet wird
		var goal: Vector3 = north.rotated(Vector3.UP, i * PI / 360.0) * 80.0
		at.call(Vector3.ZERO, north, [goal, goal.rotated(Vector3.UP, -0.01)])
		assert_float(absf(compass.places()[1]["x"] - compass.places()[0]["x"])).is_greater(Compass.SIGN)
