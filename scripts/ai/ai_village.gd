class_name AiVillage
extends Node
## Das Gegner-Volk: gleiche Regeln wie der Spieler, Werte aus data/ai.json.
## Setzt sein Start-Lager, sobald das Gelände dort geladen ist. Danach "denkt" es alle "think_seconds":
## - arbeitet seine Liste "plan" der Reihe nach ab (bauen, forschen, aufsteigen, ausbilden); was dafür fehlt, meldet es
##   dem Planer des Dorfes (needs), die Sammler holen es und bauen die Baustellen von selbst. Solange etwas fehlt,
##   macht es mit dem nächsten Schritt weiter, der ohne das Zurückgelegte bezahlbar ist;
## - verteidigt sein Dorf und schickt nach der Schonfrist ("attack") Soldaten los;
## - schaltet sein Großes Portal ein, sobald es steht, und zieht mit allen los, wenn das des Spielers läuft (_storm);
## - hat wie der Spieler jemanden, der nach einer Niederlage wieder am Lager steht: den Anführer ("leader"). Er kämpft nur
##   daheim und holt Holz, solange kein Sammler lebt.
## Feste Regeln, nichts Gelerntes. Ohne Hauptlager (besiegt) plant es nicht mehr.

signal building_placed(building: Building)
signal leader_due(unit_id: String)  ## der Anführer soll ans Hauptlager: beim Start des Dorfes und einige Zeit nach jeder Niederlage
signal raid_over  ## ein Angriff ist vorbei: Alle Angreifer sind gefallen oder umgekehrt

const SITE_SEARCH_RADIUS: int = 12  ## so weit um den Wunschort wird nach ebenem Boden fürs Start-Lager gesucht
const SITE_STEP: int = 5  ## Raster der Bauplätze ums Hauptlager
const POST_RADIUS: float = 4.0  ## so nah an der Dorfmitte steht der Anführer, wenn nichts los ist: Von außerhalb seines Schutzkreises (34) trifft ihn dort kein Bogen (30)
const FOLLOW_UP: int = 3  ## in Gruppen ab so vielen ziehen neue Soldaten dem Sturm auf ein Portal nach
const RAID_PAUSES: float = 3.0  ## so viele Pausen ("pause" bei "attack") dauert ein Angriff höchstens
const AWAY: float = 64.0  ## ab so weit von der Dorfmitte hält ein Soldat sein Gelände selbst geladen: Das des Dorfes endet bei 96 ("village_view_distance")
const LET_GO: float = 1.5  ## so viele Umkreise ("defend_radius") von der Dorfmitte weg lassen die Wachen einen Eindringling laufen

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
var _next_attack: float  ## frühestens dann der nächste Angriff; während eines Angriffs: dann endet er spätestens
var _attack_size: int
var _raiding: bool = false  ## Soldaten sind losgezogen (village.raid)
var _storming: bool = false  ## alle Soldaten ziehen gegen das Portal des Spielers (_storm)
var _leader: Dictionary  ## {"unit": id, "return_seconds": n}; leer = kein Anführer
var _leader_left: float = 0.0  ## Sekunden, bis er (wieder) da ist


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
	if Program.demo:  # was es hier nie gibt, bliebe offen: Das Dorf legte dafür alles zurück (_work_on) und baute nichts mehr
		_plan = _plan.filter(func(step: Dictionary) -> bool: return not village.research.is_full_only(_age_of(step)))
	_attack = config.get("attack", {})
	_help = config.get("help_per_minute", {})
	_leader = config.get("leader", {})
	_think_seconds = float(config.get("think_seconds", 2.0))
	_build_radius = int(config.get("build_radius", 20))
	village.tree_radius = roundi(config.get("tree_radius", village.tree_radius))
	_next_attack = float(_attack.get("first_after", 1200.0))
	_attack_size = roundi(_attack.get("size", 3))


## Anderer Schwierigkeitsgrad mitten im Spiel (config: ai.json mit den neuen Faktoren). Vor dem ersten Angriff gilt alles wie
## von Anfang an gewählt; danach rechnen sich Trupp und Wartezeit um. Soldaten und Gebäude, die es schon gibt, bleiben.
func change_difficulty(config: Dictionary) -> void:
	var old: Dictionary = _attack
	var size: int = _attack_size
	var next: float = _next_attack
	configure(village, config, _buildings, _units, _items)
	if _raiding or size > roundi(old["size"]):
		_attack_size = roundi(size * float(_attack["size"]) / float(old["size"]))
		_next_attack = next if _raiding else next + float(_attack["pause"]) - float(old["pause"])


## Für den Spielstand: die Uhr des Dorfes und der laufende Angriff (Soldaten als Platz in village.units).
func save_state() -> Dictionary:
	var raid: Array[int] = []
	for soldier: Variant in village.raid:
		if Combat.is_alive(soldier):
			raid.append(village.units.find(soldier))
	return {"started": _started, "time": _time, "next_attack": _next_attack, "attack_size": _attack_size,
		"raiding": _raiding, "raid": raid, "leader_left": _leader_left}


## Nach configure() und nachdem Gebäude und Einheiten des Dorfes wieder stehen.
func load_state(state: Dictionary) -> void:
	_started = bool(state.get("started", false))  # sonst stellt es ein zweites Start-Lager hin
	_time = float(state.get("time", 0.0))
	_next_attack = float(state.get("next_attack", _next_attack))
	_attack_size = int(state.get("attack_size", _attack_size))
	_raiding = bool(state.get("raiding", false))
	_leader_left = float(state.get("leader_left", 0.0))  # Stand von früher, noch ohne ihn: gleich da
	if _raiding and _next_attack < _time:  # Stand von früher, noch ohne spätestes Ende: sonst bräche der Angriff gleich ab
		_next_attack = _raid_end()
	village.raid.clear()
	for index: int in state.get("raid", []):
		# Nur Kämpfer: fehlt nach einer Daten-Änderung eine Einheit, verrutschen die Plätze, und ein Sammler im Trupp
		# würde den Angriff nie enden lassen. Ihr Ziel bekommen sie beim nächsten Denk-Schritt wieder.
		if index >= 0 and index < village.units.size() and (village.units[index] as Villager).can_fight():
			village.raid.append(village.units[index])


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


## Ist dieser Schritt der Liste erfüllt? state: {"buildings": {id: Anzahl}, "units": {id: Anzahl}, "researched": {id: true},
## "age": Nummer, "time": Sekunden seit dem Start}.
## Schritte: {"build": id, "count": n}, {"train": id, "count": n} (count fehlt = 1), {"research": id}, {"advance": Nummer}.
## Mit "after" (Sekunden) ist ein Schritt vorher noch nicht dran, das Dorf spart auch noch nicht dafür.
static func step_done(step: Dictionary, state: Dictionary) -> bool:
	if float(state.get("time", INF)) < float(step.get("after", 0.0)):
		return true
	if step.has("build"):
		return int(state.get("buildings", {}).get(step["build"], 0)) >= int(step.get("count", 1))
	if step.has("train"):
		return int(state.get("units", {}).get(step["train"], 0)) >= roundi(step.get("count", 1))
	if step.has("research"):
		return state.get("researched", {}).has(step["research"])
	if step.has("advance"):
		return int(state.get("age", 1)) >= int(step["advance"])
	return true  # unbekannter Schritt: überspringen


## Noch nicht erfüllte Schritte der Liste, der Reihe nach; leer = alles erledigt.
## Fällt später etwas weg (Soldat besiegt, Gebäude zerstört), ist sein Schritt wieder offen und kommt zuerst dran.
static func open_steps(plan: Array, state: Dictionary) -> Array:
	return plan.filter(func(step: Dictionary) -> bool: return not step_done(step, state))


## Reicht der Vorrat für cost, wenn reserved liegen bleibt? Nur was cost selbst braucht, zählt.
static func affordable(cost: Dictionary, reserved: Dictionary, stock: Dictionary) -> bool:
	return cost.keys().all(func(item_id: String) -> bool:
		return int(stock.get(item_id, 0)) - int(reserved.get(item_id, 0)) >= int(cost[item_id]))


## Was die Sammler holen müssen, damit das Fehlende zusammenkommt: Hergestelltes (Bronze, Mana) wird durch die Zutaten
## seines Rezepts ersetzt ("recipe" oder "convert" in buildings.json), alles andere bleibt. Zutaten, die schon im Vorrat (stock)
## liegen, zählen nicht mit: sonst holten die Sammler weiter Kupfer, obwohl nur noch Zinn fehlt.
## Was ein Markt eintauscht ("keep"), gilt nicht als hergestellt: Holz holt man im Wald.
static func raw_needs(missing: Dictionary, buildings: Dictionary, stock: Dictionary = {}) -> Dictionary:
	var result: Dictionary = {}
	for item_id: String in missing:
		var recipe: Dictionary = {}
		for building: Dictionary in buildings.values():
			var work: Dictionary = building.get("recipe", building.get("convert", {}))
			if not work.has("keep") and (work.get("output", {}) as Dictionary).has(item_id):
				recipe = work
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


## Stand des Dorfes für open_steps. Baustellen und Einheiten in Ausbildung zählen schon mit.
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
	return {"buildings": built, "units": units, "researched": village.research.researched, "age": village.research.age, "time": _time}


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
		_turn_back()  # kein Lager mehr: besiegt
		_dismiss_leader()
		return
	var gifts: Dictionary = help_due(_help, _time - _think_seconds, _time)
	for item_id: String in gifts:
		village.add_stock(item_id, int(gifts[item_id]))
	var gatherers: int = village.units.filter(func(unit: Villager) -> bool: return not unit.can_fight()).size()
	_forgo_surplus(gatherers)
	var alone: bool = not _leader.is_empty() and gatherers == 0
	var state: Dictionary = plan_state()
	var open: Array = open_steps(_plan, state)
	# Kein Sammler mehr, also ein neues Lager: Das bringt wieder welche, auch wenn keine Hütte steht.
	var starts_over: bool = alone and village.has_room_for_unit() \
		and not village.buildings.any(func(b: Building) -> bool: return b.building_id == _start_id and not b.is_finished())
	if starts_over:
		open.push_front({"build": _start_id})
	# Auf Nachschub wartet der Angriff höchstens eine Pause lang; fehlt der Rohstoff länger, ziehen die los, die da sind. Auf Sammler
	# wartet er nie.
	var more_coming: bool = not open.is_empty() and (open[0] as Dictionary).has("train") \
		and _time < _next_attack + float(_attack.get("pause", 240.0))
	var lost: String = _lost_gatherer(state["units"])
	if not lost.is_empty():
		open.insert(int(starts_over), {"train": lost})
	_work_on(open)
	_command_soldiers(more_coming)
	_lead(alone)


## Fehlt jemand von denen, die seine fertigen Lager mitgebracht haben? Den bildet die Hütte nach. "" = alle da, oder es steht noch keine
## Hütte: Sonst läge Holz für jemanden bereit, den niemand ausbilden kann. present: Einheiten-id -> Zahl
## (wird dabei verbraucht), Ausbildung zählt mit.
func _lost_gatherer(present: Dictionary) -> String:
	for building: Building in village.buildings:
		var brought: Array = building.data.get("spawns", []) if building.is_finished() else []
		for spawn: Dictionary in brought.slice(0, brought.size() - building.waiting):  # wer noch auf einen Platz wartet, kommt ja
			var id: String = spawn["unit"]
			present[id] = int(present.get(id, 0)) - 1
			if present[id] < 0 and village.buildings.any(func(b: Building) -> bool:
					return b.is_finished() and b.building_id == _units.get(id, {}).get("trained_in", "")):
				return id
	return ""


## Ein neu gebautes Lager bringt wieder Sammler, auch wenn die alten noch leben. Hat er für jedes Lager schon genug, wartet
## keiner auf Platz: Sonst nähmen die Überzähligen mit der Zeit seinen Soldaten alle Plätze weg.
func _forgo_surplus(gatherers: int) -> void:
	var enough: int = 0
	for building: Building in village.buildings:
		enough += (building.data.get("spawns", []) as Array).size()
	if gatherers >= enough:
		for building: Building in village.buildings:
			building.waiting = 0


## Der Anführer: kommt er wieder, und was tut er? alone: Es lebt kein Sammler mehr.
func _lead(alone: bool) -> void:
	if _leader.is_empty():
		return
	if not Combat.is_alive(village.leader):
		_leader_left -= _think_seconds
		if _leader_left > 0.0:
			return
		_leader_left = float(_leader.get("return_seconds", 30.0))  # läuft erst nach seiner nächsten Niederlage
		leader_due.emit(String(_leader.get("unit", "")))
	var leader := village.leader as Villager
	if leader == null:
		return
	var foes: Array[Node3D] = Combat.around(Combat.targets_of(village.enemies, false), center, village.tree_radius)  # weiter läuft er keinem nach
	var foe: Node3D = Combat.nearest(Combat.around(foes, center, float(_attack.get("defend_radius", 30.0))), leader.global_position, INF)
	if foe == null:
		foe = Combat.nearest(foes, leader.global_position, leader.sight())  # beim Holzholen weiter draußen
	if foe != null:
		if leader.foe() != foe:  # jedes Mal der Nächste: sonst bände ihn ein Gebäude oder jemand, der wegläuft
			leader.order_attack(foe)
	elif alone:
		if leader.is_ordered():
			leader.release()  # Holz holen, Baustellen bauen
	elif not leader.foe() is Building and (leader.is_attacking() or not leader.is_ordered() \
			or (leader.is_idle() and leader.global_position.distance_to(center) > POST_RADIUS)):
		leader.order_move(center)


## So viele Sekunden nach seiner Niederlage steht der Anführer wieder da; 0 = gar nicht mehr (kein Lager oder Spiel gewonnen).
func leader_returns_in() -> int:
	return 0 if village.main_building == null or not is_processing() else roundi(_leader_left)


func _try_start() -> void:
	var data: Dictionary = _buildings.get(_start_id, {})
	if not BuildMode.site_problem(_start_origin, Building.size_of(data), village, _world).is_empty():
		return  # Gelände lädt noch
	_started = true
	# Das Start-Lager steht fertig da und kostet nichts (wie das erste Lager des Spielers, nur ohne Bauzeit).
	var free: Dictionary = data.duplicate()
	free.erase("cost")
	var building: Building = BuildMode.place(_start_id, free, _start_origin, village, null, _world, _root, false)
	building.data = data  # sonst reparierte er es umsonst
	building_placed.emit(building)


## Führt den ersten Schritt aus, der gerade geht. Was die Schritte davor kosten, bleibt für sie liegen, auch Forschungspunkte: So hält ein
## fehlender Rohstoff nicht das ganze Dorf auf, und Späteres nimmt Früherem nichts weg.
## Der Planer des Dorfes merkt sich, was für den ersten fehlt, dem etwas fehlt: das holen die Sammler zuerst.
func _work_on(open: Array) -> void:
	var needs: Dictionary = {}
	var reserved: Dictionary = {}
	var points: float = village.research.points
	for open_step: Dictionary in open:
		var step: Dictionary = _with_room(open_step)
		var cost: Dictionary = _cost_of(step)
		var price: float = village.research.get_techs().get(step.get("research", ""), {}).get("points", 0.0)
		_convert_missing(cost, reserved)
		if needs.is_empty():
			needs = raw_needs(village.missing(cost, null), _buildings, village.stock)
		if price <= points and affordable(cost, reserved, village.stock) and _do(step):
			break
		points = maxf(0.0, points - price)
		for item_id: String in cost:
			reserved[item_id] = int(reserved.get(item_id, 0)) + int(cost[item_id])
	if village.planner != null:
		village.planner.needs = needs


## Ausbilden oder ein Turm mit Wächter, aber kein Platz im Dorf: erst ein Wohnhaus, falls nicht schon eines im Bau ist
## ({} = gerade nichts zu tun).
func _with_room(step: Dictionary) -> Dictionary:
	var places: int = 1 if step.has("train") else -int(_buildings.get(step.get("build", ""), {}).get("population", 0))
	if places <= 0 or village.has_room_for_unit(places):
		return step
	var house: String = _house_id()
	if house.is_empty() or village.head_count() >= village.unit_limit \
			or village.buildings.any(func(b: Building) -> bool: return b.building_id == house and not b.is_finished()):
		return {}
	return {"build": house}


## Das Zeitalter, das dieser Schritt braucht.
func _age_of(step: Dictionary) -> int:
	var techs: Dictionary = village.research.get_techs()
	var what: Dictionary = _buildings.get(step.get("build", ""), _units.get(step.get("train", ""), techs.get(step.get("research", ""), {})))
	return int(step.get("advance", what.get("age", 1)))


func _cost_of(step: Dictionary) -> Dictionary:
	if step.has("build"):
		return _buildings.get(step["build"], {}).get("cost", {})
	if step.has("research"):
		return village.research.get_techs().get(step["research"], {}).get("cost", {})
	if step.has("advance"):
		return village.research.age_data(int(step["advance"])).get("advance_cost", {})
	return _units.get(step.get("train", ""), {}).get("cost", {})


## Bezahlt und beginnt den Schritt; false, wenn er noch nicht erlaubt ist oder kein Platz dafür da ist.
func _do(step: Dictionary) -> bool:
	if step.has("build"):
		var data: Dictionary = _buildings.get(step["build"], {})
		return village.research.building_problem(data).is_empty() and BuildMode.limit_problem(step["build"], data, village).is_empty() \
			and _build(step["build"])
	if step.has("research"):
		return village.research.research(step["research"], village, null)
	if step.has("advance"):
		return int(step["advance"]) == village.research.age + 1 and village.research.advance(village, null)
	return step.has("train") and _train(step["train"])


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
	village.raid = village.raid.filter(func(soldier: Variant) -> bool: return Combat.is_alive(soldier))
	var defend_radius: float = float(_attack.get("defend_radius", 30.0))
	var portal: Building = _storm()
	var home: Array[Villager] = []  # Soldaten im Dorf, die gerade nicht kämpfen
	for node: Node3D in village.units:
		var soldier := node as Villager
		if not soldier.can_fight():
			continue
		_take_ground_along(soldier)
		if soldier in village.raid:
			continue
		if not soldier.is_attacking():
			home.append(soldier)
		elif soldier.is_chasing() and soldier.global_position.distance_to(center) > LET_GO * defend_radius:
			soldier.order_return(center)  # sonst lockte man alle Wachen vom Dorf weg, bis vor die eigenen Türme
	# Verteidigung: Feinde (Einheiten, Figur) nahe der Dorfmitte greifen alle freien Soldaten an.
	var intruder: Node3D = Combat.nearest(Combat.targets_of(village.enemies, false), center, defend_radius)
	if intruder != null:
		for soldier: Villager in home:
			soldier.order_attack(intruder)
		home.clear()
	for soldier: Villager in home:  # wer einem Eindringling weit nachgelaufen ist, kommt zurück
		if _is_astray(soldier):
			soldier.order_return(center)
	# Laufender Angriff: wer sein Ziel besiegt hat, bekommt das nächste; unterwegs geht vor, was in Sichtweite kommt.
	var in_way: Array[Node3D] = foes if portal == null else foes.filter(func(foe: Node3D) -> bool:  # im Sturm hält nur auf, wer kämpft
		return not foe is Building and (not foe is Villager or (foe as Villager).can_fight()))
	for soldier: Villager in village.raid:
		var near: Node3D = Combat.nearest(in_way, soldier.global_position, soldier.sight())
		var target: Node3D = near if near != null else portal if portal != null else Combat.nearest(foes, soldier.global_position, INF)
		if target != null and (soldier.foe() == null or ((near != null or portal != null) and target != soldier.foe() \
				and Combat.distance_to_box(soldier.global_position, Combat.box_of(soldier.foe())) > soldier.sight())):
			soldier.order_attack(target)
		# Wer auf ein Haus losgeht, nimmt sich zuerst den Turm vor, der ihn erreicht: Sonst schösse einer allein den ganzen Trupp nieder.
		if soldier.foe() is Building and not (soldier.foe() as Building).covers(soldier):
			var tower: Node3D = Combat.nearest(foes.filter(func(foe: Node3D) -> bool:
				return foe is Building and (foe as Building).covers(soldier)), soldier.global_position, INF)
			if tower != null:
				soldier.order_attack(tower)
	if foes.is_empty() or _time > _next_attack:  # nichts mehr anzugreifen oder Zeit um
		_turn_back()
	if not village.raid.is_empty() or portal != null:  # der Sturm ist erst vorbei, wenn das Portal nicht mehr läuft
		return
	if _raiding:  # Angriff vorbei: Pause, der nächste wird größer
		_raiding = false
		_next_attack = _time + float(_attack.get("pause", 240.0))
		_attack_size += roundi(_attack.get("growth", 2))
		raid_over.emit()
	more_coming = more_coming or village.buildings.any(func(b: Building) -> bool:
		return b.train_queue.any(func(id: String) -> bool: return float(_units.get(id, {}).get("damage", 0.0)) > 0.0))
	var size: int = raid_size(home.size() - int(_attack.get("guard", 0)), _attack_size, more_coming)
	if _time < _next_attack or size <= 0 or foes.is_empty():
		return
	# Angriff: zuerst das nächste Gebäude des Gegners (von der eigenen Dorfmitte aus), sonst was es gibt.
	var buildings: Array[Node3D] = []
	for other: Village in village.enemies:
		buildings.append_array(other.buildings)
	var first: Node3D = Combat.nearest(buildings if not buildings.is_empty() else foes, center, INF)
	if first == null:
		return
	# Vorn stehen die Ältesten. Zögen immer sie los, hielte die beste neue Waffe erst einmal daheim Wache.
	var newest: bool = village.research.age >= int(_attack.get("newest_from_age", 99))
	village.raid.assign(home.slice(-size) if newest else home.slice(0, size))
	_raiding = true
	_next_attack = _raid_end()
	for soldier: Villager in village.raid:
		soldier.order_attack(first)


## Wer sein Dorf weit hinter sich lässt, nimmt ein Stück geladenes Gelände mit (nur Kollision). Sonst bliebe er am Rand stehen, wo weder ein
## Hauptlager noch die Figur das Gelände hält, auch auf dem Heimweg.
func _take_ground_along(soldier: Node3D) -> void:
	if soldier.has_node(^"Ground") or soldier.global_position.distance_to(center) < AWAY:
		return
	var anchor := VoxelViewer.new()
	anchor.name = "Ground"
	anchor.view_distance = 48
	anchor.view_distance_vertical_ratio = 2.0  # so hoch und tief wie ein Dorf: siehe WorldAccess._is_held
	anchor.requires_visuals = false
	soldier.add_child(anchor)


## Das Spiel ist gegen dieses Volk gewonnen: Es plant nicht mehr, wer gerade angreift, kehrt um, und sein Portal erlischt.
func give_up() -> void:
	set_process(false)
	_turn_back()
	_dismiss_leader()
	for building: Building in village.buildings:
		if building.portal != null:
			building.portal.stop()


## Ohne Lager und nach dem Sieg hielte den Anführer nichts mehr im Dorf: Er ist weg, statt der Figur bis nach Hause nachzulaufen.
func _dismiss_leader() -> void:
	if village.leader != null:
		village.leader.queue_free()
		village.leader = null


## Die Angreifer gehen zurück ins Dorf; damit endet auch die Warnung vor ihnen. Wer nur noch in der Ferne steht, geht mit:
## Nach dem Laden weiß keiner mehr, dass er schon auf dem Heimweg war.
func _turn_back() -> void:
	for node: Node3D in village.people():
		var soldier := node as Villager
		if soldier in village.raid or (soldier.can_fight() and _is_astray(soldier)):
			soldier.order_return(center)
	village.raid.clear()


## Steht er untätig fern vom Dorf?
func _is_astray(soldier: Villager) -> bool:
	return soldier.is_idle() and soldier.global_position.distance_to(center) > float(_attack.get("defend_radius", 30.0))


## Spätestes Ende eines Angriffs, der jetzt läuft: Kommt einer unterwegs nicht weiter, darf das nicht alle weiteren aufhalten.
func _raid_end() -> float:
	return _time + RAID_PAUSES * float(_attack.get("pause", 240.0))


## Fehlt für cost etwas, das ein fertiges Haus auf Knopfdruck umwandelt (Mana aus Kristall), drückt er ihn, wie der Spieler auch. Was für
## Früheres zurückliegt (reserved), bleibt liegen.
func _convert_missing(cost: Dictionary, reserved: Dictionary) -> void:
	for building: Building in village.buildings:
		var recipe: Dictionary = building.data.get("convert", {})
		for item_id: String in recipe.get("output", {}):
			var times: int = ceili((int(cost.get(item_id, 0)) + int(reserved.get(item_id, 0)) - village.get_stock(item_id)) / float(recipe["output"][item_id]))
			for input_id: String in recipe["input"]:
				times = mini(times, floori((village.get_stock(input_id) - int(reserved.get(input_id, 0))) / float(recipe["input"][input_id])))
			if cost.has(item_id) and times > 0:
				building.convert_items(times, village, null)


## Läuft ein Portal, gilt nur das. Sein eigenes schaltet er ein, sobald es steht, und dann bleiben alle daheim. Gegen das des Spielers zieht
## sofort jeder los, auch die Wache, und neue Soldaten in Gruppen. Laufen beide, zählt das, welches zuerst fertig wäre.
## Gibt das Portal zurück, gegen das es geht; null = keins.
func _storm() -> Building:
	for building: Building in village.buildings:
		if building.portal != null:
			building.portal.start()
	var own: Portal = Portal.running(village)
	var theirs: Portal = null if village.enemies.is_empty() else Portal.running(village.enemies[0])
	if own != null and (theirs == null or own.left <= theirs.left):
		theirs = null
		_next_attack = maxf(_next_attack, _time + 2.0 * _think_seconds)
	if theirs == null:
		if _storming or own != null and _raiding:
			_turn_back()
		_storming = false
		return null
	var fresh: Array = village.units.filter(func(unit: Villager) -> bool: return unit.can_fight() and not unit in village.raid)
	if not _storming or fresh.size() >= FOLLOW_UP:
		village.raid.append_array(fresh)
		for soldier: Villager in (fresh if _storming else village.raid):
			soldier.order_attack(theirs.building)
	_storming = true
	if not village.raid.is_empty():
		_raiding = true
		_next_attack = _raid_end()
	return theirs.building
