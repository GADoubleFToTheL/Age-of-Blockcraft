class_name Villager
extends Unit
## Dorfbewohner: sucht sich Arbeit, läuft hin, baut ab, bringt alles zum Lager, fängt von vorn an.
## Aufgaben (method in units.json): "trees" = Bäume fällen, "quarry" = Treppe in den Boden graben (Stein).
## Oberste der drei Schichten Walker, Unit und Villager. Auch ein Soldat ist im Spiel ein Villager, nur ohne Aufgaben ("jobs").
## Ohne Befehl entscheidet ein Sammler selbst (WorkPlanner, Werte aus data/work.json): welcher Rohstoff dem Dorf am meisten
## fehlt, wo er dicht unter der Oberfläche liegt (sonst Treppe), welche Baustelle Hilfe braucht. Ein Befehl gilt, bis release().
## Nachts holt er ohne Befehl nur, was nahe am Lager liegt, solange es dort etwas gibt (Village.night_reach).

const TREE_SEARCH_RADIUS: int = 48
const WAIT_SECONDS: float = 2.0
const QUARRY_MAX_STEPS: int = 10  ## danach eine neue Treppe (für tiefer liegende Rohstoffe mehr, siehe WorkPlanner.stair_steps)
const QUARRY_TRIES: int = 3  ## so oft versucht er eine Treppe erneut, bevor er sie aufgibt
const FRESH: float = 0.75  ## so viel vom Gestein rund um eine neue Treppe muss noch da sein, sonst hat dort schon jemand nach Erz gesucht

var _target: Vector3i  ## Block, den er abbauen will
var _ignored: Dictionary = {}  ## Bäume, bei denen er nicht weiterkam
## Vorkommen (Zelle des Rohstoffs, nicht der Deckschicht), an die er nicht herankam oder über denen Gesperrtes liegt.
## shortcut: bleibt für diesen Sammler gesperrt, auch wenn das Erz darüber später erlaubt wird; bei Bedarf nach einer Forschung leeren.
var _bad_deposits: Dictionary = {}
var _deposit_cell: Vector3i  ## Vorkommen, zu dem _target gehört (_target kann die Deckschicht darüber sein)
var _quarry_origin: Vector3i  ## erster freier Block über dem Boden am Treppenanfang
var _quarry_direction: Vector3i
var _quarry_step: int = 0  ## 0 = noch keine Treppe angelegt
var _quarry_fails: int = 0
var _wanted_item: String = ""  ## Rohstoff, den er sich selbst ausgesucht hat
var _stair_steps: int = QUARRY_MAX_STEPS  ## so tief gräbt er die Treppe für diesen Rohstoff
var _tunnel_steps: int = 0  ## so weit gräbt er an ihrem Fuß waagrecht weiter ("tunnel_steps" in work.json)
var _other_quarry: Array = [Vector3i.ZERO, Vector3i.ZERO, 0]  ## seine zweite Grabung (Anfang, Richtung, Stufe), siehe _dig_tunnel
var _target_is_deposit: bool = false  ## das Ziel ist ein gefundenes Vorkommen, kein Baum und keine Treppenstufe


func wanted_item() -> String:
	return _wanted_item


## Befehl aufheben (Taste X): Der Sammler entscheidet wieder selbst. Soldaten ändert das nicht.
func release() -> void:
	_ordered = false
	if get_jobs().is_empty():
		return
	_has_work_center = false
	_quarry_step = 0  # nicht an der befohlenen Treppe weitergraben
	_after_flee = State.FIND  # wird er mitten in der Flucht freigegeben, arbeitet er danach wieder
	if _state != State.FLEE:
		_state = State.FIND


func _take_order() -> void:
	super()
	_wanted_item = ""


## Arbeit an dieser Stelle: Baum fällen bzw. Treppe genau hier beginnen; danach weiter rund um diese Stelle.
## false, wenn hier kein Steinbruch angelegt werden darf (z. B. unter einem Gebäude).
func order_work(job_id: String, cell: Vector3i) -> bool:
	var method: String = String(_data.get("jobs", {}).get(job_id, {}).get("method", ""))
	if method == "quarry":
		var direction: Vector3i = axis_direction(global_position, Vector3(cell))
		var origin: Vector3i = cell + Vector3i.UP - direction  # so liegt der Boden von Stufe 1 genau auf dem geklickten Block
		if _quarry_blocked(origin, direction):
			return false
		_dig_tunnel(0)
		_quarry_origin = origin
		_quarry_direction = direction
		_quarry_step = 1
		_quarry_fails = 0
	_take_order()
	_stair_steps = QUARRY_MAX_STEPS
	set_job(job_id)
	_work_center = Vector3(cell)
	_has_work_center = true
	_ignored.clear()
	_state = State.FIND  # Getragenes behält er und liefert es wie gewohnt ab
	return true


## Erster Auftrag, zu dem dieser Block gehört ("blocks" in units.json), sonst "".
static func job_for_block(jobs: Dictionary, block_name: String) -> String:
	for job_id: String in jobs:
		if block_name in (jobs[job_id].get("blocks", []) as Array):
			return job_id
	return ""


## Waagrechte Hauptrichtung von from nach to (nur x oder z); bei gleicher Stelle +x.
static func axis_direction(from: Vector3, to: Vector3) -> Vector3i:
	var d: Vector3 = to - from
	if is_zero_approx(d.x) and is_zero_approx(d.z):
		return Vector3i(1, 0, 0)
	if absf(d.x) >= absf(d.z):
		return Vector3i(int(signf(d.x)), 0, 0)
	return Vector3i(0, 0, int(signf(d.z)))


## Blöcke, die für Treppenstufe step (ab 1) frei werden: eine Spalte weiter, eine Lage tiefer, 3 Blöcke hoch.
## Reihenfolge von oben nach unten, so wie man sich hinunterarbeitet. Nach stairs Stufen geht es waagrecht weiter: ein Stollen.
static func quarry_step_blocks(origin: Vector3i, direction: Vector3i, step: int, stairs: int = 1000) -> Array[Vector3i]:
	var column: Vector3i = origin + direction * step
	var floor_y: int = origin.y - mini(step, stairs)
	return [Vector3i(column.x, floor_y + 2, column.z), Vector3i(column.x, floor_y + 1, column.z),
		Vector3i(column.x, floor_y, column.z)]


## Raum, den eine ganze Treppe frei macht: von der obersten Lage der 1. Stufe bis zum Boden der letzten.
static func quarry_area(origin: Vector3i, direction: Vector3i, steps: int = QUARRY_MAX_STEPS) -> AABB:
	var first: Vector3i = quarry_step_blocks(origin, direction, 1)[0]
	var last: Vector3i = quarry_step_blocks(origin, direction, steps)[2]
	return AABB(Vector3(first), Vector3.ONE).merge(AABB(Vector3(last), Vector3.ONE))


## Nächster Baum um center, dessen Stamm noch steht: unterster Stammblock, oder null.
## is_log(pos) prüft den echten Block; ignored enthält Fußpunkte von Bäumen, die übersprungen werden sollen.
static func find_tree(generator: WorldGenerator, center: Vector3, radius: int, is_log: Callable, ignored: Dictionary) -> Variant:
	var cell_radius: int = ceili(radius / float(WorldGenerator.TREE_CELL))
	var center_cell := Vector2i(floori(center.x / WorldGenerator.TREE_CELL), floori(center.z / WorldGenerator.TREE_CELL))
	var trees: Array[Dictionary] = []
	for dz: int in range(-cell_radius, cell_radius + 1):
		for dx: int in range(-cell_radius, cell_radius + 1):
			var tree: Dictionary = generator.tree_in_cell(center_cell.x + dx, center_cell.y + dz)
			if tree.is_empty() or ignored.has(tree["base"]):
				continue
			var base: Vector3i = tree["base"]
			var distance: float = Vector2(base.x + 0.5 - center.x, base.z + 0.5 - center.z).length()
			if distance <= radius:
				tree["distance"] = distance
				trees.append(tree)
	trees.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["distance"] < b["distance"])
	for tree: Dictionary in trees:
		for y: int in int(tree["height"]):
			var pos: Vector3i = tree["base"] + Vector3i(0, y, 0)
			if is_log.call(pos):
				return pos
	return null


func _find_work() -> void:
	if get_jobs().is_empty():
		_state = State.IDLE  # Soldat (z. B. nach dem Mitbauen): bereit stehen, sonst hielte er nie wieder Ausschau
		return
	var full: bool = carried_total() >= _carry_limit()
	if full and (not _is_free() or _nearest_dropoff() != null):
		_start_return()
		return
	var target: Variant = null
	if not _is_free():
		target = _find_target()
	else:
		var near: Array[Node3D] = village.buildings.filter(func(house: Building) -> bool:
			return house.needs_work() and _world.has_collision_between(global_position, house.get_aabb().get_center()))
		var site: Building = WorkPlanner.site_needing_builder(near, _builders(),
			int(village.planner.config.get("builders_per_site", 2)), global_position, village.leader != self)
		# Der Anführer des Gegners repariert nicht, die Figur tut es auch nicht: Ohne Sammler klopfte er sonst am alten Lager, statt ein neues zu bauen.
		if site != null:
			order_build(site)  # kein Befehl: danach entscheidet er wieder selbst
			return
		if full:
			_start_return()  # voll und kein Lager: warten (eine Lager-Baustelle hätte er oben trotzdem gebaut)
			return
		# Nachts bleibt er nahe am Lager. Wer da noch mit einer angefangenen Ladung draußen steht, macht sie dort voll und kommt dann heim.
		if village.night_reach < 1.0 and (carried_total() == 0 or _is_near_camp(global_position)):
			target = _choose_work(true)
		if target == null:  # am Tag, oder in der Nähe ist gar nichts zu tun: Herumstehen soll niemand
			target = _choose_work()
	if target == null:
		if carried_total() > 0:
			_start_return()  # keine Arbeit: wenigstens das Getragene abliefern
			return
		_state = State.WAIT
		_wait_left = WAIT_SECONDS * randf_range(0.75, 1.25)  # gestreut: sonst suchen alle Wartenden im selben Bild (ruckelt)
		return
	_target = target
	_start_walk(State.WALK)


## Ein freier Sammler sucht sich Rohstoff und Ziel, was dem Dorf am meisten fehlt zuerst; null = nichts zu tun.
## near: nur, was nahe am Lager liegt.
func _choose_work(near: bool = false) -> Variant:
	var skipped: Dictionary = {}  # Rohstoffe, von denen er gerade nichts findet
	if carried_total() == 0 or _wanted_item.is_empty():  # eine angefangene Ladung macht er mit demselben Rohstoff voll
		_choose_item(skipped)
	while not _wanted_item.is_empty():
		var target: Variant = _find_target(near)
		if target != null and (not near or _is_near_camp(_way_in() if _method == "quarry" and not _target_is_deposit else _goal)):
			return target
		skipped[_wanted_item] = true
		_choose_item(skipped)
	return null


## Nächster Block seiner Arbeit (setzt auch _goal, wo er sich dafür hinstellt); null = gerade nichts zu finden.
## near: Er sucht nur nahe am Lager. Offen Liegendes gräbt er dann nur ab, wenn es dem Dorf fehlt, sonst entstünde dort Nacht für Nacht
## eine große Grube. Eine Treppe, die weit draußen angekommen ist, bleibt, wie sie ist, sonst finge er für jeden Rohstoff eine neue an.
func _find_target(near: bool = false) -> Variant:
	var target: Variant = null
	_target_is_deposit = false
	if _method == "trees":
		var home: Vector3 = _work_center if _has_work_center else _home_position()
		target = find_tree(_world.generator, home, TREE_SEARCH_RADIUS if village == null else village.tree_radius,
			func(pos: Vector3i) -> bool: return _world.block_at(pos) == "log" and not _world.by_hand.has(pos) and not _carries_torch(pos) and _world.has_collision(pos), _ignored.merged(_world.growing_trees).merged(_taken_trees()))
		if target != null:
			_goal = Vector3(target.x + 0.5, _tree_base_of(target).y, target.z + 0.5)  # er steht am Fuß, auch wenn unten schon gefällt ist
		else:
			_ignored.clear()  # nichts mehr gefunden: beim nächsten Mal auch die übersprungenen Bäume wieder versuchen
	elif _method == "quarry":
		if _is_free():
			if _wanted_item in (village.planner.config.get("follow_veins_of", []) as Array) \
					and (not near or village.planner.is_short_of(_wanted_item, village.stock)):
				target = _find_deposit()
				if target != null:
					_target_is_deposit = true
					_goal = Vector3(target) + Vector3(0.5, 1.0, 0.5)
					return target
			if not _wanted_item in (village.planner.config.get("dig_stairs_for", []) as Array):
				return null  # liegt nur offen oder gar nicht (z. B. Lehm): keine Treppe dafür
			if near and _quarry_step > 0 and not _is_near_camp(_way_in()):
				return null
		target = _next_quarry_block()
		if target != null:
			_goal = _stair_position()
	return target


## Entscheidet er selbst? Nur Sammler ohne Befehl, in einem Dorf mit Planer.
func _is_free() -> bool:
	return not _ordered and village != null and village.planner != null and not get_jobs().is_empty()


## Sucht sich den Rohstoff aus, der dem Dorf am meisten fehlt (WorkPlanner.pick_item), und die Aufgabe dazu.
## skipped: Rohstoffe, die er in dieser Runde schon vergeblich gesucht hat.
func _choose_item(skipped: Dictionary) -> void:
	var planner: WorkPlanner = village.planner
	var jobs_by_item: Dictionary = WorkPlanner.gatherable(get_jobs(), _world.blocks, village.research)
	var allowed: Array = jobs_by_item.keys().filter(func(item_id: String) -> bool: return not skipped.has(item_id))
	var busy: Dictionary = {}
	for node: Node3D in village.units:
		var other := node as Villager
		if other != null and other != self and not other._wanted_item.is_empty():
			busy[other._wanted_item] = int(busy.get(other._wanted_item, 0)) + 1
	_wanted_item = WorkPlanner.pick_item(planner.config.get("wanted_stock", {}), planner.with_products(village.stock), planner.needs, busy,
		_carry_limit(), allowed, planner.config.get("per_trip", {}))
	if not _wanted_item.is_empty():
		set_job(String(jobs_by_item[_wanted_item]))
		_stair_steps = WorkPlanner.stair_steps(_wanted_item, _world.blocks, WorldGenerator.DIRT_DEPTH, QUARRY_MAX_STEPS, _stair_limit())
		_dig_tunnel(int((planner.config.get("tunnel_steps", {}) as Dictionary).get(_wanted_item, 0)))


## Nächstes erkundetes Vorkommen seines Rohstoffs; liegt Erde darüber, zuerst die Deckschicht. null = keins bekannt.
func _find_deposit() -> Variant:
	var names: Array[String] = WorkPlanner.blocks_dropping(_wanted_item, _world.blocks)
	var found: Variant = village.planner.nearest_deposit(names, global_position, INF,
		func(cell: Vector3i) -> bool: return _deposit_blocked(cell) or not _world.block_at(cell) in names)  # Gemerktes kann veraltet sein
	if found == null:
		return null
	var cell: Vector3i = found
	_deposit_cell = cell
	for i: int in 3:
		if not _world.is_ground(cell + Vector3i.UP):  # Laub, Stamm und Fackel sind keine Deckschicht
			break
		cell += Vector3i.UP
	return cell


## Stelle, an der er nicht abbauen soll: daran schon gescheitert, unter etwas Gebautem, einer Fackel oder einem See (auch auf der Deckschicht darüber).
func _deposit_blocked(cell: Vector3i) -> bool:
	if _bad_deposits.has(cell) or range(4).any(func(i: int) -> bool: return _is_spared(cell + Vector3i.UP * i)):
		return true
	for building: Node3D in village.all_buildings():
		var other := building as Building
		if BuildMode.edit_area(other.origin, other.size).grow(1.0).has_point(Vector3(cell) + Vector3(0.5, 0.5, 0.5)):
			return true
	return false


## Lässt er diesen Block beim Sammeln stehen? Jemand hat ihn gebaut, mit ihm fiele eine Fackel, oder es käme Wasser aus dem See nach.
func _is_spared(cell: Vector3i) -> bool:
	return _world.is_built(cell) or _carries_torch(cell) or _world.holds_water(cell)


## Bäume, an denen schon ein anderer aus dem Dorf arbeitet oder zu denen er unterwegs ist (Fußpunkt -> true).
## Ohne das laufen alle zum selben Baum, und nur der Erste bekommt Holz.
func _taken_trees() -> Dictionary:
	var result: Dictionary = {}
	for node: Node3D in ([] as Array[Node3D] if village == null else village.units):
		var other := node as Villager
		if other != null and other != self and other._method == "trees" \
				and (other._state == State.WALK or (other._state == State.MINE and other._resume == State.WALK)):
			result[_tree_base_of(other._target)] = true
	return result


## Wie viele andere an welcher Baustelle bauen (oder dorthin unterwegs sind).
func _builders() -> Dictionary:
	var result: Dictionary = {}
	for node: Node3D in village.units:
		var other := node as Villager
		var site: Building = null if other == null or other == self else other.building_site()
		if site != null:
			result[site] = int(result.get(site, 0)) + 1
	return result


## shortcut: Treppen ab 14 Stufen findet die Wegsuche (300 Zellen) nur vom Treppenanfang aus. Kommt er von der Seite,
## gibt er sie nach drei Versuchen auf und beginnt eine neue; bei Bedarf zuerst zum Treppenanfang laufen lassen.
func _stair_limit() -> int:
	return QUARRY_MAX_STEPS if village == null or village.planner == null \
		else int(village.planner.config.get("max_stair_steps", QUARRY_MAX_STEPS))


## Nächster feste Block der Treppe; legt bei Bedarf eine neue Treppe an. null, wenn keine Treppe möglich ist.
func _next_quarry_block() -> Variant:
	var last: int = _stair_steps + _tunnel_steps
	for i: int in (last + 1) * 2:
		if _quarry_step > last:
			_quarry_step = 0  # hier ist für diese Tiefe nichts mehr zu holen
		if _quarry_step == 0 and not _start_quarry():
			return null
		var cells: Array[Vector3i] = quarry_step_blocks(_quarry_origin, _quarry_direction, _quarry_step, _stair_steps)
		if cells.any(_is_spared):  # inzwischen steht dort ein Haus, eine Fackel oder Wasser: neue Treppe anfangen
			_quarry_step = 0
			continue
		for cell: Vector3i in cells:
			if _world.is_solid(cell):
				return cell
		_quarry_step += 1  # Stufe schon frei (z. B. alte Treppe): weiter
	return null


## Wo er in seiner Treppe gerade gräbt: auf der Stufe davor (jede Stufe liegt eine Lage tiefer).
func _stair_position() -> Vector3:
	return Vector3(_quarry_origin + _quarry_direction * (_quarry_step - 1)) + Vector3(0.5, -mini(_quarry_step - 1, _stair_steps), 0.5)


## Einen Stollen gräbt jeder für sich, denn vorn ist nur Platz für einen. An der Treppe für alles andere graben mehrere.
## Wechselt er den Rohstoff, merkt er sich, wo er war, und macht später dort weiter.
func _dig_tunnel(steps: int) -> void:
	if (steps > 0) != (_tunnel_steps > 0):
		var other: Array = _other_quarry
		_other_quarry = [_quarry_origin, _quarry_direction, _quarry_step]
		_quarry_origin = other[0]
		_quarry_direction = other[1]
		_quarry_step = other[2]
	_tunnel_steps = steps


## Wie weit es zu seiner Treppe ist, zählt bei einem Stollen vom Eingang aus: Unten ist es auch am Tag dunkel.
func _way_in() -> Vector3:
	return _stair_position() if _tunnel_steps == 0 else Vector3(_quarry_origin) + Vector3(0.5, 0.0, 0.5)


## Tief unten findet die Wegsuche (300 Zellen) nur vom Eingang aus hin. Von oben geht er darum zuerst dorthin.
func _path_target() -> Array:
	var way_in: Vector3 = _way_in()
	if _state == State.WALK and _method == "quarry" and _tunnel_steps > 0 and not _target_is_deposit and _quarry_step > 4 \
			and global_position.y > way_in.y - 1.5 and Vector2(way_in.x - global_position.x, way_in.z - global_position.z).length() > 1.0:
		return [AABB(way_in, Vector3.ZERO), 0.8]
	return super()


## Neue Treppe am besten freien Platz rund um die Lager (WorkPlanner.stair_place), nach einem Befehl rund um die befohlene Stelle.
## Jeder gräbt seine eigene: Der Platz ist damit fürs ganze Dorf vergeben. Zu mehreren stünden sie vorn nur an.
func _start_quarry() -> bool:
	var centers: Array[Vector3i] = []
	if _has_work_center:
		centers.append(Vector3i(_work_center.floor()))
	else:
		for node: Node3D in village.buildings:
			if (node as Building).is_dropoff():
				centers.append(Vector3i((node as Building).get_aabb().get_center().floor()))
	var place: Array[Vector3i] = WorkPlanner.stair_place(centers, global_position, _stair_steps + _tunnel_steps, village.stairs,
		_houses_and_yards(), _world.has_collision, func(start: Vector3i, direction: Vector3i) -> bool: return _fits_quarry(_quarry_start(start), direction))
	if place.is_empty():
		return false
	village.stairs[WorkPlanner.stair_key(place[0], place[1])] = true
	_quarry_origin = _quarry_start(place[0])
	_quarry_direction = place[1]
	_quarry_step = 1
	_quarry_fails = 0
	var stairs: int = _stair_steps if _tunnel_steps > 0 else _stair_limit()  # ohne Stollen gräbt er sie für einen anderen Rohstoff auch einmal tiefer
	village.pits.append([_quarry_origin, _quarry_direction, stairs, stairs + _tunnel_steps, 0.0, []])
	return true


## Ist das seine Treppe (Village.pits)? now: Daran gräbt er gerade, sonst zählt auch eine, zu der er später zurückkommt.
func has_pit(pit: Array, now: bool = false) -> bool:
	if _quarry_step > 0 and _quarry_origin == pit[Pits.START] and _quarry_direction == pit[Pits.WAY]:
		return not now or (_method == "quarry" and (not _ordered or _has_work_center))
	return not now and _other_quarry[2] > 0 and _other_quarry[0] == pit[Pits.START] and _other_quarry[1] == pit[Pits.WAY]


## Sie ist inzwischen zugefallen: Kommt er zurück, gräbt er sie von oben her wieder auf. Weiter unten ist sie noch hohl.
func reopen_pit(pit: Array) -> void:
	if _quarry_origin == pit[Pits.START] and _quarry_direction == pit[Pits.WAY]:
		_quarry_step = mini(_quarry_step, 1)
	else:
		_other_quarry[2] = 1


## Die Häuser von oben gesehen, mit dem Platz ringsum, in dem niemand von sich aus eine Treppe beginnt ("yard" in work.json).
func _houses_and_yards() -> Array[Rect2i]:
	var yard: int = 0 if village.planner == null else int(village.planner.config.get("yard", 0))
	var result: Array[Rect2i] = []
	for building: Building in village.all_buildings():
		result.append(Rect2i(building.origin.x, building.origin.z, building.size.x, building.size.z).grow(yard))
	return result


## Der erste freie Block über dem Boden an dieser Stelle.
func _quarry_start(start: Vector3i) -> Vector3i:
	return Vector3i(start.x, _world.ground_y(start.x, start.z, start.y + 20, 60), start.z)


## Lohnt sich hier eine Treppe? Sie darf nicht auf einem Dach beginnen, kein Haus, keine Fackel und keinen See treffen. Und ringsum muss das
## Gestein noch stehen: Neben alten Treppen (auch denen aus der Zeit vor dem Laden) hat schon jemand alles Erz aus den Wänden geholt.
func _fits_quarry(origin: Vector3i, direction: Vector3i) -> bool:
	if origin.y <= -999 or _world.is_built(origin + Vector3i.DOWN):
		return false
	var side := Vector3i(-direction.z, 0, direction.x)
	var firm: int = 0
	var all: int = 0
	for step: int in range(5, _stair_steps + _tunnel_steps + 1, 3):
		for cell: Vector3i in quarry_step_blocks(origin, direction, step, _stair_steps):
			for beside: Vector3i in [cell - side, cell, cell + side]:
				all += 1
				firm += int(_world.is_solid(beside))
	return firm >= all * FRESH and not _quarry_blocked(origin, direction) and not range(1, _stair_limit() + _tunnel_steps + 1).any(
		func(step: int) -> bool: return quarry_step_blocks(origin, direction, step, _stair_limit()).any(_is_spared))


func _quarry_blocked(origin: Vector3i, direction: Vector3i) -> bool:
	var area: AABB = quarry_area(origin, direction, _stair_limit())
	for building: Node3D in village.all_buildings():
		var other := building as Building
		if area.intersects(BuildMode.edit_area(other.origin, other.size)):
			return true
	return false


func _start_return() -> void:
	var dropoff: Building = _nearest_dropoff()
	if dropoff == null:
		_state = State.WAIT
		_wait_left = WAIT_SECONDS
		return
	_goal = dropoff.get_aabb().get_center()
	_start_walk(State.RETURN)


func _arrive(delta: float, distance: float) -> bool:
	if _state == State.RETURN:
		var dropoff: Building = _nearest_dropoff()
		if dropoff != null and _distance_to_box(dropoff.get_aabb()) < ARRIVE_DISTANCE:
			_deposit()
			return true
	elif _state == State.WALK and distance < ARRIVE_DISTANCE + 1.0 and _can_reach(_target):
		_begin_mining(_target, State.WALK)
		return true
	return super(delta, distance)


func _give_up() -> void:
	super()
	if _state == State.WALK:
		if _target_is_deposit:
			_bad_deposits[_deposit_cell] = true  # an dieses Vorkommen kommt er nicht heran
		elif _method == "trees":
			_ignored[_tree_base_of(_target)] = true  # diesen Baum nicht mehr versuchen
		else:
			_quarry_fails += 1  # vielleicht stand nur kurz jemand im Weg: erst nach mehreren Versuchen aufgeben
			if _quarry_fails >= QUARRY_TRIES:
				_quarry_step = 0
		_state = State.FIND
	elif _state == State.RETURN:
		_state = State.WAIT  # auf dem Rückweg: kurz warten, dann neuer Anlauf zum Lager
		_wait_left = WAIT_SECONDS


func _mine(delta: float) -> void:
	var block_name: String = _world.block_at(_mine_cell)
	if block_name.is_empty() or _world.is_torch(_mine_cell):  # inzwischen hat jemand anderes gegraben und dort eine Fackel aufgestellt
		_after_mining()
		return
	if _mine_locked(block_name):
		return
	var duration: float = mining_duration(float(_world.blocks.get(block_name, {}).get("hardness", 0.0)))
	_mine_progress += delta / maxf(duration, 0.05)
	if Sounds.at(Sounds.of_block("hit", _world.blocks.get(block_name, {})), Vector3(_mine_cell) + Vector3.ONE * 0.5, self):
		Effects.chips(AABB(_mine_cell, Vector3.ONE), global_position + Vector3.UP, _world.blocks.get(block_name, {}), 2)
	if _mine_progress < 1.0:
		return
	_dig()
	var drop: Dictionary = BlockInteraction.get_drop(_world.blocks.get(block_name, {}))
	if not drop.is_empty() and _wants(drop["item"]) and picks_up(_resume, carried_total(), _carry_limit()):
		carried[drop["item"]] = int(carried.get(drop["item"], 0)) + int(drop["amount"])
	_after_mining()


## Nimmt den Block weg. War es Boden, merkt sich das Dorf das Loch, an der eigenen Treppe oder als einzelnes.
func _dig() -> void:
	var is_hole: bool = village != null and _world.is_ground(_mine_cell)
	var at_stairs: bool = _resume == State.WALK and _mine_cell == _target and not _target_is_deposit
	_world.remove(_mine_cell)
	if is_hole:
		Pits.remember(village, _world, _mine_cell, [_quarry_origin, _quarry_direction] if at_stairs else [])


## Gesperrter Block (z. B. Erz vor der Bronzezeit): Arbeitsziel überspringen, Hindernis ohne Ertrag wegräumen.
## Ohne das würde er endlos davor stehen. true = erledigt, nicht weiter abbauen. Ein Arbeitsziel ist auch gesperrt, wenn dort Wasser einbräche.
func _mine_locked(block_name: String) -> bool:
	var is_target: bool = _resume == State.WALK and _mine_cell == _target
	if not (is_target and _world.flood_of(_mine_cell) == null) and (village == null or village.research == null \
			or village.research.mine_problem(_world.blocks.get(block_name, {})).is_empty()):
		return false
	if is_target:
		if _target_is_deposit:
			_bad_deposits[_deposit_cell] = true  # Gesperrtes liegt darüber: sonst liefe er endlos wieder hin
		elif _method == "trees":
			_ignored[_tree_base_of(_target)] = true
		else:
			_quarry_step = 0
		_state = State.FIND
	else:
		_dig()
		_after_mining()
	return true


## Freie Dorfbewohner heben nur auf, was das Dorf haben will (Wunsch-Vorrat oder aktueller Bedarf): Erde über einem
## Vorkommen würde sonst ihre Tragkraft füllen. Mit Befehl sammeln sie wie bisher alles.
func _wants(item_id: String) -> bool:
	var config: Dictionary = village.planner.config if _is_free() else {}
	return not _is_free() or (config.get("wanted_stock", {}) as Dictionary).has(item_id) \
		or item_id in (config.get("also_pick_up", []) as Array) or village.planner.needs.has(item_id)  # z. B. Kristall aus der Treppe


## Hebt er ein abgebautes Hindernis auf? Bei der Arbeit und auf dem Rückweg immer (lieber etwas mehr tragen,
## das bleibt wenig). Bei Befehlen (Hingehen, Folgen, Bauen) nur, solange Platz ist: Ein Weg quer durch einen Berg
## würde sonst unbegrenzt einsammeln. Was nicht mehr passt, bleibt nicht liegen, es geht verloren.
static func picks_up(resume: State, carried_now: int, capacity: int) -> bool:
	return resume == State.WALK or resume == State.RETURN or carried_now < capacity


func _after_mining() -> void:
	if _resume != State.WALK or _mine_cell != _target:  # Hindernis (auch bei einem Befehl): danach weiter wie vorher
		if _resume == State.WALK and carried_total() >= _carry_limit():
			_start_return()  # das Hindernis hat ihn voll gemacht
		else:
			_start_walk(_resume)  # Hindernis weg: weiterlaufen
		return
	_quarry_fails = 0  # es geht voran
	if carried_total() >= _carry_limit():
		_start_return()
		return
	# Stamm von unten nach oben fällen
	var above: Vector3i = _target + Vector3i.UP
	if _method == "trees" and _world.block_at(above) == "log" and _can_reach(above):
		_target = above
		_begin_mining(above, State.WALK)
		return
	# Ader: liegt neben dem abgebauten Block mehr vom gesuchten Rohstoff, dort weiter
	if _is_free() and _wanted_item in (village.planner.config.get("follow_veins_of", []) as Array):
		var vein: Variant = WorkPlanner.vein_neighbor(_target, WorkPlanner.blocks_dropping(_wanted_item, _world.blocks),
			_world.block_at, _deposit_blocked)
		if vein != null:
			_target = vein
			_deposit_cell = vein
			_target_is_deposit = true
			if _can_reach(vein):
				_begin_mining(vein, State.WALK)
			else:
				_goal = Vector3(vein) + Vector3(0.5, 1.0, 0.5)
				_start_walk(State.WALK)
			return
	_state = State.FIND


func _deposit() -> void:
	for item_id: String in carried:
		village.add_stock(item_id, int(carried[item_id]))
	carried.clear()
	_state = State.FIND


func _home_position() -> Vector3:
	var dropoff: Building = _nearest_dropoff()
	return dropoff.get_aabb().get_center() if dropoff != null else global_position


## Liegt dieser Punkt so nahe an einem Lager, dass freie Leute auch nachts hingehen?
func _is_near_camp(point: Vector3) -> bool:
	var camp: Building = _nearest_dropoff(point)
	return camp != null and _distance_to_box(camp.get_aabb(), point) <= village.tree_radius * village.night_reach


## Fußpunkt des Baums, zu dem ein Stammblock gehört (der unterste Stamm liegt auf dem Gras).
func _tree_base_of(cell: Vector3i) -> Vector3i:
	var tree: Dictionary = _world.generator.tree_in_cell(floori(cell.x / float(WorldGenerator.TREE_CELL)),
		floori(cell.z / float(WorldGenerator.TREE_CELL)))
	return tree.get("base", cell)
