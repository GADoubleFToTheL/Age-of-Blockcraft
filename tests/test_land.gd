extends GdUnitTestSuite
## Das Gelände: Stände von früher behalten ihre Welt Block für Block (WorldGenerator), neue Spiele bekommen eine aus einer Zahl
## (LandGenerator), und jede Zahl taugt für beide Dörfer.

## Prüfsumme der Welt von früher, ausgerechnet, bevor es eine zweite gab. Ist sie anders, stehen in alten Spielständen Gruben und Häuser in
## fremdem Boden: dann den Generator wieder richten, nie diese Zahl ändern.
const OLD_WORLD: String = "e63d70b88a22b149790e6a5bb10300d4"
## Prüfsummen der Welt mit der Zahl 1, wie sie aus den Werten alter Stände entsteht (Stand -> Summe). Die Werte liegen im Spielstand, die
## Rechnung in land_generator.gd: Ändert die sich, stehen Häuser und Gruben im Fremden. Eine neue Rechnung greift darum nur bei einem neuen
## Wert in den Daten (wie "clumps" statt "crown"). Geht das nicht, bekommt SaveGame.WORLD_VERSION eine neue Nummer.
const SAVED_WORLDS: Dictionary[String, String] = {
	"welt_ohne_pflanzen": "2387f2f1d81203032b3a85dad023ac14",
	"welt_mit_pflanzen": "dca3cc10b555062940fdcfd5096e3d62",
}
## Dieselbe Welt mit den Werten von heute. Wer etwas an "land" in data/world.json ändert, trägt hier die neue Summe ein.
const NEW_WORLD: String = "b6f3e3a490cfc737b2ceaa81309e6853"
const TYPE: int = VoxelBuffer.CHANNEL_TYPE

var _blocks: Dictionary = GameData.load_json(GameData.BLOCKS_PATH)
var _land: Dictionary = GameData.load_json(GameData.WORLD_PATH)["land"]
var _library := VoxelBlockyLibrary.new()
var _worlds: Dictionary[int, LandGenerator] = {}  ## Zahl -> ihre Welt: Jede kostet Zeit, die Tests teilen sie sich


## Blöcke unter denselben Nummern wie im Spiel, aber ohne Bilder: Die dauern Sekunden.
func before() -> void:
	for block_name: String in ["air"] + WorldAccess.block_names(_blocks):
		var model := VoxelBlockyModelEmpty.new()
		model.resource_name = block_name
		_library.add_model(model)


## Die Welt von früher, eingerichtet wie in world.gd.
func _old_world() -> WorldGenerator:
	var generator := WorldGenerator.new()
	generator.use_blocks(_blocks, _library)
	generator.tree_chance = GameData.load_json(GameData.WORLD_PATH)["trees"]["chance"]
	return generator


func _world(number: int) -> LandGenerator:
	if not _worlds.has(number):
		_worlds[number] = _world_from({"seed": number, "distance": 160.0, "land": _land})
	return _worlds[number]


func _world_from(record: Dictionary) -> LandGenerator:
	var generator := LandGenerator.new()
	generator.use_blocks(_blocks, _library)
	generator.configure(record, _library)
	return generator


## Ein Abschnitt, so wie das Gelände ihn bestellt. at zählt in Abschnitten.
func _section(generator: WorldGenerator, at: Vector3i) -> VoxelBuffer:
	var buffer := VoxelBuffer.new()
	buffer.create(16, 16, 16)
	generator._generate_block(buffer, at * 16, 0)
	return buffer


## Alle Blöcke 80 weit um den Start, von unter dem tiefsten Erz bis über den höchsten Baum.
func _checksum(generator: WorldGenerator) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_MD5)
	for x: int in range(-5, 5):
		for y: int in range(-4, 3):
			for z: int in range(-5, 5):
				context.update(_section(generator, Vector3i(x, y, z)).get_channel_as_byte_array(TYPE))
	return context.finish().hex_encode()


## Säulen quer durch 1200 × 1200 Blöcke, alle 80 Blöcke eine.
func _spread_out(world: LandGenerator) -> Array[LandGenerator.Part]:
	var parts: Array[LandGenerator.Part] = []
	for x: int in range(-37, 38, 5):
		for z: int in range(-37, 38, 5):
			parts.append(world.part_at(x, z))
	return parts


func test_the_old_world_stays_as_it_was() -> void:
	assert_str(_checksum(_old_world())).is_equal(OLD_WORLD)


## Ein vertippter Name in "land" gäbe Löcher im Boden oder kahle Bäume.
func test_every_block_of_the_land_exists() -> void:
	var world: LandGenerator = _world(1)
	var numbers: Array = Array(world._ground) + Array(world._under) + [world._shore_id, world._water_id]
	numbers.append_array(world._kinds.values().map(func(kind: Dictionary) -> int: return kind["number"]))
	for plants: Array in world._plants + [world._shore_plants]:
		assert_array(plants).is_not_empty()
		numbers.append_array(plants.map(func(plant: Array) -> int: return plant[0]))
	assert_int(numbers.count(BlockLibrary.AIR_ID)).is_equal(0)
	for lands: Array in [_land["lands"].map(func(kind: Dictionary) -> Dictionary: return kind["plants"]), [_land["shore_plants"]]]:
		for plants: Dictionary in lands:
			for plant: String in plants:  # auch durch Busch und Findling geht man hindurch, sonst bleiben Leute daran hängen
				assert_bool(_blocks[plant].get("solid", true)).override_failure_message(plant).is_false()


func test_saved_worlds_stay_as_they_were() -> void:
	for save: String in SAVED_WORLDS:
		var land: Dictionary = FileAccess.open("res://tests/saves/%s.sav" % save, FileAccess.READ).get_var()["world"]["land"]
		assert_str(_checksum(_world_from({"seed": 1, "distance": 160.0, "land": land}))).override_failure_message(save).is_equal(SAVED_WORLDS[save])
	assert_str(_checksum(_world(1))).is_equal(NEW_WORLD)


## Womit sich eine Grube wieder schließt (WorldAccess.fill_in), muss das sein, was dort gewachsen ist. Nur Lehm kommt nicht wieder.
func test_the_cover_is_what_grows_there() -> void:
	var clay: int = _library.get_model_index_from_resource_name("clay")
	for generator: WorldGenerator in [_world(1), _old_world()]:
		var seen: Dictionary = {}
		for x: int in range(-640, 640, 23):
			for z: int in range(-640, 640, 61):
				var top: int = generator.get_height(x, z)
				for y: int in [top, top - 1]:
					var here: int = _section(generator, Vector3i(x >> 4, y >> 4, z >> 4)).get_voxel(x & 15, y & 15, z & 15, TYPE)
					seen[here] = true
					if here != clay:
						assert_int(generator.cover(x, z, y == top)).override_failure_message("Bei %d, %d, %d" % [x, y, z]).is_equal(here)
		assert_int(seen.size()).is_greater(1)


## Beim Laden steht die Richtung des Gegners schon im Stand, und die Werte kommen aus der Kopie dort.
func test_a_number_gives_the_same_world_every_time() -> void:
	var record: Dictionary = {"seed": 7, "distance": 160.0, "land": _land}
	var first: String = _checksum(_world_from(record))
	assert_array([record.has("enemy"), record["nation"]]).is_equal([true, "charcoal"])
	assert_str(_checksum(_world_from(bytes_to_var(var_to_bytes(record))))).is_equal(first)
	assert_str(_checksum(_world(8))).is_not_equal(first)


## Welches Volk nebenan wohnt, sagt die Zahl. Diese drei stehen in der Anleitung (tools/bau/anleitung.txt), und keins kommt selten.
func test_every_nation_lives_in_every_third_world() -> void:
	var land := LandGenerator.new()
	var found: Array[String] = []
	for number: int in range(1, 301):
		land.world_seed = number
		found.append(land.nation())
	assert_array(found.slice(0, 3)).is_equal(["boar", "charcoal", "falcon"])
	for nation: String in GameData.load_json(GameData.AI_PATH)["nations"]:
		assert_int(found.count(nation)).override_failure_message("%s: %d von 300 Welten" % [nation, found.count(nation)]).is_between(80, 120)


## Beide Völker haben trockenen, ebenen Boden, Wald und jedes Erz in der Nähe, und der Gegner kommt zu Fuß zur Figur. Die drei letzten Zahlen
## führen ihn nicht in die erste Richtung: Dort stünde er in einem See, hätte keinen Lehm oder keinen freien Weg.
func test_every_number_is_fair_to_both_villages() -> void:
	for number: int in range(1, 21) + [191, 63, 28]:
		var world: LandGenerator = _world(number)
		assert_bool(world._is_way_free()).override_failure_message("Welt %d: Der Gegner kommt nicht zur Figur" % number).is_true()
		var tree: Dictionary = world.tree_in_cell(0, 0)
		assert_bool(tree.get("base", Vector3i.ONE) * Vector3i(1, 0, 1) == Vector3i.ZERO).is_false()  # dort steht die Figur
		for site: Vector2i in world.sites:
			var heights: Array[int] = []
			var wet: int = 0
			for x: int in range(-24, 25):
				for z: int in range(-24, 25):
					wet += int(world.is_wet(site.x + x, site.y + z))
					if maxi(absi(x), absi(z)) <= 12:
						heights.append(world.get_height(site.x + x, site.y + z))
			var where: String = "Welt %d, Dorf bei %s: " % [number, site]
			assert_int(wet).override_failure_message(where + "%d nasse Säulen" % wet).is_equal(0)
			assert_int(heights.max() - heights.min()).override_failure_message(where + "Höhen %d bis %d" % [heights.min(), heights.max()]).is_less_equal(16)
			assert_int(_trees_around(world, site)).override_failure_message(where + "nur %d Bäume" % _trees_around(world, site)).is_greater_equal(40)
			var found: Dictionary = _ores_around(world, site)
			assert_int(found.size()).is_equal(7)
			for ore: String in found:
				assert_int(found[ore]).override_failure_message(where + "%s nur %d-mal" % [ore, found[ore]]).is_greater_equal(25)


## Der erste Blick geht übers Land: Bis zum Rand der Sicht steigt der Boden nirgends deutlich über die Augen (vorher bis zu 14 Grad), und
## in der Nähe steht kein Stamm mitten im Bild.
func test_the_first_view_is_open() -> void:
	for number: int in range(1, 13):
		var world: LandGenerator = _world(number)
		var from := Vector3(0.5, world.get_height(0, 0) + 1.0, 0.5)
		var ahead: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, world.open_view(from))
		for distance: int in range(2, 49):
			var at: Vector3 = from + ahead * distance
			var rise: float = world.get_height(floori(at.x), floori(at.z)) + 1.0 - from.y - 1.6
			assert_float(rad_to_deg(atan2(rise, distance))).override_failure_message("Welt %d, %d Blöcke weit" % [number, distance]).is_less(6.0)
		for cell: Vector2i in [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1)]:
			var tree: Dictionary = world.tree_in_cell(cell.x, cell.y)
			if not tree.is_empty():
				var way: Vector3 = Vector3(tree["base"]) + Vector3(0.5, 0.0, 0.5) - from
				assert_float(ahead.angle_to(way * Vector3(1, 0, 1))).override_failure_message("Welt %d: Stamm im Blick" % number).is_greater(0.39)


func _trees_around(world: LandGenerator, site: Vector2i) -> int:
	var count: int = 0
	for x: int in range((site.x - 48) >> 3, ((site.x + 48) >> 3) + 1):
		for z: int in range((site.y - 48) >> 3, ((site.y + 48) >> 3) + 1):
			var tree: Dictionary = world.tree_in_cell(x, z)
			count += int(not tree.is_empty() and Vector2(tree["base"].x - site.x, tree["base"].z - site.y).length() <= 48.0)
	return count


## Wie oft es Lehm, Feuerstein und jedes Erz 24 weit um diese Stelle gibt. Gezählt wird nur jede zweite Säule in x und z, also ein Viertel.
func _ores_around(world: LandGenerator, site: Vector2i) -> Dictionary:
	var names: Dictionary = {world.clay_id: "clay", world.flint_id: "flint"}
	for ore: Dictionary in world.ores:
		names[ore["id"]] = _library.models[ore["id"]].resource_name
	var found: Dictionary = {}
	for block_name: String in names.values():
		found[block_name] = 0
	for at_x: int in range((site.x - 24) >> 4, ((site.x + 24) >> 4) + 1):
		for at_z: int in range((site.y - 24) >> 4, ((site.y + 24) >> 4) + 1):
			for at_y: int in range(-2, 2):
				var buffer: VoxelBuffer = _section(world, Vector3i(at_x, at_y, at_z))
				for x: int in range(0, 16, 2):
					for z: int in range(0, 16, 2):
						if Vector2(at_x * 16 + x - site.x, at_z * 16 + z - site.y).length() > 24.0:
							continue
						for y: int in 16:
							var block: String = names.get(buffer.get_voxel(x, y, z, TYPE), "")
							if not block.is_empty():
								found[block] += 1
	return found


## Vier Landschaften, keine überwiegt, dazu Seen und Fels.
func test_every_world_has_all_landscapes() -> void:
	for number: int in range(1, 6):
		var counts: Array[int] = [0, 0, 0, 0, 0]
		var wet: int = 0
		var parts: Array[LandGenerator.Part] = _spread_out(_world(number))
		for part: LandGenerator.Part in parts:
			wet += part.wet.count(1)
			for land: int in counts.size():
				counts[land] += part.lands.count(land)
		var all: float = parts.size() * 256.0
		for land: int in counts.size():
			assert_float(counts[land] / all).override_failure_message("Welt %d: %s auf %.1f %%" % [number, _land["lands"][land]["name"], counts[land] / all * 100.0]) \
				.is_between(0.01 if land == LandGenerator.ROCK else 0.05, 0.6)
		assert_float(wet / all).override_failure_message("Welt %d: Wasser auf %.1f %%" % [number, wet / all * 100.0]).is_between(0.02, 0.1)


## Eine Krone, die über ihr 8×8-Feld ragt, wäre an der Grenze zum nächsten Abschnitt abgeschnitten. "top" stimmt für jeden Baum, "reach" für
## den breitesten seiner Art. Unter jeder Krone kommt man durch, und in neuen Welten sind die Bäume einer Art verschieden.
func test_crowns_stay_in_their_own_cell() -> void:
	var widest: Dictionary = {}  # Baumart -> so viel fehlt der breitesten Krone bis "reach"
	var looks: Dictionary = {}  # Baumart -> verschiedene Kronen
	var count: int = 0
	for world: WorldGenerator in [_old_world(), _world(1), _world(2), _world(3), _world(4), _world(5)]:
		for x: int in range(-32, 32):
			for z: int in range(-8, 8):
				var tree: Dictionary = world.tree_in_cell(x, z)
				if tree.is_empty():
					continue
				count += 1
				var base: Vector3i = tree["base"]
				var width: int = 0
				var top: int = 0
				var wrong: bool = Vector2i(base.x >> 3, base.z >> 3) != Vector2i(x, z)
				for offset: Vector3i in world.crown_of(tree):
					width = maxi(width, maxi(absi(offset.x), absi(offset.z)))
					top = maxi(top, offset.y)
					wrong = wrong or offset.y < 2 and tree.has("kind") or Vector2i(base.x + offset.x >> 3, base.z + offset.z >> 3) != Vector2i(x, z)
				if wrong or width > int(tree["reach"]) or top != tree["top"]:
					fail("Feld %s: Krone %d breit, %d hoch, an %s" % [Vector2i(x, z), width, top, tree])
					return
				widest[tree.get("kind")] = mini(widest.get(tree.get("kind"), 99), int(tree["reach"]) - width)
				looks.get_or_add(tree.get("kind"), {})[hash(world.crown_of(tree))] = true
	assert_int(count).is_greater_equal(2000)
	assert_int(widest.size()).is_greater_equal(8)  # die von früher und sieben neue
	assert_array(widest.values().filter(func(missing: int) -> bool: return missing != 0)).is_empty()
	looks.erase(null)  # die von früher sind alle gleich
	assert_int(looks.values().map(func(crowns: Dictionary) -> int: return crowns.size()).min()).is_greater_equal(12)


## Ein Baum, der von der Seite ein Kasten ist, sieht aus wie der aus einem anderen Spiel. Jede Krone lässt in ihrem Rahmen darum Luft.
func test_no_crown_looks_like_a_box() -> void:
	var kinds: Dictionary = GameData.load_json(GameData.WORLD_PATH)["land"]["tree_kinds"]
	for kind: String in kinds:
		for height: int in range(WorldGenerator.TREE_MIN_HEIGHT, WorldGenerator.TREE_MAX_HEIGHT + 1):
			for crown: Dictionary in LandGenerator.crowns_of(kinds[kind], height):
				for side: int in [Vector3i.AXIS_X, Vector3i.AXIS_Z]:
					var seen: Dictionary[Vector2i, bool] = {}
					for cell: Vector3i in crown["cells"]:
						seen[Vector2i(cell[side], cell.y)] = true
					var low: Vector2i = seen.keys().reduce(func(a: Vector2i, b: Vector2i) -> Vector2i: return a.min(b))
					var size: Vector2i = seen.keys().reduce(func(a: Vector2i, b: Vector2i) -> Vector2i: return a.max(b)) - low + Vector2i.ONE
					assert_float(seen.size() / float(size.x * size.y)).override_failure_message("%s, Stamm %d hoch" % [kind, height]).is_less(0.9)


## Ein See ist einen Block tief und hat rundum Ufer. Pflanzen stehen auf ihrem Boden, Schilf nur am Wasser.
func test_lakes_and_plants() -> void:
	var land: Dictionary = _land.duplicate(true)
	for kind: Dictionary in land["lands"]:
		kind["plants"] = {"tall_grass": [1.0, 0.1]} if kind["id"] == "meadow" else {}
	land["shore_plants"] = {"reeds": [1.0, 0.35]}
	var world: LandGenerator = _world_from({"seed": 1, "distance": 160.0, "land": land})
	var id: Callable = _library.get_model_index_from_resource_name
	var found: Dictionary = {"water": 0, "tall_grass": 0, "reeds": 0}
	var meadow: int = 0
	for x: int in range(-16, 0):
		for z: int in range(-12, 0):
			var part: LandGenerator.Part = world.part_at(x, z)
			if part.wet.count(1) == 0 and x < -4:
				continue  # Seen, und am Start die Wiese
			var layers: Dictionary = {}
			for y: int in range(-1, 2):
				layers[y] = _section(world, Vector3i(x, y, z))
			for i: int in 256:
				var top: int = part.heights[i]
				var above: int = (layers[(top + 1) >> 4] as VoxelBuffer).get_voxel(i & 15, (top + 1) & 15, i >> 4, TYPE)
				if part.wet[i] == 1:
					assert_int(top).is_equal(world.water - 1)
					assert_int(above).is_equal(id.call("water"))
					found["water"] += 1
					continue
				if top < world.water:
					fail("Kein Ufer")
				meadow += int(part.grounds[i] == world.grass_id)
				if above == id.call("tall_grass"):
					found["tall_grass"] += 1
					assert_int(part.grounds[i]).is_equal(world.grass_id)
				elif above == id.call("reeds"):
					found["reeds"] += 1
					assert_int(part.grounds[i]).is_equal(id.call("sand"))
					assert_int(top).is_equal(world.water)
	assert_int(found["water"]).is_greater(100)
	assert_int(found["reeds"]).is_greater(10)
	assert_float(float(found["tall_grass"]) / meadow).is_between(0.05, 0.15)
