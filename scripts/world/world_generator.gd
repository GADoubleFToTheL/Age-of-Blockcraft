class_name WorldGenerator
extends VoxelGeneratorScript
## Hügelgelände: oben Gras, darunter Erde, tiefer Stein.
## Angepasst aus Zylann/voxelgame (MIT), siehe CREDITS.md.

const CHANNEL: int = VoxelBuffer.CHANNEL_TYPE
const HEIGHT_AMPLITUDE: float = 24.0
const DIRT_DEPTH: int = 3

var grass_id: int = 0
var dirt_id: int = 0
var stone_id: int = 0
var _noise := FastNoiseLite.new()


func _init() -> void:
	_noise.frequency = 1.0 / 128.0
	_noise.fractal_octaves = 4


func _get_used_channels_mask() -> int:
	return 1 << CHANNEL


## Höhe (y) des obersten Grasblocks an dieser Stelle.
func get_height(x: int, z: int) -> int:
	return roundi(_noise.get_noise_2d(x, z) * HEIGHT_AMPLITUDE)


func _generate_block(buffer: VoxelBuffer, origin: Vector3i, _lod: int) -> void:
	var size: int = buffer.get_size().y
	if origin.y > HEIGHT_AMPLITUDE:
		return  # ganz Luft
	for z: int in buffer.get_size().z:
		for x: int in buffer.get_size().x:
			var surface: int = get_height(origin.x + x, origin.z + z) - origin.y
			_fill(buffer, x, z, size, -size, surface - DIRT_DEPTH, stone_id)
			_fill(buffer, x, z, size, surface - DIRT_DEPTH, surface, dirt_id)
			_fill(buffer, x, z, size, surface, surface + 1, grass_id)


## Füllt eine Säule von from_y bis (ohne) to_y, beschnitten auf den Block.
func _fill(buffer: VoxelBuffer, x: int, z: int, size: int, from_y: int, to_y: int, block: int) -> void:
	from_y = maxi(from_y, 0)
	to_y = mini(to_y, size)
	if from_y < to_y:
		buffer.fill_area(block, Vector3i(x, from_y, z), Vector3i(x + 1, to_y, z + 1), CHANNEL)
