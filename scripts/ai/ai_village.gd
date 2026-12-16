class_name AiVillage
extends Node
## Das Gegner-Volk: gleiche Regeln wie der Spieler, Werte aus data/ai.json.
## Setzt sein Start-Lager, sobald das Gelände dort geladen ist; die Dorfbewohner daraus arbeiten von selbst.

signal building_placed(building: Building)

const SITE_SEARCH_RADIUS: int = 12  ## so weit um den Wunschort wird nach ebenem Boden gesucht

var village: Village
var center: Vector3  ## Mitte des Dorfes (Bauplatz des Start-Lagers)

var _buildings: Dictionary
var _world: WorldAccess
var _root: Node3D
var _start_id: String
var _start_origin: Vector3i


func setup(ai_village: Village, config: Dictionary, buildings: Dictionary, world: WorldAccess, root: Node3D, player_start: Vector3) -> void:
	village = ai_village
	_buildings = buildings
	_world = world
	_root = root
	_start_id = String(config.get("start_building", "storehouse"))
	var size: Vector3i = Building.size_of(buildings.get(_start_id, {}))
	var wish: Vector2i = start_cell(player_start, float(config.get("distance", 160.0)), float(config.get("direction_degrees", 90.0)))
	_start_origin = flattest_origin(world.generator.get_height, wish, size, SITE_SEARCH_RADIUS)
	center = Vector3(_start_origin) + Vector3(size) / 2.0


## Spalte (x, z) in dieser Entfernung und Himmelsrichtung: 0° = Norden (−z), 90° = Osten (+x).
static func start_cell(from: Vector3, distance: float, degrees: float) -> Vector2i:
	var angle: float = deg_to_rad(degrees)
	return Vector2i(floori(from.x + sin(angle) * distance), floori(from.z - cos(angle) * distance))


## Untere Ecke des ebensten Bauplatzes im Umkreis (kleinster Höhenunterschied unter der Grundfläche, dann der nächste).
## height_at(x, z) liefert die Höhe des obersten Bodenblocks. Das Gebäude steht auf dem höchsten Block darunter.
static func flattest_origin(height_at: Callable, wish: Vector2i, size: Vector3i, radius: int) -> Vector3i:
	var best := Vector3i.ZERO
	var best_score: float = INF
	for dz: int in range(-radius, radius + 1):
		for dx: int in range(-radius, radius + 1):
			var corner := Vector2i(wish.x + dx - floori(size.x / 2.0), wish.y + dz - floori(size.z / 2.0))
			var lowest: int = 1 << 30
			var highest: int = -(1 << 30)
			for x: int in size.x:
				for z: int in size.z:
					var height: int = height_at.call(corner.x + x, corner.y + z)
					lowest = mini(lowest, height)
					highest = maxi(highest, height)
			var score: float = (highest - lowest) * 1000.0 + Vector2(dx, dz).length()
			if score < best_score:
				best_score = score
				best = Vector3i(corner.x, highest + 1, corner.y)
	return best


func _process(_delta: float) -> void:
	var data: Dictionary = _buildings.get(_start_id, {})
	if not BuildMode.site_problem(_start_origin, Building.size_of(data), village, _world).is_empty():
		return  # Gelände lädt noch
	set_process(false)
	# Das Start-Lager steht fertig da und kostet nichts (wie das erste Lager des Spielers, nur ohne Bauzeit).
	var free: Dictionary = data.duplicate()
	free.erase("cost")
	building_placed.emit(BuildMode.place(_start_id, free, _start_origin, village, null, _world, _root, false))
