class_name Finds
extends Node3D
## Etwas zu entdecken: Zur genannten Minute steigt irgendwo Rauch auf. Dort steht ein Lager mit einer Kiste ("finds" in data/world.json).
## Der Platz kommt aus der Zahl der Welt und davon, wo der Spieler wohnt. Die Welt von früher hat keine Zahl und darum keine Funde.

const APART: float = 40.0  ## so weit ist ein Fund von allen Häusern, von den anderen Funden und von der Figur weg, wenn er auftaucht
const REST: float = 10.0  ## Sekunden nach dem Start oder Laden ohne Meldung: Da steht oben links noch, worum es geht
const PAUSE: float = 120.0  ## Sekunden zwischen zwei Meldungen. In einem Spielstand von früher ist oft mehreres zugleich fällig

## Kennung -> {"at" (untere Ecke; fehlt = in dieser Welt ist kein Platz dafür), "open" (die Kiste), "left" (Wache -> wie viele noch leben)}.
## So steht es im Spielstand. Wer hier fehlt, ist noch nicht aufgetaucht.
var state: Dictionary = {}

var _finds: Dictionary
var _size: Vector3i
var _world: WorldAccess
var _land: LandGenerator
var _village: Village
var _player: Player
var _tell: Callable  ## zeigt eine Meldung; false = gerade nicht möglich
var _wait: float = REST  ## Sekunden bis zur nächsten Meldung
var _due: String = ""  ## dieser Fund sucht seinen Platz …
var _columns: Array[Vector2i] = []  ## … noch in diesen Säulen von 16 × 16 Blöcken
var _rank: int  ## Platz der besten Landschaft bisher in "lands"
var _spot: Variant  ## die untere Ecke dort (Vector3i); null = noch keine


func setup(config: Dictionary, world: WorldAccess, village: Village, player: Player, tell: Callable) -> void:
	_finds = config["finds"]
	_size = Building.size_of(config["find_site"])
	_world = world
	_land = world.generator
	_village = village
	_player = player
	_tell = tell


## Einmal je Bild. play_time: so viele Sekunden wurden in dieser Welt schon gespielt.
func tick(delta: float, play_time: float) -> void:
	_wait -= delta
	if _wait <= 0.0 and not _player.untargetable:  # tot, oder die Leistungs-Probe läuft
		_announce(play_time)


## Der nächste fällige Fund sucht sich über ein paar Bilder seinen Platz. Mit der Meldung ist er da.
func _announce(play_time: float) -> void:
	if _due.is_empty():
		for id: String in _finds:
			if not state.has(id) and play_time >= float(_finds[id]["minute"]) * 60.0:
				_begin(id)
				return
	elif not _columns.is_empty():
		_search(_columns.pop_back())
	elif _spot == null:
		state[_due] = {"open": true}
		_due = ""
	elif not _is_free(_spot):
		_begin(_due)  # während er suchte oder wartete, hat dort jemand gebaut
	else:
		var find: Dictionary = _finds[_due]
		var peaceful: bool = _village.enemies.is_empty()
		if _tell.call(find.get("calm_text", find["text"]) if peaceful else find["text"]):
			state[_due] = {"at": _spot, "open": false, "left": {} if peaceful else find.get("guards", {}).duplicate()}
			_due = ""
			_wait = PAUSE


func _begin(id: String) -> void:
	_due = id
	_rank = 1 << 20
	_spot = null
	var home: Vector2 = _home()
	var ring: Array = _finds[id]["distance"]
	var reach: int = ceili(ring[1])
	for x: int in range((floori(home.x) - reach) >> 4, ((floori(home.x) + reach) >> 4) + 1):
		for z: int in range((floori(home.y) - reach) >> 4, ((floori(home.y) + reach) >> 4) + 1):
			var distance: float = home.distance_to(Vector2(x, z) * LandGenerator.PART + Vector2.ONE * LandGenerator.PART / 2.0)
			if distance > ring[0] - LandGenerator.PART and distance < ring[1] + LandGenerator.PART:
				_columns.append(Vector2i(x, z))
	var number: int = _land.seed_of("finds " + id)  # eigener Zufall je Fund: Ein neuer verschiebt keinen anderen
	_columns.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return hash(Vector3i(a.x, a.y, number)) < hash(Vector3i(b.x, b.y, number)))


## Sucht in einer Säule weiter. Alle in einem Bild wären ein Ruckler, denn die Höhen der fernen kennt noch niemand.
func _search(column: Vector2i) -> void:
	var part: LandGenerator.Part = _land.part_at(column.x, column.y)
	var lands: Array = _finds[_due]["lands"]
	for z: int in range(1, LandGenerator.PART - _size.z):
		for x: int in range(1, LandGenerator.PART - _size.x):
			if not _is_level(part, x, z):
				continue
			var corner := Vector3i(column.x * LandGenerator.PART + x, part.heights[z * LandGenerator.PART + x] + 1, column.y * LandGenerator.PART + z)
			var rank: int = lands.find(_land.land_name(corner.x + _size.x / 2, corner.z + _size.z / 2))
			if rank < 0:
				rank = lands.size()  # lieber in einer anderen Landschaft als gar nicht
			if rank < _rank and _is_free(corner):
				_rank = rank
				_spot = corner
				if rank == 0:
					_columns.clear()
					return


## Ist der Boden hier eben und trocken, und kommt man von allen Seiten heran?
func _is_level(part: LandGenerator.Part, from_x: int, from_z: int) -> bool:
	var ground := Rect2i(from_x, from_z, _size.x, _size.z)
	var y: int = part.heights[from_z * LandGenerator.PART + from_x]
	for z: int in range(from_z - 1, ground.end.y + 1):
		for x: int in range(from_x - 1, ground.end.x + 1):
			var i: int = z * LandGenerator.PART + x
			if part.wet[i] == 1 or absi(part.heights[i] - y) > (0 if ground.has_point(Vector2i(x, z)) else 1):
				return false
	return true


## Liegt der Platz mit dieser unteren Ecke im Ring, weit genug weg von allen, frei von Bäumen, und hat dort noch niemand gegraben oder gebaut?
func _is_free(corner: Vector3i) -> bool:
	var middle: Vector2 = _middle(corner)
	var ring: Array = _finds[_due]["distance"]
	var distance: float = middle.distance_to(_home())
	if distance < ring[0] or distance > ring[1] or middle.distance_to(Vector2(_player.position.x, _player.position.z)) < APART:
		return false
	if _land.sites.any(func(site: Vector2i) -> bool: return middle.distance_to(site) < APART):
		return false
	if _village.all_buildings().any(func(building: Building) -> bool: return middle.distance_to(_flat(building.get_aabb().get_center())) < APART):
		return false
	if state.values().any(func(find: Dictionary) -> bool: return find.has("at") and middle.distance_to(_middle(find["at"])) < APART):
		return false
	var ground := Rect2i(corner.x - 1, corner.z - 1, _size.x + 2, _size.z + 2)
	for x: int in range(ground.position.x >> 3, (ground.end.x - 1 >> 3) + 1):
		for z: int in range(ground.position.y >> 3, (ground.end.y - 1 >> 3) + 1):
			var tree: Dictionary = _land.tree_in_cell(x, z)
			if not tree.is_empty() and Rect2i(tree["base"].x, tree["base"].z, 1, 1).grow(tree["reach"]).intersects(ground):
				return false
	return not range(corner.y - 2 >> 4, (corner.y + _size.y >> 4) + 1).any(func(y: int) -> bool:
		return _world.saved_sections.has(Vector3i(corner.x >> 4, y, corner.z >> 4)))


## Von hier aus zählt die Entfernung: vom Hauptlager, davor vom Start.
func _home() -> Vector2:
	return Vector2(_land.sites[0]) if _village.main_building == null else _flat(_village.main_building.get_aabb().get_center())


func _middle(corner: Vector3i) -> Vector2:
	return Vector2(corner.x + _size.x / 2.0, corner.z + _size.z / 2.0)


static func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)
