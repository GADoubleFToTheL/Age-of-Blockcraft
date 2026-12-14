class_name Player
extends CharacterBody3D
## Spielfigur: laufen, springen, Mausblick, Wechsel 1st/3rd Person (Taste V).
## Blick-Logik angelehnt an Zylann/voxelgame (MIT), siehe CREDITS.md.

const THIRD_PERSON_DISTANCE: float = 4.0
const SHOULDER_DISTANCE: float = 0.6  ## Kamera seitlich über der rechten Schulter, damit die Figur das Ziel nicht verdeckt
const BODY_RADIUS: float = 0.35
const BODY_HEIGHT: float = 1.8

@export var speed: float = 5.0
@export var jump_velocity: float = 5.0
@export var mouse_sensitivity: float = 0.25  ## Grad pro Pixel Mausbewegung

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _ground_loaded: bool = false

@onready var _head: Node3D = $Head
## Zwei Teleskopstangen: erst vom Kopf zur Schulter, dann nach hinten. Beide fahren bei Wänden ein,
## so landet die Kamera nie im Fels (auch nicht in engen Tunneln).
@onready var _shoulder_arm: SpringArm3D = $Head/ShoulderArm
@onready var _spring_arm: SpringArm3D = $Head/ShoulderArm/SpringArm3D
@onready var _body: MeshInstance3D = $Body


func _ready() -> void:
	_shoulder_arm.add_excluded_object(get_rid())
	_spring_arm.add_excluded_object(get_rid())
	_set_third_person(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	var captured: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and captured:
		var motion: Vector2 = (event as InputEventMouseMotion).relative * mouse_sensitivity
		rotate_y(deg_to_rad(-motion.x))
		_head.rotation.x = clampf(_head.rotation.x - deg_to_rad(motion.y), deg_to_rad(-89.0), deg_to_rad(89.0))
	elif event.is_action_pressed("toggle_view"):
		_set_third_person(_spring_arm.spring_length == 0.0)
	elif event.is_action_pressed("release_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif not captured and (event.is_action_pressed("mine") or event.is_action_pressed("place")):
		# Klick ins Fenster holt die Maus zurück, ohne gleich einen Block abzubauen.
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if not _ground_loaded:
		_ground_loaded = _is_ground_below()
		return  # nicht fallen, bevor das Gelände (mit Kollision) geladen ist

	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif Input.is_action_pressed("jump"):
		velocity.y = jump_velocity

	var input: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction: Vector3 = (transform.basis * Vector3(input.x, 0.0, input.y)).normalized()
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	move_and_slide()


## Der Platz, den die Figur einnimmt (für „kein Block in der Figur").
func get_body_aabb() -> AABB:
	return AABB(global_position - Vector3(BODY_RADIUS, 0.0, BODY_RADIUS),
		Vector3(BODY_RADIUS * 2.0, BODY_HEIGHT, BODY_RADIUS * 2.0))


func _set_third_person(enabled: bool) -> void:
	_spring_arm.spring_length = THIRD_PERSON_DISTANCE if enabled else 0.0
	_shoulder_arm.spring_length = SHOULDER_DISTANCE if enabled else 0.0
	_body.visible = enabled


func _is_ground_below() -> bool:
	var query := PhysicsRayQueryParameters3D.create(global_position, global_position + Vector3.DOWN * 500.0)
	query.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()
