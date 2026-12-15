extends GdUnitTestSuite
## Inventar-Fenster: Tauschen durch Anklicken von zwei Feldern.

var _inventory: Inventory
var _window: InventoryWindow


func before_test() -> void:
	_inventory = Inventory.new({"dirt": {"stack_size": 64}, "stone": {"stack_size": 64}}, 2, 2)
	_inventory.add("dirt", 5)
	_inventory.add("stone", 64)
	_inventory.add("stone", 1)  # Feld 0 Erde, Feld 1 Stein ×64, Feld 2 Stein ×1, Feld 3 leer
	_window = auto_free(InventoryWindow.new())
	_window.setup(_inventory, {})


func test_two_clicks_swap_slots() -> void:
	_window.click_slot(0)
	assert_int(_window.get_marked()).is_equal(0)
	_window.click_slot(3)
	assert_dict(_inventory.get_slot(0)).is_empty()
	assert_dict(_inventory.get_slot(3)).is_equal({"item": "dirt", "count": 5})
	assert_int(_window.get_marked()).is_equal(-1)


func test_same_slot_twice_unmarks() -> void:
	_window.click_slot(1)
	_window.click_slot(1)
	assert_int(_window.get_marked()).is_equal(-1)
	assert_dict(_inventory.get_slot(1)).is_equal({"item": "stone", "count": 64})


func test_close_forgets_mark() -> void:
	_window.click_slot(1)
	_window.close()
	_window.click_slot(2)  # markiert neu, tauscht nicht
	assert_dict(_inventory.get_slot(1)).is_equal({"item": "stone", "count": 64})
	assert_int(_window.get_marked()).is_equal(2)


func test_window_shows_all_slots() -> void:
	assert_int(_window.find_children("*", "ItemSlot", true, false).size()).is_equal(_inventory.size() + 1)  # + Rüstungsfeld


func test_armor_slot_takes_only_armor() -> void:
	var items: Dictionary = {"dirt": {"stack_size": 64}, "coat": {"stack_size": 1, "equipment": {"slot": "armor"}}}
	_inventory = Inventory.new(items, 2, 0)
	_inventory.add("dirt", 1)
	_inventory.add("coat", 1)
	_window = auto_free(InventoryWindow.new())
	_window.setup(_inventory, items)
	_window.click_slot(0)
	_window.click_slot(InventoryWindow.ARMOR)  # Erde: abgelehnt
	assert_dict(_inventory.armor).is_empty()
	_window.click_slot(InventoryWindow.ARMOR)
	_window.click_slot(1)  # andersherum markiert geht auch
	assert_str(_inventory.armor["item"]).is_equal("coat")
	assert_dict(_inventory.get_slot(1)).is_empty()
	assert_int(_window.get_marked()).is_equal(-1)
