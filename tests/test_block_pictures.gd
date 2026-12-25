extends GdUnitTestSuite
## Die Block-Bilder in assets/blocks/: Größe, Relief und Ränder. Im Spiel stoßen gerade Fassungen immer nur an ungerade
## (Schachbrett im Shader), diese Ränder müssen zueinander passen. Gemalt werden die Bilder von tools/malen/bloecke.py, genauer misst tools/malen/messen.py.

const SEAM: float = 2.0  ## so oft stärker als mitten im Bild darf der Sprung am Rand sein, darüber sieht man eine Linie
const CALM: Array[String] = ["grass_top", "dirt", "stone", "clay", "leaves", "sand", "forest_floor_top", "snow_top", "needles", "dry_leaves", "light_leaves"]  ## laufen über viele Blöcke, ein dunkler Rand zeichnet dort ein Gitter
const UNDER: Dictionary[String, String] = {"grass_side": "dirt", "forest_floor_side": "dirt", "snow_side": "stone"}  ## unter diesem Block geht es damit weiter, sonst mit seinesgleichen
const CAPPED: String = "snowy_needles"  ## trägt oben Schnee und unten keinen: Jede Lage der Krone setzt sich mit Absicht von der darunter ab
const DARKER: float = 1.0  ## so viele Helligkeitsstufen (von 255) darf ein Rand höchstens unter dem Bildmittel liegen

var _names: Array[String]
var _tiles: Dictionary[String, Array] = {}  # Bild -> seine Fassungen
var _inner: Dictionary[String, Vector2] = {}  # "Bild rechts" oder "Bild unten" -> üblicher Sprung im Bild (Mittel, 99. Hundertstel)


func before() -> void:
	_names = BlockLibrary.tile_names(GameData.load_json(GameData.BLOCKS_PATH)).slice(1)  # ohne das weiße Feld
	for tile_name: String in _names:
		for sheet: String in [tile_name, tile_name + "_n"]:
			_tiles[sheet] = BlockLibrary._tiles(sheet)
			for tile: Image in _tiles[sheet]:
				tile.clear_mipmaps()
				tile.convert(Image.FORMAT_RGB8)


func test_pictures_hold_whole_variants_with_relief() -> void:
	for tile_name: String in _names:
		var size := Vector2i((load(BlockLibrary.TILE_DIR + tile_name + ".png") as Texture2D).get_size())
		assert_int(size.x).override_failure_message(tile_name + ": nicht 256 breit").is_equal(BlockLibrary.TILE_PIXELS)
		assert_int(size.y % size.x).override_failure_message(tile_name + ": die letzte Fassung ist nicht ganz").is_equal(0)
		var count: int = size.y / size.x
		assert_bool(count == 1 or count % 2 == 0).override_failure_message("%s: %d Fassungen, der Shader braucht gerade viele" % [tile_name, count]).is_true()
		var relief := BlockLibrary.TILE_DIR + tile_name + "_n.png"
		assert_bool(ResourceLoader.exists(relief)).override_failure_message(tile_name + ": Relief fehlt").is_true()
		assert_that(Vector2i((load(relief) as Texture2D).get_size())).override_failure_message(tile_name + ": Relief anders groß").is_equal(size)


func test_edges_of_all_variants_fit() -> void:
	var rock: Array = _names.filter(func(n: String) -> bool: return n == "stone" or n == "flint" or n.ends_with("_ore"))
	var seams: Array[String] = []
	for tile_name: String in _names:
		var beside: Array = rock if tile_name in rock else [tile_name]
		var under: Array = [UNDER[tile_name]] if UNDER.has(tile_name) else [] if tile_name == CAPPED else beside
		for kind: String in ["", "_n"]:  # Bild und Relief: ein Sprung im Relief zeichnet im Licht genauso eine Linie
			for other: String in beside:
				seams.append_array(_seams(tile_name + kind, other + kind, false))
			for other: String in under:
				seams.append_array(_seams(tile_name + kind, other + kind, true))
	assert_array(seams).is_empty()


func test_edges_are_as_bright_as_the_middle() -> void:
	var size: int = BlockLibrary.TILE_PIXELS
	var dark: Array[String] = []
	for tile_name: String in CALM:
		var middle: float = _light(tile_name, Rect2i(0, 0, size, size))
		for wide: int in [1, 8]:
			var rims: Dictionary[String, Rect2i] = {
				"oben": Rect2i(0, 0, size, wide), "unten": Rect2i(0, size - wide, size, wide),
				"links": Rect2i(0, 0, wide, size), "rechts": Rect2i(size - wide, 0, wide, size)}
			for side: String in rims:
				var gap: float = _light(tile_name, rims[side]) - middle
				if gap < -DARKER:
					dark.append("%s %s, %d breit: %.1f" % [tile_name, side, wide, gap])
	assert_array(dark).is_empty()


## Mittlere Helligkeit eines Ausschnitts über alle Fassungen, 0 bis 255.
func _light(tile_name: String, part: Rect2i) -> float:
	var sum: float = 0.0
	for tile: Image in _tiles[tile_name]:
		var cut: Image = tile.get_region(part)
		cut.convert(Image.FORMAT_RGBF)  # mit Kommazahlen, sonst rundet jede Stufe
		cut.generate_mipmaps()  # die letzte Stufe ist ein Bildpunkt: der Mittelwert
		var last: int = cut.get_mipmap_offset(cut.get_mipmap_count())
		var data: PackedByteArray = cut.get_data()
		sum += Color(data.decode_float(last), data.decode_float(last + 4), data.decode_float(last + 8)).get_luminance()
	return sum / _tiles[tile_name].size() * 255.0


## Die Fassungen von first gegen die von second, die rechts daneben (oder darunter) stehen können. Ergebnis: die Paare mit sichtbarer Naht.
func _seams(first: String, second: String, below: bool) -> Array[String]:
	var ends: Array[PackedByteArray] = _lines(first, below, BlockLibrary.TILE_PIXELS - 1)
	var starts: Array[PackedByteArray] = _lines(second, below, 0)
	var usual: Vector2 = (_usual_jump(first, below) + _usual_jump(second, below)) / 2.0
	var found: Array[String] = []
	for a: int in ends.size():
		for b: int in starts.size():
			if (a + b) % 2 == 0 and ends.size() > 1:
				continue  # der Shader setzt sie nie nebeneinander
			var jump: Vector2 = _measure(_jumps(ends[a], starts[b])) / usual
			if jump.x > SEAM or jump.y > SEAM:
				found.append("%s %d %s %s %d: %.1f / %.1f" % [first, a, "über" if below else "neben", second, b, jump.x, jump.y])
	return found


func _usual_jump(tile_name: String, below: bool) -> Vector2:
	var key := tile_name + (" unten" if below else " rechts")
	if not _inner.has(key):
		var jumps := PackedInt32Array()
		for at: int in range(15, BlockLibrary.TILE_PIXELS - 1, 16):  # jede 16. Zeile reicht für den Vergleich
			var here: Array[PackedByteArray] = _lines(tile_name, below, at)
			var next: Array[PackedByteArray] = _lines(tile_name, below, at + 1)
			for index: int in here.size():
				jumps.append_array(_jumps(here[index], next[index]))
		_inner[key] = _measure(jumps)
	return _inner[key]


## Eine Zeile (below) oder Spalte aus jeder Fassung, je Bildpunkt drei Farben.
func _lines(tile_name: String, below: bool, at: int) -> Array[PackedByteArray]:
	var lines: Array[PackedByteArray] = []
	for tile: Image in _tiles[tile_name]:
		lines.append(tile.get_region(Rect2i(0, at, tile.get_width(), 1) if below else Rect2i(at, 0, 1, tile.get_height())).get_data())
	return lines


func _jumps(a: PackedByteArray, b: PackedByteArray) -> PackedInt32Array:
	var jumps := PackedInt32Array()
	for i: int in range(0, a.size(), 3):
		jumps.append(absi(a[i] - b[i]) + absi(a[i + 1] - b[i + 1]) + absi(a[i + 2] - b[i + 2]))
	return jumps


## (Mittelwert, 99. Hundertstel)
func _measure(jumps: PackedInt32Array) -> Vector2:
	var sorted := jumps.duplicate()
	sorted.sort()
	var sum: int = 0
	for jump: int in sorted:
		sum += jump
	return Vector2(float(sum) / sorted.size(), sorted[int(sorted.size() * 0.99)])
