extends Node
## scenario-godot-vfx 0.1, shortened: camera shake from smooth noise (Mostly Mad pG4KGyxQp40), trauma squared [added].
## Template: one node in the world, add_trauma(0.4) on an impact.
## Owns Camera3D.h_offset / v_offset of the current camera while shaking.

@export var max_offset_3d := Vector2(0.30, 0.22)   # metres, Camera3D h_offset / v_offset at trauma 1
@export var decay := 1.8                            # trauma lost per second
@export var frequency := 22.0                       # noise samples per second

var trauma := 0.0
var shake := Vector2.ZERO
var _noise := FastNoiseLite.new()
var _t := 0.0


func _ready() -> void:
	_noise.seed = randi()
	_noise.frequency = 1.0


func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)


func _process(delta: float) -> void:
	_t += delta * frequency
	trauma = maxf(trauma - decay * delta, 0.0)
	var s := trauma * trauma
	shake = Vector2(_noise.get_noise_2d(_t, 0.0), _noise.get_noise_2d(0.0, _t)) * s
	var vp := get_viewport()
	var c3 := vp.get_camera_3d()
	if c3:
		c3.h_offset = shake.x * max_offset_3d.x
		c3.v_offset = shake.y * max_offset_3d.y
