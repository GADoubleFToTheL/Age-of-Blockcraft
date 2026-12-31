extends GdUnitTestSuite
## Inventar-Fenster: Stapel mit der Maus umlegen, Herstellen im Raster, Aussehen der Felder.

const Pseudo := preload("res://tests/pseudo_translation.gd")
const RECIPES: Dictionary = {
	"pile": {"pattern": ["D"], "key": {"D": "dirt"}, "result": {"item": "stone", "count": 2}},
	"wall": {"pattern": ["SSS"], "key": {"S": "stone"}, "result": {"item": "dirt", "count": 1}},
	"anvil": {"pattern": ["S"], "key": {"S": "stone"}, "result": {"item": "coat", "count": 1}, "at": "smithy"},
}
const BUILDINGS: Dictionary = {"bench": {"name": "Werkbank", "opens": "crafting"}, "smithy": {"name": "Schmiede", "opens": "crafting"}}
const ITEMS: Dictionary = {"dirt": {"stack_size": 64}, "stone": {"stack_size": 64},
	"coat": {"stack_size": 1, "equipment": {"slot": "armor"}}}

var _inventory: Inventory
var _window: InventoryWindow


func before_test() -> void:
	_inventory = Inventory.new(ITEMS, 2, 2)
	_inventory.add("dirt", 5)
	_inventory.add("stone", 64)
	_inventory.add("stone", 1)  # Feld 0 Erde, Feld 1 Stein ×64, Feld 2 Stein ×1, Feld 3 leer
	_window = auto_free(InventoryWindow.new())
	add_child(_window)
	_window.setup(_inventory, ITEMS)
	_window.setup_crafting(RECIPES, BUILDINGS, null)
	_window.open()


func after_test() -> void:
	Pseudo.speak("de")


func test_click_picks_up_and_puts_down() -> void:
	_window.click_slot(0)
	assert_dict(_inventory.hand).is_equal({"item": "dirt", "count": 5})
	assert_dict(_inventory.get_slot(0)).is_empty()
	assert_bool(_window._hand.visible).is_true()
	_window.click_slot(3)
	assert_dict(_inventory.get_slot(3)).is_equal({"item": "dirt", "count": 5})
	assert_dict(_inventory.hand).is_empty()
	assert_bool(_window._hand.visible).is_false()


func test_click_on_other_item_swaps_and_on_same_item_fills_up() -> void:
	_window.click_slot(0)
	_window.click_slot(2)  # Erde in der Hand, im Feld liegt Stein: tauschen
	assert_dict(_inventory.get_slot(2)).is_equal({"item": "dirt", "count": 5})
	assert_dict(_inventory.hand).is_equal({"item": "stone", "count": 1})
	_window.click_slot(1)  # voller Stapel Stein: nichts passt mehr dazu
	assert_dict(_inventory.hand).is_equal({"item": "stone", "count": 1})
	_inventory.remove_from_slot(1, 10)
	_window.click_slot(1)
	assert_dict(_inventory.get_slot(1)).is_equal({"item": "stone", "count": 55})
	assert_dict(_inventory.hand).is_empty()


func test_right_click_takes_half_and_puts_one() -> void:
	_window.click_slot(0, true)  # 5 Erde: 3 in die Hand, 2 bleiben
	assert_dict(_inventory.hand).is_equal({"item": "dirt", "count": 3})
	assert_dict(_inventory.get_slot(0)).is_equal({"item": "dirt", "count": 2})
	_window.click_slot(3, true)
	_window.click_slot(3, true)
	assert_dict(_inventory.get_slot(3)).is_equal({"item": "dirt", "count": 2})
	assert_dict(_inventory.hand).is_equal({"item": "dirt", "count": 1})


func test_close_puts_hand_and_grid_back() -> void:
	_window.click_slot(0)
	_window.click_slot(Inventory.GRID, true)  # 1 Erde ins Raster, 4 bleiben in der Hand
	_window.close()
	assert_dict(_inventory.hand).is_empty()
	assert_int(_inventory.count("dirt")).is_equal(5)
	assert_array(_inventory.grid_items()).is_equal(["", "", "", "", "", "", "", "", ""])


func test_full_inventory_keeps_the_rest_in_the_grid() -> void:
	var hints: Array[String] = []
	_window.hint.connect(func(text: String) -> void: hints.append(text))
	_window.click_slot(1, true)  # Stein teilen: 32 in der Hand
	_window.click_slot(3)  # … ins letzte freie Feld
	_window.click_slot(0)
	_window.click_slot(Inventory.GRID)  # 5 Erde ins Raster
	_inventory.add("stone", 191)  # währenddessen füllt sich das Inventar bis zum Rand
	_window.close()
	assert_dict(_inventory.grid[0]).is_equal({"item": "dirt", "count": 5})
	_inventory.hand = {"item": "coat", "count": 1}
	_window.close()
	_inventory.grid[0] = {}
	_window.close()
	assert_dict(_inventory.hand).is_equal({"item": "coat", "count": 1})
	assert_array(hints).is_equal(["Inventar voll – der Rest wartet im Raster",
		"Inventar voll – der Rest wartet am Mauszeiger und im Raster", "Inventar voll – der Rest wartet am Mauszeiger"])


func test_crafting_takes_one_from_each_cell_into_the_hand() -> void:
	_window.click_slot(0)
	_window.click_slot(Inventory.GRID + 4)  # liegt irgendwo im Raster
	assert_str(_window._result_slot.tooltip_text).is_equal("stone")
	_window.click_slot(InventoryWindow.RESULT)
	assert_dict(_inventory.hand).is_equal({"item": "stone", "count": 2})
	assert_dict(_inventory.grid[4]).is_equal({"item": "dirt", "count": 4})
	_window.click_slot(InventoryWindow.RESULT)  # gleiche Sorte in der Hand: kommt dazu
	assert_dict(_inventory.hand).is_equal({"item": "stone", "count": 4})
	assert_dict(_inventory.grid[4]).is_equal({"item": "dirt", "count": 3})


func test_crafting_refuses_when_the_hand_holds_something_else() -> void:
	_window.click_slot(0)
	_window.click_slot(Inventory.GRID, true)  # 1 Erde im Raster, 4 Erde noch in der Hand: das Ergebnis (Stein) passt nicht dazu
	_window.click_slot(InventoryWindow.RESULT)
	assert_dict(_inventory.hand).is_equal({"item": "dirt", "count": 4})
	assert_dict(_inventory.grid[0]).is_equal({"item": "dirt", "count": 1})
	assert_str(_window._problem.text).is_equal("Leg erst ab, was am Mauszeiger hängt")
	_window.click_slot(0)
	assert_str(_window._problem.text).is_empty()


## Was im Dorf-Vorrat liegt, zählt beim Herstellen nicht. Dann sagt der Grund, wo man es holt.
func test_missing_things_from_the_stock_must_be_fetched() -> void:
	var village := Village.new(10)
	var window: InventoryWindow = auto_free(InventoryWindow.new())
	window.setup(Inventory.new(ITEMS, 2, 2), ITEMS)
	window.setup_crafting(RECIPES, BUILDINGS, null, village)
	window.show_station("bench")
	window.open()
	window.choose("wall")
	assert_str(window._problem.text).is_equal("Es fehlen: 3 stone")
	village.stock = {"dirt": 9}
	window._refresh()
	assert_str(window._problem.text).is_equal("Es fehlen: 3 stone")
	village.stock["stone"] = 1
	window._refresh()
	assert_str(window._problem.text).is_equal("Es fehlen: 3 stone – Vorrat erst am Lager holen")


## Unterwegs stecken in fünf Mulden Stopfen, und ein Schild nennt die Werkbank.
func test_small_grid_shows_four_cells_and_refuses_big_patterns() -> void:
	assert_int(_window._grid_slots.filter(func(slot: ItemSlot) -> bool: return slot.visible).size()).is_equal(4)
	assert_bool(_window._sign.visible).is_true()
	_window.click_slot(1)
	for cell: int in 3:
		_window.click_slot(Inventory.GRID + cell, true)  # drei Stein nebeneinander: zu breit für unterwegs
	assert_str(_window._problem.text).starts_with("Braucht neun Mulden: Werkbank")
	_window.click_slot(3)  # Hand leeren
	_window.click_slot(InventoryWindow.RESULT)
	assert_dict(_inventory.hand).is_empty()
	# Es liegt etwas außerhalb der vier Felder: das ganze Raster bleibt sichtbar.
	assert_int(_window._grid_slots.filter(func(slot: ItemSlot) -> bool: return slot.visible).size()).is_equal(9)
	assert_bool(_window._sign.visible).is_false()
	_window.close()
	_window.show_station("bench")
	_window.open()
	assert_str(_window._title.text).is_equal("Werkbank")
	assert_int(_window._grid_slots.filter(func(slot: ItemSlot) -> bool: return slot.visible).size()).is_equal(9)
	_window.click_slot(3)
	for cell: int in 3:
		_window.click_slot(Inventory.GRID + 3 + cell, true)
	assert_str(_window._problem.text).is_empty()
	_window.click_slot(3)  # Rest Stein ablegen
	_window.click_slot(InventoryWindow.RESULT)
	assert_dict(_inventory.hand).is_equal({"item": "dirt", "count": 1})


func test_recipe_only_at_its_building() -> void:
	_window.click_slot(2)
	_window.click_slot(Inventory.GRID)
	assert_str(_window._problem.text).is_equal("Geht nur hier: Schmiede")
	_window.click_slot(InventoryWindow.RESULT)
	assert_dict(_inventory.hand).is_empty()
	_window.close()
	_window.show_station("smithy")
	_window.open()
	_window.click_slot(2)
	_window.click_slot(Inventory.GRID)
	_window.click_slot(InventoryWindow.RESULT)
	assert_dict(_inventory.hand).is_equal({"item": "coat", "count": 1})
	_window.close()
	_window.open()  # close() vergisst das Gebäude: wieder das kleine Raster
	assert_str(_window._title.text).is_equal("Inventar")


## Fenster mit den echten Rezepten in der kleinsten Bildgröße, an diesem Gebäude offen ("" = unterwegs).
func _open_real(station: String, researched: Array[String] = []) -> InventoryWindow:
	var screen: SubViewport = auto_free(SubViewport.new())
	screen.size = Vector2i(1152, 648)
	add_child(screen)
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var research := Research.new(GameData.load_json(GameData.TECHS_PATH), GameData.load_json(GameData.AGES_PATH), items)
	for id: String in researched:
		research.researched[id] = true
	_inventory = Inventory.new(items, 9, 18)
	var window := InventoryWindow.new()
	window.theme = WindowFrame.look()
	window.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.add_child(window)
	window.setup(_inventory, items)
	window.setup_crafting(GameData.load_json(GameData.RECIPES_PATH), GameData.load_json(GameData.BUILDINGS_PATH), research)
	window.show_station(station)
	window.open()
	for i: int in 3:
		await get_tree().process_frame
	return window


## Ein echter Mausklick auf dieses Feld oder diese Kachel.
func _click(target: Control, double: bool = false) -> void:
	var at: Vector2 = target.get_global_rect().get_center()
	await _drag(target.get_viewport(), at, at, MOUSE_BUTTON_LEFT, double)


## Dieser Reiter ist offen.
func _turn_to(window: InventoryWindow, group: String) -> void:
	window._tabs[group].button_pressed = true
	for i: int in 2:
		await get_tree().process_frame


## Die Maustaste an einer Stelle drücken und an einer anderen loslassen.
func _drag(screen: Viewport, from: Vector2, to: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT, double: bool = false) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = down
		event.double_click = double and down
		event.position = from if down else to
		screen.push_input(event)
	await get_tree().process_frame


## Mit gehaltener Taste in ein anderes Feld ziehen legt dort ab. Loslassen auf demselben Feld, auf dem Ergebnisfeld, neben dem Fenster oder nach
## einem kleinen Rutscher ändert nichts: Der Stapel bleibt am Mauszeiger, wie nach einem Klick.
func test_dragging_puts_the_stack_where_the_button_is_released() -> void:
	var window: InventoryWindow = await _open_real("workbench")
	var screen: Viewport = window.get_viewport()
	var middle := func(slot: ItemSlot) -> Vector2: return slot.get_global_rect().get_center()
	var first: Vector2 = middle.call(window._slots[0])
	var held := func() -> Array: return [_inventory.hand.get("count", 0), _inventory.get_slot(0).get("count", 0)]
	_inventory.add("wood", 10)
	await _drag(screen, first, middle.call(window._slots[12]))
	assert_dict(_inventory.get_slot(12)).is_equal({"item": "wood", "count": 10})
	assert_array(held.call()).is_equal([0, 0])
	await _drag(screen, middle.call(window._slots[12]), middle.call(window._slots[0]), MOUSE_BUTTON_RIGHT)  # rechts: die Hälfte
	assert_array(held.call()).is_equal([0, 5])
	assert_int(_inventory.get_slot(12)["count"]).is_equal(5)
	await _drag(screen, first, middle.call(window._grid_slots[4]))
	assert_array(_inventory.grid_items()).is_equal(["", "", "", "", "wood", "", "", "", ""])
	await _drag(screen, middle.call(window._result_slot), first)  # auch Hergestelltes lässt sich wegziehen
	assert_dict(_inventory.get_slot(0)).is_equal({"item": "planks", "count": 3})
	assert_int(_inventory.grid[4]["count"]).is_equal(4)
	var edge: Vector2 = window._slots[0].get_global_rect().end - Vector2(2, 20)
	for to: Vector2 in [first, middle.call(window._result_slot), Vector2(4, 4), edge + Vector2(6, 0)]:
		await _drag(screen, edge if to.x == edge.x + 6.0 else first, to)
		assert_array(held.call()).override_failure_message("losgelassen bei %s: %s" % [to, held.call()]).is_equal([3, 0])
		await _drag(screen, first, middle.call(window._slots[2]))  # mit vollem Zeiger legt schon der Druck ab, das Loslassen nimmt nichts mit
		assert_array(held.call()).is_equal([0, 3])
	assert_dict(_inventory.get_slot(1)).is_empty()
	assert_dict(_inventory.get_slot(2)).is_empty()


## Jede Gruppe hat ihren Reiter, und jede Kachel passt samt Namen hinein. Das Fenster ist überall gleich groß, und was auf der Tafel steht, passt darauf.
func test_every_recipe_is_in_sight_on_the_tab_of_its_group(language: String, _test_parameters := [["de"], ["en"]]) -> void:
	Pseudo.speak(language)
	var window: InventoryWindow = await _open_real("")
	var recipes: Dictionary = GameData.load_json(GameData.RECIPES_PATH)
	assert_array(window._tiles.keys()).contains_exactly_in_any_order(recipes.keys())
	assert_int(window._tabs.size()).is_equal(5)
	var extent: Vector2 = window._frame.size
	assert_float(extent.x).is_less_equal(882.0)  # breiter verdeckt es den Kasten „Nächster Schritt“
	for group: String in window._tabs:
		await _turn_to(window, group)
		assert_vector(window._frame.size).is_equal(extent)
		for id: String in recipes:
			var tile: PictureButton = window._tiles[id]
			assert_bool(tile.is_visible_in_tree()).override_failure_message(id).is_equal(recipes[id]["group"] == group)
			if tile.is_visible_in_tree():
				assert_bool(window._frame.body.get_global_rect().encloses(tile.get_global_rect())).override_failure_message("Rezept %s liegt außerhalb" % id).is_true()
				assert_float(tile.size.y).is_equal(floorf((InventoryWindow.PAGE.y - 5.0 * InventoryWindow.GAP) / 6.0))  # sechs stehen untereinander, auf jeder Seite
				for part: Control in [tile.title, tile.cost, tile.note]:
					assert_bool(not part.is_visible_in_tree() or tile.get_global_rect().grow(-PictureButton.INSET).encloses(part.get_global_rect())).override_failure_message(
						"„%s“: %s stößt an den Rand seiner Kachel" % [tile.title.text, part.get_global_rect()]).is_true()
	assert_that(window._sign.get_rect()).is_equal(InventoryWindow.SIGN)  # ein zu langer Text machte es größer
	var about: Control = window._name.get_parent()
	for station: String in ["", "workbench", "smithy"]:
		window._station = station
		for id: String in recipes:
			window._point_at(id)
			await get_tree().process_frame
			assert_float(about.get_combined_minimum_size().y).override_failure_message("%s an „%s“: der Text ist zu lang" % [id, station]) \
				.is_less_equal(InventoryWindow.SLATE.size.y)


## Steht ein Rezept in einer eigenen Zeile, ist rechts Platz: für große Zutaten oder das Bild und den Namen dessen, was noch fehlt. Und auf dem Tuch
## ist die Stickerei nur zu sehen, solange dort nichts liegt.
func test_a_wide_row_shows_what_is_missing_with_its_picture() -> void:
	var window: InventoryWindow = await _open_real("", ["bronze_tools"])
	var shown := func(id: String) -> Array:
		var lock: Control = window._locks[id]
		var tile: PictureButton = window._tiles[id]
		return [lock.is_visible_in_tree(), tile.cost.is_visible_in_tree(), (lock.get_child(0) as TextureRect).texture, (lock.get_child(1).get_child(0) as Label).text, tile.note.text]
	assert_array(shown.call("torch")).is_equal([true, false, load("res://assets/ui/points.png"), "Forschung", "Feuer"])
	await _turn_to(window, "Rüstung")
	assert_array(shown.call("bronze_armor")).is_equal([true, false, ItemSlot.icon_of(window._buildings["smithy"]), "Gebäude", "Schmiede"])
	window._research.researched["fire"] = true
	window._refresh()
	await _turn_to(window, "Alltag")
	assert_array(shown.call("torch").slice(0, 2)).is_equal([false, true])
	assert_bool(window._mark.visible).is_true()
	window.choose("torch")
	assert_bool(window._mark.visible).is_false()


## Vorn steht, was gerade geht, dann, wofür nur Zutaten fehlen, zuletzt das Gesperrte: Es trägt ein Schloss und sagt kurz, was fehlt. Was sich beim
## Herstellen ändert, sieht man sofort, aber die Kacheln wandern erst beim nächsten Öffnen: Sonst träfe der nächste Klick daneben.
func test_what_can_be_made_comes_first() -> void:
	var window: InventoryWindow = await _open_real("", ["fire"])
	await _turn_to(window, "Werkzeuge")
	var page: Control = window._pages["Alltag"]
	var order := func() -> Array: return page.get_children().map(func(tile: PictureButton) -> String: return window._tiles.find_key(tile))
	assert_array(order.call()).is_equal(["planks", "stick", "torch", "lantern"])
	_inventory.add("planks", 1)
	assert_array(order.call()).is_equal(["planks", "stick", "torch", "lantern"])
	assert_that(window._tiles["stick"]._picture.modulate).is_equal(Color.WHITE)
	assert_that(window._tiles["planks"]._picture.modulate).is_equal(PictureButton.PALE)
	assert_that(window._tiles["planks"].cost._numbers["wood"].get_theme_color("font_color")).is_equal(WindowFrame.MISSING)
	await _turn_to(window, "Alltag")
	assert_array(order.call()).is_equal(["stick", "planks", "torch", "lantern"])
	for entry: Array in [["planks", "", false], ["iron_axe", "Eisenwerkzeug", true], ["wood_axe", "Werkbank", true]]:
		var tile: PictureButton = window._tiles[entry[0]]
		assert_array([tile.note.text, tile._badge.texture != null, tile.disabled]).override_failure_message(entry[0]).is_equal([entry[1], entry[2], false])
	window._station = "workbench"
	window._refresh()
	assert_array([window._tiles["wood_axe"].cost.visible, window._tiles["wood_axe"]._badge.texture == null]).is_equal([true, true])


## Ganz ohne Maus: Die erste Pfeiltaste wählt den Reiter, die Pfeile führen weiter, Enter legt wie ein Linksklick, die Leertaste wie ein Rechtsklick.
func test_everything_works_with_the_keyboard_alone() -> void:
	var window: InventoryWindow = await _open_real("")
	_inventory.add("wood", 5)
	var press := func(action: String) -> void:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = true
		window.get_viewport().push_input(event)
	press.call("ui_down")
	assert_object(window.get_viewport().gui_get_focus_owner()).is_same(window._tabs["Alltag"])
	press.call("ui_down")
	assert_object(window.get_viewport().gui_get_focus_owner()).is_same(window._tiles["planks"])
	assert_str(window._name.text).is_equal("Bretter ×3")
	window._slots[0].grab_focus()
	assert_bool(window._slots[0]._ring.visible).is_true()
	var key := InputEventKey.new()
	key.pressed = true
	for step: Array in [[KEY_SPACE, 3, 2], [KEY_ENTER, 0, 5], [KEY_ENTER, 5, 0]]:
		key.keycode = step[0]
		window.get_viewport().push_input(key)
		assert_array([_inventory.hand.get("count", 0), _inventory.get_slot(0).get("count", 0)]).override_failure_message(str(step)).is_equal([step[1], step[2]])
	window._grid_slots[0].grab_focus()
	assert_bool(window._slots[0]._ring.visible).is_false()
	key.keycode = KEY_SPACE
	window.get_viewport().push_input(key)
	assert_array(_inventory.grid_items()).is_equal(["wood", "", "", "", "", "", "", "", ""])


## Geht das Fenster zu, während die Maus auf einem Feld steht, ist dessen heller Rand beim nächsten Öffnen weg.
func test_the_bright_edge_goes_with_the_window() -> void:
	var window: InventoryWindow = await _open_real("")
	var slot: ItemSlot = window._slots[3]
	var motion := InputEventMouseMotion.new()
	for at: Vector2 in [slot.get_global_rect().get_center(), Vector2(2.0, 2.0)]:
		motion.position = at
		motion.global_position = at
		window.get_viewport().push_input(motion)
		await get_tree().process_frame
		assert_bool(slot._ring.visible).is_equal(at.x > 2.0)
		if slot._ring.visible:
			window.visible = false
			assert_bool(slot._ring.visible).is_false()
			window.visible = true


## Neben der Rüstung steht die eigene Figur und hält, was in der Schnellleiste gewählt ist. Das leere Feld zeigt blass, was hineingehört.
## Ihre Bühne schwebt hoch über jedem Berg: Ihr Licht richtet sich nach der Himmelskarte der Welt, und unten stünde sie darin mitten im Boden.
func test_the_own_figure_stands_beside_the_armor() -> void:
	var window: InventoryWindow = await _open_real("")
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	window.show_hero(Hero.new(GameData.load_json(GameData.CLASSES_PATH), "builder", items))
	assert_object(window._figure).is_not_null()
	assert_float(window._figure.global_position.y).is_greater(500.0)
	assert_float(window._armor_slot._icon.modulate.a).is_less(1.0)
	assert_str(window._armor_slot.tooltip_text).starts_with("Rüstungsfeld")
	_inventory.add("stone_axe", 1)
	assert_str(window._figure._weapon_model).is_equal(items["stone_axe"]["equipment"]["model"])


func test_a_chosen_recipe_lies_pale_in_the_grid() -> void:
	var window: InventoryWindow = await _open_real("workbench", ["stone_tools"])
	_inventory.add("stone", 1)
	_inventory.add("stick", 5)
	assert_str(window._needs.text).is_equal(InventoryWindow.HOW)
	var before: Dictionary = _inventory.save_state()
	await _turn_to(window, "Werkzeuge")
	await _click(window._tiles["stone_axe"])
	var shown := func() -> Array: return window._grid_slots.map(func(slot: ItemSlot) -> String:
		return "" if slot._icon.texture == null else slot._icon.texture.resource_path.get_file().get_basename())
	assert_array(shown.call()).is_equal(["stone", "", "", "stone", "stick", "", "", "stick", ""])
	assert_float(window._grid_slots[0]._icon.modulate.a).is_equal_approx(ItemSlot.GHOST, 0.01)
	assert_object(window._result_slot._icon.texture).is_same(window._tiles["stone_axe"]._picture.texture)
	assert_float(window._result_slot._icon.modulate.a).is_less(1.0)
	assert_array([window._name.text, window._needs.text, window._problem.text]).is_equal(["Steinaxt", "2 Stein, 2 Stöcke", "Es fehlt: 1 Stein"])
	assert_dict(_inventory.save_state()).is_equal(before)  # nichts bewegt, nichts verbraucht
	await _click(window._slots[0])  # ein echter Stein auf das blasse Feld: verdeckt es
	await _click(window._grid_slots[0])
	assert_dict(_inventory.grid[0]).is_equal({"item": "stone", "count": 1})
	assert_float(window._grid_slots[0]._icon.modulate.a).is_equal(1.0)
	assert_float(window._grid_slots[3]._icon.modulate.a).is_equal_approx(ItemSlot.GHOST, 0.01)
	await _click(window._grid_slots[0])
	await _click(window._tiles["stone_axe"], true)  # der zweite Druck eines Doppelklicks: bleibt gewählt
	assert_str(window._chosen).is_equal("stone_axe")
	await _click(window._tiles["stone_axe"])  # zweiter Klick: Wahl weg
	assert_str("".join(shown.call())).is_empty()
	assert_object(window._result_slot._icon.texture).is_null()


## Liegt noch etwas anderes im Raster, kommt es beim Klick auf ein Rezept zurück ins Inventar: Text und Ergebnis gehören dann zum gewählten.
## Passt es nicht hinein, bleibt alles, wie es ist.
func test_choosing_a_recipe_clears_the_grid() -> void:
	_window._chosen = "wall"
	_inventory.grid[0] = {"item": "dirt", "count": 2}
	_inventory.grid[8] = {"item": "stone", "count": 1}
	_inventory.changed.emit()
	_window.choose("pile")
	assert_str(_window._chosen).is_equal("pile")
	assert_array([_inventory.count("dirt"), _inventory.count("stone")]).is_equal([7, 66])
	assert_array(_inventory.grid_items()).is_equal(["", "", "", "", "", "", "", "", ""])
	_window.click_slot(0)
	_window.click_slot(Inventory.GRID)
	_window.click_slot(3)
	_window.choose("pile")
	_window.choose("pile")  # genau dieses Rezept liegt schon da: Es bleibt
	assert_dict(_inventory.grid[0]).is_equal({"item": "dirt", "count": 7})
	_inventory.add("coat", 1)
	_inventory.add("stone", 200)
	_inventory.remove_from_slot(3, 1)
	_inventory.grid[1] = {"item": "stone", "count": 1}  # der Stein hätte Platz, die Erde nicht
	var before: Dictionary = _inventory.save_state()
	_window.choose("wall")
	assert_dict(_inventory.save_state()).is_equal(before)
	assert_array([_window._chosen, _window._problem.text]).is_equal(["pile", "Kein Platz im Inventar für das, was noch im Raster liegt"])


func test_pointing_at_a_recipe_explains_it() -> void:
	var window: InventoryWindow = await _open_real("workbench", ["stone_tools"])
	assert_that(window._tiles["iron_axe"]._picture.modulate).is_equal(PictureButton.PALE)  # geht hier nicht
	window._tiles["iron_axe"].mouse_entered.emit()
	assert_array([window._name.text, window._needs.text, window._problem.text]).is_equal(
		["Eisenaxt", "2 Eisen, 2 Stöcke", "Braucht die Forschung „Eisenwerkzeug“ (R)"])
	window._tiles["iron_axe"].mouse_exited.emit()
	assert_array([window._name.visible, window._needs.text, window._problem.text]).is_equal([false, InventoryWindow.HOW, ""])
	window.choose("planks")
	assert_str(window._name.text).is_equal("Bretter ×3")
	window._tiles["torch"].mouse_entered.emit()  # Zeigen geht vor, danach gilt wieder das angeklickte
	assert_array([window._name.text, window._problem.text]).is_equal(["Fackel ×3", "Braucht die Forschung „Feuer“ (R)"])
	window._tiles["torch"].mouse_exited.emit()
	assert_str(window._name.text).is_equal("Bretter ×3")
	window.choose("thatch")
	assert_str(window._problem.text).is_equal("Es fehlen: 4 Stroh – Stroh geben Gräser, Farn und Büsche")


## Ein Klick auf das blasse Ergebnis bleibt nicht ohne ein Wort: Ist alles da, muss es nur noch ins Raster. Fehlt etwas, steht das schon da.
func test_a_click_on_the_pale_result_says_what_to_do(language: String, _test_parameters := [["de"], ["en"]]) -> void:
	Pseudo.speak(language)
	var techs: Array[String] = []
	techs.assign(GameData.load_json(GameData.TECHS_PATH).keys())
	var window: InventoryWindow = await _open_real("workbench", techs)
	for id: String in window._recipes:
		window._station = window._recipes[id].get("at", "workbench")
		window.choose(id)
		var missing: String = window._problem.text
		assert_str(missing).override_failure_message(id).is_not_empty()
		window.click_slot(InventoryWindow.RESULT)
		assert_str(window._problem.text).is_equal(missing)
		for item_id: String in Crafting.ingredients(window._recipes[id]):
			_inventory.add(item_id, int(Crafting.ingredients(window._recipes[id])[item_id]))
		await get_tree().process_frame
		assert_str(window._problem.text).override_failure_message(id).is_empty()
		window.click_slot(InventoryWindow.RESULT)
		assert_str(window._problem.text).is_equal("Leg erst alles ins Raster, wo es blass zu sehen ist")
		await get_tree().process_frame
		assert_float((window._name.get_parent() as Control).get_combined_minimum_size().y).override_failure_message("%s: der Text ist zu lang" % id) \
			.is_less_equal(InventoryWindow.SLATE.size.y)
		assert_dict(_inventory.hand).is_empty()
		_inventory.load_state(Inventory.new(_inventory._items, 9, 18).save_state())


func test_a_big_recipe_shows_the_big_grid_on_the_road() -> void:
	var window: InventoryWindow = await _open_real("")
	var seen := func() -> int: return window._grid_slots.filter(func(slot: ItemSlot) -> bool: return slot.visible).size()
	window.choose("planks")
	assert_int(seen.call()).is_equal(4)
	window.choose("wood_pickaxe")
	assert_int(seen.call()).is_equal(9)
	assert_str(window._problem.text).starts_with("Braucht neun Mulden: Werkbank")
	window.close()
	window.open()  # wieder offen: nichts gewählt
	assert_int(seen.call()).is_equal(4)


func test_crafting_counts_for_the_goals() -> void:
	var research := Research.new({}, {}, ITEMS, {"first": {"points": 5, "trigger": {"type": "craft", "id": "stone"}}})
	var window: InventoryWindow = auto_free(InventoryWindow.new())
	window.setup(_inventory, ITEMS)
	window.setup_crafting(RECIPES, BUILDINGS, research)
	window.open()
	window.click_slot(InventoryWindow.RESULT)  # leeres Raster: nichts gemacht, nichts gemeldet
	assert_float(research.points).is_equal(0.0)
	window.click_slot(0)
	window.click_slot(Inventory.GRID)
	window.click_slot(InventoryWindow.RESULT)
	assert_float(research.points).is_equal(5.0)


func test_window_shows_all_slots() -> void:
	# Inventar-Felder, Rüstungsfeld, 9 Raster-Felder, Ergebnisfeld und der Stapel am Mauszeiger
	assert_int(_window.find_children("*", "ItemSlot", true, false).size()).is_equal(_inventory.size() + 1 + 9 + 1 + 1)


func test_armor_slot_takes_only_armor() -> void:
	_inventory.add("coat", 1)  # Feld 3
	_window.click_slot(0)
	_window.click_slot(InventoryWindow.ARMOR)  # Erde: abgelehnt, bleibt in der Hand
	assert_dict(_inventory.armor).is_empty()
	assert_dict(_inventory.hand).is_equal({"item": "dirt", "count": 5})
	_window.click_slot(0)
	_window.click_slot(3)
	_window.click_slot(InventoryWindow.ARMOR)
	assert_str(_inventory.armor["item"]).is_equal("coat")
	assert_dict(_inventory.hand).is_empty()
	_window.click_slot(InventoryWindow.ARMOR)  # und wieder herausnehmen
	assert_dict(_inventory.armor).is_empty()


func test_slot_shows_the_picture_from_the_data_or_the_colour() -> void:
	var items: Dictionary = {
		"stone": {"name": "Stein", "color": "#808080", "icon": "items/stone"},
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
	# Die Fenster bauen sich erst mit Dorf und Inventar auf – keines darf wieder einen eigenen Rahmen mitbringen.
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var village := Village.new(10)
	village.research = Research.new(GameData.load_json(GameData.TECHS_PATH), GameData.load_json(GameData.AGES_PATH), items)
	hud.setup(Inventory.new(items, 9, 27), items, GameData.load_json(GameData.BUILDINGS_PATH), GameData.load_json(GameData.ENCHANTMENTS_PATH))
	hud.show_village(village)
	var panels: Array[Node] = hud.find_children("*", "PanelContainer", true, false)
	for panel: Node in panels:
		if not panel.get_parent() is ScrollContainer:  # Rollflächen bringen ein Hilfsteil von Godot mit
			assert_bool((panel as Control).has_theme_stylebox_override("panel")).override_failure_message(
				"%s hat wieder einen eigenen Rahmen" % panel.get_path()).is_false()
	var windows: Array = hud.get_children().filter(func(child: Node) -> bool: return child.has_method("close"))
	assert_int(windows.size()).is_equal(10)  # Inventar, Forschung, Magie, Klasse, Schrein, Runentisch, Kaserne, Lager, Spielende, Esc-Menü
	for window: Node in windows:
		var panel: Array[Node] = window.find_children("*", "PanelContainer", true, false)
		assert_bool(panel.is_empty() or panel[0] is WindowFrame).override_failure_message("%s ist nicht im gemeinsamen Rahmen" % window.name).is_true()
	var later := Control.new()  # z. B. das Spielende-Fenster: kommt erst später dazu
	hud.add_child(later)
	assert_object(later.theme).is_same(look)


## Jeder Reiter zeigt seine Gebäude in einer Reihe, auch bei der größten Oberfläche (1152). Beim Zeigen steht darüber, was das Gebäude bringt und
## was dafür fehlt, auch das passt ins Bild.
func test_the_build_board_fits_the_screen(language: String, _test_parameters := [["de"], ["en"]]) -> void:
	Pseudo.speak(language)
	var window: SubViewport = auto_free(SubViewport.new())
	add_child(window)
	var hud: Hud = (load("res://scenes/ui/hud.tscn") as PackedScene).instantiate()
	window.add_child(hud)
	var buildings: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var village := Village.new(50)
	village.research = Research.new(GameData.load_json(GameData.TECHS_PATH), GameData.load_json(GameData.AGES_PATH), items)
	village.research.age = 5
	for tech_id: String in GameData.load_json(GameData.TECHS_PATH):
		village.research.researched[tech_id] = true
	village.stock = {"stone": 100, "wood": 19, "bronze": 2}
	var inventory := Inventory.new(items, 9, 27)
	inventory.add("wood", 1)  # bezahlt wird auch aus dem Inventar
	hud.setup(inventory, items, buildings)
	hud.show_village(village)
	hud.set_map_mode(true)
	var board: BuildBoard = hud._build_board
	var about: Control = board.about
	var groups: Dictionary[String, Array] = BuildBoard.groups(buildings)
	assert_array(board._tiles.keys()).is_equal(buildings.keys())
	assert_int(groups.size()).is_equal(4)
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1152, 648)]:
		window.size = size
		for group: String in groups:
			board._tabs[group].button_pressed = true
			await await_idle_frame()
			await await_idle_frame()
			assert_array(board._tiles.keys().filter(func(id: String) -> bool: return board._tiles[id].is_visible_in_tree())).is_equal(groups[group])
			for id: String in groups[group]:
				var tile: PictureButton = board._tiles[id]
				assert_float(tile.global_position.y).is_equal(board._tiles[groups[group][0]].global_position.y)
				assert_bool(window.get_visible_rect().encloses(tile.get_global_rect())).override_failure_message(
					"Kachel %s liegt außerhalb des Fensters: %s" % [id, tile.get_global_rect()]).is_true()
				tile.mouse_entered.emit()
				await await_idle_frame()
				await await_idle_frame()
				assert_bool(about.visible and window.get_visible_rect().encloses(about.get_global_rect())).override_failure_message(
					"Kasten zu %s fehlt oder ragt hinaus: %s" % [id, about.get_global_rect()]).is_true()
				assert_str(board._about_text.text).is_equal(Controls.fill(Hud.about_text(buildings[id], items, village)))
				tile.mouse_exited.emit()
				assert_bool(about.visible).is_false()
	if language != "de":
		return  # ab hier geht es um den Wortlaut
	# Schmiede: 30 Stein, 20 Holz, 5 Bronze. Kommt etwas dazu, ändern sich nur die Zahlen, sonst verschluckt die Leiste den Klick.
	var smithy: PictureButton = board._tiles["smithy"]
	var missing: Label = board._about_missing
	smithy.mouse_entered.emit()
	assert_str(board._about_name.text).is_equal("Schmiede")
	assert_array(board._about_cost._numbers.values().map(func(number: Label) -> String: return number.text)).is_equal(["30", "20", "2/5"])
	assert_str(missing.text).is_equal("Es fehlen: 3 Bronze")
	assert_that(smithy.cost._numbers["bronze"].get_theme_color("font_color")).is_equal(WindowFrame.MISSING)
	assert_that(smithy._picture.modulate).is_equal(PictureButton.PALE)  # man sieht es auch ohne die Farbe
	assert_that(smithy.cost._numbers["wood"].get_theme_color("font_color")).is_equal(WindowFrame.TEXT)
	village.add_stock("bronze", 3)
	assert_bool(missing.visible).is_false()
	assert_that(smithy._picture.modulate).is_equal(Color.WHITE)
	assert_that(smithy.cost._numbers["bronze"].get_theme_color("font_color")).is_equal(WindowFrame.TEXT)
	inventory.remove_item("wood", 1)
	assert_str(missing.text).is_equal("Es fehlt: 1 Holz")
	village.research.changed.emit()
	assert_object(board._tiles["smithy"]).is_same(smithy)
	# Eine Denkerhütte je Dorf: Schon mit der Baustelle ist die Kachel blass und sagt es statt des Preises, im Kasten auch. Abgebrochen geht es wieder.
	village.stock = {"wood": 40, "stone": 10}
	var root: Node3D = auto_free(Node3D.new())
	add_child(root)
	var tile: PictureButton = board._tiles["study"]
	tile.mouse_entered.emit()
	var site: Building = BuildMode.place("study", buildings["study"], Vector3i.ZERO, village, null, null, root)
	for there: bool in [true, false]:
		assert_bool(tile.disabled).is_equal(there)
		assert_bool(tile.cost.visible).is_equal(not there)
		assert_bool(board._about_cost.visible).is_equal(not there)
		assert_bool(missing.visible).is_equal(there)
		if there:
			assert_array([tile.note.text, missing.text]).is_equal(["Im Bau", "Im Bau"])
			site.demolish()
	# Volles Dorf: Der Wächter im Turm fände keinen Platz. Auf der Kachel steht es kurz, im Kasten auch, was hilft.
	while village.has_room_for_unit():
		village.units.append(auto_free(Node3D.new()))
	village.changed.emit()
	var tower: PictureButton = board._tiles["watchtower"]
	tower.mouse_entered.emit()
	assert_bool(tower.disabled).is_true()
	assert_str(tower.note.text).is_equal("Kein Platz")
	assert_str(missing.text).is_equal("Kein Platz (19 von 19) – bau eine Hütte")


## Ein neues Gebäude ohne "group" geht nicht verloren: Es steht auf dem ersten Reiter. Aus einer Gruppe, die noch gesperrt ist, steht keiner da.
func test_buildings_find_their_tab() -> void:
	var buildings: Dictionary = {"hut": {"group": "Wohnen"}, "tower": {"group": "Wehr", "age": 3}, "new": {}, "wall": {"group": "Wehr", "age": 2}}
	assert_dict(BuildBoard.groups(buildings)).is_equal({"Wohnen": ["hut", "new"], "Wehr": ["tower", "wall"]})
	assert_dict(BuildBoard.groups({"new": {}})).is_equal({"": ["new"]})
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var village := Village.new(4)
	village.research = Research.new({}, GameData.load_json(GameData.AGES_PATH), items)
	var board: BuildBoard = auto_free(BuildBoard.new())
	auto_free(board.about)
	add_child(board)
	board.setup(buildings, items, Inventory.new(items, 9, 27))
	board.show_village(village)
	assert_array([board._tiles.keys(), board._tab_row.visible]).is_equal([["hut", "new"], false])  # ein Reiter allein wäre nur im Weg
	village.research.age = 2
	village.research.changed.emit()
	assert_array([board._tiles.keys(), board._tab_row.visible, board._tabs["Wohnen"].button_pressed]).is_equal([["hut", "new", "wall"], true, true])
