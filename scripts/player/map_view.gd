class_name MapView
extends Node3D
## Kartenansicht (Taste Tab): Kamera schräg von oben. W A S D verschieben, Mausrad zoomen, Q/E drehen.
## Dieser Knoten ist der Drehpunkt am Boden; die Kamera hängt schräg darüber und schaut auf ihn.
## Linke Maustaste ziehen/klicken wählt Dorfbewohner aus, Rechtsklick gibt einen Befehl.

signal hint(text: String, seconds: float)

const CLICK_GROW: float = 8.0  ## ein einfacher Klick zählt als kleines Rechteck um den Mauszeiger
const COMMAND_REACH: float = 400.0

var active: bool = false
var selected: Array[Villager] = []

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
var _drag_from: Vector2
var _dragging: bool = false

@onready var _player: Player = get_parent()
@onready var _camera: Camera3D = $Camera
@onready var _hud: Hud = get_parent().get_node("HUD")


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
		_camera.environment = clear_view(_camera.get_world_3d().environment)
		_camera.make_current()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		_dragging = false
		_hud.show_selection_box(Rect2())
		(_player.get_node("Head/ShoulderArm/SpringArm3D/Camera3D") as Camera3D).make_current()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Lage der Kamera über dem Drehpunkt: nach hinten (+z) und oben, so weit wie distance.
static func camera_offset(pitch_deg: float, distance: float) -> Vector3:
	var pitch: float = deg_to_rad(pitch_deg)
	return Vector3(0.0, sin(pitch), cos(pitch)) * distance


## Punkt pos höchstens radius von center entfernt halten (gleiche Richtung).
static func clamp_to_radius(center: Vector2, pos: Vector2, radius: float) -> Vector2:
	return center + (pos - center).limit_length(maxf(radius, 0.0))  # kleine Sichtweite: nicht verschieben statt hin und her springen


## Auswahlrechteck zwischen zwei Mauspunkten, in jede Zugrichtung; ein Klick ergibt ein kleines Quadrat.
static func drag_rect(a: Vector2, b: Vector2) -> Rect2:
	return Rect2(a, b - a).abs().grow(CLICK_GROW)


## Welche Bildschirmpunkte im Rechteck liegen; Punkte hinter der Kamera (visible false) zählen nicht.
static func indices_in_rect(points: Array[Vector2], visible: Array[bool], rect: Rect2) -> Array[int]:
	var result: Array[int] = []
	for i: int in points.size():
		if visible[i] and rect.has_point(points[i]):
			result.append(i)
	return result


## Block unter dem Mauszeiger (Strahl von der Kartenkamera); null ohne Treffer.
func pointed_voxel() -> VoxelRaycastResult:
	var mouse: Vector2 = get_viewport().get_mouse_position()
	return _world.raycast(_camera.project_ray_origin(mouse), _camera.project_ray_normal(mouse), COMMAND_REACH)


## Taste F: ausgewählte Dorfbewohner folgen der Figur; folgen schon alle, bleiben sie stehen. Gibt den Hinweis zurück.
func toggle_follow(leader: Node3D) -> String:
	_drop_invalid()
	if selected.is_empty():
		return "Niemand ausgewählt – in der Kartenansicht (Tab) auswählen"
	if selected.all(func(v: Villager) -> bool: return v.is_following()):
		for villager: Villager in selected:
			villager.order_stop()
		return "%d bleiben stehen" % selected.size()
	for villager: Villager in selected:
		villager.order_follow(leader)
	return "%d folgen dir" % selected.size()


## Ausgewählte Soldaten greifen target an (Rechtsklick in der Karte, Taste G in der Figur-Ansicht). Gibt den Hinweis zurück.
func order_attack(target: Node3D) -> String:
	_drop_invalid()
	if selected.is_empty():
		return "Niemand ausgewählt – in der Kartenansicht (Tab) auswählen"
	var count: int = 0
	for villager: Villager in selected:
		if villager.order_attack(target):
			count += 1
	return "%d greifen an" % count if count > 0 else "Nur Soldaten können angreifen"


## Taste X: Ausgewählte entscheiden wieder selbst (ihr Befehl ist aufgehoben). Gibt den Hinweis zurück.
func release() -> String:
	_drop_invalid()
	if selected.is_empty():
		return "Niemand ausgewählt – in der Kartenansicht (Tab) auswählen"
	for villager: Villager in selected:
		villager.release()
	return "%d entscheiden wieder selbst" % selected.size()


func _process(delta: float) -> void:
	if not active:
		return
	if _dragging:
		_hud.show_selection_box(drag_rect(_drag_from, get_viewport().get_mouse_position()))
		if not Input.is_action_pressed("map_select"):  # Loslassen hier prüfen: kommt auch an, wenn die Oberfläche das Ereignis schluckt
			_finish_selection()
	var input: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var move: Vector3 = Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, rotation.y) * _pan_speed * delta
	rotation.y += Input.get_axis("map_rotate_left", "map_rotate_right") * deg_to_rad(_rotate_speed) * delta
	# shortcut: Kamera nur im geladenen Umkreis der Figur; erweitern, wenn eine Karte der ganzen Welt gebraucht wird
	var flat: Vector2 = clamp_to_radius(Vector2(_player.global_position.x, _player.global_position.z),
		Vector2(global_position.x + move.x, global_position.z + move.z), _pan_limit)
	# Von über dem höchsten Gelände suchen: so landet der Drehpunkt auch nach einem tiefen Schacht auf der Oberfläche.
	var from_y: int = maxi(floori(global_position.y) + 40, ceili(WorldGenerator.HEIGHT_AMPLITUDE) + WorldGenerator.TREE_MAX_HEIGHT + 40)
	var ground: int = _world.ground_y(floori(flat.x), floori(flat.y), from_y, from_y - floori(global_position.y) + 40)
	var y: float = global_position.y if ground < -999 else lerpf(global_position.y, float(ground), minf(1.0, delta * 5.0))
	global_position = Vector3(flat.x, y, flat.y)


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event.is_action_pressed("map_select") and not _player.is_building():
		_drag_from = get_viewport().get_mouse_position()
		_dragging = true
	elif event.is_action_pressed("map_command") and not _player.is_building():
		_command()
	elif event.is_action_pressed("release_units"):
		hint.emit(release(), 2.0)
	elif event.is_action_pressed("map_zoom_in"):
		_distance = clampf(_distance - _zoom_step, _zoom_min, _zoom_max)
	elif event.is_action_pressed("map_zoom_out"):
		_distance = clampf(_distance + _zoom_step, _zoom_min, _zoom_max)
	else:
		return
	_place_camera()
	get_viewport().set_input_as_handled()


func _finish_selection() -> void:
	_dragging = false
	var rect: Rect2 = drag_rect(_drag_from, get_viewport().get_mouse_position())
	_hud.show_selection_box(Rect2())
	var units: Array[Villager] = []
	var points: Array[Vector2] = []
	var visible_flags: Array[bool] = []
	for node: Node3D in _village.units:
		var villager := node as Villager
		if villager == null or not is_instance_valid(villager):
			continue
		var middle: Vector3 = villager.global_position + Vector3.UP * 0.9
		units.append(villager)
		points.append(_camera.unproject_position(middle))
		visible_flags.append(not _camera.is_position_behind(middle))
	for villager: Villager in selected:
		if is_instance_valid(villager):
			villager.set_selected(false)
	selected.clear()
	for i: int in indices_in_rect(points, visible_flags, rect):
		selected.append(units[i])
		units[i].set_selected(true)
	if not selected.is_empty():
		var ordered: int = selected.filter(func(v: Villager) -> bool: return v.is_ordered()).size()
		hint.emit("%d ausgewählt (%d frei, %d mit Befehl) – Rechtsklick: Befehl, X: freigeben" % [
			selected.size(), selected.size() - ordered, ordered], 3.0)


## Rechtsklick: Feind = angreifen, Baustelle = bauen, Block einer Aufgabe (units.json "blocks") = dort arbeiten, sonst hingehen.
func _command() -> void:
	_drop_invalid()
	if selected.is_empty():
		hint.emit("Erst Dorfbewohner auswählen (linke Maustaste ziehen)", 2.0)
		return
	var hit: VoxelRaycastResult = pointed_voxel()
	var mouse: Vector2 = get_viewport().get_mouse_position()
	var from: Vector3 = _camera.project_ray_origin(mouse)
	var max_distance: float = from.distance_to(Vector3(hit.position)) if hit != null else COMMAND_REACH
	var foe: Node3D = Combat.pick(Combat.targets_of(_village.enemies), from, _camera.project_ray_normal(mouse), max_distance)
	if foe != null:
		hint.emit(order_attack(foe), 2.0)
		return
	var site: Building = Building.pick(_village.buildings, from, _camera.project_ray_normal(mouse), max_distance)
	if site != null and not site.is_finished():
		for villager: Villager in selected:
			villager.order_build(site)
		hint.emit("Bauen", 2.0)
		return
	if hit == null:
		hint.emit("Dort ist kein Gelände geladen", 2.0)
		return
	var block_name: String = _world.block_at(hit.position)
	var block: Dictionary = _world.blocks.get(block_name, {})
	var problem: String = "" if _village.research == null else _village.research.mine_problem(block)
	if not problem.is_empty():
		hint.emit("%s: %s" % [String(block.get("name", "?")), problem], 2.0)
		return
	var text: String = "Hingehen"
	for villager: Villager in selected:
		var jobs: Dictionary = villager.get_jobs()
		var job_id: String = Villager.job_for_block(jobs, block_name)
		if job_id.is_empty():
			villager.order_move(Vector3(hit.position) + Vector3(0.5, 1.0, 0.5))
		elif villager.order_work(job_id, hit.position):
			text = String(jobs[job_id].get("name", job_id))
		else:
			text = "Hier kann nicht gegraben werden"
	hint.emit(text, 2.0)


func _drop_invalid() -> void:
	for i: int in range(selected.size() - 1, -1, -1):
		if not is_instance_valid(selected[i]):
			selected.remove_at(i)


## Dieselbe Stimmung ohne Dunst: Die Kartenkamera steht so weit weg, dass sonst die halbe Karte im Dunst läge.
static func clear_view(environment: Environment) -> Environment:
	if environment == null:
		return null
	var clear := environment.duplicate() as Environment
	clear.fog_enabled = false
	return clear


func _place_camera() -> void:
	_camera.position = camera_offset(_pitch, _distance)
	_camera.rotation = Vector3(-deg_to_rad(_pitch), 0.0, 0.0)
