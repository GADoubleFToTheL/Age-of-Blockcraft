extends GdUnitTestSuite
## Inventar: Stapeln, Überlauf, Entnehmen, Tauschen, Auswahl.

const ITEMS: Dictionary = {
	"dirt": {"stack_size": 64},
	"tool": {"stack_size": 1},
}


func _inventory(hotbar: int = 2, extra: int = 1) -> Inventory:
	return Inventory.new(ITEMS, hotbar, extra)


func test_stacks_up_to_stack_size_then_uses_next_slot() -> void:
	var inv := _inventory()
	assert_int(inv.add("dirt", 70)).is_equal(0)
	assert_dict(inv.get_slot(0)).is_equal({"item": "dirt", "count": 64})
	assert_dict(inv.get_slot(1)).is_equal({"item": "dirt", "count": 6})
	inv.add("dirt", 3)
	assert_dict(inv.get_slot(1)).is_equal({"item": "dirt", "count": 9})  # füllt erst den angefangenen Stapel


func test_returns_rest_when_full() -> void:
	var inv := _inventory()
	assert_int(inv.add("tool", 5)).is_equal(2)  # 3 Felder, Stapelgröße 1
	assert_int(inv.free_space_for("tool")).is_equal(0)
	assert_int(inv.free_space_for("dirt")).is_equal(0)


func test_free_space_counts_partial_stacks() -> void:
	var inv := _inventory()
	inv.add("dirt", 60)
	assert_int(inv.free_space_for("dirt")).is_equal(4 + 64 + 64)


func test_remove_from_slot_empties_at_zero() -> void:
	var inv := _inventory()
	inv.add("dirt", 2)
	inv.remove_from_slot(0)
	assert_dict(inv.get_slot(0)).is_equal({"item": "dirt", "count": 1})
	inv.remove_from_slot(0)
	assert_dict(inv.get_slot(0)).is_empty()
	inv.remove_from_slot(0)  # leeres Feld: nichts passiert
	assert_dict(inv.get_slot(0)).is_empty()


func test_swap() -> void:
	var inv := _inventory()
	inv.add("dirt", 1)
	inv.swap(0, 2)
	assert_dict(inv.get_slot(0)).is_empty()
	assert_dict(inv.get_slot(2)).is_equal({"item": "dirt", "count": 1})


func test_select_wraps_around_hotbar() -> void:
	var inv := _inventory(9, 18)
	inv.select(-1)
	assert_int(inv.selected).is_equal(8)
	inv.select(9)
	assert_int(inv.selected).is_equal(0)
	inv.select(3)
	assert_int(inv.selected).is_equal(3)


func test_unknown_item_stacks_to_one() -> void:
	var inv := _inventory()
	assert_int(inv.add("unknown", 2)).is_equal(0)
	assert_dict(inv.get_slot(1)).is_equal({"item": "unknown", "count": 1})


func test_count_and_remove_item_across_slots() -> void:
	var inv := _inventory(2, 2)
	inv.add("dirt", 70)  # Feld 0: 64, Feld 1: 6
	assert_int(inv.count("dirt")).is_equal(70)
	assert_int(inv.remove_item("dirt", 10)).is_equal(10)  # hinten zuerst: Feld 1 leer, Feld 0 = 60
	assert_dict(inv.get_slot(1)).is_empty()
	assert_dict(inv.get_slot(0)).is_equal({"item": "dirt", "count": 60})
	assert_int(inv.remove_item("dirt", 100)).is_equal(60)  # mehr verlangt als da
	assert_int(inv.count("dirt")).is_equal(0)


func test_stow_keeps_enchanted_item_whole_or_leaves_it_in_the_hand() -> void:
	var inv := _inventory(1, 0)
	inv.add("dirt", 1)
	inv.hand = {"item": "tool", "count": 1, "enchantments": {"sharp": 1}}
	assert_bool(inv.stow()).is_false()  # kein Feld frei: bleibt am Mauszeiger, geht nicht verloren
	assert_dict(inv.hand).is_equal({"item": "tool", "count": 1, "enchantments": {"sharp": 1}})
	inv.remove_from_slot(0)
	assert_bool(inv.stow()).is_true()
	assert_dict(inv.get_slot(0)).is_equal({"item": "tool", "count": 1, "enchantments": {"sharp": 1}})
	assert_dict(inv.hand).is_empty()


func test_tool_wears_out_and_breaks() -> void:
	var items: Dictionary = {"pick": {"stack_size": 1, "equipment": {"slot": "tool", "durability": 3}}, "dirt": {"stack_size": 64},
		"coat": {"stack_size": 1, "equipment": {"slot": "armor"}}}
	var inv := Inventory.new(items, 3, 0)
	inv.add("pick", 1)
	inv.add("dirt", 5)
	inv.add("coat", 1)
	inv.set_enchantment(0, "sharp", 1)
	assert_bool(inv.wear_selected()).is_false()
	assert_dict(inv.get_slot(0)).is_equal({"item": "pick", "count": 1, "enchantments": {"sharp": 1}, "durability": 2})
	assert_bool(inv.wear_selected()).is_false()
	assert_bool(inv.wear_selected()).is_true()  # dritter Einsatz: zerbrochen
	assert_dict(inv.get_slot(0)).is_empty()
	assert_bool(inv.wear_selected()).is_false()  # leere Hand
	inv.select(1)
	assert_bool(inv.wear_selected()).is_false()  # Erde nutzt sich nicht ab
	assert_dict(inv.get_slot(1)).is_equal({"item": "dirt", "count": 5})
	inv.select(2)
	assert_bool(inv.wear_selected()).is_false()  # Rüstung ohne "durability" hält ewig
	assert_dict(inv.get_slot(2)).is_equal({"item": "coat", "count": 1})


func test_slot_shows_durability_bar_only_when_used() -> void:
	var items: Dictionary = {"pick": {"name": "Hacke", "stack_size": 1, "equipment": {"slot": "tool", "durability": 10}}}
	var slot: ItemSlot = auto_free(ItemSlot.new())
	slot.show_slot({"item": "pick", "count": 1}, items)
	assert_bool(slot._wear.visible).is_false()  # wie neu: kein Balken
	assert_str(slot.tooltip_text).contains("Haltbarkeit: 10 von 10")
	slot.show_slot({"item": "pick", "count": 1, "durability": 4}, items)
	assert_bool(slot._wear.visible).is_true()
	assert_float(slot._wear.value / slot._wear.max_value).is_equal_approx(0.4, 0.001)
	assert_str(slot.tooltip_text).contains("Haltbarkeit: 4 von 10")
	slot.show_slot({}, items)
	assert_bool(slot._wear.visible).is_false()


func test_slot_writes_the_count_as_a_whole_number() -> void:
	var slot: ItemSlot = auto_free(ItemSlot.new())
	slot.show_slot({"item": "dirt", "count": 3.0}, {"dirt": {"name": "Erde", "stack_size": 64}})  # so kommt die Zahl aus einem Rezept
	assert_str(slot._count.text).is_equal("3")
