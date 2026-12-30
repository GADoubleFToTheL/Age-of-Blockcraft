class_name WornGround
extends Node
## Festgetretene Erde: ein Ring um jedes fertige Haus und Trampelpfade, wo oft jemand geht. Das ist nur Farbe, die Blöcke bleiben, was sie sind: Ein Bild
## mit einem Punkt je Blocksäule sagt dem Shader, wie ausgetreten der Boden dort ist. Was er dann statt Gras zeigt, steht als "worn" in blocks.json.

const SIZE: int = 384  ## Kantenlänge des Bildes in Säulen
const TILE: int = 32  ## Kantenlänge eines Stücks. In solchen Schritten folgt das Bild der Kamera
const INSIDE := Rect2i(1, 1, SIZE - 2, SIZE - 2)  ## ein Rand bleibt leer: Außerhalb des Bildes gilt überall sein letzter Punkt
const LOOK_SECONDS: float = 0.05  ## so oft wird nachgesehen, wer wo geht …
const TURNS: int = 4  ## … reihum bei jedem Vierten: So ruckelt es nicht, und in der Zeit kommt niemand weiter als einen Block
const DRAW_SECONDS: float = 1.0  ## öfter geht das Bild nicht an die Grafikkarte
const STEP: float = 0.04  ## so viel tritt jemand aus, der einmal darübergeht. Ab etwa 0,5 ist die Erde nackt
const BESIDE: float = 0.4  ## … und so viel davon auf den vier Säulen daneben
const FEW: float = 20.0  ## sind es mehr Leute, zählt jeder weniger: Sonst wäre ein großes Dorf eine einzige Erdfläche
const FADE: float = 0.99  ## in FADE_SECONDS wächst es so weit wieder zu: Nach zwölf Minuten ohne Schritte ist noch die Hälfte da
const FADE_SECONDS: float = 10.0
const FADE_AT_ONCE: int = 100  ## Säulen je Bild, damit es beim Zuwachsen nicht ruckelt
const GONE: float = 0.005  ## darunter wird die Säule vergessen: Ein einziger Schritt daneben zählt noch, wenn erst nach Minuten der nächste kommt
const SEEN: float = 0.1  ## ab hier sieht man etwas, darunter muss es nicht in den Spielstand
const RING: float = 2.6  ## so weit reicht der Ring um ein Haus …
const RING_SOFT: float = 2.0  ## … auf so vielen Blöcken läuft er aus …
const DOOR: float = 1.5  ## … und so viel weiter reicht er vor der Tür

var _world: WorldAccess
var _walkers: Callable  ## alle, die gehen: Array[Node3D]
var _buildings: Callable  ## alle Gebäude: Array[Node3D]
var _trails: Dictionary[Vector2i, float] = {}  ## Säule -> 0..1
var _rings: Dictionary[int, Dictionary] = {}  ## Kennung eines fertigen Gebäudes -> sein Ring (Säule -> 0..1)
var _ring: Dictionary[Vector2i, float] = {}  ## alle zusammen
var _last: Dictionary[int, Vector2i] = {}  ## Kennung -> Säule, in der er zuletzt stand
var _fading: Array[Vector2i] = []  ## Säulen, die in dieser Runde noch ein Stück zuwachsen
var _tiles: Dictionary[Vector2i, Image] = {}  ## alles Ausgetretene in fertigen Stücken: So ruckelt es nicht, wenn das Bild weiterzieht
var _image: Image = Image.create_empty(SIZE, SIZE, false, Image.FORMAT_R8)
var _texture: ImageTexture = ImageTexture.create_from_image(_image)
var _corner: Vector2i = Vector2i.MAX  ## Säule des ersten Bildpunkts
var _dirty: bool = false  ## die Grafikkarte kennt den neuen Stand noch nicht
var _look_left: float = 0.0
var _turn: int = -1
var _draw_left: float = 0.0
var _fade_left: float = FADE_SECONDS


## saved: Trampelpfade aus dem Spielstand, siehe save_state.
func setup(world: WorldAccess, walkers: Callable, buildings: Callable, saved: PackedInt32Array = []) -> void:
	_world = world
	_walkers = walkers
	_buildings = buildings
	for i: int in range(0, saved.size() - 2, 3):
		_trails[Vector2i(saved[i], saved[i + 1])] = saved[i + 2] / 255.0
		_paint(Vector2i(saved[i], saved[i + 1]))


## Trampelpfade für den Spielstand: je Säule x, z und wie ausgetreten sie ist (0 bis 255). Die Ringe ergeben sich aus den Häusern.
func save_state() -> PackedInt32Array:
	var state := PackedInt32Array()
	for column: Vector2i in _trails:
		if _trails[column] > SEEN:
			state.append_array([column.x, column.y, roundi(_trails[column] * 255.0)])
	return state


## 0 = unberührt, 1 = nackte Erde.
func wear(column: Vector2i) -> float:
	return maxf(_ring.get(column, 0.0), _trails.get(column, 0.0))


func _process(delta: float) -> void:
	_look_left -= delta
	if _look_left <= 0.0:
		_look_left = LOOK_SECONDS
		_turn = (_turn + 1) % TURNS
		if _turn == 0:
			_look_at_buildings()
		var walkers: Array = _walkers.call()
		for i: int in range(_turn, walkers.size(), TURNS):
			_follow(walkers[i], STEP * minf(1.0, FEW / walkers.size()))
	_grow_over(delta)
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		var center := Vector2(camera.global_position.x, camera.global_position.z)
		_show_around(Vector2i((center / TILE).round()) * TILE - Vector2i.ONE * SIZE / 2)
	_draw_left -= delta
	if _dirty and _draw_left <= 0.0:
		_draw_left = DRAW_SECONDS
		_dirty = false
		_texture.update(_image)


## Neue Häuser bekommen ihren Ring sofort. Der eines gefallenen bleibt als Spur zurück und wächst zu wie ein Pfad.
func _look_at_buildings() -> void:
	var standing: Dictionary[int, bool] = {}
	for building: Building in _buildings.call():
		if building.is_finished():
			var id: int = building.get_instance_id()
			standing[id] = true
			if not _rings.has(id):
				_rings[id] = ring(building.position, Building.size_of(building.data), building.rotation.y)
				for column: Vector2i in _rings[id]:
					_ring[column] = maxf(_ring.get(column, 0.0), _rings[id][column])
					_paint(column)
				_draw_left = 0.0
	for id: int in _rings.keys():
		if not standing.has(id):
			var left: Dictionary = _rings[id]
			_rings.erase(id)
			for column: Vector2i in left:
				_trails[column] = maxf(_trails.get(column, 0.0), left[column])
				_ring[column] = _rings.values().reduce(func(most: float, other: Dictionary) -> float: return maxf(most, other.get(column, 0.0)), 0.0)


## Der ausgetretene Ring um ein Haus: size sind seine Maße ungedreht, turn ist seine Drehung. Vor der Tür (vorn in der Mitte) reicht er weiter.
static func ring(center: Vector3, size: Vector3, turn: float) -> Dictionary[Vector2i, float]:
	var half := Vector2(size.x, size.z) / 2.0
	var door := Vector2(half.x / 3.0, half.y + DOOR)
	var reach: int = ceili(half.length() + DOOR + RING)
	var result: Dictionary[Vector2i, float] = {}
	for x: int in range(floori(center.x) - reach, floori(center.x) + reach + 1):
		for z: int in range(floori(center.z) - reach, floori(center.z) + reach + 1):
			var at: Vector2 = Vector2(x + 0.5 - center.x, z + 0.5 - center.z).rotated(turn)  # in den Maßen des Hauses, +y ist vorn
			var away: float = minf(at.distance_to(at.clamp(-half, half)), at.distance_to(at.clamp(Vector2(-door.x, 0.0), door)))
			if away < RING:
				result[Vector2i(x, z)] = minf((RING - away) / RING_SOFT, 1.0)
	return result


## Wer eine neue Säule betritt, tritt sie ein wenig aus – aber nur, wenn er dort auf dem Boden geht und nicht im Stollen darunter.
func _follow(walker: Node3D, much: float) -> void:
	var feet: Vector3 = walker.global_position
	var column := Vector2i(floori(feet.x), floori(feet.z))
	var id: int = walker.get_instance_id()
	if _last.get(id) == column:
		return
	_last[id] = column
	if not (_world.blocks.get(_world.block_at(Vector3i(column.x, floori(feet.y - 0.5), column.y)), {}) as Dictionary).has("worn"):
		return
	_tread(column, much)
	for beside: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		_tread(column + beside, much * BESIDE)


func _tread(column: Vector2i, much: float) -> void:
	_trails[column] = minf(_trails.get(column, 0.0) + much, 1.0)
	_paint(column)


func _grow_over(delta: float) -> void:
	_fade_left -= delta
	if _fade_left <= 0.0 and _fading.is_empty():
		_fade_left = FADE_SECONDS
		_fading = _trails.keys()
	for i: int in mini(_fading.size(), FADE_AT_ONCE):
		var column: Vector2i = _fading.pop_back()
		if _trails.has(column):
			_trails[column] *= FADE
			if _trails[column] < GONE:
				_trails.erase(column)
			_paint(column)


func _paint(column: Vector2i) -> void:
	var tile := Vector2i((Vector2(column) / TILE).floor())
	if not _tiles.has(tile):
		_tiles[tile] = Image.create_empty(TILE, TILE, false, Image.FORMAT_R8)
	var shade := Color(wear(column), 0.0, 0.0)
	_tiles[tile].set_pixelv(column - tile * TILE, shade)
	if INSIDE.has_point(column - _corner):
		_image.set_pixelv(column - _corner, shade)
		_dirty = true


## Das Bild zeigt die Gegend ab dieser Säule.
func _show_around(corner: Vector2i) -> void:
	if corner == _corner:
		return
	_corner = corner
	_image.fill(Color.BLACK)
	for tile: Vector2i in _tiles:
		_image.blit_rect(_tiles[tile], Rect2i(0, 0, TILE, TILE), tile * TILE - _corner)
	for border: Rect2i in [Rect2i(0, 0, SIZE, 1), Rect2i(0, SIZE - 1, SIZE, 1), Rect2i(0, 0, 1, SIZE), Rect2i(SIZE - 1, 0, 1, SIZE)]:
		_image.fill_rect(border, Color.BLACK)
	_texture.update(_image)
	BlockLibrary.show_worn(_texture, _corner)
