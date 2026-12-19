extends GdUnitTestSuite
## Werkzeug, Waffe, Rüstung: Wirkung auf die Werte der Figur, Rüstungsfeld, Herstellen in der Schmiede.

var _items: Dictionary
var _research: Research
var _village: Village
var _inventory: Inventory


func before_test() -> void:
	_items = GameData.load_json(GameData.ITEMS_PATH)
	_research = Research.new(GameData.load_json(GameData.TECHS_PATH), GameData.load_json(GameData.AGES_PATH), _items)
	_village = Village.new(200)
	_village.research = _research
	_inventory = Inventory.new(_items, 9, 18)


func _stat(stat_name: String, base: float = 1.0) -> float:
	return Equipment.player_stat(stat_name, base, _village, _inventory, _items, {})


func test_pickaxe_in_hand_speeds_up_mining() -> void:
	assert_float(_stat("mining_speed")).is_equal_approx(1.0, 0.0001)
	_inventory.add("bronze_pickaxe", 1)  # landet im gewählten Feld 0
	assert_float(_stat("mining_speed")).is_equal_approx(2.0, 0.0001)
	_inventory.select(1)  # Spitzhacke nicht mehr in der Hand
	assert_float(_stat("mining_speed")).is_equal_approx(1.0, 0.0001)


func test_pickaxe_stacks_with_research() -> void:
	_research.researched["stone_tools"] = true  # Abbau ×1,25 laut techs.json
	_inventory.add("iron_pickaxe", 1)
	assert_float(_stat("mining_speed")).is_equal_approx(1.25 * 2.5, 0.0001)


func test_sword_in_hand_does_not_change_mining() -> void:
	_inventory.add("bronze_sword", 1)
	assert_float(_stat("mining_speed")).is_equal_approx(1.0, 0.0001)
	assert_float(_stat("damage", 1.0)).is_equal_approx(5.0, 0.0001)


func test_armor_only_counts_in_armor_slot() -> void:
	_inventory.add("bronze_armor", 1)  # in der Hand: zählt nicht
	assert_float(_stat("armor", 0.0)).is_equal(0.0)
	assert_bool(_inventory.swap_armor(0)).is_true()
	assert_dict(_inventory.get_slot(0)).is_empty()
	assert_str(_inventory.armor["item"]).is_equal("bronze_armor")
	assert_float(_stat("armor", 0.0)).is_equal_approx(2.0, 0.0001)


func test_armor_slot_refuses_non_armor() -> void:
	_inventory.add("dirt", 5)
	assert_bool(_inventory.swap_armor(0)).is_false()
	assert_dict(_inventory.armor).is_empty()
	assert_dict(_inventory.get_slot(0)).is_equal({"item": "dirt", "count": 5})
	_inventory.add("bronze_sword", 1)
	assert_bool(_inventory.swap_armor(1)).is_false()


func test_add_count_and_pay_never_use_armor_slot() -> void:
	_inventory = Inventory.new(_items, 1, 0)
	_inventory.add("iron_armor", 1)
	_inventory.swap_armor(0)
	assert_int(_inventory.add("dirt", 70)).is_equal(70 - 64)  # nur das eine normale Feld
	assert_int(_inventory.count("iron_armor")).is_equal(0)
	assert_int(_inventory.remove_item("iron_armor", 1)).is_equal(0)
	assert_str(_inventory.armor["item"]).is_equal("iron_armor")


func test_swaps_keep_enchantments() -> void:
	_inventory.add("bronze_armor", 1)
	_inventory.get_slot(0)["enchantments"] = {"light_foot": 1}
	_inventory.swap(0, 5)
	assert_dict(_inventory.get_slot(5).get("enchantments", {})).is_equal({"light_foot": 1})
	_inventory.swap_armor(5)
	assert_dict(_inventory.armor.get("enchantments", {})).is_equal({"light_foot": 1})


func test_enchantment_effects_are_added() -> void:
	var enchantments: Dictionary = {"efficiency": {"levels": [
		{"effects": [{"stat": "mining_speed", "op": "mul", "value": 1.2}]},
		{"effects": [{"stat": "mining_speed", "op": "mul", "value": 1.4}]}]}}
	var slot: Dictionary = {"item": "bronze_pickaxe", "count": 1, "enchantments": {"efficiency": 2}}
	assert_float(Research.apply_effects(Equipment.effects_of(slot, _items, enchantments), "mining_speed", 1.0)) \
		.is_equal_approx(2.0 * 1.4, 0.0001)  # Stufe II ersetzt Stufe I


func test_crafting_is_locked_without_tech() -> void:
	_village.add_stock("bronze", 10)
	_village.add_stock("wood", 10)
	assert_str(CraftingWindow.problem("bronze_pickaxe", _items, _village, _inventory)).is_equal("Braucht Bronzewerkzeug")
	assert_bool(CraftingWindow.craft("bronze_pickaxe", _items, _village, _inventory)).is_false()
	assert_int(_village.get_stock("bronze")).is_equal(10)


func test_crafting_pays_and_adds_item() -> void:
	_research.researched["bronze_tools"] = true
	assert_str(CraftingWindow.problem("bronze_pickaxe", _items, _village, _inventory)).starts_with("Es fehlen: ")
	_village.add_stock("bronze", 2)
	_inventory.add("bronze", 1)
	_inventory.add("wood", 2)
	assert_bool(CraftingWindow.craft("bronze_pickaxe", _items, _village, _inventory)).is_true()
	assert_int(_village.get_stock("bronze")).is_equal(0)
	assert_int(_inventory.count("bronze")).is_equal(0)
	assert_int(_inventory.count("wood")).is_equal(0)
	assert_int(_inventory.count("bronze_pickaxe")).is_equal(1)


func test_crafting_with_full_inventory_pays_nothing() -> void:
	_research.researched["bronze_tools"] = true
	_inventory = Inventory.new(_items, 1, 0)
	_inventory.add("dirt", 1)
	_village.add_stock("bronze", 3)
	_village.add_stock("wood", 2)
	assert_str(CraftingWindow.problem("bronze_pickaxe", _items, _village, _inventory)).is_equal("Inventar voll")
	assert_bool(CraftingWindow.craft("bronze_pickaxe", _items, _village, _inventory)).is_false()
	assert_int(_village.get_stock("bronze")).is_equal(3)


func test_smithy_lists_its_items() -> void:
	var at_smithy: Array[String] = CraftingWindow.recipes_at("smithy", _items)
	assert_array(at_smithy).contains(["bronze_pickaxe", "iron_pickaxe", "bronze_sword", "iron_sword", "bronze_armor", "iron_armor"])
	assert_array(CraftingWindow.recipes_at("storehouse", _items)).is_empty()


func test_tooltip_names_kind_and_places() -> void:
	assert_str(ItemSlot.tooltip({"item": "bronze_pickaxe", "count": 1}, _items)).is_equal("Bronze-Spitzhacke (Werkzeug, 1 Platz)")
	assert_str(ItemSlot.tooltip({"item": "iron_armor", "count": 1}, _items)).is_equal("Eisenrüstung (Rüstung, 2 Plätze)")
	assert_str(ItemSlot.tooltip({"item": "dirt", "count": 3}, _items)).is_equal("Erde")
