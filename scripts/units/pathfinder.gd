class_name Pathfinder
extends RefCounted
## Wegsuche für Einheiten auf dem Block-Gitter (A*).
## Eine Einheit kann in einer Zelle stehen, wenn darunter fester Boden ist und zwei Blöcke Luft für den Körper frei sind.
## Schritte: geradeaus und schräg auf gleicher Höhe, 1 Block hinauf (Sprung), bis MAX_DROP Blöcke hinunter.
## Für den Umweg um eine Mauer reicht eine einzelne Suche nicht. Dafür gibt es die Karte (map_around): einmal gerechnet, für alle da.

## So viele Zellen werden höchstens untersucht (begrenzt die Rechenzeit; gemessen etwa 25 µs je Zelle).
## shortcut: jeder Block wird einzeln aus der Welt gelesen; bei Rucklern mit vielen Einheiten den Bereich einmal am Stück kopieren.
const MAX_NODES: int = 300
const MAX_DROP: int = 3
const SEARCHES_PER_FRAME: int = 1  ## im ganzen Spiel; wer nicht drankommt, plant ein Bild später
const HEURISTIC_WEIGHT: float = 1.2  ## > 1: sucht zielstrebiger, der Weg ist dann nicht immer der allerkürzeste
const ARRIVE_HEIGHT: float = 1.5  ## so viel Höhenunterschied zum Ziel gilt noch als angekommen
const MAP_NODES: int = 15000  ## so viele Zellen kennt eine Karte: in offenem Gelände rund 70 Blöcke um ihre Mitte
const MAP_BESIDE: int = 16  ## kommt man nicht bis ans Ziel, führt sie zur nächsten Stelle so weit ringsum
const DIRECTIONS: Array[Vector3i] = [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1),
	Vector3i(1, 0, 1), Vector3i(1, 0, -1), Vector3i(-1, 0, 1), Vector3i(-1, 0, -1)]

static var _frame: int = -1
static var _searches: int = 0

var _is_solid: Callable
var _blocked: Dictionary
var _cache: Dictionary = {}  ## Zelle -> fest? (jede Zelle wird in einer Suche nur einmal nachgeschlagen)
var _stand_cache: Dictionary = {}  ## Zelle -> kann man dort stehen?
var _weight: float = HEURISTIC_WEIGHT
var _max_drop: int = MAX_DROP
var _from: Vector3i
var _cost: Dictionary = {}  ## Zelle -> Länge des Wegs von _from dorthin
var _came_from: Dictionary = {}
var _done: Dictionary = {}
var _open_keys := PackedFloat32Array()  ## offene Zellen, sortiert nach −(Weg bisher + geschätzter Rest): die beste steht hinten
var _open_cells: Array[Vector3i] = []
var _columns: Dictionary = {}  ## nur in einer Karte: Spalte (x, z) -> eine bekannte Zelle darin


## true, wenn in diesem Bild noch eine Suche erlaubt ist (zählt sie dann mit).
static func take_slot() -> bool:
	var frame: int = Engine.get_physics_frames()
	if frame != _frame:
		_frame = frame
		_searches = 0
	_searches += 1
	return _searches <= SEARCHES_PER_FRAME


## Weg von start bis auf arrive (waagrecht) an den Kasten goal heran; ein Punkt ist ein Kasten ohne Größe.
## is_solid(Vector3i) sagt, ob dort ein fester Block ist. blocked: Spalten mit Gebäuden (Building.blocked_columns).
## Ergebnis: die Zellen des Wegs ohne die Start-Zelle. Ist das Ziel nicht erreichbar oder zu weit weg, endet der Weg
## an der Stelle, die dem Ziel am nächsten kommt; leer, wenn es keine nähere Stelle gibt.
static func find_path(start: Vector3i, goal: AABB, arrive: float, is_solid: Callable, blocked: Dictionary = {},
		max_nodes: int = MAX_NODES) -> Array[Vector3i]:
	var finder := Pathfinder.new()
	finder._is_solid = is_solid
	finder._blocked = blocked
	if not finder._begin(start):
		return []
	return finder._way_to(finder._search(goal, arrive, max_nodes))


## Karte aller Wege rund um cell. Sie wächst mit jedem grow() und kennt danach den Weg zwischen zwei Stellen (way_between), auch einen weiten.
## Darin zählen nur Schritte, die man auch zurückgehen kann, also höchstens einen Block hinunter.
static func map_around(cell: Vector3i, is_solid: Callable, blocked: Dictionary) -> Pathfinder:
	var map := Pathfinder.new()
	map._is_solid = is_solid
	map._blocked = blocked
	map._weight = 0.0  # kein Ziel: nach allen Seiten gleich weit
	map._max_drop = 1
	map._begin(cell)
	return map


func is_grown() -> bool:
	return _open_cells.is_empty() or _done.size() >= MAP_NODES


func knows(cell: Vector3i) -> bool:
	return _done.has(cell)


## Untersucht so viele weitere Zellen.
func grow(nodes: int) -> void:
	if is_grown():
		return
	var known: int = _done.size()
	_search(AABB(), -1.0, mini(known + nodes, MAP_NODES))
	for cell: Vector3i in _done.keys().slice(known):
		_columns[Vector2i(cell.x, cell.z)] = cell
	if is_grown():  # nur zum Rechnen gebraucht, und es sind Megabyte
		_cache.clear()
		_stand_cache.clear()


## Wie find_path, aber aus der Karte. Kennt sie am Ziel keine Stelle (es liegt auf einem steilen Hang, oder dort hat inzwischen jemand gegraben),
## endet der Weg an der nächsten daneben. Leer = (noch) kein Weg bekannt. Start und Ziel laufen auf ihre Mitte zu, bis die Wege zusammenkommen.
## blocked: Häuser von heute.
func way_between(start: Vector3i, goal: AABB, arrive: float, blocked: Dictionary) -> Array[Vector3i]:
	var from: Vector3i = start
	for i: int in MAX_DROP:
		if not _done.has(from):
			from += Vector3i.DOWN  # in der Luft zählt die Standfläche darunter
	if not _done.has(from):
		return []
	var now: Pathfinder = _today(blocked)
	var to: Vector3i = from
	var best: float = INF
	for x: int in range(floori(goal.position.x - arrive), floori(goal.end.x + arrive) + 1):
		for z: int in range(floori(goal.position.z - arrive), floori(goal.end.z + arrive) + 1):
			for y: int in range(floori(goal.position.y - ARRIVE_HEIGHT), floori(goal.end.y + ARRIVE_HEIGHT) + 1):
				var cell := Vector3i(x, y, z)
				if _done.has(cell) and is_arrived(cell, goal, arrive) and _cost[cell] < best and now._standable(cell):
					best = _cost[cell]
					to = cell
	if best == INF:
		var middle := Vector3i(goal.get_center().floor())
		for x: int in range(middle.x - MAP_BESIDE, middle.x + MAP_BESIDE + 1):
			for z: int in range(middle.z - MAP_BESIDE, middle.z + MAP_BESIDE + 1):
				var beside: Variant = _columns.get(Vector2i(x, z))
				if beside != null and goal_distance(beside, goal) < best and now._standable(beside):
					best = goal_distance(beside, goal)
					to = beside
	var there: Array[Vector3i] = _way_to(to)
	var back: Array[Vector3i] = _way_to(from)
	var same: int = 0
	while same < mini(there.size(), back.size()) and there[same] == back[same]:
		same += 1
	var path: Array[Vector3i] = []
	for i: int in range(back.size() - 2, same - 1, -1):  # ohne das Feld, auf dem er steht
		path.append(back[i])
	if same < back.size():
		path.append(_from if same == 0 else back[same - 1])
	path.append_array(there.slice(same))
	return path


## Kann man diesen Weg aus der Karte jetzt noch gehen, oder steht inzwischen etwas darauf?
func is_free(path: Array[Vector3i], blocked: Dictionary) -> bool:
	return path.all(_today(blocked)._standable)


## Die Welt, wie sie jetzt aussieht, nicht wie beim Zeichnen der Karte.
func _today(blocked: Dictionary) -> Pathfinder:
	var now := Pathfinder.new()
	now._is_solid = _is_solid
	now._blocked = blocked
	return now


static func is_arrived(cell: Vector3i, goal: AABB, arrive: float) -> bool:
	return _flat_distance(cell, goal) <= arrive and _height_distance(cell, goal) <= ARRIVE_HEIGHT


static func _flat_distance(cell: Vector3i, goal: AABB) -> float:
	var x: float = cell.x + 0.5
	var z: float = cell.z + 0.5
	return Vector2(x - clampf(x, goal.position.x, goal.end.x), z - clampf(z, goal.position.z, goal.end.z)).length()


static func _height_distance(cell: Vector3i, goal: AABB) -> float:
	return absf(cell.y - clampf(cell.y, goal.position.y, goal.end.y))


## Wie weit das Feld vom Ziel weg ist: waagrecht plus Höhenunterschied.
static func goal_distance(cell: Vector3i, goal: AABB) -> float:
	return _flat_distance(cell, goal) + _height_distance(cell, goal)


func _solid(cell: Vector3i) -> bool:
	var known: Variant = _cache.get(cell)
	if known != null:
		return known
	var result: bool = _is_solid.call(cell)
	if not result:
		var column: Variant = _blocked.get(Vector2i(cell.x, cell.z))
		result = column != null and cell.y >= column.x and cell.y < column.y
	_cache[cell] = result
	return result


func _standable(cell: Vector3i) -> bool:
	var known: Variant = _stand_cache.get(cell)
	if known != null:
		return known
	var result: bool = _solid(cell + Vector3i.DOWN) and not _solid(cell) and not _solid(cell + Vector3i.UP)
	_stand_cache[cell] = result
	return result


## Stellt sich auf start. false = dort und darunter kann man nicht stehen.
func _begin(start: Vector3i) -> bool:
	# In der Luft (Sprung, Kante) zählt die Standfläche darunter.
	_from = start
	for i: int in MAX_DROP:
		if _standable(_from):
			break
		_from += Vector3i.DOWN
	if not _standable(_from):
		return false
	_cost[_from] = 0.0
	_open_keys.append(0.0)
	_open_cells.append(_from)
	return true


## Die Zellen des Wegs von _from bis cell, ohne _from.
func _way_to(cell: Vector3i) -> Array[Vector3i]:
	var path: Array[Vector3i] = []
	while cell != _from:
		path.append(cell)
		cell = _came_from[cell]
	path.reverse()
	return path


## Sucht weiter, bis das Ziel erreicht ist oder max_nodes Zellen untersucht sind. Gibt die Zelle zurück, die am nächsten herankommt.
func _search(goal: AABB, arrive: float, max_nodes: int) -> Vector3i:
	var best: Vector3i = _from
	var best_distance: float = goal_distance(_from, goal) - 0.5  # ein Teilweg muss wirklich näher heranführen
	while not _open_cells.is_empty() and _done.size() < max_nodes:
		var cell: Vector3i = _open_cells.pop_back()
		_open_keys.remove_at(_open_keys.size() - 1)
		if _done.has(cell):
			continue
		_done[cell] = true
		if is_arrived(cell, goal, arrive):
			best = cell
			break
		var distance: float = goal_distance(cell, goal)
		if distance < best_distance:
			best_distance = distance
			best = cell
		for i: int in DIRECTIONS.size():
			var direction: Vector3i = DIRECTIONS[i]
			var next: Vector3i = cell + direction
			var step_cost: float = 1.0
			if i >= 4:
				# schräg nur auf gleicher Höhe und wenn beide Felder daneben frei sind (nicht um Ecken schneiden)
				if not (_standable(next) and _standable(cell + Vector3i(direction.x, 0, 0)) and _standable(cell + Vector3i(0, 0, direction.z))):
					continue
				step_cost = 1.41
			elif _standable(next):
				pass
			elif _standable(next + Vector3i.UP) and not _solid(cell + Vector3i.UP * 2):
				next += Vector3i.UP  # Sprung auf eine Stufe; über dem eigenen Kopf muss dafür Platz sein
				step_cost = 1.5
			elif not _solid(next) and not _solid(next + Vector3i.UP):
				var drop: int = 0
				for depth: int in range(1, _max_drop + 1):
					if _standable(next + Vector3i.DOWN * depth):
						drop = depth
						break
				if drop == 0:
					continue  # zu tief
				next += Vector3i.DOWN * drop
				step_cost = 1.0 + 0.2 * drop
			else:
				continue
			var new_cost: float = float(_cost[cell]) + step_cost
			if _done.has(next) or new_cost >= float(_cost.get(next, INF)):
				continue
			_cost[next] = new_cost
			_came_from[next] = cell
			var key: float = -(new_cost + goal_distance(next, goal) * _weight)
			var at: int = _open_keys.bsearch(key)
			_open_keys.insert(at, key)
			_open_cells.insert(at, next)
	return best
