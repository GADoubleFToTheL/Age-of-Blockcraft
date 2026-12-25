class_name Pathfinder
extends RefCounted
## Wegsuche für Einheiten auf dem Block-Gitter (A*).
## Eine Einheit kann in einer Zelle stehen, wenn darunter fester Boden ist und zwei Blöcke Luft für den Körper frei sind.
## Schritte: geradeaus und schräg auf gleicher Höhe, 1 Block hinauf (Sprung), bis MAX_DROP Blöcke hinunter.

## So viele Zellen werden höchstens untersucht (begrenzt die Rechenzeit; gemessen etwa 25 µs je Zelle).
## shortcut: jeder Block wird einzeln aus der Welt gelesen; bei Rucklern mit vielen Einheiten den Bereich einmal am Stück kopieren.
const MAX_NODES: int = 300
const MAX_DROP: int = 3
const SEARCHES_PER_FRAME: int = 1  ## im ganzen Spiel; wer nicht drankommt, plant ein Bild später
const HEURISTIC_WEIGHT: float = 1.2  ## > 1: sucht zielstrebiger, der Weg ist dann nicht immer der allerkürzeste
const ARRIVE_HEIGHT: float = 1.5  ## so viel Höhenunterschied zum Ziel gilt noch als angekommen
const DIRECTIONS: Array[Vector3i] = [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1),
	Vector3i(1, 0, 1), Vector3i(1, 0, -1), Vector3i(-1, 0, 1), Vector3i(-1, 0, -1)]

static var _frame: int = -1
static var _searches: int = 0

var _is_solid: Callable
var _blocked: Dictionary
var _cache: Dictionary = {}  ## Zelle -> fest? (jede Zelle wird in einer Suche nur einmal nachgeschlagen)
var _stand_cache: Dictionary = {}  ## Zelle -> kann man dort stehen?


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
	return finder._search(start, goal, arrive, max_nodes)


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


func _search(start: Vector3i, goal: AABB, arrive: float, max_nodes: int) -> Array[Vector3i]:
	# In der Luft (Sprung, Kante) zählt die Standfläche darunter.
	var from: Vector3i = start
	for i: int in MAX_DROP:
		if _standable(from):
			break
		from += Vector3i.DOWN
	if not _standable(from):
		return []
	var cost: Dictionary = {from: 0.0}
	var came_from: Dictionary = {}
	var done: Dictionary = {}
	# offene Zellen, sortiert nach −(Weg bisher + geschätzter Rest): die beste steht hinten
	var open_keys := PackedFloat32Array([0.0])
	var open_cells: Array[Vector3i] = [from]
	var best: Vector3i = from
	var best_distance: float = goal_distance(from, goal) - 0.5  # ein Teilweg muss wirklich näher heranführen
	while not open_cells.is_empty() and done.size() < max_nodes:
		var cell: Vector3i = open_cells.pop_back()
		open_keys.remove_at(open_keys.size() - 1)
		if done.has(cell):
			continue
		done[cell] = true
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
				for depth: int in range(1, MAX_DROP + 1):
					if _standable(next + Vector3i.DOWN * depth):
						drop = depth
						break
				if drop == 0:
					continue  # zu tief
				next += Vector3i.DOWN * drop
				step_cost = 1.0 + 0.2 * drop
			else:
				continue
			var new_cost: float = float(cost[cell]) + step_cost
			if done.has(next) or new_cost >= float(cost.get(next, INF)):
				continue
			cost[next] = new_cost
			came_from[next] = cell
			var key: float = -(new_cost + goal_distance(next, goal) * HEURISTIC_WEIGHT)
			var at: int = open_keys.bsearch(key)
			open_keys.insert(at, key)
			open_cells.insert(at, next)
	var path: Array[Vector3i] = []
	while best != from:
		path.append(best)
		best = came_from[best]
	path.reverse()
	return path
