extends GdUnitTestSuite
## Prüft die JSON-Dateien auf Tippfehler und fehlende Verweise.

const WORLD_BLOCKS: Array[String] = ["grass", "dirt", "stone", "log", "leaves", "clay", "flint"]  ## Blöcke, die world.gd braucht

var _blocks: Dictionary
var _items: Dictionary


func before() -> void:
	_blocks = GameData.load_json(GameData.BLOCKS_PATH)
	_items = GameData.load_json(GameData.ITEMS_PATH)


func test_every_drop_is_an_item() -> void:
	for block_id: String in _blocks:
		var drop: Dictionary = BlockInteraction.get_drop(_blocks[block_id])
		if not drop.is_empty():
			assert_bool(_items.has(drop["item"])).override_failure_message(
				"Block '%s' droppt '%s', das fehlt in items.json" % [block_id, drop["item"]]).is_true()


func test_every_places_block_is_a_block() -> void:
	for item_id: String in _items:
		var block: String = _items[item_id].get("places_block", "")
		if not block.is_empty():
			assert_bool(_blocks.has(block)).override_failure_message(
				"Gegenstand '%s' setzt Block '%s', der fehlt in blocks.json" % [item_id, block]).is_true()


func test_world_blocks_exist() -> void:
	for block_id: String in WORLD_BLOCKS:
		assert_bool(_blocks.has(block_id)).override_failure_message("Block '%s' fehlt in blocks.json" % block_id).is_true()


func test_colors_are_valid() -> void:
	for data: Dictionary in _blocks.values() + _items.values():
		assert_bool(Color.html_is_valid(String(data.get("color", "")))).override_failure_message(
			"Ungültige Farbe bei '%s'" % data.get("name", "?")).is_true()


func test_player_values() -> void:
	var player: Dictionary = GameData.load_json(GameData.PLAYER_PATH)
	assert_int(int(player.get("hotbar_slots", 0))).is_between(1, 9)  # Tasten 1–9
	assert_int(int(player.get("inventory_slots", -1))).is_greater_equal(0)
	assert_float(float(player.get("mining_speed", 0.0))).is_greater(0.0)
