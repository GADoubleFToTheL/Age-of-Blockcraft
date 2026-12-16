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


func test_slot_shows_the_picture_from_the_data_or_the_colour() -> void:
	var items: Dictionary = {
		"stone": {"name": "Stein", "color": "#808080", "icon": "blocks/stone"},
		"pouch": {"name": "Beutel", "color": "#8b5a2b"},
		"broken": {"name": "Kaputt", "color": "#ff0000", "icon": "gibt/es-nicht"},
	}
	var slot: ItemSlot = auto_free(ItemSlot.new())
	slot.show_slot({"item": "stone", "count": 3}, items)
	assert_object(slot._icon.texture).is_not_null()
	assert_bool(slot._swatch.visible).is_false()
	slot.show_slot({"item": "pouch", "count": 1}, items)
	assert_object(slot._icon.texture).is_null()
	assert_bool(slot._swatch.visible).is_true()
	slot.show_slot({"item": "broken", "count": 1}, items)  # fehlendes Bild: Farbfeld statt Absturz
	assert_object(slot._icon.texture).is_null()
	assert_bool(slot._swatch.visible).is_true()
	slot.show_slot({}, items)
	assert_object(slot._icon.texture).is_null()
	assert_bool(slot._swatch.visible).is_false()


func test_every_item_picture_in_the_data_exists() -> void:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	for id: String in items:
		if items[id].has("icon"):
			assert_object(ItemSlot.icon_of(items[id])).override_failure_message(
				"Bild '%s.png' von '%s' fehlt in assets/" % [items[id]["icon"], id]).is_not_null()


func test_all_windows_share_one_look() -> void:
	var hud: Hud = auto_free((load("res://scenes/ui/hud.tscn") as PackedScene).instantiate())
	add_child(hud)
	var look := (hud.get_node("InventoryWindow") as Control).theme
	assert_object(look).is_not_null()
	for kind: String in ["PanelContainer", "Button", "ProgressBar"]:
		assert_bool(look.get_stylebox_list(kind).size() > 0).override_failure_message("Aussehen für %s fehlt" % kind).is_true()
	for child: Node in hud.get_children():
		if child is Control:
			assert_object((child as Control).theme).override_failure_message("%s ohne Aussehen" % child.name).is_same(look)
	var later := Control.new()  # z. B. das Spielende-Fenster: kommt erst später dazu
	hud.add_child(later)
	assert_object(later.theme).is_same(look)
