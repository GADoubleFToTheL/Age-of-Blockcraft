extends GdUnitTestSuite
## Abbaudauer und Drops.


func test_mining_time_is_hardness_divided_by_speed() -> void:
	assert_float(BlockInteraction.mining_time(0.5, 1.0)).is_equal_approx(0.5, 0.0001)
	assert_float(BlockInteraction.mining_time(2.0, 1.0)).is_equal_approx(2.0, 0.0001)
	assert_float(BlockInteraction.mining_time(2.0, 1.25)).is_equal_approx(1.6, 0.0001)


func test_mining_time_zero_hardness_is_instant() -> void:
	assert_float(BlockInteraction.mining_time(0.0, 1.0)).is_equal(0.0)


func test_mining_time_survives_zero_speed() -> void:
	assert_float(BlockInteraction.mining_time(1.0, 0.0)).is_greater(0.0)


func test_get_drop() -> void:
	assert_dict(BlockInteraction.get_drop({"drop": {"item": "dirt", "amount": 1}})).is_equal({"item": "dirt", "amount": 1})
	assert_dict(BlockInteraction.get_drop({"drop": null})).is_empty()
	assert_dict(BlockInteraction.get_drop({})).is_empty()
	assert_dict(BlockInteraction.get_drop({"drop": {"item": "", "amount": 1}})).is_empty()


func test_grass_drops_dirt() -> void:
	var blocks: Dictionary = GameData.load_json(GameData.BLOCKS_PATH)
	assert_dict(BlockInteraction.get_drop(blocks["grass"])).is_equal({"item": "dirt", "amount": 1})


func test_has_room_for_drop() -> void:
	var inv := Inventory.new({"dirt": {"stack_size": 1}, "stone": {"stack_size": 1}}, 1, 1)
	var drop: Dictionary = {"item": "dirt", "amount": 1}
	assert_bool(BlockInteraction.has_room_for_drop(inv, drop)).is_true()
	inv.add("stone", 2)  # jetzt voll
	assert_bool(BlockInteraction.has_room_for_drop(inv, drop)).is_false()
	assert_bool(BlockInteraction.has_room_for_drop(inv, {})).is_true()  # Block ohne Drop geht immer
