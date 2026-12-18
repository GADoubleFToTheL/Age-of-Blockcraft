class_name AiVillage
extends Node
## Das Gegner-Volk: gleiche Regeln wie der Spieler, Werte aus data/ai.json.
## Setzt sein Start-Lager, sobald das Gelände dort geladen ist. Danach "denkt" es alle "think_seconds":
## - arbeitet seine Liste "plan" der Reihe nach ab (bauen, forschen, aufsteigen, ausbilden); was dafür fehlt, meldet es
##   dem Planer des Dorfes (needs), die Sammler holen es und bauen die Baustellen von selbst;
## - verteidigt sein Dorf und schickt nach der Schonfrist ("attack") Soldaten los.
## Feste Regeln, nichts Gelerntes. Ohne Hauptlager (besiegt) plant es nicht mehr.

signal building_placed(building: Building)

const SITE_SEARCH_RADIUS: int = 12  ## so weit um den Wunschort wird nach ebenem Boden fürs Start-Lager gesucht
const SITE_STEP: int = 5  ## Raster der Bauplätze ums Hauptlager

var village: Village
var center: Vector3  ## Mitte des Dorfes (Bauplatz des Start-Lagers)

var _buildings: Dictionary
var _units: Dictionary
var _items: Dictionary
var _world: WorldAccess
var _root: Node3D
var _start_id: String
var _start_origin: Vector3i
var _distance: float
var _direction: float
var _plan: Array
var _attack: Dictionary
var _help: Dictionary
var _think_seconds: float
var _build_radius: int
var _started: bool = false
var _think_left: float = 0.0
var _time: float = 0.0  ## Sekunden seit dem Start des Dorfes
var _next_attack: float
var _attack_size: int
var _raid: Array[Villager] = []  ## Soldaten, die gerade angreifen
var _raiding: bool = false


## Liest die Werte aus data/ai.json. units und items sind die Daten aus units.json und items.json.
func configure(ai_village: Village, config: Dictionary, buildings: Dictionary, units: Dictionary, items: Dictionary) -> void:
	village = ai_village
	_buildings = buildings
	_units = units
	_items = items
	_start_id = String(config.get("start_building", "storehouse"))
	_distance = float(config.get("distance", 160.0))
	_direction = float(config.get("direction_degrees", 90.0))
	_plan = config.get("plan", [])
	_attack = config.get("attack", {})
	_help = config.get("help_per_minute", {})
	_think_seconds = float(config.get("think_seconds", 2.0))
	_build_radius = int(config.get("build_radius", 20))
	_next_attack = float(_attack.get("first_after", 1200.0))
	_attack_size = int(_attack.get("size", 3))


## Für den Spielstand: die Uhr des Dorfes und der laufende Angriff (Soldaten als Platz in village.units).
func save_state() -> Dictionary:
	var raid: Array[int] = []
	for soldier: Variant in _raid:
		if Combat.is_alive(soldier):
			raid.append(village.units.find(soldier))
	return {"started": _started, "time": _time, "next_attack": _next_attack, "attack_size": _attack_size,
		"raiding": _raiding, "raid": raid}


## Nach configure() und nachdem Gebäude und Einheiten des Dorfes wieder stehen.
func load_state(state: Dictionary) -> void:
	_started = bool(state.get("started", false))  # sonst stellt es ein zweites Start-Lager hin
	_time = float(state.get("time", 0.0))
	_next_attack = float(state.get("next_attack", _next_attack))
	_attack_size = int(state.get("attack_size", _attack_size))
	_raiding = bool(state.get("raiding", false))
	_raid.clear()
	for index: int in state.get("raid", []):
		# Nur Kämpfer: fehlt nach einer Daten-Änderung eine Einheit, verrutschen die Plätze, und ein Sammler im Trupp
		# würde den Angriff nie enden lassen. Ihr Ziel bekommen sie beim nächsten Denk-Schritt wieder.
		if index >= 0 and index < village.units.size() and (village.units[index] as Villager).can_fight():
			_raid.append(village.units[index] as Villager)


func setup(world: WorldAccess, root: Node3D, player_start: Vector3) -> void:
	_world = world
	_root = root
	var size: Vector3i = Building.size_of(_buildings.get(_start_id, {}))
	_start_origin = flattest_origin(world.generator.get_height, start_cell(player_start, _distance, _direction), size, SITE_SEARCH_RADIUS)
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


## Ist dieser Schritt der Liste erfüllt? state: {"buildings": {id: Anzahl}, "units": {id: Anzahl}, "researched": {id: true}, "age": Nummer}.
## Schritte: {"build": id, "count": n}, {"train": id, "count": n} (count fehlt = 1), {"research": id}, {"advance": Nummer}.
static func step_done(step: Dictionary, state: Dictionary) -> bool:
	if step.has("build"):
		return int(state.get("buildings", {}).get(step["build"], 0)) >= int(step.get("count", 1))
	if step.has("train"):
		return int(state.get("units", {}).get(step["train"], 0)) >= int(step.get("count", 1))
	if step.has("research"):
		return state.get("researched", {}).has(step["research"])
	if step.has("advance"):
		return int(state.get("age", 1)) >= int(step["advance"])
	return true  # unbekannter Schritt: überspringen


## Erster noch nicht erfüllte Schritt der Liste; leer = alles erledigt.
## Fällt später etwas weg (Soldat besiegt, Gebäude zerstört), ist sein Schritt wieder offen und kommt zuerst dran.
static func next_step(plan: Array, state: Dictionary) -> Dictionary:
	for step: Dictionary in plan:
		if not step_done(step, state):
			return step
	return {}


## Was die Sammler holen müssen, damit das Fehlende zusammenkommt: Hergestelltes (z. B. Bronze) wird durch die Zutaten
## seines Rezepts ersetzt ("recipe" in buildings.json), alles andere bleibt. Zutaten, die schon im Vorrat (stock)
## liegen, zählen nicht mit: sonst holten die Sammler weiter Kupfer, obwohl nur noch Zinn fehlt.
static func raw_needs(missing: Dictionary, buildings: Dictionary, stock: Dictionary = {}) -> Dictionary:
	var result: Dictionary = {}
	for item_id: String in missing:
		var recipe: Dictionary = {}
		for building: Dictionary in buildings.values():
			if (building.get("recipe", {}).get("output", {}) as Dictionary).has(item_id):
				recipe = building["recipe"]
				break
		if recipe.is_empty():
			result[item_id] = int(result.get(item_id, 0)) + int(missing[item_id])
			continue
		var rounds: int = ceili(int(missing[item_id]) / float(recipe["output"][item_id]))
		for input_id: String in recipe.get("input", {}):
			var amount: int = rounds * int(recipe["input"][input_id]) - int(stock.get(input_id, 0))
			if amount > 0:
				result[input_id] = int(result.get(input_id, 0)) + amount
	return result


## Geschenkte Rohstoffe ("help_per_minute") für die Zeit von before bis after (Sekunden seit dem Start): ganze Stücke.
static func help_due(per_minute: Dictionary, before: float, after: float) -> Dictionary:
	var result: Dictionary = {}
	for item_id: String in per_minute:
		var rate: float = float(per_minute[item_id]) / 60.0
		var amount: int = floori(rate * after) - floori(rate * before)
		if amount > 0:
			result[item_id] = amount
	return result


## Wunschorte für neue Gebäude: Raster (step) im Umkreis radius um die Dorfmitte, die nächsten zuerst, die Mitte selbst nicht.
static func site_wishes(middle: Vector2i, radius: int, step: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var reach: int = floori(radius / float(step))
	for dz: int in range(-reach, reach + 1):
		for dx: int in range(-reach, reach + 1):
			var offset := Vector2i(dx * step, dz * step)
			if offset != Vector2i.ZERO and offset.length() <= radius:
				result.append(middle + offset)
	result.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da: int = (a - middle).length_squared()
		var db: int = (b - middle).length_squared()
		return da < db or (da == db and (a.x < b.x or (a.x == b.x and a.y < b.y))))
	return result


## Wie viele Soldaten jetzt zum Angriff aufbrechen: wanted, wenn so viele bereitstehen. Kommen gerade keine weiteren
## nach (more_coming = false), ziehen die los, die da sind; sonst wird gewartet (0).
static func raid_size(ready: int, wanted: int, more_coming: bool) -> int:
	if ready >= wanted:
		return wanted
	return 0 if more_coming else ready


## Stand des Dorfes für next_step. Baustellen und Einheiten in Ausbildung zählen schon mit.
func plan_state() -> Dictionary:
	var built: Dictionary = {}
	var units: Dictionary = {}
	for node: Node3D in village.buildings:
		var building := node as Building
		built[building.building_id] = int(built.get(building.building_id, 0)) + 1
		for unit_id: String in building.train_queue:
			units[unit_id] = int(units.get(unit_id, 0)) + 1
	for node: Node3D in village.units:
		var unit_id: String = (node as Villager).unit_id
		units[unit_id] = int(units.get(unit_id, 0)) + 1
	return {"buildings": built, "units": units, "researched": village.research.researched, "age": village.research.age}


func _process(delta: float) -> void:
	if not _started:
		_try_start()
		return
	_time += delta
	_think_left -= delta
	if _think_left > 0.0:
		return
	_think_left = _think_seconds
	think()


## Ein Denk-Schritt: Hilfe gutschreiben, am Plan weiterarbeiten, Soldaten führen.
func think() -> void:
	if village.main_building == null:
		return  # kein Lager mehr: besiegt
	var gifts: Dictionary = help_due(_help, _time - _think_seconds, _time)
	for item_id: String in gifts:
		village.add_stock(item_id, int(gifts[item_id]))
	var step: Dictionary = next_step(_plan, plan_state())
	_work_on(step)
	# Auf Nachschub wartet der Angriff höchstens eine Pause lang; fehlt der Rohstoff länger, ziehen die los, die da sind.
	_command_soldiers(step.has("train") and _time < _next_attack + float(_attack.get("pause", 240.0)))


func _try_start() -> void:
	var data: Dictionary = _buildings.get(_start_id, {})
	if not BuildMode.site_problem(_start_origin, Building.size_of(data), village, _world).is_empty():
		return  # Gelände lädt noch
	_started = true
	# Das Start-Lager steht fertig da und kostet nichts (wie das erste Lager des Spielers, nur ohne Bauzeit).
	var free: Dictionary = data.duplicate()
	free.erase("cost")
	building_placed.emit(BuildMode.place(_start_id, free, _start_origin, village, null, _world, _root, false))


## Führt den Schritt aus, wenn er bezahlbar ist; sonst merkt sich der Planer des Dorfes, was dafür fehlt.
func _work_on(step: Dictionary) -> void:
	var cost: Dictionary = {}
	var done: bool = false
	if step.has("build"):
		var data: Dictionary = _buildings.get(step["build"], {})
		cost = data.get("cost", {})
		done = village.research.building_problem(data).is_empty() and village.missing(cost, null).is_empty() and _build(step["build"])
	elif step.has("research"):
		cost = village.research.get_techs().get(step["research"], {}).get("cost", {})
		done = village.research.research(step["research"], village, null)
	elif step.has("advance"):
		cost = village.research.next_age().get("advance_cost", {})
		done = village.research.advance(village, null)
	elif step.has("train"):
		if village.has_room_for_unit():
			cost = _units.get(step["train"], {}).get("cost", {})
			done = _train(step["train"])
		else:  # kein Platz im Dorf: erst ein Wohnhaus, falls nicht schon eines im Bau ist
			var house: String = _house_id()
			if not house.is_empty() and village.units.size() < village.unit_limit \
					and not village.buildings.any(func(b: Building) -> bool: return b.building_id == house and not b.is_finished()):
				cost = _buildings[house].get("cost", {})
				done = village.missing(cost, null).is_empty() and _build(house)
	if village.planner != null:
		village.planner.needs = {} if done else raw_needs(village.missing(cost, null), _buildings, village.stock)


## Erstes Gebäude, das Platz für Dorfbewohner bringt ("population") und schon gebaut werden darf; "" = keins.
func _house_id() -> String:
	for id: String in _buildings:
		if int(_buildings[id].get("population", 0)) > 0 and village.research.building_problem(_buildings[id]).is_empty():
			return id
	return ""


## Setzt eine Baustelle auf den nächsten freien Platz ums Hauptlager (mit einem Block Abstand zu allem anderen).
## Gebaut wird sie von den freien Sammlern. false, wenn gerade kein Platz frei ist.
func _build(id: String) -> bool:
	if _world == null:
		return false
	var data: Dictionary = _buildings[id]
	var size: Vector3i = Building.size_of(data)
	for wish: Vector2i in site_wishes(Vector2i(floori(center.x), floori(center.z)), _build_radius, SITE_STEP):
		var origin: Vector3i = flattest_origin(_world.generator.get_height, wish, size, 1)
		if not BuildMode.site_problem(origin - Vector3i(1, 0, 1), size + Vector3i(2, 0, 2), village, _world).is_empty():
			continue
		var building: Building = BuildMode.place(id, data, origin, village, null, _world, _root)
		if building != null:
			building_placed.emit(building)
		return building != null
	return false


## Reiht die Einheit im passenden fertigen Gebäude ein ("trained_in"), dem mit der kürzesten Warteschlange.
func _train(unit_id: String) -> bool:
	var best: Building = null
	for node: Node3D in village.buildings:
		var building := node as Building
		if building.train_problem(unit_id, _units, _items, null).is_empty() \
				and (best == null or building.train_queue.size() < best.train_queue.size()):
			best = building
	return best != null and best.train(unit_id, _units, _items, null)


## Verteidigen, Angriff beginnen, laufenden Angriff weiterführen. more_coming: es werden gerade Soldaten ausgebildet.
func _command_soldiers(more_coming: bool) -> void:
	var foes: Array[Node3D] = Combat.targets_of(village.enemies)
	# Ohne Typ: Gefallene sind hier schon gelöscht, und Gelöschtes darf nicht in einen Parameter mit Typ.
	_raid = _raid.filter(func(soldier: Variant) -> bool: return Combat.is_alive(soldier))
	var home: Array[Villager] = []  # Soldaten im Dorf, die gerade nicht kämpfen
	for node: Node3D in village.units:
		var soldier := node as Villager
		if soldier.can_fight() and not soldier in _raid and not soldier.is_attacking():
			home.append(soldier)
	# Verteidigung: Feinde (Einheiten, Figur) nahe der Dorfmitte greifen alle freien Soldaten an.
	var intruder: Node3D = Combat.nearest(Combat.targets_of(village.enemies, false), center, float(_attack.get("defend_radius", 30.0)))
	if intruder != null:
		for soldier: Villager in home:
			soldier.order_attack(intruder)
		home.clear()
	for soldier: Villager in home:  # wer einem Eindringling weit nachgelaufen ist, kommt zurück
		if soldier.is_idle() and soldier.global_position.distance_to(center) > float(_attack.get("defend_radius", 30.0)):
			soldier.order_move(center)
	# Laufender Angriff: wer sein Ziel besiegt hat, bekommt das nächste; unterwegs geht vor, was in Sichtweite kommt.
	for soldier: Villager in _raid:
		var near: Node3D = Combat.nearest(foes, soldier.global_position, soldier.sight())
		var target: Node3D = near if near != null else Combat.nearest(foes, soldier.global_position, INF)
		if target != null and (soldier.foe() == null or (near != null and near != soldier.foe() \
				and Combat.distance_to_box(soldier.global_position, Combat.box_of(soldier.foe())) > soldier.sight())):
			soldier.order_attack(target)
	if foes.is_empty():  # nichts mehr anzugreifen: zurück ins Dorf
		for soldier: Villager in _raid:
			soldier.order_move(center)
		_raid.clear()
	if not _raid.is_empty():
		return
	if _raiding:  # Angriff vorbei: Pause, der nächste wird größer
		_raiding = false
		_next_attack = _time + float(_attack.get("pause", 240.0))
		_attack_size += int(_attack.get("growth", 2))
	var size: int = raid_size(home.size(), _attack_size, more_coming or village.queued_units() > 0)
	if _time < _next_attack or size <= 0 or foes.is_empty():
		return
	# Angriff: zuerst das nächste Gebäude des Gegners (von der eigenen Dorfmitte aus), sonst was es gibt.
	# shortcut: liegt das Ziel in nicht geladenem Gelände (Figur ohne Lager weit weg), warten die Soldaten am Rand;
	# bei Bedarf einen Welt-Anker mit dem Trupp mitführen.
	var buildings: Array[Node3D] = []
	for other: Village in village.enemies:
		buildings.append_array(other.buildings)
	var first: Node3D = Combat.nearest(buildings if not buildings.is_empty() else foes, center, INF)
	if first == null:
		return
	_raid = home.slice(0, size)
	_raiding = true
	for soldier: Villager in _raid:
		soldier.order_attack(first)
