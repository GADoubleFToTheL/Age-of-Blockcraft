extends GdUnitTestSuite
## Verzaubern: Plätze, Stufenfolge, Forschungs-Sperre, Kosten, Wirkung, Glück, Meilenstein.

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
	assert_str(_problem(0, "sharpness")).is_equal("Braucht die Forschung „Runenkunde II“ (M)")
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
	assert_str(ItemSlot.tooltip(slot, _items, _enchantments)).is_equal("Eisen-Spitzhacke (Werkzeug, 2 Plätze)\nHaltbarkeit: 300 von 300\nVerzaubert: Effizienz II, Glück I")


func test_each_level_says_what_it_brings() -> void:
	var of := func(id: String) -> Array: return _enchantments[id]["levels"].map(Enchanting.effect_text)
	assert_array(of.call("efficiency")).is_equal(["+20 %", "+40 %", "+60 %"])
	assert_array(of.call("luck")).is_equal(["15 %", "30 %", "45 %"])
	assert_array(of.call("light_foot")).is_equal(["+20 %"])


func test_window_lists_only_enchantable_items() -> void:
	_inventory.add("dirt", 5)
	_inventory.add("bronze_pickaxe", 1)
	_inventory.add("bronze_armor", 1)
	_inventory.swap_armor(2)
	assert_array(EnchantWindow.enchantable(_inventory, _items)).contains_exactly([1, Inventory.ARMOR])


## Links steht je Gegenstand eine Kachel, rechts je Verzauberung eine mit Preis und daneben der Grund. Liegt im selben Feld plötzlich ein
## anderes Stück, zeigt die Liste das neue.
func test_window_shows_prices_and_reasons_on_tiles() -> void:
	_inventory.add("bronze_pickaxe", 1)
	var window: EnchantWindow = auto_free(EnchantWindow.new())
	add_child(window)
	window.setup(_village, _inventory, _items, _enchantments)
	window.open()
	var named := func() -> Array: return window._item_tiles.values().map(func(tile: PictureButton) -> String: return tile.title.text)
	assert_array(named.call()).is_equal(["Bronze-Spitzhacke"])
	var efficiency: PictureButton = window.get_button("efficiency")
	var luck: PictureButton = window.get_button("luck")
	assert_array([efficiency.title.text, efficiency.cost._numbers["mana"].text, efficiency.disabled]).is_equal(["Effizienz I", "10", false])
	assert_bool(window.get_button("sharpness").is_visible_in_tree()).is_false()  # passt nicht zum Werkzeug
	efficiency.pressed.emit()
	await await_idle_frame()
	assert_array([efficiency.title.text, efficiency.cost._numbers["mana"].text]).is_equal(["Effizienz II", "25"])
	assert_str(window._item_tiles[0].note.text).is_equal("Effizienz I")
	assert_array([luck.disabled, window._reasons["luck"].text]).is_equal([true, "Keine freien Plätze (1 von 1 belegt)"])
	for i: int in 2:
		efficiency.pressed.emit()
	await await_idle_frame()
	assert_array([efficiency.title.text, efficiency.disabled, efficiency.cost.visible, window._reasons["efficiency"].text]) \
		.is_equal(["Effizienz III", true, false, "Höchste Stufe erreicht"])
	_inventory.remove_from_slot(0, 1)
	_inventory.add("iron_sword", 1)
	await await_idle_frame()
	assert_array(named.call()).is_equal(["Eisenschwert"])
	assert_bool(window.get_button("sharpness").is_visible_in_tree() and not efficiency.is_visible_in_tree()).is_true()
