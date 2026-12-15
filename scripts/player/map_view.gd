class_name MapView
extends Node3D
## Kartenansicht (Taste Tab): Kamera schräg von oben. W A S D verschieben, Mausrad zoomen, Q/E drehen.
## Dieser Knoten ist der Drehpunkt am Boden; die Kamera hängt schräg darüber und schaut auf ihn.

var active: bool = false

var _world: WorldAccess
var _village: Village
var _pitch: float = 55.0
var _pan_speed: float = 25.0
var _rotate_speed: float = 90.0
var _zoom_min: float = 10.0
var _zoom_max: float = 80.0
var _zoom_step: float = 5.0
var _zoom_start: float = 35.0
var _distance: float = 35.0
var _pan_limit: float = 96.0

@onready var _player: Player = get_parent()
@onready var _camera: Camera3D = $Camera


func setup(world: WorldAccess, village: Village, cam: Dictionary, pan_limit: float) -> void:
	_world = world
	_village = village
	_pitch = float(cam.get("pitch", _pitch))
	_pan_speed = float(cam.get("pan_speed", _pan_speed))
	_rotate_speed = float(cam.get("rotate_speed", _rotate_speed))
	_zoom_min = float(cam.get("zoom_min", _zoom_min))
	_zoom_max = float(cam.get("zoom_max", _zoom_max))
	_zoom_step = float(cam.get("zoom_step", _zoom_step))
	_zoom_start = float(cam.get("zoom_start", _zoom_start))
	_pan_limit = pan_limit


func set_active(on: bool) -> void:
	if _world == null or on == active:
		return
	active = on
	if on:
		global_position = _player.global_position
		rotation = Vector3(0.0, _player.rotation.y, 0.0)
		_distance = clampf(_zoom_start, _zoom_min, _zoom_max)
		_place_camera()
		_camera.make_current()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		(_player.get_node("Head/ShoulderArm/SpringArm3D/Camera3D") as Camera3D).make_current()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Lage der Kamera über dem Drehpunkt: nach hinten (+z) und oben, so weit wie distance.
static func camera_offset(pitch_deg: float, distance: float) -> Vector3:
	var pitch: float = deg_to_rad(pitch_deg)
	return Vector3(0.0, sin(pitch), cos(pitch)) * distance


## Punkt pos höchstens radius von center entfernt halten (gleiche Richtung).
static func clamp_to_radius(center: Vector2, pos: Vector2, radius: float) -> Vector2:
	return center + (pos - center).limit_length(radius)


func _process(delta: float) -> void:
	if not active:
		return
	var input: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var move: Vector3 = Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, rotation.y) * _pan_speed * delta
	rotation.y += Input.get_axis("map_rotate_left", "map_rotate_right") * deg_to_rad(_rotate_speed) * delta
	# shortcut: Kamera nur im geladenen Umkreis der Figur; erweitern, wenn eine Karte der ganzen Welt gebraucht wird
	var flat: Vector2 = clamp_to_radius(Vector2(_player.global_position.x, _player.global_position.z),
		Vector2(global_position.x + move.x, global_position.z + move.z), _pan_limit)
	var ground: int = _world.ground_y(floori(flat.x), floori(flat.y), floori(global_position.y) + 40, 80)
	var y: float = global_position.y if ground < -999 else lerpf(global_position.y, float(ground), minf(1.0, delta * 5.0))
	global_position = Vector3(flat.x, y, flat.y)


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event.is_action_pressed("map_zoom_in"):
		_distance = clampf(_distance - _zoom_step, _zoom_min, _zoom_max)
	elif event.is_action_pressed("map_zoom_out"):
		_distance = clampf(_distance + _zoom_step, _zoom_min, _zoom_max)
	else:
		return
	_place_camera()
	get_viewport().set_input_as_handled()


func _place_camera() -> void:
	_camera.position = camera_offset(_pitch, _distance)
	_camera.rotation = Vector3(-deg_to_rad(_pitch), 0.0, 0.0)
