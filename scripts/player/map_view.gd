class_name MapView
extends Node3D
## Kartenansicht (Taste Tab): Kamera schräg von oben. W A S D verschieben, Mausrad zoomen, Q/E drehen.
## Dieser Knoten ist der Drehpunkt am Boden; die Kamera hängt schräg darüber und schaut auf ihn.
## Linke Maustaste ziehen/klicken wählt Dorfbewohner aus, ein Klick auf ein eigenes Gebäude öffnet sein Fenster, Rechtsklick gibt einen Befehl.
## G lässt die ausgewählten Soldaten bis zur Maus vorrücken. Strg und eine Zahl merkt sich die Auswahl als Gruppe, die Zahl allein ruft sie auf.
##
## Boden: Die Figur hat Gelände nur um sich herum, Dörfer haben keins zum Ansehen. Wo die Karte weiter hinsieht, lädt ihr „Auge“
## (ein VoxelViewer nur für Bilder) den Boden nach. Dahinter liegt Dunst: nirgends ein Haus ohne Boden, nirgends eine Kante.

signal hint(text: String, seconds: float)
signal building_clicked(building: Building)  ## eigenes Gebäude, auch eine Baustelle

const TOO_FAR: String = "Zu weit weg – geh mit der Figur näher heran"
const LOADING: String = "Das Gelände lädt noch …"
const NOBODY: String = "Niemand ausgewählt – in der Kartenansicht ({map_view}) auswählen"
const NOBODY_HERE: String = "Niemand ausgewählt – erst anklicken oder einen Rahmen ziehen"  ## die Karte ist schon offen
const COMMANDS: Array[String] = ["map_select", "map_command", "attack_target", "release_units"]
const CLICK_GROW: float = 8.0  ## ein einfacher Klick zählt als kleines Rechteck um den Mauszeiger
const EARS: float = 0.25  ## so weit auf dem Weg von der Bildmitte zur Kamera hört man: nah genug am Dorf, und herausgezoomt wird es leiser
const HAZE_SPEED: float = 60.0  ## Blöcke pro Sekunde, um die der Dunst zurückweicht, sobald neuer Boden da ist
const CLEAR_SIZE: int = 384  ## Blöcke: so groß ist die Fläche rund um den Drehpunkt, in der Bäume vor Gebäuden wegfallen …
const CLEAR_STEP: int = 32  ## … und in solchen Schritten rückt sie nach
const BACKLOG: int = 100  ## Hat die Engine so viele Bodenstücke in Arbeit, wächst das Auge der Karte erst einmal nicht weiter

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
var _view_extra: int = 80  ## so viele Blöcke weiter als um die Figur lädt das Auge, und so weit um sie herum geht die Karte
var _reach: float = 0.0  ## so weit liegt rund um den Drehpunkt sichtbarer Boden, danach richtet sich der Dunst
var _eye_loaded: int = 0  ## so weit hat das Auge seinen Boden beisammen (view_distance: so weit hat es ihn bestellt)
var _drag_from: Vector2
var _dragging: bool = false
var _marked: Array = []  ## für welche Gebäude und welche Stelle die Bäume zuletzt weggelassen wurden

@onready var _player: Player = get_parent()
@onready var _camera: Camera3D = $Camera
@onready var _ears: AudioListener3D = $Ears
@onready var _hud: Hud = get_parent().get_node("HUD")
@onready var _viewer: VoxelViewer = get_parent().get_node("VoxelViewer")  ## lädt den Boden rund um die Figur
@onready var _eye: VoxelViewer = get_parent().get_node("MapEye")  ## Sichtweite 0 = zu


func setup(world: WorldAccess, village: Village, cam: Dictionary) -> void:
	_world = world
	_village = village
	_pitch = float(cam.get("pitch", _pitch))
	_pan_speed = float(cam.get("pan_speed", _pan_speed))
	_rotate_speed = float(cam.get("rotate_speed", _rotate_speed))
	_zoom_min = float(cam.get("zoom_min", _zoom_min))
	_zoom_max = float(cam.get("zoom_max", _zoom_max))
	_zoom_step = float(cam.get("zoom_step", _zoom_step))
	_zoom_start = float(cam.get("zoom_start", _zoom_start))
	_view_extra = int(cam.get("view_extra", _view_extra))


func set_active(on: bool) -> void:
	if _world == null or on == active:
		return
	active = on
	BlockLibrary.set_map_view(on)
	if on:
		global_position = _player.global_position
		rotation = Vector3(0.0, _player.rotation.y, 0.0)
		_distance = clampf(_zoom_start, _zoom_min, _zoom_max)
		_place_camera()
		_marked = []  # Seit dem letzten Mal kann ein Haus weg und ein anderes neu sein: Die Zahl allein verrät das nicht
		_clear_view()
		_camera.environment = own_haze(_camera.get_world_3d().environment)
		_reach = _visible_reach()
		if _reach < WorldAccess.SECTION * 2:  # gleich nach dem Laden eines Spielstands: Statt des Dorfes ist noch fast nur Dunst zu sehen
			hint.emit(LOADING, 3.0)
		_camera.make_current()
		_ears.make_current()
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


## Anfang und Ende des Dunstes ab der Kamera, wenn rund um den Drehpunkt reach Blöcke Boden zu sehen sind. Er ist dicht, bevor irgendeine
## Sichtlinie diesen Kreis verlässt, und das geschieht zuerst in einer Bildecke. camera: Lage der Kamera ab dem Drehpunkt,
## corners: Sichtlinien (Länge 1) durch die obere und die untere Ecke.
static func haze_range(reach: float, camera: Vector3, corners: Array[Vector3]) -> Vector2:
	var from := Vector2(camera.x, camera.z)
	var end: float = INF
	for corner: Vector3 in corners:
		var line := Vector2(corner.x, corner.z)
		var middle: float = -from.dot(line) / line.length_squared()  # hier kommt die Sichtlinie dem Drehpunkt am nächsten
		var half: float = sqrt(maxf(reach * reach - (from + line * middle).length_squared(), 0.0)) / line.length()  # von dort bis zum Kreis
		end = minf(end, middle + half)
	return Vector2(end - camera.length() * 0.4, end)


## So weit weg (in Blickrichtung gemessen, wie "far" der Kamera) ist am oberen Bildrand Boden, der drop Blöcke unter der Kamera liegt.
static func depth_at_top(pitch_deg: float, fov_deg: float, drop: float) -> float:
	var pitch: float = deg_to_rad(pitch_deg)
	return drop / (sin(pitch) - tan(deg_to_rad(fov_deg / 2.0)) * cos(pitch))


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


## Block unter dem Mauszeiger (Strahl von der Kartenkamera); null im Dunst und dort, wo niemand hinkommt: Die Karte zeigt mehr
## Boden, als trägt (WorldAccess.map_eye). Einheiten blieben an dessen Rand stehen.
func pointed_voxel() -> VoxelRaycastResult:
	var mouse: Vector2 = get_viewport().get_mouse_position()
	var hit: VoxelRaycastResult = _world.raycast(_camera.project_ray_origin(mouse), _camera.project_ray_normal(mouse), _camera.environment.fog_depth_end)
	return hit if hit != null and _world.has_collision(hit.position) else null


## Das vorderste dieser Gebäude unter dem Mauszeiger, sonst null. Ein Hügel davor verdeckt es, ein Baum nicht: Durch den sieht man hier
## hindurch (_clear_view).
func _pointed_building(buildings: Array[Node3D]) -> Building:
	var mouse: Vector2 = get_viewport().get_mouse_position()
	var from: Vector3 = _camera.project_ray_origin(mouse)
	var direction: Vector3 = _camera.project_ray_normal(mouse)
	var ground: VoxelRaycastResult = _world.raycast(from, direction, _camera.environment.fog_depth_end, true)
	return Building.pick(buildings, from, direction, _camera.environment.fog_depth_end if ground == null else ground.distance)


## Taste F: ausgewählte Dorfbewohner folgen der Figur; folgen schon alle, bleiben sie stehen. Gibt den Hinweis zurück.
func toggle_follow(leader: Node3D) -> String:
	_drop_invalid()
	if selected.is_empty():
		return _refuse(NOBODY_HERE if active else NOBODY)
	Sounds.ui("order")
	if selected.all(func(v: Villager) -> bool: return v.is_following()):
		for villager: Villager in selected:
			villager.order_stop()
		return "1 bleibt stehen" if selected.size() == 1 else GameData.say("%d bleiben stehen") % selected.size()
	for villager: Villager in selected:
		villager.order_follow(leader)
	return "1 folgt dir" if selected.size() == 1 else GameData.say("%d folgen dir") % selected.size()


## Ausgewählte Soldaten greifen target an (Rechtsklick in der Karte, Taste G in der Figur-Ansicht). Gibt den Hinweis zurück.
func order_attack(target: Node3D) -> String:
	_drop_invalid()
	if selected.is_empty():
		return _refuse(NOBODY_HERE if active else NOBODY)
	var count: int = 0
	for villager: Villager in selected:
		if villager.order_attack(target):
			count += 1
	if count == 0:
		return _refuse("Nur Soldaten können angreifen")
	Sounds.ui("order_attack")
	return "1 greift an" if count == 1 else GameData.say("%d greifen an") % count


## Geht nicht: der Ton dafür, der Hinweis kommt zurück.
func _refuse(text: String) -> String:
	Sounds.ui("denied")
	return text


## Taste X: Ausgewählte entscheiden wieder selbst (ihr Befehl ist aufgehoben). Gibt den Hinweis zurück.
func release() -> String:
	_drop_invalid()
	if selected.is_empty():
		return _refuse(NOBODY_HERE if active else NOBODY)
	var workers: Array[Villager] = selected.filter(func(villager: Villager) -> bool: return not villager.get_jobs().is_empty())
	if workers.is_empty():
		return _refuse("Nur Sammler entscheiden selbst – Soldaten führen ihren Befehl zu Ende")
	Sounds.ui("order")
	for villager: Villager in workers:
		villager.release()
	return "1 entscheidet wieder selbst" if workers.size() == 1 else GameData.say("%d entscheiden wieder selbst") % workers.size()


func _process(delta: float) -> void:
	if _world == null:
		return
	if not active:
		_world.map_eye = _eye.view_distance > 0  # vor dem Schließen: Sein Gelände liegt noch ein Bild länger da
		if _world.map_eye:
			_eye.view_distance = 0
			_eye_loaded = 0
			_eye.position = Vector3.ZERO  # bei der Figur: Ganz zu bekommt man es nicht, ein paar Abschnitte bleiben geladen
		return
	if _dragging:
		_hud.show_selection_box(drag_rect(_drag_from, get_viewport().get_mouse_position()))
		if not Input.is_action_pressed("map_select"):  # Loslassen hier prüfen: kommt auch an, wenn die Oberfläche das Ereignis schluckt
			_finish_selection()
	var input: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var move: Vector3 = Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, rotation.y) * _pan_speed * delta
	rotation.y += Input.get_axis("map_rotate_left", "map_rotate_right") * deg_to_rad(_rotate_speed) * delta
	# shortcut: Karte nur im Umkreis der Figur, so weit ihr Auge sieht; erweitern, wenn eine Karte der ganzen Welt gebraucht wird
	var flat: Vector2 = clamp_to_radius(Vector2(_player.global_position.x, _player.global_position.z),
		Vector2(global_position.x + move.x, global_position.z + move.z), _viewer.view_distance + _view_extra)
	# Von über dem höchsten Gelände suchen: so landet der Drehpunkt auch nach einem tiefen Schacht auf der Oberfläche.
	var from_y: int = maxi(floori(global_position.y), _world.generator.highest + WorldGenerator.TREE_MAX_HEIGHT) + 40
	# Bis unter das tiefste Tal: Beim Start hängt die Figur noch hoch in der Luft, auch von dort soll die Karte herunterfinden.
	var lowest: int = floori(minf(global_position.y, _world.generator.lowest)) - 40
	_world.map_eye = false  # nur für diese eine Frage: Die Karte folgt auch dem Boden, den allein ihr Auge lädt
	var ground: int = _world.ground_y(floori(flat.x), floori(flat.y), from_y, from_y - lowest)
	_world.map_eye = _eye.view_distance > 0
	var y: float = global_position.y if ground < -999 else lerpf(global_position.y, float(ground), minf(1.0, delta * 5.0))
	global_position = Vector3(flat.x, y, flat.y)
	_clear_view()
	_show_ground(delta)


## Bäume vor Gebäuden weglassen: sagt dem Shader der Blöcke, wo Gebäude und Bäume stehen, sobald sich daran etwas ändert.
func _clear_view() -> void:
	var buildings: Array[Node3D] = _village.all_buildings()  # auch die Lager der Funde: Sie stehen oft im Wald
	var middle := Vector2i((Vector2(global_position.x, global_position.z) / CLEAR_STEP).round()) * CLEAR_STEP
	if _marked == [buildings.size(), middle]:
		return
	_marked = [buildings.size(), middle]
	var boxes: Array[AABB] = []
	for building: Building in buildings:
		boxes.append(building.get_aim_aabb())
	var corner: Vector2i = middle - Vector2i.ONE * (CLEAR_SIZE / 2)
	BlockLibrary.show_roofs(BlockLibrary.roof_image(boxes, corner, CLEAR_SIZE), BlockLibrary.tree_image(_world.generator, boxes, corner, CLEAR_SIZE), corner)


static func _buildings_of(villages: Array) -> Array[Node3D]:
	var buildings: Array[Node3D] = []
	for village: Village in villages:
		buildings.append_array(village.buildings)
	return buildings


## Lädt Boden nach, wo er zu knapp wird, und zieht den Dunst so weit auf, wie er schon zu sehen ist.
func _show_ground(delta: float) -> void:
	var reach: float = _visible_reach()
	var camera: Vector3 = _camera.global_position - global_position
	var corners: Array[Vector3] = [_camera.project_ray_normal(Vector2.ZERO),
		_camera.project_ray_normal(Vector2(0.0, get_viewport().get_visible_rect().size.y))]
	# Am weitesten sieht man in den oberen Ecken. Reicht der Boden der Figur bis dort, bleibt das Auge zu (Blick aufs eigene Dorf).
	# Es öffnet, eine Sekunde bevor beim Schieben Dunst ins Bild käme (so viel Vorsprung hat das Laden), und bleibt offen bis zum Schließen
	# der Karte: Jedes Zu kostet ein langes Bild. Es wächst Ring um Ring und nur, solange die Engine nachkommt. Alles auf einmal wären rund
	# 3600 Bodenstücke, und die Engine baut sie der Reihe nach ein: Ein Block, den man gleich nach der Karte abbaut, bliebe sekundenlang stehen.
	if ((_eye.view_distance > 0 or haze_range(reach, camera, corners).x < camera.y / -corners[0].y + _pan_speed)
			and VoxelEngine.get_stats()["tasks"].values().max() < BACKLOG):
		_world.map_eye = true
		_eye_loaded = _eye.view_distance
		_eye.view_distance = mini(_eye.view_distance + WorldAccess.SECTION, _viewer.view_distance + _view_extra)
		_eye.view_distance_vertical_ratio = float(WorldAccess.EYE_HEIGHT) / _eye.view_distance
	# Geladen wird in ganzen Abschnitten: um einen halben versetzt reicht es in alle Richtungen gleich weit.
	_eye.global_position = Vector3(global_position.x + WorldAccess.SECTION / 2.0, _world.generator.middle, global_position.z + WorldAccess.SECTION / 2.0)
	# Der Rand des Bodens kommt nur so schnell näher, wie sich die Karte schieben lässt, der Dunst also auch: sonst zuckt er bei jeder
	# neuen Reihe. Fehlt auf einmal viel mehr (Figur gefallen und wieder im Dorf), folgt er sofort.
	_reach = minf(move_toward(_reach, reach, (HAZE_SPEED if reach > _reach else _pan_speed) * delta), reach + WorldAccess.SECTION)
	var haze: Vector2 = haze_range(_reach, camera, corners)
	_camera.environment.fog_depth_begin = haze.x
	_camera.environment.fog_depth_end = haze.y
	# Weiter weg als das tiefste Tal am oberen Bildrand ist nichts zu sehen, darum zeichnet die Kamera nur bis dorthin. Sonst wirft auch
	# Boden weit außerhalb Schatten, und Schatten sind nah herangezoomt fast alles, was gezeichnet wird (gemessen 546 von 628 Teilen).
	var valley: float = depth_at_top(_pitch, _camera.fov, _camera.global_position.y - _world.generator.lowest)
	_camera.far = maxf(minf(valley, haze.y), _distance * 2.0)


## So weit ist der Boden rund um den Drehpunkt schon zu sehen, auf einen Abschnitt genau. Was weder Figur noch Auge beisammen haben,
## zählt nicht: Rund um ein Dorf ist zwar überall Kollision, gezeichnet ist dort aber noch nichts, und is_visible_around kennt den
## Unterschied nicht.
func _visible_reach() -> float:
	var away: Vector3 = (global_position - _player.global_position).abs()
	var most: int = maxi(_viewer.view_distance - ceili(maxf(away.x, away.z)), _eye_loaded) - WorldAccess.SECTION
	for radius: int in range(most, 0, -WorldAccess.SECTION):
		if _world.is_visible_around(global_position, radius):
			return radius
	return 0.0


func _unhandled_input(event: InputEvent) -> void:
	# Neben dem Gebäude-Fenster schließt jeder Befehl es und gilt gleich: Sonst sperrte ein Fehlklick mitten im Kampf Rahmen und Befehle.
	if active and _player._window == _hud.train_window and (_number_of(event) > 0
			or COMMANDS.any(func(action: String) -> bool: return event.is_action_pressed(action))):
		_player._set_window(null)
	if not active or _player._window != null:  # am Ende einer Liste reicht das Mausrad sonst bis zur Karte dahinter
		return
	if event.is_action_pressed("map_select") and not _player.is_building() and not _player._build_mode.just_placed():
		_drag_from = get_viewport().get_mouse_position()
		_dragging = true
	elif event.is_action_pressed("map_command") and not _player.is_building():
		_command()
	elif event.is_action_pressed("attack_target") and not _player.is_building():
		_command(true)
	elif event.is_action_pressed("release_units") and not _player.is_building():
		hint.emit(release(), 2.0)
	elif event.is_action_pressed("map_zoom_in", true):  # true: auf eine Taste gelegt, zoomt sie weiter, solange man sie hält
		_distance = clampf(_distance - _zoom_step, _zoom_min, _zoom_max)
	elif event.is_action_pressed("map_zoom_out", true):
		_distance = clampf(_distance + _zoom_step, _zoom_min, _zoom_max)
	elif _player.is_building() or not _handle_group_input(event):  # beim Bauen steht unten, was es kostet
		return
	_place_camera()
	get_viewport().set_input_as_handled()


## Zahlen: mit Strg die Auswahl als Gruppe merken, allein die Gruppe aufrufen. Gibt true zurück, wenn die Eingabe dazu gehörte.
func _handle_group_input(event: InputEvent) -> bool:
	var number: int = _number_of(event)
	if number > 0:
		hint.emit(_store_group(number) if Input.is_action_pressed("store_group") else _call_group(number), 2.0)
	return number > 0


## 1 bis 9, wenn gerade diese Zahl gedrückt wurde, sonst 0.
static func _number_of(event: InputEvent) -> int:
	for number: int in range(1, 10):
		if event.is_action_pressed("hotbar_%d" % number):
			return number
	return 0


## Auswahl nach dem Loslassen. Ein Klick (kaum bewegt) trifft auch ein Gebäude, Personen davor gehen vor.
func _finish_selection() -> void:
	_dragging = false
	var mouse: Vector2 = get_viewport().get_mouse_position()
	var rect: Rect2 = drag_rect(_drag_from, mouse)
	_hud.show_selection_box(Rect2())
	var house: Building = _pointed_building(_village.buildings) if _drag_from.distance_to(mouse) < CLICK_GROW else null
	var eye: Vector3 = _camera.global_position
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
		var hidden_from: float = _camera.environment.fog_depth_end  # nicht, wer ganz im Dunst steht …
		if house != null:
			hidden_from = minf(hidden_from, Combat.ray_distance(house, eye, eye.direction_to(middle)))  # … oder hinter dem angeklickten Haus
		visible_flags.append(not _camera.is_position_behind(middle) and eye.distance_to(middle) < hidden_from)
	var found: Array[Villager] = []
	for i: int in indices_in_rect(points, visible_flags, rect):
		found.append(units[i])
	# Soldaten gehen vor: Sonst liefen die Sammler, die zwischen ihnen arbeiten, mit in den Kampf.
	var fighters: Array[Villager] = found.filter(func(unit: Villager) -> bool: return unit.can_fight())
	_select(found if fighters.is_empty() else fighters)
	if not fighters.is_empty():
		Sounds.ui("selected")
		hint.emit(GameData.say("%s ausgewählt – {map_command}: hingehen oder angreifen, {attack_target}: vorrücken, {store_group}: Gruppe merken") % (
			GameData.say("1 Soldat") if fighters.size() == 1 else GameData.say("%d Soldaten") % fighters.size()), 3.0)
	elif not selected.is_empty():
		Sounds.ui("selected")
		var ordered: int = selected.filter(func(v: Villager) -> bool: return v.is_ordered()).size()
		hint.emit(GameData.say("%d ausgewählt (%d frei, %d mit Befehl) – {map_command}: Befehl, {release_units}: freigeben") % [
			selected.size(), selected.size() - ordered, ordered], 3.0)
	elif house != null:
		building_clicked.emit(house)  # das Fenster hat seinen eigenen Ton
	else:
		Sounds.ui("unselected")


func _select(units: Array[Villager]) -> void:
	_drop_invalid()
	for villager: Villager in selected:
		villager.set_selected(false)
	selected = units
	for villager: Villager in selected:
		villager.set_selected(true)


## Die Ausgewählten sind ab jetzt diese Gruppe, wer vorher darin war, nicht mehr. Gibt den Hinweis zurück.
func _store_group(number: int) -> String:
	_drop_invalid()
	if selected.is_empty():
		return _refuse(NOBODY_HERE if active else NOBODY)
	for unit: Villager in _village.units:
		if unit in selected:
			unit.group = number
		elif unit.group == number:
			unit.group = 0
	Sounds.ui("order")
	return GameData.say("Gruppe %d: %d gemerkt") % [number, selected.size()]


func _call_group(number: int) -> String:
	var members: Array[Villager] = []
	for unit: Villager in _village.units:
		if unit.group == number:
			members.append(unit)
	if members.is_empty():
		return _refuse(GameData.say("Gruppe %d ist leer – erst auswählen, dann %s+{hotbar_%d}") % [number, Controls.name_of(Controls.code_of("store_group")), number])
	_select(members)
	Sounds.ui("selected")
	return GameData.say("Gruppe %d: %d ausgewählt") % [number, members.size()]


## Rechtsklick: Feind = angreifen, Baustelle = bauen, beschädigtes Haus = reparieren, Block einer Aufgabe (units.json "blocks") = dort arbeiten, sonst hingehen.
## advance (Taste G): Feind = angreifen, sonst rücken die Soldaten unter den Ausgewählten bis dorthin vor.
func _command(advance: bool = false) -> void:
	_drop_invalid()
	if selected.is_empty():
		hint.emit(_refuse("Erst Leute auswählen ({map_select} ziehen)"), 2.0)
		return
	if not selected.any(func(v: Villager) -> bool: return _world.has_collision(Vector3i(v.global_position.floor()))):
		hint.emit(_refuse(TOO_FAR), 3.0)  # Wo nur das Auge der Karte Boden hat, trägt er nicht: Dort geht niemand los
		return
	var hit: VoxelRaycastResult = pointed_voxel()
	var mouse: Vector2 = get_viewport().get_mouse_position()
	var from: Vector3 = _camera.project_ray_origin(mouse)
	var direction: Vector3 = _camera.project_ray_normal(mouse)
	var max_distance: float = from.distance_to(Vector3(hit.position)) if hit != null else _camera.environment.fog_depth_end
	var foe: Node3D = Combat.pick(Combat.targets_of(_village.enemies), from, direction, max_distance)
	if foe == null:
		foe = _pointed_building(_buildings_of(_village.enemies))
	if foe != null:
		if not _world.has_collision(Vector3i(foe.global_position.floor())):  # sie blieben unterwegs stehen
			hint.emit(_refuse(TOO_FAR), 3.0)
			return
		hint.emit(order_attack(foe), 2.0)
		return
	if advance:
		var fighters: Array[Villager] = selected.filter(func(unit: Villager) -> bool: return unit.can_fight())
		if fighters.is_empty() or hit == null:
			hint.emit(_refuse("Nur Soldaten können angreifen" if fighters.is_empty() else TOO_FAR), 3.0)
			return
		for unit: Villager in fighters:
			unit.order_advance(Vector3(hit.position) + Vector3(0.5, 1.0, 0.5))
		Sounds.ui("order_attack")
		hint.emit("1 rückt vor" if fighters.size() == 1 else GameData.say("%d rücken vor") % fighters.size(), 2.0)
		return
	var site: Building = _pointed_building(_village.buildings)
	if site != null and site.needs_work():
		for villager: Villager in selected:
			villager.order_build(site)
		Sounds.ui("order")
		hint.emit("Reparieren" if site.is_finished() else "Bauen", 2.0)
		return
	if site != null and site.is_damaged() and site.is_calm():  # ohne Ruhe gehen sie hin: Dort wird gerade gekämpft
		hint.emit(_refuse(site.repair_problem(_player._items)), 3.0)
		return
	if hit == null:
		hint.emit(_refuse(TOO_FAR), 3.0)
		return
	var block_name: String = _world.block_at(hit.position)
	var block: Dictionary = _world.blocks.get(block_name, {})
	var problem: String = "" if _village.research == null else _village.research.mine_problem(block)
	if not problem.is_empty():
		hint.emit(_refuse("%s: %s" % [String(block.get("name", "?")), problem]), 2.0)
		return
	var text: String = ""
	for villager: Villager in selected:
		var jobs: Dictionary = villager.get_jobs()
		var job_id: String = Villager.job_for_block(jobs, block_name)
		if job_id.is_empty():
			villager.order_move(Vector3(hit.position) + Vector3(0.5, 1.0, 0.5))
			text = "Hingehen" if text.is_empty() else text
		elif villager.order_work(job_id, hit.position):
			text = String(jobs[job_id].get("name", job_id))
	if text.is_empty():
		hint.emit(_refuse("Hier kann nicht gegraben werden"), 2.0)
		return
	Sounds.ui("order")
	hint.emit(text, 2.0)


func _drop_invalid() -> void:
	for i: int in range(selected.size() - 1, -1, -1):
		if not is_instance_valid(selected[i]):
			selected.remove_at(i)


## Dieselbe Stimmung mit eigenem Dunst (Entfernung: haze_range): Im Dunst der Figur läge die halbe Karte, so weit weg steht die Kamera.
## Er ist auch an, wenn "fog" in settings.json aus ist: Er verdeckt, wo der Boden aufhört.
static func own_haze(environment: Environment) -> Environment:
	if environment == null:
		return null
	var own := environment.duplicate() as Environment
	own.fog_enabled = true
	own.fog_sky_affect = 1.0  # auch der Himmel dahinter ist Dunst, egal wie er aussieht: sonst höbe sich die letzte Reihe Boden ab
	return own


func _place_camera() -> void:
	_camera.position = camera_offset(_pitch, _distance)
	_camera.rotation = Vector3(-deg_to_rad(_pitch), 0.0, 0.0)
	_ears.transform = Transform3D(_camera.basis, _camera.position * EARS)
