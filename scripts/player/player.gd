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
@onready var _interaction: BlockInteraction = $BlockInteraction
@onready var _hud: Hud = $HUD
@onready var _build_mode: BuildMode = $BuildMode
@onready var _map_view: MapView = $MapView

var inventory: Inventory


## Wird von der Welt aufgerufen, sobald Blöcke und Daten geladen sind.
func setup(terrain: VoxelTerrain, library: VoxelBlockyLibrary, blocks: Dictionary, items: Dictionary,
		player_data: Dictionary, village: Village, buildings: Dictionary, buildings_root: Node3D,
		world: WorldAccess, map_camera: Dictionary, map_pan_limit: float) -> void:
	inventory = Inventory.new(items, int(player_data.get("hotbar_slots", 9)), int(player_data.get("inventory_slots", 18)))
	_interaction.reach = float(player_data.get("reach", 10.0))
	_interaction.setup(terrain, library, blocks, items, inventory, float(player_data.get("mining_speed", 1.0)), village)
	_hud.setup(inventory, items, buildings)
	_hud.building_chosen.connect(func(id: String) -> void: _build_mode.set_active(true, id))
	_interaction.mining_progress_changed.connect(_hud.set_mining_progress)
	_interaction.hint.connect(_hud.show_hint)
	_build_mode.setup(terrain, library, village, buildings, items, inventory, buildings_root, world)
	_build_mode.hint.connect(_hud.show_hint)
	_hud.show_village(village)
	_map_view.setup(world, village, map_camera, map_pan_limit)
	_map_view.hint.connect(_hud.show_hint)


func is_building() -> bool:
	return _build_mode.active


func is_map_view() -> bool:
	return _map_view.active


func _ready() -> void:
	_shoulder_arm.add_excluded_object(get_rid())
	_spring_arm.add_excluded_object(get_rid())
	_set_third_person(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if inventory != null and event.is_action_pressed("map_view") and not _hud.inventory_window.visible and not _hud.research_tree.visible:
		_set_map_view(not _map_view.active)
		get_viewport().set_input_as_handled()
		return
	if _build_mode.active and event.is_action_pressed("release_mouse"):
		_build_mode.set_active(false)  # Esc bricht das Bauen ab, in beiden Ansichten
		get_viewport().set_input_as_handled()
		return
	if inventory != null and not _hud.inventory_window.visible and (event.is_action_pressed("research")
			or (event.is_action_pressed("release_mouse") and _hud.research_tree.visible)):
		_set_research_open(not _hud.research_tree.visible)  # in beiden Ansichten
		get_viewport().set_input_as_handled()
		return
	if _map_view.active:
		return  # in der Kartenansicht steuert MapView; kein Umschauen, keine Schnellleiste, Klick fängt die Maus nicht ein
	var captured: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and captured:
		var motion: Vector2 = (event as InputEventMouseMotion).relative * mouse_sensitivity
		rotate_y(deg_to_rad(-motion.x))
		_head.rotation.x = clampf(_head.rotation.x - deg_to_rad(motion.y), deg_to_rad(-89.0), deg_to_rad(89.0))
	elif captured and inventory != null and _handle_hotbar_input(event):
		get_viewport().set_input_as_handled()
	elif inventory != null and not _hud.research_tree.visible and (event.is_action_pressed("inventory")
			or (event.is_action_pressed("release_mouse") and _hud.inventory_window.visible)):
		_set_inventory_open(not _hud.inventory_window.visible)
		get_viewport().set_input_as_handled()
	elif captured and inventory != null and event.is_action_pressed("build"):
		_build_mode.set_active(not _build_mode.active)
		get_viewport().set_input_as_handled()
	elif captured and event.is_action_pressed("follow"):
		_hud.show_hint(_map_view.toggle_follow(self))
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
	elif Input.is_action_pressed("jump") and not _map_view.active:
		velocity.y = jump_velocity

	var input: Vector2 = Vector2.ZERO
	if not _map_view.active:  # in der Kartenansicht verschieben W A S D die Kamera, die Figur bleibt stehen
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction: Vector3 = (transform.basis * Vector3(input.x, 0.0, input.y)).normalized()
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	move_and_slide()


## Schnellleiste: Mausrad und Tasten 1–9. Gibt true zurück, wenn die Eingabe dazu gehörte.
func _handle_hotbar_input(event: InputEvent) -> bool:
	if event.is_action_pressed("hotbar_next"):
		inventory.select(inventory.selected + 1)
		return true
	if event.is_action_pressed("hotbar_prev"):
		inventory.select(inventory.selected - 1)
		return true
	for i: int in inventory.hotbar_size:
		if event.is_action_pressed("hotbar_%d" % (i + 1)):
			inventory.select(i)
			return true
	return false


func _set_map_view(open: bool) -> void:
	_build_mode.set_active(false)
	_map_view.set_active(open)
	_hud.set_map_mode(open)
	_body.visible = open or _spring_arm.spring_length > 0.0  # in der Karte sieht man die eigene Figur


## Bei offenem Inventar ist die Maus frei; damit sind Umschauen, Abbauen und Platzieren aus.
func _set_inventory_open(open: bool) -> void:
	if open:
		_build_mode.set_active(false)
		_hud.inventory_window.open()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		_hud.inventory_window.close()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Forschungsbaum: Maus frei; beim Schließen wird sie nur in der Figur-Ansicht wieder eingefangen.
func _set_research_open(open: bool) -> void:
	if open:
		_build_mode.set_active(false)
		_hud.research_tree.open()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		_hud.research_tree.close()
		if not _map_view.active:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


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
