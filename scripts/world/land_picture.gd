class_name LandPicture
extends Node
## Das gewachsene Land von oben, als Bild mit einem Punkt je Blocksäule: rot = hier liegt ein See, grün = Höhe des obersten Blocks (& 255). Daran sieht
## das Wasser sein Ufer und die Karte ihre Geländekanten (assets/land.gdshaderinc). Gemalt wird auf einem eigenen Faden, wenn die Kamera weiterzieht.
## shortcut: Was jemand aufschüttet, steht nicht darin. Nötig erst, wenn Leute Hügel bauen oder Seen zuschütten sollen.

const TILE: int = 32  ## Kantenlänge eines Stücks in Säulen. In solchen Schritten folgt das Bild der Kamera
const SIZE: int = 12 * TILE  ## Kantenlänge des Bildes: So weit sieht man in der Karte

var _land: LandGenerator  ## null in der Welt von früher: Dort gibt es keine Seen
var _tiles: Dictionary[Vector2i, Image] = {}  ## erste Säule -> fertiges Stück. Gewachsenes Land ändert sich nie. Gehört dem Faden, solange er läuft
var _image: Image
var _corner: Vector2i = Vector2i.MAX  ## Säule des ersten Bildpunkts
var _task: int = -1


func setup(generator: WorldGenerator) -> void:
	_land = generator as LandGenerator
	process_mode = Node.PROCESS_MODE_ALWAYS  # auch hinter dem Ladebild: Geht es auf, hat der See schon sein Ufer


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if _land == null or camera == null:
		return
	if _task >= 0:
		if WorkerThreadPool.is_task_completed(_task):
			_finish()
			RenderingServer.global_shader_parameter_set("land_map", ImageTexture.create_from_image(_image))
			RenderingServer.global_shader_parameter_set("land_map_corner", Vector2(_corner))
		return
	var center := Vector2(camera.global_position.x, camera.global_position.z)
	var corner: Vector2i = Vector2i((center / TILE).round()) * TILE - Vector2i.ONE * SIZE / 2
	if corner != _corner:
		_corner = corner
		_task = WorkerThreadPool.add_task(_draw.bind(corner))


func _exit_tree() -> void:
	if _task >= 0:
		_finish()
	RenderingServer.global_shader_parameter_set("land_map", null)
	RenderingServer.global_shader_parameter_set("land_map_corner", Vector2.ONE * 1e6)


func _finish() -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1


func _draw(corner: Vector2i) -> void:
	var image := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RG8)
	for z: int in range(0, SIZE, TILE):
		for x: int in range(0, SIZE, TILE):
			var from: Vector2i = corner + Vector2i(x, z)
			if not _tiles.has(from):
				_tiles[from] = _tile(from)
			image.blit_rect(_tiles[from], Rect2i(0, 0, TILE, TILE), Vector2i(x, z))
	image.generate_mipmaps()
	_image = image


func _tile(from: Vector2i) -> Image:
	var tile := Image.create_empty(TILE, TILE, false, Image.FORMAT_RG8)
	for z: int in TILE:
		for x: int in TILE:
			tile.set_pixel(x, z, Color8(255 if _land.is_wet(from.x + x, from.y + z) else 0, _land.get_height(from.x + x, from.y + z) & 255, 0))
	return tile
