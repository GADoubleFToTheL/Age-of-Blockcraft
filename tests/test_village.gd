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


func test_stock_text() -> void:
	assert_str(Hud.stock_text({}, {})).is_equal("Dorf: noch leer")
	assert_str(Hud.stock_text({"wood": 12, "stone": 5}, {"wood": {"name": "Holz"}, "stone": {"name": "Stein"}})) \
		.is_equal("Dorf: Holz 12 · Stein 5")
