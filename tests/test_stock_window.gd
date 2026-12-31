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


func _open(items: Dictionary = ITEMS, recipes: Dictionary = {}) -> StockWindow:
	var screen: SubViewport = auto_free(SubViewport.new())
	screen.size = Vector2i(1152, 648)
	add_child(screen)
	var window := StockWindow.new()
	window.theme = WindowFrame.look()
	screen.add_child(window)
	window.setup(_village, _inventory, items, recipes, load("res://assets/icons/buildings/storehouse.png"))
	window.open()
	await _settle()
	return window


func _settle() -> void:
	for i: int in 3:
		await get_tree().process_frame


## Ein echter Mausklick auf die Sorte.
func _click(window: StockWindow, item_id: String, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = down
		event.position = window._slots[item_id].get_global_rect().get_center()
		window.get_viewport().push_input(event)
	await _settle()


func test_left_takes_a_stack_and_right_takes_one() -> void:
	_village.add_stock("backpack", 2)
	_village.add_stock("stone", 3)
	var window: StockWindow = await _open()
	assert_array(window._slots.keys()).is_equal(["wood", "stone", "backpack"])  # wie in items.json, nicht wie sie hereinkamen
	assert_str(window._slots["wood"]._count.text).is_equal("100")
	await _click(window, "wood")
	assert_int(_inventory.count("wood")).is_equal(64)
	assert_str(window._slots["wood"]._count.text).is_equal("36")
	await _click(window, "stone", MOUSE_BUTTON_RIGHT)
	assert_array([_inventory.count("stone"), _village.get_stock("stone")]).is_equal([1, 2])
	window._slots["wood"].mouse_entered.emit()
	assert_str(window._info.text).is_equal("Holz: 36 im Dorf, 64 bei dir")
	await _click(window, "wood")  # beide Felder sind belegt: nichts geht verloren, und es steht da, warum
	assert_array([_inventory.count("wood"), _village.get_stock("wood")]).is_equal([64, 36])
	assert_str(window._info.text).is_equal("Inventar voll")
	window._slots["wood"].mouse_exited.emit()
	assert_str(window._info.text).starts_with("Zum Herstellen")


## Was ausgeht, bleibt blass an seinem Platz: Sonst nimmt der nächste schnelle Klick die Sorte daneben.
func test_an_emptied_item_keeps_its_place_until_the_window_closes() -> void:
	_village.add_stock("stone", 5)
	_village.add_stock("backpack", 1)
	var window: StockWindow = await _open()
	await _click(window, "stone")
	assert_array(window._slots.keys()).is_equal(["wood", "stone", "backpack"])
	assert_float(window._slots["stone"]._icon.modulate.a + window._slots["stone"]._swatch.modulate.a).is_less(1.0)
	_village.add_stock("stone", 7)
	await _settle()
	assert_str(window._slots["stone"]._count.text).is_equal("7")
	_village.pay({"stone": 7, "wood": 100, "backpack": 1}, null)
	window.close()
	window.open()
	await _settle()
	assert_array(window._slots.keys()).is_empty()
	assert_int(window._rack.get_child_count()).is_equal(1)  # ein leeres Brett
	assert_str(window._info.text).is_equal("Der Vorrat ist leer.")
	_village.add_stock("stone", 1)  # neue Sorte bei offenem Fenster: Feld kommt dazu
	await _settle()
	assert_array(window._slots.keys()).is_equal(["stone"])


## Eine neue Sorte schiebt nichts unter der Maus weg: Sie kommt dazu, sobald die Maus auf keiner mehr steht.
func test_a_new_item_waits_while_something_is_pointed_at() -> void:
	_village.add_stock("backpack", 1)
	var window: StockWindow = await _open()
	var slot: ItemSlot = window._slots["backpack"]
	slot.mouse_entered.emit()
	_village.add_stock("stone", 5)
	await _settle()
	assert_array(window._slots.keys()).is_equal(["wood", "backpack"])
	assert_object(window._slots["backpack"]).is_same(slot)
	assert_str(window._info.text).is_equal("Rucksack: 1 im Dorf, 0 bei dir")
	slot.mouse_exited.emit()
	window._slots["wood"].mouse_entered.emit()  # hinüber zur nächsten
	await _settle()
	assert_array(window._slots.keys()).is_equal(["wood", "backpack"])
	window._slots["wood"].mouse_exited.emit()
	await _settle()
	assert_array(window._slots.keys()).is_equal(["wood", "stone", "backpack"])


## Gleiches steht beisammen, jedes Ding genau einmal: Rohstoffe zuerst, dann wie die Reiter an der Werkbank.
func test_the_rack_keeps_like_with_like() -> void:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var kinds: Dictionary[String, Array] = StockWindow.kinds(items, GameData.load_json(GameData.RECIPES_PATH))
	assert_array(kinds.keys()).is_equal(["Rohstoffe", "Alltag", "Werkzeuge", "Waffen", "Rüstung", "Bauen"])
	var all: Array = kinds.values().reduce(func(sum: Array, some: Array) -> Array: return sum + some, [])
	assert_array(all).contains_exactly_in_any_order(items.keys())
	assert_array(kinds["Rohstoffe"]).contains(["wood", "bronze", "crystal"]).not_contains(["planks", "backpack"])
	assert_array(kinds["Alltag"]).contains(["planks", "backpack"])
	assert_array(kinds["Werkzeuge"].slice(0, 4)).is_equal(["wood_pickaxe", "wood_axe", "wood_shovel", "stone_pickaxe"])  # wie an der Werkbank


## Jedes Fach nennt seine Art. Auch wenn alles da ist, passt es bei der größten Oberfläche ohne Rollbalken auf den Bildschirm.
func test_the_whole_rack_fits_the_smallest_screen() -> void:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	for item_id: String in items:
		_village.add_stock(item_id, 1000)
	var window: StockWindow = await _open(items, GameData.load_json(GameData.RECIPES_PATH))
	assert_array(window._slots.keys()).has_size(items.size())
	var titles: Array = window._rack.get_children().map(func(shelf: Node) -> String: return shelf.get_child(0).get_child(0).text)
	assert_array(titles).is_equal(["Rohstoffe", "", "Alltag", "Werkzeuge", "Waffen", "Rüstung", "Bauen"])  # ohne Namen: zweiter Boden
	var scroll := window._rack.get_parent() as ScrollContainer
	assert_bool(scroll.get_v_scroll_bar().visible or scroll.get_h_scroll_bar().visible).is_false()
	assert_float(window._frame.size.x).is_less_equal(882.0)  # sonst schöbe der Kasten „Nächster Schritt“ es zur Seite
	assert_float(window._frame.size.y).is_less_equal(648.0 - 2.0 * WindowFrame.EDGE - WindowFrame.PICTURE_UP)
	for shelf: Control in window._rack.get_children():
		var title: Label = shelf.get_child(0).get_child(0)
		var words: float = title.get_theme_font("font").get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, title.get_theme_font_size("font_size")).x
		assert_float((shelf.get_child(0).get_child(1) as Control).global_position.x - title.global_position.x - words).is_greater_equal(10.0)
		assert_float(shelf.size.y).is_equal(StockWindow.SHELF + (InventoryWindow.GAP if title.text.is_empty() else 0))
		assert_bool(scroll.get_global_rect().encloses(shelf.get_global_rect())).is_true()
	for last: int in [0, 2, 3, 4, 6]:  # jede Reihe reicht bis an denselben Rand
		assert_float((window._rack.get_child(last) as Control).get_rect().end.x).is_equal(window._rack.size.x)


func test_four_digits_fit_the_field() -> void:
	_village.add_stock("stone", 9999)
	var window: StockWindow = await _open()
	assert_vector(window._slots["stone"].size).is_equal(StockWindow.SLOT)


## Nur mit der Tastatur: Pfeiltasten wählen, die Zeile darunter sagt, was es ist, Enter nimmt einen Stapel, die Leertaste ein Stück.
func test_the_keyboard_alone_takes_things() -> void:
	_village.add_stock("stone", 5)
	var window: StockWindow = await _open()
	var press := func(key: Key) -> void:
		for down: bool in [true, false]:
			var event := InputEventKey.new()
			event.keycode = key
			event.physical_keycode = key
			event.pressed = down
			window.get_viewport().push_input(event)
		await _settle()
	await press.call(KEY_RIGHT)
	assert_str(window._info.text).is_equal("Holz: 100 im Dorf, 0 bei dir")
	await press.call(KEY_SPACE)
	assert_int(_inventory.count("wood")).is_equal(1)
	await press.call(KEY_RIGHT)
	await press.call(KEY_ENTER)
	assert_array([_inventory.count("stone"), window._info.text]).is_equal([5, "Stein: 0 im Dorf, 5 bei dir"])
