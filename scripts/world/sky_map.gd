class_name SkyMap
extends Node
## Wohin kommt Himmelslicht? Dunkel ist es nur unter gewachsenem Boden, und dort auch nicht nahe einer Säule, die jemand von oben her aufgegraben
## hat. Ein Bild mit einem Punkt je Blocksäule sagt das den Shadern (assets/skylight.gdshaderinc), openness rechnet dasselbe für einen Ort.
## Es merkt sich auch, wo jemand den Boden aufgeschüttet hat: Sonst sähe die Karte im eingeebneten Dorf noch die Geländestufe von früher.

signal redrawn  ## openness kann sich geändert haben

const TILE: int = WorldAccess.SECTION  ## Kantenlänge einer Kachel: So viele Säulen werden auf einmal gerechnet
const SIZE: int = 256  ## Kantenlänge des Bildes in Säulen
const SHIFT: int = 32  ## in solchen Schritten folgt es der Kamera
const REACH: int = 6  ## so viele Blöcke weit reicht das Licht einer Öffnung unter die Erde
const DEPTH: int = 64  ## so tief unter der gewachsenen Höhe wird der Boden einer Öffnung gesucht
const DIAGONAL: float = 1.41
const AROUND: Array[Vector2i] = [Vector2i(2, 0), Vector2i(2, 2), Vector2i(0, 2), Vector2i(-2, 2), Vector2i(-2, 0), Vector2i(-2, -2), Vector2i(0, -2), Vector2i(2, -2)]
const EDGE: int = TILE + 2 * REACH + 2  ## Kachel mit allem, was sie beeinflusst, und ringsum einem Feld Rand
const UNTOUCHED := Color(-1000.0, REACH, 0.0)  ## hier hat noch niemand gegraben
const NOT_RAISED: float = -1000.0

var _world: WorldAccess
var _floors: Dictionary[Vector2i, int] = {}  ## aufgegrabene Säulen (der oberste gewachsene Block fehlt) -> Höhe ihres Bodens
var _raised: Dictionary[Vector2i, int] = {}  ## aufgeschüttete Säulen (auf dem obersten gewachsenen Block steht noch einer) -> Höhe ihrer Oberseite
var _tiles: Dictionary[Vector2i, Image] = {}
var _changed: Dictionary[Vector2i, bool] = {}  ## Säulen, in denen seit dem letzten Bild etwas gegraben oder gesetzt wurde
var _unread: Dictionary[Vector2i, AABB] = {}  ## Kacheln aus dem Spielstand, die noch niemand gelesen hat -> das Gelände, das dafür geladen sein muss
var _stale: Dictionary[Vector2i, bool] = {}  ## Kacheln, die neu zu rechnen sind
var _image: Image = Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBAH)
var _texture: ImageTexture
var _corner: Vector2i = Vector2i.MAX  ## Säule des ersten Bildpunkts
var _rest: float = 0.0  ## Sekunden, bis wieder nachgesehen wird, ob das Gelände für _unread da ist


func setup(world: WorldAccess) -> void:
	_world = world
	process_mode = Node.PROCESS_MODE_ALWAYS  # auch hinter dem Ladebild: Geht es auf, sind die Stollen aus dem Spielstand schon dunkel
	world.changed.connect(func(pos: Vector3i) -> void:
		var column := Vector2i(pos.x, pos.z)
		if pos.y <= world.generator.get_height(pos.x, pos.z) + 1 or _raised.has(column):  # was darüber steht (Bäume, Hütten), verdeckt nichts
			_changed[column] = true)
	for section: Vector3i in world.saved_sections:
		var tile := Vector2i(section.x, section.z)
		# Auch die Oberfläche muss da sein: Was noch nicht geladen ist, sieht aus wie Luft
		var lowest: int = world.generator.lowest
		var box := AABB(Vector3(tile.x * TILE, lowest, tile.y * TILE), Vector3(TILE, world.generator.highest - lowest + 1, TILE))
		_unread[tile] = (_unread.get(tile, box) as AABB).merge(AABB(section * TILE, Vector3.ONE * TILE))
		if (section.y + 1) * TILE <= lowest:  # so tief unten lädt das Land darüber nicht mit: Bis es da ist, gilt es als zu
			_stale[tile] = true
	_image.fill(UNTOUCHED)
	_texture = ImageTexture.create_from_image(_image)
	RenderingServer.global_shader_parameter_set("sky_map", _texture)


## 1 = freier Himmel, 0 = tief unter der Erde. Dieselbe Rechnung wie skylight in assets/skylight.gdshaderinc.
func openness(place: Vector3) -> float:
	var at := Vector2(place.x, place.z) - Vector2(_corner)
	var column := Vector2i(at.floor())
	if not Rect2i(1, 1, SIZE - 2, SIZE - 2).has_point(column):
		return 1.0
	var here: Color = _image.get_pixelv(column)
	if place.y >= here.r:
		return 1.0
	at -= Vector2.ONE * 0.5
	var from := Vector2i(at.floor())
	var part: Vector2 = at - at.floor()
	var way: float = lerpf(lerpf(_way(from), _way(from + Vector2i(1, 0)), part.x), lerpf(_way(from + Vector2i(0, 1)), _way(from + Vector2i(1, 1)), part.x), part.y)
	way += maxf(here.b - place.y - way - 1.0, 0.0) * 3.0
	return 1.0 - clampf((way - 1.0) / 5.0, 0.0, 1.0)


## So sehr fehlt hier das Tageslicht: 0 = auf dem Boden oder in einer weiten Grube, 1 = im Stollen und schon im engen Einstieg dazu. Dort ist noch Himmel
## über einem, aber ringsum stehen die Wände im Schatten.
func gloom(head: Vector3) -> float:
	var at := Vector2i(floori(head.x), floori(head.z))
	var below: float = _world.generator.get_height(at.x, at.y) + 1.0 - head.y
	if below <= -0.5:
		return 0.0
	var walls: int = 0
	for way: Vector2i in AROUND:
		var column: Vector2i = at + way
		if head.y < (_floors[column] if _floors.has(column) else _world.generator.get_height(column.x, column.y) + 1):
			walls += 1
	return maxf(1.0 - openness(head), smoothstep(-0.5, 0.5, below) * walls / AROUND.size())


## So viele Blöcke tief liegt dieser Ort unter dem gewachsenen Boden, darüber 0.
func depth(place: Vector3) -> float:
	return maxf(0.0, _world.generator.get_height(floori(place.x), floori(place.z)) + 1.0 - place.y)


func _way(column: Vector2i) -> float:
	return _image.get_pixelv(column).g


## Je Bild höchstens eine Kachel, die nächste zuerst: So ruckelt es weder beim Graben noch nach dem Laden eines Stands mit vielen Stollen.
func _process(delta: float) -> void:
	for column: Vector2i in _changed:
		_look(column)
	_changed.clear()
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var center := Vector2(camera.global_position.x, camera.global_position.z)
	var corner: Vector2i = Vector2i((center / SHIFT).round()) * SHIFT - Vector2i.ONE * SIZE / 2
	var redraw: bool = corner != _corner
	if redraw:
		_corner = corner
		_image.fill(UNTOUCHED)
		for tile: Vector2i in _tiles:
			_paste(tile)
	_rest -= delta
	var loaded: Array = []
	if _rest <= 0.0:
		loaded = _unread.keys().filter(func(tile: Vector2i) -> bool: return _world.is_area_loaded(_unread[tile]))
		if loaded.is_empty():
			_rest = 0.5
	var shown: Array = _stale.keys().filter(_is_in_picture)  # das ferne Dorf des Gegners gräbt ständig: Gerechnet wird es erst, wenn man hinkommt
	if not loaded.is_empty():
		_read(_nearest(loaded, center))
	elif not shown.is_empty():
		var next: Vector2i = _nearest(shown, center)
		_stale.erase(next)
		_tiles[next] = _draw(next)
		_paste(next)
		redraw = true
	if redraw:
		_texture.update(_image)
		RenderingServer.global_shader_parameter_set("sky_map_corner", Vector2(_corner))
		redrawn.emit()


func _is_in_picture(tile: Vector2i) -> bool:
	return Rect2i(_corner, Vector2i.ONE * SIZE).has_point(tile * TILE)


static func _nearest(tiles: Array, center: Vector2) -> Vector2i:
	var best: Vector2i = tiles[0]
	var least: float = INF
	for tile: Vector2i in tiles:
		var away: float = ((Vector2(tile) + Vector2.ONE * 0.5) * TILE).distance_squared_to(center)
		if away < least:
			least = away
			best = tile
	return best


func _read(tile: Vector2i) -> void:
	_unread.erase(tile)
	for x: int in TILE:
		for z: int in TILE:
			_look(tile * TILE + Vector2i(x, z))


## Sieht nach, ob diese Säule aufgegraben ist und wo ihr Boden liegt. Hat sich das geändert, sind die Kacheln im Umkreis neu zu rechnen.
func _look(column: Vector2i) -> void:
	var tile := Vector2i(column.x >> 4, column.y >> 4)
	if not _tiles.has(tile):
		_stale[tile] = true  # auch wer waagerecht unter sie gräbt, braucht ihre Höhen
	var top: int = _world.generator.get_height(column.x, column.y)
	if _world.blocks.get(_world.block_at(Vector3i(column.x, top, column.y)), {}).get("material") == "glass":
		top -= 1  # durch eine Scheibe im Boden fällt Licht in den Keller. shortcut: nur in der obersten Schicht, sonst müsste ground_y hindurchsehen
	var opened: bool = not _world.is_ground(Vector3i(column.x, top, column.y))
	if opened and not _world.is_area_loaded(AABB(Vector3(column.x, top, column.y), Vector3.ONE)):
		return  # nur nicht geladen
	var grown: int = _world.generator.get_height(column.x, column.y) + 1
	var raised: int = grown
	while not opened and _world.is_ground(Vector3i(column.x, raised, column.y)):
		raised += 1
	if raised != _raised.get(column, grown):
		_stale[tile] = true
		if raised > grown:
			_raised[column] = raised
		else:
			_raised.erase(column)
	var ground: int = _world.ground_y(column.x, column.y, top, DEPTH) if opened else 0
	if opened == _floors.has(column) and (not opened or ground == _floors[column]):
		return
	if opened:
		_floors[column] = ground
	else:
		_floors.erase(column)
	for x: int in range((column.x - REACH) >> 4, ((column.x + REACH) >> 4) + 1):
		for z: int in range((column.y - REACH) >> 4, ((column.y + REACH) >> 4) + 1):
			_stale[Vector2i(x, z)] = true


## Rechnet eine Kachel: rot = ab dieser Höhe freier Himmel, grün = Weg zur nächsten Öffnung, blau = deren Boden, alpha = so hoch ist aufgeschüttet.
func _draw(tile: Vector2i) -> Image:
	var way := PackedFloat32Array()
	way.resize(EDGE * EDGE)
	way.fill(REACH)
	var ground := PackedFloat32Array()
	ground.resize(EDGE * EDGE)
	var first: Vector2i = tile * TILE - Vector2i.ONE * (REACH + 1)
	var found: bool = false
	for z: int in range(1, EDGE - 1):
		for x: int in range(1, EDGE - 1):
			var column: Vector2i = first + Vector2i(x, z)
			if _floors.has(column):
				way[z * EDGE + x] = 0.0
				ground[z * EDGE + x] = _floors[column]
				found = true
	if found:
		for turn: int in [1, -1]:  # einmal hin, einmal zurück: Jede Säule fragt die vier Nachbarn, die schon dran waren
			for z: int in range(1, EDGE - 1):
				for x: int in range(1, EDGE - 1):
					var i: int = z * EDGE + x if turn == 1 else EDGE * EDGE - 1 - z * EDGE - x
					var from: int = i
					var best: float = way[i]
					if way[i - turn] + 1.0 < best:
						from = i - turn
						best = way[from] + 1.0
					if way[i - turn * EDGE] + 1.0 < best:
						from = i - turn * EDGE
						best = way[from] + 1.0
					if way[i - turn * (EDGE + 1)] + DIAGONAL < best:
						from = i - turn * (EDGE + 1)
						best = way[from] + DIAGONAL
					if way[i - turn * (EDGE - 1)] + DIAGONAL < best:
						from = i - turn * (EDGE - 1)
						best = way[from] + DIAGONAL
					if from != i:
						way[i] = best
						ground[i] = ground[from]
	var values := PackedFloat32Array()
	values.resize(TILE * TILE * 4)
	for z: int in TILE:
		for x: int in TILE:
			var i: int = (z + REACH + 1) * EDGE + x + REACH + 1
			var at: int = (z * TILE + x) * 4
			values[at] = ground[i] if way[i] == 0.0 else float(_world.generator.get_height(tile.x * TILE + x, tile.y * TILE + z) + 1)
			values[at + 1] = way[i]
			values[at + 2] = ground[i]
			values[at + 3] = _raised.get(tile * TILE + Vector2i(x, z), NOT_RAISED)
	var image := Image.create_from_data(TILE, TILE, false, Image.FORMAT_RGBAF, values.to_byte_array())
	image.convert(Image.FORMAT_RGBAH)
	return image


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set("sky_map", null)


func _paste(tile: Vector2i) -> void:
	_image.blit_rect(_tiles[tile], Rect2i(0, 0, TILE, TILE), tile * TILE - _corner)
