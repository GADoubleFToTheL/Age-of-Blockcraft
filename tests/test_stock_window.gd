extends GdUnitTestSuite
## Dorf-Vorrat am Lager: Rohstoffe ins Inventar nehmen.

const ITEMS: Dictionary = {"wood": {"name": "Holz", "stack_size": 64}, "stone": {"name": "Stein", "stack_size": 64},
	"backpack": {"name": "Rucksack", "stack_size": 1}}

var _village: Village
var _inventory: Inventory


func before_test() -> void:
	_village = Village.new(10)
	_village.add_stock("wood", 100)
	_inventory = Inventory.new(ITEMS, 1, 1)


func test_take_moves_from_stock_to_inventory() -> void:
	assert_int(StockWindow.take("wood", 1, _village, _inventory)).is_equal(1)
	assert_int(_village.get_stock("wood")).is_equal(99)
	assert_int(_inventory.count("wood")).is_equal(1)


func test_take_is_limited_by_stock_and_free_space() -> void:
	_village.add_stock("stone", 5)
	assert_int(StockWindow.take("stone", 64, _village, _inventory)).is_equal(5)  # mehr liegt nicht im Vorrat
	assert_bool(_village.stock.has("stone")).is_false()
	assert_int(StockWindow.take("wood", 64, _village, _inventory)).is_equal(64)
	assert_int(StockWindow.take("wood", 64, _village, _inventory)).is_equal(0)  # beide Felder belegt
	assert_int(_village.get_stock("wood")).is_equal(36)
	assert_int(StockWindow.take("stone", 1, _village, _inventory)).is_equal(0)  # nichts mehr da


func test_window_has_a_row_per_item_and_buttons_take() -> void:
	var window: StockWindow = auto_free(StockWindow.new())
	add_child(window)
	window.setup(_village, _inventory, ITEMS)
	window.open()
	assert_int(window.get_buttons("wood").size()).is_equal(2)
	(window.get_buttons("wood")[1] as Button).pressed.emit()  # Stapel nehmen
	assert_int(_inventory.count("wood")).is_equal(64)
	(window.get_buttons("wood")[0] as Button).pressed.emit()
	assert_int(_village.get_stock("wood")).is_equal(35)
	_village.add_stock("stone", 3)  # neuer Rohstoff: Zeile kommt dazu
	await await_idle_frame()
	assert_int(window.get_buttons("stone").size()).is_equal(2)
	_village.add_stock("backpack", 2)  # nicht stapelbar: kein zweiter, gleicher Knopf
	await await_idle_frame()
	assert_int(window.get_buttons("backpack").size()).is_equal(1)
	_inventory.add("wood", 63)  # Inventar voll: Knöpfe aus
	await await_idle_frame()
	assert_bool((window.get_buttons("stone")[0] as Button).disabled).is_true()
	assert_bool((window.get_buttons("wood")[0] as Button).disabled).is_true()
