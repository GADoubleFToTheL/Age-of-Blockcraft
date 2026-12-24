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
func test_people_text() -> void:
	assert_str(Hud.people_text(_village)).is_equal("Leute 0/2")
	var store: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	store.setup("storehouse", GameData.load_json(GameData.BUILDINGS_PATH)["storehouse"], Vector3i.ZERO, false, _village)
	_village.buildings.append(store)
	_village.units.append(auto_free(Node3D.new()))
	store.train_queue.append("clubman")
	store.waiting = 1
	assert_str(Hud.people_text(_village)).is_equal("Leute 2/2 (1 wartet auf Platz)")  # Leistungsgrenze: eine Hütte hilft nicht mehr
	store.waiting = 2
	assert_str(Hud.people_text(_village)).is_equal("Leute 2/2 (2 warten auf Platz)")


func test_stock_text() -> void:
	assert_str(Hud.stock_text({}, {})).is_equal("Vorrat: noch leer")
	assert_str(Hud.stock_text({"wood": 12, "stone": 5}, {"wood": {"name": "Holz"}, "stone": {"name": "Stein"}})) \
		.is_equal("Vorrat: Holz 12 · Stein 5")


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


func test_direction_text_is_relative_to_view() -> void:
	var north := Vector3(0, 0, -1)  # Blick nach −z
	assert_str(Hud.direction_text(Vector3.ZERO, north, Vector3(0, 0, -152))).is_equal("152 Blöcke, vorne")
	assert_str(Hud.direction_text(Vector3.ZERO, north, Vector3(100, 30, 0))).is_equal("100 Blöcke, rechts")  # Höhe zählt nicht
	assert_str(Hud.direction_text(Vector3.ZERO, north, Vector3(-50, 0, 0))).is_equal("50 Blöcke, links")
	assert_str(Hud.direction_text(Vector3.ZERO, north, Vector3(0, 0, -1.2))).is_equal("1 Block, vorne")
	assert_str(Hud.direction_text(Vector3.ZERO, north, Vector3(0, 0, 80))).is_equal("80 Blöcke, hinten")
	assert_str(Hud.direction_text(Vector3.ZERO, north, Vector3(30, 0, -40))).is_equal("50 Blöcke, rechts vorne")
	assert_str(Hud.direction_text(Vector3(10, 5, 10), Vector3(1, -0.5, 0), Vector3(10, 0, 30))).is_equal("20 Blöcke, rechts")
