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


## Holz bekommt eine helle Kerbe, Erde krümelt, Stein reißt. Unter dem Gras kommt Erde hervor.
func test_a_block_breaks_open_like_its_material() -> void:
	var mining: BlockInteraction = auto_free(BlockInteraction.new())
	mining._blocks = GameData.load_json(GameData.BLOCKS_PATH)
	mining._cracks = auto_free(MeshInstance3D.new())
	var look := ShaderMaterial.new()
	look.shader = load("res://assets/effects/cracks.gdshader")
	mining._cracks.material_override = look
	for case: Array in [["log", BlockInteraction.BREAKS["wood"], Effects.WOOD["color"]], ["grass", BlockInteraction.CRUMBS, mining._blocks["dirt"]["color"]],
			["stone", BlockInteraction.CRACKS, mining._blocks["stone"]["color"]]]:
		mining._break_open(Vector3i.ZERO, mining._blocks[case[0]], 0.5)
		assert_object(look.get_shader_parameter("picture")).override_failure_message(case[0]).is_same(case[1])
		assert_that(look.get_shader_parameter("tint")).override_failure_message(case[0]).is_equal(Color(case[2]))
