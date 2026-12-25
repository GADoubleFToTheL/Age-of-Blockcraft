extends GdUnitTestSuite
## Das Gelände: Stände von früher behalten ihre Welt Block für Block (WorldGenerator).

## Prüfsumme der Welt von früher, ausgerechnet, bevor es eine zweite gab. Ist sie anders, stehen in alten Spielständen Gruben und Häuser in
## fremdem Boden: dann den Generator wieder richten, nie diese Zahl ändern.
const OLD_WORLD: String = "e63d70b88a22b149790e6a5bb10300d4"


## Blöcke unter denselben Nummern wie im Spiel, aber ohne Bilder: Die dauern Sekunden.
func _library() -> VoxelBlockyLibrary:
	var library := VoxelBlockyLibrary.new()
	for block_name: String in ["air"] + WorldAccess.block_names(GameData.load_json(GameData.BLOCKS_PATH)):
		var model := VoxelBlockyModelEmpty.new()
		model.resource_name = block_name
		library.add_model(model)
	return library


## Die Welt von früher, eingerichtet wie in world.gd.
func _old_world() -> WorldGenerator:
	var generator := WorldGenerator.new()
	generator.use_blocks(GameData.load_json(GameData.BLOCKS_PATH), _library())
	generator.tree_chance = GameData.load_json(GameData.WORLD_PATH)["trees"]["chance"]
	return generator


## Alle Blöcke 80 weit um den Start, von unter dem tiefsten Erz bis über den höchsten Baum, in Abschnitten wie im Spiel.
func _checksum(generator: WorldGenerator) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_MD5)
	for x: int in range(-80, 80, 16):
		for y: int in range(-64, 48, 16):
			for z: int in range(-80, 80, 16):
				var buffer := VoxelBuffer.new()
				buffer.create(16, 16, 16)
				generator._generate_block(buffer, Vector3i(x, y, z), 0)
				context.update(buffer.get_channel_as_byte_array(VoxelBuffer.CHANNEL_TYPE))
	return context.finish().hex_encode()


func test_the_old_world_stays_as_it_was() -> void:
	assert_str(_checksum(_old_world())).is_equal(OLD_WORLD)
