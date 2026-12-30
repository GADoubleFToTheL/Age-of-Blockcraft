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


## „20 % mehr Schaden“ gilt für den ganzen Schlag mit dem Schwert, nicht nur für die bloße Faust.
func test_research_makes_the_whole_strike_stronger() -> void:
	_inventory.add("bronze_sword", 1)
	var before: float = _stat("damage", 2.0)
	_research.researched["warlords"] = true
	assert_float(_stat("damage", 2.0)).is_equal_approx(before * 1.2, 0.0001)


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


## Legt die Zutaten eines Rezepts so ins Raster, wie das Muster es zeigt (Zutaten kommen aus dem Nichts).
func _lay(recipe_id: String) -> Dictionary:
	var recipe: Dictionary = GameData.load_json(GameData.RECIPES_PATH)[recipe_id]
	var rows: Array = recipe["pattern"]
	for y: int in rows.size():
		for x: int in String(rows[y]).length():
			if rows[y][x] != " ":
				_inventory.grid[y * Crafting.SIZE + x] = {"item": recipe["key"][rows[y][x]], "count": 1}
	return recipe


func _craft(station: String) -> bool:
	return Crafting.craft(_inventory, GameData.load_json(GameData.RECIPES_PATH), station, _research, GameData.load_json(GameData.BUILDINGS_PATH))


func test_crafting_is_locked_without_tech() -> void:
	var recipe: Dictionary = _lay("bronze_pickaxe")
	assert_str(Crafting.problem(recipe, "smithy", _research, {})).is_equal("Braucht die Forschung „Bronzewerkzeug“ (R)")
	assert_bool(_craft("smithy")).is_false()
	assert_str(_inventory.grid[1]["item"]).is_equal("bronze")  # nichts verbraucht


func test_crafting_uses_the_grid_and_gives_the_item() -> void:
	_research.researched["bronze_tools"] = true
	_lay("bronze_pickaxe")
	assert_bool(_craft("workbench")).is_false()  # Bronze nur an der Schmiede
	assert_bool(_craft("smithy")).is_true()
	assert_dict(_inventory.hand).is_equal({"item": "bronze_pickaxe", "count": 1})
	assert_array(_inventory.grid_items()).is_equal(["", "", "", "", "", "", "", "", ""])
	_lay("bronze_pickaxe")
	assert_bool(_craft("smithy")).is_false()  # die Hand hält noch die erste Spitzhacke
	assert_str(_inventory.grid[1]["item"]).is_equal("bronze")


func test_first_tools_need_no_research_but_the_big_grid() -> void:
	_inventory.grid[0] = {"item": "wood", "count": 2}
	assert_bool(_craft("")).is_true()  # Bretter gehen unterwegs
	assert_str(_inventory.hand["item"]).is_equal("planks")
	assert_dict(_inventory.grid[0]).is_equal({"item": "wood", "count": 1})
	_inventory.hand = {}
	_inventory.grid[0] = {}
	var recipe: Dictionary = _lay("wood_pickaxe")
	assert_str(Crafting.problem(recipe, "", _research, GameData.load_json(GameData.BUILDINGS_PATH))).starts_with("Braucht neun Mulden: Werkbank")
	assert_bool(_craft("")).is_false()
	assert_bool(_craft("workbench")).is_true()
	assert_dict(_inventory.hand).is_equal({"item": "wood_pickaxe", "count": 1})



func test_tooltip_names_kind_and_places() -> void:
	assert_str(ItemSlot.tooltip({"item": "bronze_pickaxe", "count": 1}, _items)).is_equal("Bronze-Spitzhacke (Werkzeug, Platz für 1 Verzauberung)\nHaltbarkeit: 200 von 200")
	assert_str(ItemSlot.tooltip({"item": "iron_armor", "count": 1}, _items)).is_equal("Eisenrüstung (Rüstung, Platz für 1 Verzauberung)")
	assert_str(ItemSlot.tooltip({"item": "iron_axe", "count": 1}, _items)).starts_with("Eisenaxt (Werkzeug, Platz für 2 Verzauberungen)")
	assert_str(ItemSlot.tooltip({"item": "wood_axe", "count": 1}, _items)).starts_with("Holzaxt (Werkzeug)\n")  # trägt keine
	assert_str(ItemSlot.tooltip({"item": "dirt", "count": 3}, _items)).is_equal("Erde")
	assert_str(ItemSlot.tooltip({"item": "bronze", "count": 3}, _items)).is_equal("Bronze\nIm Dorf-Vorrat je Stück 0,5 Forschungspunkte")
	assert_str(ItemSlot.tooltip({"item": "crystal", "count": 3}, _items)).is_equal("Kristall\nIm Dorf-Vorrat je Stück 1 Forschungspunkt")


func test_tool_must_match_the_block() -> void:
	var blocks: Dictionary = GameData.load_json(GameData.BLOCKS_PATH)
	var pickaxe: Dictionary = {"item": "wood_pickaxe", "count": 1}
	assert_bool(Equipment.tool_fits(pickaxe, blocks["stone"], _items)).is_true()
	assert_bool(Equipment.tool_fits(pickaxe, blocks["log"], _items)).is_false()  # Holz will die Axt
	assert_bool(Equipment.tool_fits({"item": "wood_sword", "count": 1}, blocks["stone"], _items)).is_false()
	assert_bool(Equipment.tool_fits({}, blocks["stone"], _items)).is_false()
	assert_bool(Equipment.tool_fits(pickaxe, blocks["leaves"], _items)).is_false()  # Laub kennt kein Werkzeug


func test_harvest_needs_the_tool_level() -> void:
	var blocks: Dictionary = GameData.load_json(GameData.BLOCKS_PATH)
	assert_bool(Equipment.can_harvest({}, blocks["log"], _items)).is_true()  # Holz geht mit der Hand
	assert_bool(Equipment.can_harvest({}, blocks["stone"], _items)).is_false()
	assert_bool(Equipment.can_harvest({"item": "wood_axe", "count": 1}, blocks["stone"], _items)).is_false()
	assert_bool(Equipment.can_harvest({"item": "wood_pickaxe", "count": 1}, blocks["stone"], _items)).is_true()
	assert_bool(Equipment.can_harvest({"item": "wood_pickaxe", "count": 1}, blocks["copper_ore"], _items)).is_false()
	assert_bool(Equipment.can_harvest({"item": "stone_pickaxe", "count": 1}, blocks["copper_ore"], _items)).is_true()
	assert_bool(Equipment.can_harvest({"item": "bronze_pickaxe", "count": 1}, blocks["crystal_ore"], _items)).is_false()
	assert_bool(Equipment.can_harvest({"item": "iron_pickaxe", "count": 1}, blocks["crystal_ore"], _items)).is_true()
	assert_str(Equipment.needed_tool_name(blocks["stone"], _items)).is_equal("Holz-Spitzhacke")
	assert_str(Equipment.needed_tool_name(blocks["iron_ore"], _items)).is_equal("Bronze-Spitzhacke")


func test_wrong_tool_counts_like_the_bare_hand() -> void:
	_inventory.add("iron_pickaxe", 1)
	_inventory.get_slot(0)["enchantments"] = {"efficiency": 1}
	var enchantments: Dictionary = GameData.load_json(GameData.ENCHANTMENTS_PATH)
	assert_float(Equipment.player_stat("mining_speed", 1.0, _village, _inventory, _items, enchantments)).is_greater(2.5)
	assert_float(Equipment.player_stat("mining_speed", 1.0, _village, _inventory, _items, enchantments, false)).is_equal(1.0)
	_inventory.add("iron_armor", 1)
	_inventory.swap_armor(1)  # die Rüstung zählt weiter
	assert_float(Equipment.player_stat("armor", 0.0, _village, _inventory, _items, enchantments, false)).is_equal(4.0)
