class_name Walker
extends CharacterBody3D
## Körper und Wege einer Einheit: Werte aus units.json, Gestalt, laufen, springen, sich freigraben, Platz machen.
## Unterste der drei Schichten Walker, Unit und Villager. Wohin und wozu er läuft, entscheiden die beiden darüber. Sie überschreiben, was hier
## gebraucht, aber nicht gewusst wird: _path_target (wohin), _arrive (angekommen), _give_up (kommt nicht weiter).
## Läuft mit Wegsuche (Pathfinder) um Hindernisse herum. Nur wenn es keinen Weg gibt (z. B. rundum zugemauert),
## geht er gerade aufs Ziel zu und baut ab, was im Weg ist.
## Einheiten stoßen nicht aneinander (eigene Kollisions-Ebene 2): so versperrt keiner dem anderen den Weg.
## Wer auf dem Fleck eines anderen stehen bleibt, rückt auf ein freies Nachbarfeld (_make_room).
## Durch die Figur des Spielers gehen nur seine eigenen Leute (World._add_unit); stehen bleiben sie nicht in ihr.

enum State { FIND, WALK, MINE, RETURN, WAIT, MOVE, IDLE, FOLLOW, BUILD, ATTACK, FLEE }
enum Step { NONE, JUMP, MINE_FRONT_HEAD, MINE_FRONT_ABOVE, MINE_CEILING }

const JUMP_VELOCITY: float = 5.0
const STUCK_SECONDS: float = 3.0
const QUARRY_DIRECTIONS: Array[Vector3i] = [Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(-1, 0, 0), Vector3i(0, 0, -1)]
const BODY_RADIUS: float = 0.3
const BODY_HEIGHT: float = 1.7
const EYE_HEIGHT: float = BODY_HEIGHT - 0.2  ## von so hoch über den Füßen schießt er
const REPLAN_SECONDS: float = 1.0  ## so oft plant er höchstens neu (Ziel bewegt sich, Weg zu Ende)
const REPLAN_GOAL_MOVED: float = 1.5  ## ab so viel Zielbewegung lohnt ein neuer Weg
const WAYPOINT_RADIUS: float = 0.25  ## so nah an der Zellenmitte gilt ein Wegpunkt als erreicht
const CROWD_RADIUS: float = 6.0  ## so weit um sich weicht ein Angreifer stehenden Einheiten aus
const SAME_SPOT: float = 0.45  ## näher beieinander stehen zwei Einheiten "auf demselben Fleck"
const ROOM_SECONDS: float = 0.5  ## so oft prüft ein Stehender, ob er Platz machen muss …
const ROOM_FIRST_SECONDS: float = 0.1  ## … und so bald, nachdem er angekommen ist
const ROOM_TRY_SECONDS: float = 2.0  ## so lange versucht er, das freie Feld zu erreichen
const NOSE: float = 3.0  ## so nah vor die Figur tritt dabei keiner; weiter weg stört er nicht
const DIG_MAX_FALL: int = 20  ## Notfall-Graben: so tief schaut er in ein Loch hinunter
const DIG_UNDER_BUILDING: float = 20.0  ## ... so viele Felder Umweg sind besser, als unter ein Gebäude zu graben
const DIG_THROUGH_WALL: float = 3.0  ## ... und so viele, als dass ein Sammler durch die eigene Mauer gräbt

var unit_id: String = ""  ## id aus units.json (setzt, wer die Einheit erzeugt)
var job: String = ""
var carried: Dictionary = {}  ## Gegenstand -> Anzahl
var village: Village
var health: float = 1.0
var max_health: float = 1.0
var buffs := Buffs.new()  ## Wirkungen auf Zeit, z. B. aus einer Fähigkeit der Figur

var _data: Dictionary
var _world: WorldAccess
var _health_bar: MeshInstance3D
var _figure: Figure  ## Modell aus units.json "model"; null = schlichte Kapsel
var _method: String
var _speed: float
var _capacity: int
var _mining_speed: float
var _reach: float
var _damage: float = 0.0  ## Schaden je Schlag; 0 = kämpft nicht (Sammler)
var _attack_range: float = 1.6
var _min_range: float = 0.0  ## wer näher ist, den kann er nicht beschießen (Rakete); 0 = jeden
var _attack_cooldown: float = 1.0
var _sight: float = 12.0
var _ranged: Dictionary = {}  ## Werte des Schusses aus units.json ("ranged"); leer = Nahkämpfer
var _throws: bool = false  ## er wirft, was er in der Hand hält (Waffe und Geschoss sind dasselbe Modell)

var _state: State = State.FIND
var _goal: Vector3  ## wohin er gerade läuft
var _foe: Node3D  ## wen er angreift
var _mine_cell: Vector3i  ## Block, der gerade abgebaut wird (Ziel oder Hindernis)
var _mine_progress: float = 0.0
var _resume: State = State.WALK  ## wohin es nach dem Abbauen eines Hindernisses weitergeht
var _stuck_time: float = 0.0
var _best_distance: float = INF
var _path: Array[Vector3i] = []  ## Zellen, die er der Reihe nach abläuft
var _path_goal: Vector3  ## Ziel, für das der Weg geplant wurde
var _path_planned: bool = false
var _path_complete: bool = true  ## der Weg führt bis ans Ziel; false = am Ende durchgraben (Notfall)
var _map_grows: bool = false  ## das nächste Tor sucht noch einen Umweg: Er geht schon los und fragt gleich noch einmal
var _asks_gate: bool = false  ## … oder kennt vielleicht einen, wenn er am Ende dieses Wegs steht: bis dahin wird nicht gegraben
var _replan_left: float = 0.0
var _spot: Variant = null  ## freies Feld (Vector3), auf das er gerade ausweicht
var _dig_from: Variant = null  ## Notfall-Graben: Feld (Vector3i), für das er sich zuletzt entschieden hat; null = neu entscheiden
var _dig_to: Vector3i  ## ... und das Nachbarfeld, in das er sich von dort vorarbeitet
var _dig_seen: Dictionary = {}  ## ... Feld -> wie oft er schon dort war oder hinwollte
var _spot_time: float = 0.0
var _room_left: float = 0.0
var _look_left: float = 0.0  ## Sekunden, bis er im Lauf wieder nachsieht, ob er in einem anderen steckt
var _is_behind: bool = false  ## … und ob er darum gerade zurückbleibt
var _heading: float = 0.0  ## Blickrichtung (rotation.y), in die er sich gerade dreht


func setup(unit_data: Dictionary, job_id: String, world: WorldAccess, owner_village: Village) -> void:
	_data = unit_data
	_world = world
	village = owner_village
	collision_mask = Building.mask_of(village)
	max_health = float(unit_data.get("health", 25.0))
	health = max_health
	_health_bar = Combat.make_health_bar(Combat.PERSON, village)
	var height: float = float(unit_data.get("height", BODY_HEIGHT))  # nur fürs Auge: Platz braucht jede Einheit gleich viel
	_health_bar.position.y = height + 0.35
	add_child(_health_bar)
	set_job(job_id)
	_speed = float(unit_data.get("speed", 4.0))
	_capacity = int(unit_data.get("carry_capacity", 10))
	_mining_speed = float(unit_data.get("mining_speed", 1.0))
	_reach = float(unit_data.get("reach", 5.0))
	_damage = float(unit_data.get("damage", 0.0))
	_attack_range = float(unit_data.get("attack_range", 1.6))
	_min_range = float(unit_data.get("min_range", 0.0))
	_attack_cooldown = float(unit_data.get("attack_cooldown", 1.0))
	_sight = float(unit_data.get("sight", 12.0))
	_ranged = unit_data.get("ranged", {})
	_throws = unit_data.has("weapon") and unit_data["weapon"] == _ranged.get("model")
	if get_jobs().is_empty():
		_state = State.IDLE  # Soldat: keine Arbeit suchen
	var wears: Dictionary = {} if village == null else village.nation.get("people", {})
	_figure = Figure.create(String(unit_data.get("model", "")), height, Color.WHITE if village == null else village.cloth, wears.get(unit_id, wears.get("default", "")))
	if _figure != null:
		_health_bar.position.y = Models.bounds_of(_figure).end.y + 0.35  # über dem Hut: In der Haube der Köhlerleute steckte das Zeichen sonst
		_figure.hold(String(unit_data.get("weapon", "")), not _ranged.is_empty())
		($Body as MeshInstance3D).visible = false
		add_child(_figure)
		return
	var material := StandardMaterial3D.new()
	material.albedo_color = Color.html(String(unit_data.get("color", "#ffffff"))) * (Color.WHITE if village == null else village.cloth)
	($Body as MeshInstance3D).material_override = material


func set_job(job_id: String) -> void:
	job = job_id
	_method = String(_data.get("jobs", {}).get(job_id, {}).get("method", ""))


## Aufgaben dieses Dorfbewohners aus units.json ("jobs").
func get_jobs() -> Dictionary:
	return _data.get("jobs", {})


## Wer steht, dreht sich zu dieser Stelle hin.
func face(point: Vector3) -> void:
	_heading = atan2(global_position.x - point.x, global_position.z - point.z)


## Farbiger Schein, solange eine Fähigkeit wirkt.
func glow(color: Color, seconds: float) -> void:
	if _figure != null:
		_figure.glow(color, seconds)


func set_selected(on: bool) -> void:
	($SelectionRing as MeshInstance3D).visible = on


func get_body_aabb() -> AABB:
	return AABB(global_position - Vector3(BODY_RADIUS, 0.0, BODY_RADIUS),
		Vector3(BODY_RADIUS * 2.0, BODY_HEIGHT, BODY_RADIUS * 2.0))


func carried_total() -> int:
	var total: int = 0
	for item_id: String in carried:
		total += int(carried[item_id])
	return total


## Was tun vor einem Hindernis? Eingaben: Blöcke vor ihm auf Fuß-, Kopf- und darüber-Höhe, und über dem eigenen Kopf.
static func step_action(front_feet: bool, front_head: bool, front_above: bool, ceiling: bool) -> Step:
	if front_head:
		return Step.MINE_FRONT_HEAD
	if not front_feet:
		return Step.NONE
	if front_above:
		return Step.MINE_FRONT_ABOVE  # sonst stößt er nach der Stufe mit dem Kopf an
	if ceiling:
		return Step.MINE_CEILING  # kein Platz zum Springen
	return Step.JUMP


## Steht auf diesem Block eine Fackel? Sie fiele mit ihm.
func _carries_torch(cell: Vector3i) -> bool:
	return _world.is_torch(cell + Vector3i.UP)


func _start_walk(state: State) -> void:
	_state = state
	_stuck_time = 0.0
	_best_distance = INF
	_path.clear()
	_path_planned = false
	_path_complete = true  # bis der erste Weg geplant ist, wird nicht gegraben
	_spot = null  # ein altes Ausweichfeld gilt am neuen Ort nicht mehr


## Wohin der Weg führen soll: Kasten (ein Punkt ist ein Kasten ohne Größe) und wie nah er heran muss.
func _path_target() -> Array:
	return [AABB(_goal, Vector3.ZERO), 0.8]


func _plan_path() -> void:
	var target: Array = _path_target()
	var start := Vector3i((global_position + Vector3(0.0, 0.1, 0.0)).floor())
	var houses: Dictionary = Building.blocked_columns(village.all_buildings(), village)
	var blocked: Dictionary = houses
	if _state == State.ATTACK:
		blocked = houses.merged(standing_columns(village.all_units(), self, _foe, global_position, CROWD_RADIUS))
	_path = Pathfinder.find_path(start, target[0], target[1], _world.is_solid, blocked)
	var end: Vector3i = start if _path.is_empty() else _path[-1]
	_path_complete = Pathfinder.is_arrived(end, target[0], target[1])
	var gate: Building = null if _path_complete else Building.gate_between(village.buildings, global_position, _goal)
	var way: Variant = [] if gate == null else gate.way(start, target[0], target[1], _world.is_solid, houses)
	if way != null and not way.is_empty():  # durchs Tor statt durch die Mauer, notfalls nur bis dicht ans Ziel
		var whole: bool = Pathfinder.is_arrived(way[-1], target[0], target[1])
		if whole or Pathfinder.goal_distance(way[-1], target[0]) < Pathfinder.goal_distance(end, target[0]) - 0.5:
			_path = way
			_path_complete = whole
	if _path_complete or _path_goal.distance_to(_goal) > REPLAN_GOAL_MOVED:
		_dig_seen.clear()  # nicht mehr graben oder ein neues Ziel: von vorn entscheiden
		_dig_from = null
	elif not _path.is_empty() and _dig_seen.has(_path[-1]):
		_path.clear()  # von dort kam er beim Graben schon einmal nicht weiter: nicht zurück, sondern weitergraben
	_map_grows = way == null
	_asks_gate = _map_grows or (gate != null and not _path.is_empty())
	_path_goal = _goal
	_path_planned = true
	_replan_left = REPLAN_SECONDS
	if not _path.is_empty() or _map_grows:  # ein leerer Weg ist kein Neuanfang: sonst gäbe er nie auf (jede Sekunde wird neu geplant)
		_stuck_time = 0.0
		_best_distance = INF


## Spalten, in denen nahe Einheiten stehen bleiben (z. B. schon am Ziel kämpfen), im Format von Building.blocked_columns.
## Angreifer planen um sie herum und verteilen sich so rund ums Ziel, statt hinter dem Vordermann zu hängen.
static func standing_columns(units: Array[Node3D], me: Node3D, foe: Node3D, center: Vector3, radius: float) -> Dictionary:
	var columns: Dictionary = {}
	for node: Node3D in units:
		var other := node as Walker
		if other == null or other == me or other == foe or other.global_position.distance_to(center) > radius or not _is_standing(other):
			continue
		var cell := Vector3i((other.global_position + Vector3(0.0, 0.1, 0.0)).floor())
		columns[Vector2i(cell.x, cell.z)] = Vector2i(cell.y, cell.y + 2)
	columns.erase(Vector2i(floori(center.x), floori(center.z)))  # das eigene Feld nie sperren, auch wenn dort noch jemand steht
	return columns


## Nächstes freie Feld (Mitte, auf dem Boden) um from, höchstens 2 Felder weit und nicht höher: fester Boden, zwei Blöcke Luft,
## nicht in taken (Spalten mit stehenden Einheiten oder Gebäuden), geradeaus zu erreichen, und keep(Feld) ist erfüllt.
static func free_spot(from: Vector3, is_solid: Callable, taken: Dictionary, keep: Callable) -> Variant:
	var cell := Vector3i((from + Vector3(0.0, 0.1, 0.0)).floor())
	var best: Variant = null
	var best_distance: float = INF
	for dx: int in range(-2, 3):
		for dz: int in range(-2, 3):
			if (dx == 0 and dz == 0) or taken.has(Vector2i(cell.x + dx, cell.z + dz)):
				continue
			for dy: int in [0, -1]:
				var c: Vector3i = cell + Vector3i(dx, dy, dz)
				var point := Vector3(c.x + 0.5, c.y, c.z + 0.5)
				if is_solid.call(c) or is_solid.call(c + Vector3i.UP) or not is_solid.call(c + Vector3i.DOWN):
					continue
				if from.distance_to(point) >= best_distance:
					break  # vor keep: Das kann teuer sein
				if not keep.call(point):
					continue
				if _is_way_clear(from, point, is_solid):
					best_distance = from.distance_to(point)
					best = point
				break
	return best


## Keine Wand und keine Lücke auf dem geraden Weg zu diesem Feld? Sein eigenes zählt nicht: Am Rand steht er schon halb darüber hinaus.
## Schräg zwischen zwei Blöcken hindurch, die sich über Eck berühren, passt er nicht.
static func _is_way_clear(from: Vector3, to: Vector3, is_solid: Callable) -> bool:
	var start := Vector3i((from + Vector3(0.0, 0.1, 0.0)).floor())
	var last: Vector3i = start
	var is_wall := func(x: int, z: int) -> bool: return is_solid.call(Vector3i(x, start.y, z)) or is_solid.call(Vector3i(x, start.y + 1, z))
	for i: int in range(1, 11):
		var at: Vector3 = from.lerp(to, i / 11.0)  # ungerade: schräg von Mitte zu Mitte nie genau auf der Ecke, die zu keinem Feld gehört
		var c := Vector3i(floori(at.x), start.y, floori(at.z))
		var on_ground: bool = is_solid.call(c + Vector3i.DOWN) or is_solid.call(Vector3i(c.x, int(to.y) - 1, c.z))
		if c != start and (is_wall.call(c.x, c.z) or not on_ground or (is_wall.call(c.x, last.z) and is_wall.call(last.x, c.z))):
			return false
		last = c
	return true


## Steht er in der stehenden Figur des Spielers oder auf demselben Fleck wie ein anderer Stehender, rückt er auf ein freies Nachbarfeld,
## für das keep gilt (z. B. „noch in Schlagweite“), und ist keins mehr frei, in eine Lücke. Von zweien weicht nur der später Entstandene aus, sonst
## liefen beide zum selben Feld.
func _make_room(delta: float, keep: Callable) -> void:
	if _spot != null:
		var to := Vector2(_spot.x - global_position.x, _spot.z - global_position.z)
		_spot_time += delta
		if to.length() < 0.15 or _spot_time > ROOM_TRY_SECONDS:
			_spot = null
		else:
			var speed: float = _walk_speed()
			velocity.x = to.normalized().x * speed
			velocity.z = to.normalized().y * speed
		return
	_room_left -= delta
	if _room_left > 0.0:
		return
	_room_left = ROOM_SECONDS
	# Läuft die Figur nur hindurch, bleibt er stehen: sonst verließen Wachen ihren Posten.
	var crowded: bool = _in_player(global_position) and _is_standing(village.leader)
	var here: Vector3 = global_position
	for node: Node3D in village.all_units():
		if node.global_position.distance_squared_to(here) >= SAME_SPOT * SAME_SPOT:
			continue  # zuerst das, was fast alle ausschließt: In einem großen Dorf fragt jeder Stehende alle anderen ab
		var other := node as Walker
		if other != null and other != self and other.get_instance_id() < get_instance_id() and other._spot == null and _is_standing(other):
			crowded = true
			break
	if not crowded:
		return
	var houses: Dictionary = Building.blocked_columns(village.all_buildings())
	var taken: Dictionary = houses.merged(standing_columns(village.all_units(), self, null, global_position, 4.0))
	var is_before: bool = _before_player(global_position) and not _in_player(global_position)  # wer schon vor ihr steht, darf dort bleiben
	var may_go := func(point: Vector3) -> bool: return keep.call(point) and not _in_player(point) and (is_before or not _before_player(point))
	_spot = free_spot(global_position, _world.is_solid, taken, may_go)
	if _spot == null:
		_spot = _gap(houses, may_go)
	_spot_time = 0.0


## Dicht gedrängt, z. B. zu zehnt um einen Gegner: die nächste Lücke auf gleicher Höhe, eine Körperbreite von jedem anderen entfernt.
func _gap(houses: Dictionary, may_go: Callable) -> Variant:
	var others: Array[Node3D] = village.all_units().filter(func(node: Node3D) -> bool:
		return node != self and node.global_position.distance_to(global_position) < 3.0)
	for far: float in [0.6, 1.2, 1.8]:
		for i: int in 12:
			var point: Vector3 = global_position + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 12.0) * far
			var cell := Vector3i((point + Vector3(0.0, 0.1, 0.0)).floor())
			if not houses.has(Vector2i(cell.x, cell.z)) \
					and others.all(func(node: Node3D) -> bool: return node.global_position.distance_to(point) > BODY_RADIUS * 2.0 - 0.05) \
					and _world.is_solid(cell + Vector3i.DOWN) and not _world.is_solid(cell) and not _world.is_solid(cell + Vector3i.UP) \
					and _is_way_clear(global_position, point, _world.is_solid) and may_go.call(point):
				return point
	return null


static func _is_standing(body: CharacterBody3D) -> bool:
	return Vector2(body.velocity.x, body.velocity.z).length() < 0.1


## Steckt er an dieser Stelle (Füße) in der Figur des Spielers? Gilt nur für dessen eigene Leute.
func _in_player(point: Vector3) -> bool:
	if village == null or not village.leader is Player:
		return false
	var to: Vector3 = village.leader.global_position - point
	return Vector2(to.x, to.z).length() < BODY_RADIUS + Player.BODY_RADIUS and absf(to.y) < BODY_HEIGHT


## Stünde er an dieser Stelle der Figur des Spielers vor der Nase? Dort gräbt und zielt sie.
func _before_player(point: Vector3) -> bool:
	if not village.leader is Player:
		return false
	var to := Vector2(point.x - village.leader.global_position.x, point.z - village.leader.global_position.z)
	var forward: Vector3 = -village.leader.global_basis.z
	return to.length() < NOSE and to.normalized().dot(Vector2(forward.x, forward.z)) > 0.7


## Steckt die Kamera in ihm (praktisch nur in der Ich-Sicht)? Dann füllte sein Gesicht das ganze Bild. Gilt nur für die eigenen
## Leute: Ein Gegner drängt sich an der Figur fast so nah heran und soll dabei nicht verschwinden.
## margin: auch schon so viele Blöcke davor.
func _camera_inside(margin: float = 0.0) -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d() if village != null and village.leader is Player else null
	if camera == null:
		return false
	var to: Vector3 = camera.global_position - global_position
	return Vector2(to.x, to.z).length() < BODY_RADIUS + Player.BODY_RADIUS + margin \
		and to.y > -margin and to.y < BODY_HEIGHT + Player.BODY_RADIUS + margin


## Nächster Wegpunkt (Zelle) oder null; erreichte Wegpunkte werden abgehakt.
func _next_waypoint() -> Variant:
	while not _path.is_empty():
		var cell: Vector3i = _path[0]
		var offset := Vector2(cell.x + 0.5 - global_position.x, cell.z + 0.5 - global_position.z)
		if offset.length() > WAYPOINT_RADIUS or absf(global_position.y - cell.y) > 0.6:
			return cell
		_path.remove_at(0)
	return null


## Ist er am Ziel (distance: waagrechter Abstand), tut er, wozu er kam, und läuft nicht weiter (true). Das entscheiden die Schichten darüber.
func _arrive(_delta: float, _distance: float) -> bool:
	return false


func _walk(delta: float) -> void:
	var to_goal := Vector2(_goal.x - global_position.x, _goal.z - global_position.z)
	if _arrive(delta, to_goal.length()):
		return
	_spot = null  # er läuft wirklich weiter: ein altes Ausweichfeld gilt am nächsten Halt nicht mehr
	_room_left = minf(_room_left, ROOM_FIRST_SECONDS)
	# Weg planen: beim Loslaufen, und danach höchstens alle REPLAN_SECONDS, wenn der Weg zu Ende ist oder das Ziel wandert.
	_replan_left -= delta
	var outdated: bool = _path.is_empty() or _map_grows or _path_goal.distance_to(_goal) > REPLAN_GOAL_MOVED
	if (not _path_planned or (outdated and _replan_left <= 0.0)) and Pathfinder.take_slot():
		_plan_path()
	var direction: Vector2 = to_goal.normalized()
	var remaining: float = to_goal.length()
	var waypoint: Variant = _next_waypoint()
	if waypoint != null:
		var to_waypoint := Vector2(waypoint.x + 0.5 - global_position.x, waypoint.z + 0.5 - global_position.z)
		direction = to_waypoint.normalized() if to_waypoint.length() > 0.05 else Vector2.ZERO  # genau darüber: fallen lassen
		remaining = _path.size() + to_waypoint.length()
		if waypoint.y > floori(global_position.y + 0.1) and is_on_floor():
			velocity.y = JUMP_VELOCITY
	# Hängt er fest (kein Fortschritt seit STUCK_SECONDS), gibt er dieses Ziel auf.
	if remaining < _best_distance - 0.3:
		_best_distance = remaining
		_stuck_time = 0.0
	else:
		_stuck_time += delta
		if _stuck_time > STUCK_SECONDS:
			_give_up()
			return
	# Ohne Wegpunkt (Weg zu Ende oder keiner gefunden) geradeaus; graben nur, wenn kein Weg bis ans Ziel führt.
	if waypoint == null:
		var may_dig: bool = not _path_complete and not _asks_gate
		if may_dig:
			# Neu entscheiden nur in einem neuen Feld und am Boden: im Sprung oder nach jedem Block finge er sonst überall an.
			var feet := Vector3i((global_position + Vector3(0.0, 0.1, 0.0)).floor())
			if _dig_from == null or (feet != _dig_from and is_on_floor()):
				_dig_from = feet
				_dig_to = dig_cell(feet, _path_target()[0], _world.is_solid, _spared_columns(feet), _dig_seen)
			may_dig = feet == _dig_from  # schon über dem nächsten Feld: erst landen
			# zur Feldmitte: am Rand stieße er beim Springen an die Blöcke daneben
			direction = Vector2(_dig_to.x + 0.5 - global_position.x, _dig_to.z + 0.5 - global_position.z).normalized()
		if _handle_obstacle(direction, may_dig):
			return
	var speed: float = _walk_speed() * (0.5 if _state == State.ATTACK and _is_in_another(delta) else 1.0)
	velocity.x = direction.x * speed
	velocity.z = direction.y * speed
	if direction != Vector2.ZERO:  # sonst drehte er sich auf jeder Treppenstufe einmal um sich selbst
		_heading = atan2(-direction.x, -direction.y)


## Zwei, die denselben Gegner jagen, laufen sonst leicht genau ineinander. Der später Entstandene bleibt zurück, bis man beide sieht.
func _is_in_another(delta: float) -> bool:
	_look_left -= delta
	if _look_left <= 0.0:
		_look_left = ROOM_FIRST_SECONDS
		_is_behind = village.units.any(func(other: Walker) -> bool: return other.get_instance_id() < get_instance_id() \
			and other.global_position.distance_squared_to(global_position) < SAME_SPOT * SAME_SPOT and not _is_standing(other))
	return _is_behind


## Waagrechter Abstand vom Dorfbewohner (oder von point) zum Rand eines Kastens.
func _distance_to_box(box: AABB, point: Vector3 = global_position) -> float:
	var nearest := Vector2(clampf(point.x, box.position.x, box.end.x), clampf(point.z, box.position.z, box.end.z))
	return nearest.distance_to(Vector2(point.x, point.z))


func _walk_speed() -> float:
	return _stat("unit_speed", _speed) * _world.wading(global_position)


## Er kommt seit STUCK_SECONDS nicht voran. Was er dann tut, entscheiden die Schichten darüber.
func _give_up() -> void:
	_dig_from = null  # beim Graben neu entscheiden, sonst liefe er wieder gegen dasselbe Hindernis


## Notfall-Graben: das Nachbarfeld, das ihn dem Ziel am nächsten bringt, gemessen wie in der Wegsuche. Wo Stein ist, zählt die
## Stufe darauf, über einem Loch der Boden darunter. Nur gerade: über Eck passt er zwischen zwei Blöcken nicht durch.
## seen (Feld -> wie oft er schon dort war oder hinwollte, wird hier weitergezählt) zählt wie ein Umweg, so läuft er nicht
## endlos im Kreis. In blocked (siehe _spared_columns, eine Zahl darin = so viele Felder Umweg) nur im Notfall.
static func dig_cell(from: Vector3i, goal: AABB, is_solid: Callable, blocked: Dictionary, seen: Dictionary) -> Vector3i:
	var best: Vector3i = from
	var best_distance: float = INF
	for direction: Vector3i in QUARRY_DIRECTIONS:
		var cell: Vector3i = from + direction
		if is_solid.call(cell):
			cell += Vector3i.UP
		else:
			for i: int in DIG_MAX_FALL:
				if is_solid.call(cell + Vector3i.DOWN):
					break
				cell += Vector3i.DOWN
		var distance: float = Pathfinder.goal_distance(cell, goal) + int(seen.get(cell, 0))
		var spared: Variant = blocked.get(Vector2i(cell.x, cell.z))
		if spared != null:
			distance += spared if spared is float else DIG_UNDER_BUILDING
		if distance < best_distance:
			best_distance = distance
			best = cell
	for cell: Vector3i in [from, best]:
		seen[cell] = int(seen.get(cell, 0)) + 1
	return best


## Wohin er sich nur im Notfall gräbt: unter Gebäude (im Fundament käme er nicht hoch), und wo er dafür einer Fackel den Boden nähme. Die Leute des
## Spielers lassen auch stehen, was gebaut ist. Sammler gehen da erst durch, wenn sonst nichts hilft: Ein Dorf, das rundum zugemauert ist, käme an
## kein Holz mehr.
func _spared_columns(feet: Vector3i) -> Dictionary:
	var columns: Dictionary = Building.blocked_columns(village.all_buildings())
	var wall: float = DIG_THROUGH_WALL if _state in [State.WALK, State.RETURN, State.BUILD, State.FLEE] else INF
	for direction: Vector3i in QUARRY_DIRECTIONS:
		var front: Vector3i = feet + direction
		if _carries_torch(front + Vector3i.UP) or (_world.is_solid(front)
				and (_carries_torch(front + Vector3i.UP * 2) or _carries_torch(feet + Vector3i.UP * 2))):  # was er für eine Stufe wegnimmt (step_action)
			columns[Vector2i(front.x, front.z)] = true
		elif not village.is_foe and [front + Vector3i.UP, front + Vector3i.UP * 2,
				Vector3i(front.x, _world.generator.get_height(front.x, front.z) + 1, front.z)].any(_world.is_built):  # auch nicht darunter hindurch
			columns.get_or_add(Vector2i(front.x, front.z), wall)
	return columns


## Prüft den Block vor ihm; gibt true zurück, wenn er stattdessen abbaut (dann nicht weiterlaufen).
## may_dig = false: nur springen, nichts abbauen.
func _handle_obstacle(direction: Vector2, may_dig: bool) -> bool:
	var feet := Vector3i((global_position + Vector3(0.0, 0.1, 0.0)).floor())
	var front := Vector3i((global_position + Vector3(direction.x, 0.0, direction.y) * 0.7 + Vector3(0.0, 0.1, 0.0)).floor())
	if front.x == feet.x and front.z == feet.z:
		return false
	var action: Step = step_action(_world.is_solid(front), _world.is_solid(front + Vector3i.UP),
		_world.is_solid(front + Vector3i.UP * 2), _world.is_solid(feet + Vector3i.UP * 2))
	if action != Step.JUMP and not may_dig:
		return false
	match action:
		Step.JUMP:
			if is_on_floor():
				velocity.y = JUMP_VELOCITY
		Step.MINE_FRONT_HEAD:
			_begin_mining(front + Vector3i.UP, _state)
			return true
		Step.MINE_FRONT_ABOVE:
			_begin_mining(front + Vector3i.UP * 2, _state)
			return true
		Step.MINE_CEILING:
			_begin_mining(feet + Vector3i.UP * 2, _state)
			return true
	return false


func _begin_mining(cell: Vector3i, resume: State) -> void:
	_mine_cell = cell
	_mine_progress = 0.0
	_resume = resume
	_state = State.MINE


## Abbauzeit für diese Härte, mit dem Abbau-Tempo aus der Forschung (wirkt sofort, auch auf schon vorhandene Dorfbewohner).
func mining_duration(hardness: float) -> float:
	return BlockInteraction.mining_time(hardness, _stat("mining_speed", _mining_speed))


func _carry_limit() -> int:
	return int(_stat("carry_capacity", _capacity))


## Grundwert aus units.json, mit der Forschung des Dorfes und den Wirkungen auf Zeit verrechnet.
func _stat(stat_name: String, base: float) -> float:
	return buffs.apply(stat_name, base if village == null else village.stat(stat_name, base))
