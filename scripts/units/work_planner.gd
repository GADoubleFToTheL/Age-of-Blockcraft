class_name WorkPlanner
extends RefCounted
## Wie freie Dorfbewohner entscheiden (Werte aus data/work.json, je Dorf ein Planer):
## welchen Rohstoff sie als Nächstes holen, wo er liegt und welche Baustelle Hilfe braucht.
## Der Planer erkundet reihum die Gegend ums Hauptlager (scan) und merkt sich, was dicht unter der Oberfläche liegt.
## Feste Regeln, nichts Gelerntes.

const COLUMNS_PER_FRAME: int = 4  ## so viele Spalten erkundet scan pro Bild: alle 10 s einmal rundum (je Spalte gemessen 0,04 ms)
const SCAN_ABOVE: int = 4  ## so weit über der ursprünglichen Geländehöhe beginnt die Suche nach dem Boden
const SCAN_BELOW: int = 24  ## so tief darunter wird der Boden noch gefunden (Gruben)
const STAIR_START: int = 6  ## so weit vom Lager beginnen die ersten Treppen
const STAIR_GAP: int = 5  ## so weit liegt die nächste weg, daneben wie dahinter: So sieht man an ihren Wänden Erz, das man von keiner anderen sieht
const STAIR_ROWS: int = 13  ## so viele Reihen passen um ein Lager, die letzte beginnt 66 Blöcke weit weg: Dahinter trägt der Boden nicht mehr
const STAIR_WALK_SHARE: float = 0.2  ## so viel zählt der Weg dorthin gegenüber dem zum Lager
const STAIR_OPEN: int = 3  ## so viele Stufen sind auf ebenem Boden nach oben offen, danach ist sie ein Gang unter der Erde
const STAIR_TRIES: int = 4  ## so viele Plätze prüft einer auf einmal genau (je gut eine halbe Millisekunde), damit es nicht ruckelt
const REPAIR_LATER: float = 1.0e5  ## Blöcke, um die ein beschädigtes Haus weiter weg zählt: Jede Baustelle geht vor

var config: Dictionary
var needs: Dictionary = {}  ## was dem Dorf für sein nächstes Vorhaben fehlt (Gegenstand -> Anzahl); geht vor dem Wunsch-Vorrat
var known: Dictionary = {}  ## erkundete Spalte (Vector2i) -> [[Zelle (Vector3i), Blockname], ...], oberste Bodenblöcke

var _cells: Dictionary = {}  ## dasselbe nach Namen: Blockname -> {Zelle: true}. Wer Kristall sucht, geht so nicht alles Gras ums Lager durch
var _cursor: int = 0

static var _stair_spots: Array[Array] = []


func _init(work_config: Dictionary) -> void:
	config = work_config


## Rohstoff, den ein freier Dorfbewohner als Nächstes holen soll ("" = nichts davon ist gefragt).
## wanted: Wunsch-Vorrat; stock: Vorrat des Dorfes; village_needs: was für das nächste Vorhaben fehlt (geht vor);
## busy: wie viele andere gerade welchen Rohstoff holen; carry: Tragkraft; allowed: was er holen kann und darf.
## Gewählt wird, was am weitesten unter seinem Soll liegt; was andere schon holen, zählt als fast da.
## per_trip: so viel bringt einer von seltenen Rohstoffen im Schnitt heim – fehlen fürs Vorhaben 8 Zinnerz, suchen mehrere.
static func pick_item(wanted: Dictionary, stock: Dictionary, village_needs: Dictionary, busy: Dictionary, carry: int,
		allowed: Array, per_trip: Dictionary = {}) -> String:
	var best: String = ""
	var best_fill: float = INF
	var best_urgent: bool = false
	for item_id: String in allowed:
		var coming: int = int(busy.get(item_id, 0)) * carry
		var need: int = int(village_needs.get(item_id, 0))
		var target: float = float(wanted.get(item_id, 0))
		if need > 0:
			target = maxf(target, float(stock.get(item_id, 0)) + need)
		if target <= 0.0:
			continue  # weder gewünscht noch gebraucht (z. B. Erde)
		var urgent: bool = need > int(busy.get(item_id, 0)) * mini(carry, int(per_trip.get(item_id, carry)))
		var fill: float = (int(stock.get(item_id, 0)) + coming) / target
		if (urgent and not best_urgent) or (urgent == best_urgent and fill < best_fill):
			best = item_id
			best_fill = fill
			best_urgent = urgent
	return best


## Vorrat, in dem auch zählt, was aus einem Rohstoff schon gemacht ist ("made_into" in work.json): Liegen 100 Bronze da, fehlt kein Zinn.
## Die Schmelze lässt nie welches übrig, und ohne das grübe ein Viertel der Sammler für immer danach.
func with_products(stock: Dictionary) -> Dictionary:
	var result: Dictionary = stock.duplicate()
	var made_into: Dictionary = config.get("made_into", {})
	for item_id: String in made_into:
		result[item_id] = int(stock.get(item_id, 0)) + int(stock.get(made_into[item_id], 0))
	return result


## Fehlt davon etwas für den Wunsch-Vorrat oder das nächste Vorhaben?
func is_short_of(item_id: String, stock: Dictionary) -> bool:
	return needs.has(item_id) or int(with_products(stock).get(item_id, 0)) < int((config.get("wanted_stock", {}) as Dictionary).get(item_id, 0))


## Was ein Dorfbewohner holen kann: Gegenstand -> Aufgabe (job-id). Aus den Blöcken seiner Aufgaben (units.json),
## die etwas fallen lassen und die das Dorf schon abbauen darf (Zeitalter, Werkzeug).
static func gatherable(jobs: Dictionary, blocks: Dictionary, research: Research) -> Dictionary:
	var result: Dictionary = {}
	for job_id: String in jobs:
		for block_name: String in jobs[job_id].get("blocks", []):
			var block: Dictionary = blocks.get(block_name, {})
			var drop: Dictionary = BlockInteraction.get_drop(block)
			if drop.is_empty() or result.has(drop["item"]) or (research != null and not research.mine_problem(block).is_empty()):
				continue
			result[drop["item"]] = job_id
	return result


## Blöcke, die diesen Gegenstand fallen lassen (blocks.json "drop").
static func blocks_dropping(item_id: String, blocks: Dictionary) -> Array[String]:
	var result: Array[String] = []
	for block_name: String in blocks:
		if BlockInteraction.get_drop(blocks[block_name]).get("item", "") == item_id:
			result.append(block_name)
	return result


## Nächster erkundeter Block mit einem dieser Namen, höchstens max_distance von from; null = keiner bekannt.
## skip(cell) = true überspringt eine Stelle (z. B. unter einem Gebäude).
func nearest_deposit(names: Array[String], from: Vector3, max_distance: float, skip: Callable) -> Variant:
	var best: Variant = null
	var best_distance: float = max_distance
	for block_name: String in names:
		for cell: Vector3i in _cells.get(block_name, {}):
			var distance: float = from.distance_to(Vector3(cell) + Vector3(0.5, 0.5, 0.5))
			if distance <= best_distance and not skip.call(cell):
				best_distance = distance
				best = cell
	return best


## Was in dieser Spalte oben liegt; leer = nichts (mehr) bekannt.
func remember(column: Vector2i, entries: Array) -> void:
	var before: Array = known.get(column, [])
	if entries == before:
		return
	for entry: Array in before:
		(_cells[entry[1]] as Dictionary).erase(entry[0])
	for entry: Array in entries:
		(_cells.get_or_add(entry[1], {}) as Dictionary)[entry[0]] = true
	if entries.is_empty():
		known.erase(column)
	else:
		known[column] = entries


## Nachbarblock von cell (unten, Seiten, oben) mit einem dieser Namen, sonst null: so folgt der Abbau einer Ader.
## block_at(Zelle) liefert den Blocknamen; skip(Zelle) = true überspringt eine Stelle.
static func vein_neighbor(cell: Vector3i, names: Array[String], block_at: Callable, skip: Callable) -> Variant:
	for offset: Vector3i in [Vector3i.DOWN, Vector3i.RIGHT, Vector3i.LEFT, Vector3i.BACK, Vector3i.FORWARD, Vector3i.UP]:
		if block_at.call(cell + offset) in names and not skip.call(cell + offset):
			return cell + offset
	return null


## Stufen einer Treppe, damit sie die Tiefe dieses Rohstoffs erreicht ("ore.max_depth" in blocks.json, gezählt ab dem Stein);
## ohne solche Angabe default_steps, nie mehr als limit.
static func stair_steps(item_id: String, blocks: Dictionary, dirt_depth: int, default_steps: int, limit: int) -> int:
	var steps: int = default_steps
	for block_name: String in blocks_dropping(item_id, blocks):
		var ore: Dictionary = blocks[block_name].get("ore", {})
		if not ore.is_empty():
			steps = maxi(steps, dirt_depth + int(ore.get("max_depth", 0)) + 1)
	return mini(steps, limit)


## Unter diesem Schlüssel merkt sich ein Dorf eine Treppe (Village.stairs): wo sie beginnt und wohin sie führt.
static func stair_key(origin: Vector3i, direction: Vector3i) -> Vector3i:
	return Vector3i(origin.x, direction.x + direction.z * 2, origin.z)


## Alle Plätze für Treppen rund um ein Lager, der nächste zuerst: [Abstand, laufende Nummer, Versatz zum Lager, Richtung]. Jede Treppe führt
## vom Lager weg, und seitlich liegt keine weiter draußen als nach vorn: So kreuzen sich keine zwei.
static func stair_spots() -> Array[Array]:
	if _stair_spots.is_empty():
		for row: int in STAIR_ROWS:
			var out: int = STAIR_START + row * STAIR_GAP
			for lane: int in range(-row - 1, row + 2):
				for direction: Vector3i in Walker.QUARRY_DIRECTIONS:
					_stair_spots.append([Vector2(out, lane * STAIR_GAP).length(), _stair_spots.size(),
						direction * out + Vector3i(-direction.z, 0, direction.x) * lane * STAIR_GAP, direction])
		_stair_spots.sort()
	return _stair_spots


## Bester freier Platz für eine Treppe dieser Länge: [Anfang, Richtung], leer = gerade keiner. Es zählt, wie weit es von dort zum Lager ist und
## ein wenig der Weg dorthin. used: Village.stairs; yards: Hier liegt nie der offene Eingang. is_firm(Zelle): Trägt der Boden dort? Weit weg vom
## Dorf ist er nicht geladen, und wer hinausliefe, bliebe für immer stehen. fits(Anfang, Richtung): Taugt der Platz? Wenn nicht, kommt er zu used
## (ebenso einer in yards), dann sieht dort keiner mehr nach.
static func stair_place(centers: Array[Vector3i], from: Vector3, steps: int, used: Dictionary[Vector3i, bool], yards: Array[Rect2i],
		is_firm: Callable, fits: Callable) -> Array[Vector3i]:
	var places: Array[Array] = []  # die günstigsten: [Kosten, laufende Nummer, Anfang, Richtung]
	var limit: float = INF
	for center: Vector3i in centers:
		for spot: Array in stair_spots():
			if float(spot[0]) >= limit:
				break  # weiter draußen wird es nur schlechter
			var start: Vector3i = center + (spot[2] as Vector3i)
			var direction: Vector3i = spot[3]
			if used.has(stair_key(start, direction)):
				continue
			var cost: float = float(spot[0]) + Vector2(start.x - from.x, start.z - from.z).length() * STAIR_WALK_SHARE
			if cost >= limit:
				continue
			var end: Vector3i = start + direction * STAIR_OPEN
			var hole := Rect2i(mini(start.x, end.x), mini(start.z, end.z), absi(end.x - start.x) + 1, absi(end.z - start.z) + 1)
			if yards.any(func(yard: Rect2i) -> bool: return yard.intersects(hole)):
				used[stair_key(start, direction)] = true
			elif is_firm.call(start) and is_firm.call(start + direction * steps):
				places.append([cost, spot[1], start, direction])
				if places.size() > STAIR_TRIES:
					places.sort()
					places.pop_back()
					limit = places[-1][0]
	places.sort()
	for place: Array in places:
		if fits.call(place[2], place[3]):
			return [place[2], place[3]]
		used[stair_key(place[2], place[3])] = true
	return []


## Baustelle, die noch Arbeiter braucht und from am nächsten liegt, sonst (nur mit repair) das nächste beschädigte Haus; null = nichts zu tun.
## builders: Gebäude -> wie viele schon dort bauen, reparieren oder hingehen.
static func site_needing_builder(buildings: Array[Node3D], builders: Dictionary, per_site: int, from: Vector3, repair: bool = true) -> Building:
	var best: Building = null
	var best_distance: float = INF
	for node: Node3D in buildings:
		var site := node as Building
		if site == null or int(builders.get(site, 0)) >= per_site or not site.needs_work() or (site.is_finished() and not repair):
			continue
		var distance: float = from.distance_to(site.get_aabb().get_center()) + (REPAIR_LATER if site.is_finished() else 0.0)
		if distance < best_distance:
			best_distance = distance
			best = site
	return best


## Erkundet ein paar Spalten weiter, reihum im Umkreis "search_radius" um center (das Hauptlager).
## Gemerkt werden die obersten "search_depth" Bodenblöcke jeder Spalte (also auch, was direkt unter dem Gras liegt).
func scan(world: WorldAccess, center: Vector3i) -> void:
	var radius: int = int(config.get("search_radius", 24))
	var side: int = radius * 2 + 1
	for i: int in COLUMNS_PER_FRAME:
		var x: int = center.x - radius + _cursor % side
		var z: int = center.z - radius + floori(_cursor / float(side))
		_cursor = (_cursor + 1) % (side * side)
		var from_y: int = (center.y if world.generator == null else world.generator.get_height(x, z)) + SCAN_ABOVE
		var top: int = world.ground_y(x, z, from_y, SCAN_ABOVE + SCAN_BELOW)
		var entries: Array = []
		if top > -999:
			for depth: int in int(config.get("search_depth", 2)):
				var cell := Vector3i(x, top - 1 - depth, z)
				var block_name: String = world.block_at(cell)
				if not block_name.is_empty():
					entries.append([cell, block_name])
		remember(Vector2i(x, z), entries)
