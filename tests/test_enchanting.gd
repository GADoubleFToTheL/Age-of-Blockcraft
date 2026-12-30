extends GdUnitTestSuite
## Verzaubern: Plätze, Stufenfolge, Forschungs-Sperre, Kosten, Wirkung, Glück, Meilenstein.

const Pseudo := preload("res://tests/pseudo_translation.gd")

var _items: Dictionary
var _enchantments: Dictionary
var _research: Research
var _village: Village
var _inventory: Inventory


func before_test() -> void:
	_items = GameData.load_json(GameData.ITEMS_PATH)
	_enchantments = GameData.load_json(GameData.ENCHANTMENTS_PATH)
	_research = Research.new(GameData.load_json(GameData.TECHS_PATH), GameData.load_json(GameData.AGES_PATH), _items,
		GameData.load_json(GameData.MILESTONES_PATH))
	_research.age = 3
	for tech: String in ["rune_lore", "rune_lore_2", "rune_mastery"]:
		_research.researched[tech] = true
	_village = Village.new(200)
	_village.research = _research
	_village.stock = {"mana": 1000, "crystal": 100}
	_inventory = Inventory.new(_items, 9, 18)


func after_test() -> void:
	Pseudo.speak("de")


func _problem(index: int, id: String) -> String:
	return Enchanting.problem(_inventory.slot_at(index), id, _items, _enchantments, _village, _inventory)


func _enchant(index: int, id: String) -> bool:
	return Enchanting.enchant(index, id, _items, _enchantments, _village, _inventory)


func test_levels_go_up_one_by_one_and_cost() -> void:
	_inventory.add("iron_pickaxe", 1)
	assert_bool(_enchant(0, "efficiency")).is_true()
	assert_int(_village.get_stock("mana")).is_equal(1000 - 10)
	assert_int(_village.get_stock("crystal")).is_equal(100 - 1)
	assert_bool(_enchant(0, "efficiency")).is_true()
	assert_bool(_enchant(0, "efficiency")).is_true()
	assert_dict(_inventory.get_slot(0)["enchantments"]).is_equal({"efficiency": 3})
	assert_int(_village.get_stock("mana")).is_equal(1000 - 10 - 25 - 50)
	assert_str(_problem(0, "efficiency")).is_equal("Höchste Stufe erreicht")
	assert_bool(_enchant(0, "efficiency")).is_false()


func test_places_bronze_one_iron_two() -> void:
	_inventory.add("bronze_pickaxe", 1)
	_inventory.add("iron_pickaxe", 1)
	assert_bool(_enchant(0, "efficiency")).is_true()
	assert_str(_problem(0, "luck")).is_equal("Keine freien Plätze (1 von 1 belegt)")
	assert_bool(_enchant(0, "efficiency")).is_true()  # höhere Stufe derselben belegt keinen weiteren Platz
	assert_bool(_enchant(1, "efficiency")).is_true()
	assert_bool(_enchant(1, "luck")).is_true()
	assert_dict(_inventory.get_slot(1)["enchantments"]).is_equal({"efficiency": 1, "luck": 1})


func test_wrong_item_and_research_lock_and_missing_cost() -> void:
	_inventory.add("bronze_sword", 1)
	_inventory.add("dirt", 1)
	assert_str(_problem(0, "efficiency")).is_equal("Passt nicht zu diesem Gegenstand")
	assert_str(_problem(1, "sharpness")).is_equal("Passt nicht zu diesem Gegenstand")
	_research.researched.erase("rune_lore_2")
	assert_bool(_enchant(0, "sharpness")).is_true()
	assert_str(_problem(0, "sharpness")).is_equal("Braucht Runenkunde II ({magic})")
	_village.stock = {}
	_inventory.add("bronze_pickaxe", 1)
	assert_str(_problem(2, "efficiency")).is_equal("Es fehlen: 10 Mana, 1 Kristall")
	assert_bool(_enchant(2, "efficiency")).is_false()
	assert_dict(_inventory.get_slot(2).get("enchantments", {})).is_empty()


func test_armor_slot_can_be_enchanted_and_light_foot_speeds_up() -> void:
	_inventory.add("bronze_armor", 1)
	_inventory.swap_armor(0)
	assert_bool(_enchant(Inventory.ARMOR, "light_foot")).is_true()
	assert_dict(_inventory.armor["enchantments"]).is_equal({"light_foot": 1})
	assert_float(Equipment.player_stat("move_speed", 5.0, _village, _inventory, _items, _enchantments)).is_equal_approx(6.0, 0.0001)


func test_efficiency_works_only_in_hand() -> void:
	_inventory.add("bronze_pickaxe", 1)
	_enchant(0, "efficiency")
	assert_float(Equipment.player_stat("mining_speed", 1.0, _village, _inventory, _items, _enchantments)).is_equal_approx(2.0 * 1.2, 0.0001)
	_inventory.select(1)
	assert_float(Equipment.player_stat("mining_speed", 1.0, _village, _inventory, _items, _enchantments)).is_equal_approx(1.0, 0.0001)


func test_first_enchantment_is_a_milestone() -> void:
	_inventory.add("bronze_pickaxe", 1)
	var points: float = _research.points
	_enchant(0, "luck")
	assert_bool(_research.reached.has("first_enchant")).is_true()
	assert_float(_research.points).is_equal_approx(points + 20.0, 0.001)


func test_set_enchantment_emits_changed() -> void:
	_inventory.add("bronze_pickaxe", 1)
	var calls: Array[int] = [0]
	_inventory.changed.connect(func() -> void: calls[0] += 1)
	_inventory.set_enchantment(0, "luck", 1)
	assert_int(calls[0]).is_equal(1)


func test_luck_doubles_drop_by_chance() -> void:
	assert_int(BlockInteraction.drop_amount(1, 0.3, 0.29)).is_equal(2)
	assert_int(BlockInteraction.drop_amount(1, 0.3, 0.3)).is_equal(1)
	assert_int(BlockInteraction.drop_amount(3, 0.0, 0.0)).is_equal(3)  # ohne Glück nie


func test_names_and_summary() -> void:
	assert_str(Enchanting.level_name(_enchantments["efficiency"], 2)).is_equal("Effizienz II")
	assert_str(Enchanting.level_name(_enchantments["light_foot"], 1)).is_equal("Leichtfuß")
	var slot: Dictionary = {"item": "iron_pickaxe", "count": 1, "enchantments": {"efficiency": 2, "luck": 1}}
	assert_str(Enchanting.summary(slot, _enchantments)).is_equal("Effizienz II, Glück I")
	assert_str(ItemSlot.tooltip(slot, _items, _enchantments)).is_equal("Eisen-Spitzhacke (Werkzeug, Platz für 2 Verzauberungen)\nHaltbarkeit: 300 von 300\nVerzaubert: Effizienz II, Glück I")


func test_each_level_says_what_it_brings() -> void:
	var of := func(id: String) -> Array: return _enchantments[id]["levels"].map(Enchanting.effect_text)
	assert_array(of.call("efficiency")).is_equal(["+20 %", "+40 %", "+60 %"])
	assert_array(of.call("luck")).is_equal(["15 %", "30 %", "45 %"])
	assert_array(of.call("light_foot")).is_equal(["+20 %"])


## Auf der Steinplatte steht, was das Stück kann, vorher und nachher. Die Zahlen sind die des Spiels: Mit genau diesem Stück in der Hand hat die
## Figur (ohne Forschung) denselben Wert.
func test_the_slab_says_what_the_item_can_do() -> void:
	var figure: Dictionary = GameData.load_json(GameData.PLAYER_PATH)
	var of := func(item: String, id: String, level: int) -> String:
		return Enchanting.value_text({"item": item, "count": 1}, id, level, _items, _enchantments, figure)
	assert_array([0, 1, 3].map(func(level: int) -> String: return of.call("bronze_pickaxe", "efficiency", level))).is_equal(["200 %", "240 %", "320 %"])
	assert_array([0, 2].map(func(level: int) -> String: return of.call("iron_axe", "luck", level))).is_equal(["0 %", "30 %"])
	assert_array([0, 1].map(func(level: int) -> String: return of.call("bronze_armor", "light_foot", level))).is_equal(["100 %", "120 %"])
	assert_array([0, 1].map(func(level: int) -> String: return of.call("bronze_sword", "sharpness", level))).is_equal(["6", "7,2"])
	assert_array([0, 1].map(func(level: int) -> String: return of.call("bow", "sharpness", level))).is_equal(["6", "7,2"])  # der Schuss, nicht der Schlag damit
	_research.researched.clear()
	_inventory.add("bronze_sword", 1)
	_inventory.set_enchantment(0, "sharpness", 2)
	assert_str(Enchanting.value_text(_inventory.get_slot(0), "sharpness", 2, _items, _enchantments, figure)).is_equal(
		GameData.decimal("%.1f" % Equipment.player_stat("damage", figure["damage"], _village, _inventory, _items, _enchantments)))


func test_window_lists_only_enchantable_items() -> void:
	_inventory.add("dirt", 5)
	_inventory.add("bronze_pickaxe", 1)
	_inventory.add("bronze_armor", 1)
	_inventory.swap_armor(2)
	assert_array(EnchantWindow.enchantable(_inventory, _items)).contains_exactly([1, Inventory.ARMOR])


func _window(parent: Node = self) -> EnchantWindow:
	var window: EnchantWindow = auto_free(EnchantWindow.new())
	window.theme = WindowFrame.look()
	parent.add_child(window)
	window.setup(_village, _inventory, _items, _enchantments)
	window.open()
	return window


## Wie viele Fassungen eine Reihe zeigt und wie viele davon eine Rune tragen.
func _places(row: HBoxContainer) -> Array:
	var sockets: Array = row.get_children().filter(func(part: Node) -> bool: return part is TextureRect)
	return [sockets.size(), sockets.filter(func(socket: Node) -> bool: return socket.get_child_count() > 0).size()]


## Links steht je Gegenstand eine Kachel mit seinen Plätzen, rechts auf dem Stein, was er kann und was daraus wird, darunter je Verzauberung eine
## Karte mit Preis und Grund. Der Preis bleibt stehen, auch wenn es aus einem anderen Grund nicht geht. Liegt im selben Feld plötzlich ein
## anderes Stück, zeigt die Liste das neue.
func test_window_shows_prices_and_reasons_on_cards() -> void:
	_inventory.add("bronze_pickaxe", 1)
	var window: EnchantWindow = _window()
	var named := func() -> Array: return window._item_tiles.values().map(func(tile: PictureButton) -> String: return tile.title.text)
	assert_array(named.call()).is_equal(["Bronze-Spitzhacke"])
	assert_array([_places(window._item_places[0]), _places(window._places)]).is_equal([[1, 0], [1, 0]])
	var slab := func() -> Array: return window._values.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
	assert_array(slab.call()).is_equal(["Abbau-Tempo", "200 %", "240 %", "Doppelter Ertrag", "oder", "0 %", "15 %"])  # Bronze hat nur einen Platz
	assert_str((window._places.get_child(0) as Label).text).is_equal("1 Platz frei")
	var efficiency: ActionCard = window._cards["efficiency"]
	var luck: ActionCard = window._cards["luck"]
	assert_array([efficiency.title.text, efficiency.cost._numbers["mana"].text, efficiency.button.disabled]).is_equal(["Effizienz I", "10", false])
	assert_bool(window._cards["sharpness"].is_visible_in_tree()).is_false()  # passt nicht zum Werkzeug
	window.get_button("efficiency").pressed.emit()
	await await_idle_frame()
	assert_array([efficiency.title.text, efficiency.cost._numbers["mana"].text]).is_equal(["Effizienz II", "25"])
	assert_array([_places(window._item_places[0]), _places(window._places)]).is_equal([[1, 1], [1, 1]])
	assert_array(slab.call()).is_equal(["Abbau-Tempo", "240 %", "280 %", "Doppelter Ertrag", "0 %", ""])  # für Glück ist kein Platz mehr
	assert_int(window._places.get_child_count()).is_equal(1)  # nur die Rune, kein Wort über freie Plätze
	assert_array([luck.button.disabled, luck.cost.is_visible_in_tree(), luck.reason.text]).is_equal([true, true, "Keine freien Plätze (1 von 1 belegt)"])
	_research.researched.erase("rune_lore_2")
	window._refresh()
	assert_array([efficiency.button.disabled, efficiency.cost.is_visible_in_tree(), efficiency.reason.text, efficiency.reason._keys.size()]).is_equal([true, true, "Braucht Runenkunde II (M)", 1])
	_research.researched["rune_lore_2"] = true
	for i: int in 2:
		efficiency.button.pressed.emit()
	await await_idle_frame()
	assert_array([efficiency.title.text, efficiency.button.is_visible_in_tree(), efficiency.cost.is_visible_in_tree(), efficiency.reason.text]) \
		.is_equal(["Effizienz III", false, false, "Höchste Stufe erreicht"])
	assert_array(slab.call().slice(0, 3)).is_equal(["Abbau-Tempo", "320 %", ""])
	_inventory.remove_from_slot(0, 1)
	_inventory.add("iron_pickaxe", 1)
	await await_idle_frame()
	assert_str((window._places.get_child(0) as Label).text).is_equal("2 Plätze frei")
	assert_array(slab.call()).not_contains(["oder"])  # hier passt beides
	_inventory.remove_from_slot(0, 1)
	_inventory.add("iron_sword", 1)
	await await_idle_frame()
	assert_array(named.call()).is_equal(["Eisenschwert"])
	assert_bool(window._cards["sharpness"].is_visible_in_tree() and not efficiency.is_visible_in_tree()).is_true()


## Danach steht an derselben Stelle der Knopf für die nächste Stufe: Ein Doppelklick kauft sie nicht mit.
func test_a_double_click_buys_one_level() -> void:
	_inventory.add("bronze_pickaxe", 1)
	var screen: SubViewport = auto_free(SubViewport.new())
	screen.size = Vector2i(1280, 720)
	add_child(screen)
	var window: EnchantWindow = _window(screen)
	for next: String in ["Effizienz II", "Effizienz II", "Effizienz III"]:
		await get_tree().process_frame
		for down: bool in [true, false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = down
			event.double_click = down and window._cards["efficiency"].title.text == "Effizienz II" and next == "Effizienz II"
			event.position = window.get_button("efficiency").get_global_rect().get_center()
			screen.push_input(event)
		await get_tree().process_frame
		assert_str(window._cards["efficiency"].title.text).is_equal(next)


## Ob ein Gegenstand eine oder zwei Verzauberungen annimmt, ob Forschung, Rohstoffe oder ein Platz fehlt: Das Fenster bleibt gleich groß, jeder
## Name passt auf seine Kachel und jeder Grund in eine Zeile neben den Namen, und was auf dem Stein steht, bleibt in seinem Feld.
func test_the_window_keeps_its_size(language: String, _test_parameters := [["de"], ["en"]]) -> void:
	Pseudo.speak(language)
	var gear: Array = _items.keys().filter(func(id: String) -> bool: return int(_items[id].get("equipment", {}).get("enchant_slots", 0)) > 0)
	for id: String in gear:
		_inventory.add(id, 1)
	var window: EnchantWindow = _window()
	await await_idle_frame()
	var before: Vector2 = window._frame.size
	assert_float(before.x).is_less_equal(1280.0 / 1.1 - GuideCard.MARGIN - GuideCard.AREA.x - WindowFrame.GAP - WindowFrame.EDGE)  # neben den Kasten „Nächster Schritt“
	for state: String in ["ready", "poor", "unknown", "full"]:
		_village.stock = {} if state == "poor" else {"mana": 1000, "crystal": 100}
		_research.researched = {} if state == "unknown" else {"rune_lore": true, "rune_lore_2": true, "rune_mastery": true}
		for index: int in window._item_tiles:
			if state == "full":
				_inventory.set_enchantment(index, _enchantments.keys()[0], 1)
			window.select(index)
			for i: int in 2:
				await await_idle_frame()
			var title: String = "%s, %s" % [state, window._name.text]
			assert_vector(window._frame.size).override_failure_message(title).is_equal(before)
			var tile: PictureButton = window._item_tiles[index]
			assert_float(tile.title.get_global_rect().end.x).override_failure_message(title).is_less(window._item_places[index].global_position.x)
			for card: ActionCard in window._cards.values():
				if card.visible and card.reason.visible:
					assert_float(card.reason.size.x).override_failure_message("%s: %s" % [title, card.reason.text]).is_greater_equal(card.reason.get_minimum_size().x)
					assert_float(card.reason.size.y).is_less(30.0)
			var field: Rect2 = Rect2(window._item.get_parent().global_position + EnchantWindow.FIELD.position, EnchantWindow.FIELD.size)
			assert_bool(field.encloses(window._values.get_parent().get_global_rect())).override_failure_message("%s passt nicht auf den Stein" % title).is_true()


## Weitere Verzauberungen sind nur neue Daten: Auch mit vieren am selben Gegenstand bleibt das Fenster gleich groß, sie rollen.
func test_more_enchantments_do_not_burst_the_window() -> void:
	_inventory.add("iron_pickaxe", 1)
	var today: EnchantWindow = _window()
	_enchantments = _enchantments.duplicate()
	for id: String in ["a", "b"]:
		_enchantments[id] = _enchantments["luck"]
	var window: EnchantWindow = _window()
	await await_idle_frame()
	assert_vector(window._frame.size).is_equal(today._frame.size)
	var last: Button = window.get_button("b")
	last.grab_focus()
	await await_idle_frame()
	assert_bool(window._frame.body.get_global_rect().encloses(last.get_global_rect())).is_true()


## Hat man nichts dabei, was sich verzaubern lässt, stehen alle Verzauberungen zum Ansehen da.
func test_without_gear_the_window_shows_what_there_is() -> void:
	_inventory.add("wood_pickaxe", 1)
	var window: EnchantWindow = _window()
	assert_array([window._list.visible, window._overview.visible, window._overview.get_child_count()]).is_equal([false, true, _enchantments.size()])
	assert_str(window._name.text).starts_with("Nichts dabei")
	assert_array(window._cards.values().filter(func(card: ActionCard) -> bool: return card.visible)).is_empty()
