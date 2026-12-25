class_name Guide
extends RefCounted
## Einführung (data/guide.json): welcher Schritt als Nächster dran ist und was dafür noch fehlt. Den Kasten dazu zeichnet GuideCard.
## Die Auslöser heißen wie in milestones.json: "item" (mit "count") und "building", dazu "tech" (erforscht) und "milestone" (erreicht).

var data: Dictionary
var steps: Array  ## nur die Schritte dieser Partie: Ohne Gegner fehlen die mit "enemy"
var open: int = 0  ## der erste offene Schritt; steps.size() = alle geschafft
var done: bool = false  ## für immer vorbei (steht im Spielstand): alles geschafft, Bronzezeit oder gewonnen

var _village: Village
var _inventory: Inventory
var _items: Dictionary
var _buildings: Dictionary
var _units: Dictionary
var _had: Dictionary = {}  ## Schritte vom Typ "item", die einmal erledigt waren: Ausgeben nimmt nichts zurück


func _init(guide_data: Dictionary, village: Village, inventory: Inventory, items: Dictionary, buildings: Dictionary, units: Dictionary) -> void:
	data = guide_data
	_village = village
	_inventory = inventory
	_items = items
	_buildings = buildings
	_units = units
	steps = (data["steps"] as Array).filter(func(step: Dictionary) -> bool: return not (step.has("enemy") and village.enemies.is_empty()))
	update()


## Von hinten nach vorn: Gesammeltes gilt auch dann, wenn der Schritt danach geschafft ist oder seine Baustelle steht: Dafür war es da.
## Ein späterer beweist nichts: Wer zuerst eine Hütte baut, hat noch nie Bretter gemacht.
func update() -> void:
	if done:
		return
	open = steps.size()
	var used: bool = false
	for i: int in range(steps.size() - 1, -1, -1):
		var trigger: Dictionary = steps[i]["trigger"]
		var built: Building = null
		var finished: bool = false
		match String(trigger["type"]):
			"item":
				if used or _amount(trigger["id"]) >= count(i):
					_had[i] = true
				finished = _had.has(i)
			"building":
				built = _building(trigger["id"])
				finished = built != null and built.is_finished()
			"tech":
				finished = _village.research.researched.has(trigger["id"])
			"milestone":
				finished = _village.research.reached.has(trigger["id"])
		used = finished or built != null
		if not finished:
			open = i
	done = open == steps.size() or _village.research.age > 1


## So viele Stück verlangt ein Schritt vom Typ "item".
func count(index: int) -> int:
	return int(steps[index]["trigger"].get("count", 1))


## "name" oder "text" eines Schritts, steps.size() ist die Zeile am Ende. Zahl, Ziel des Spielmodus und Tasten sind eingesetzt.
func line(index: int, key: String) -> String:
	var ended: bool = index == steps.size()
	return Controls.fill(String((data["end"] if ended else steps[index])[key]).format({
		"count": 0 if ended else count(index), "goal": String(GameData.mode().get("goal_text", ""))}))


## Wie weit der offene Schritt ist und was dafür noch fehlt; "" = dazu gibt es nichts zu sagen.
func status() -> String:
	var step: Dictionary = steps[open]
	var id: String = step["trigger"]["id"]
	var problem: String = ""
	match String(step["trigger"]["type"]):
		"item":
			var from: String = step.get("from", "")  # daraus wird es gemacht: nach einer Niederlage ist nichts mehr davon da
			if not from.is_empty() and not _carries(from):
				return String(data["lacks"]).format({"item": _items[from]["name"]})
			return step.get("status", "") if count(open) == 1 else String(data["amount"]).format({
				"item": _items[id]["name"], "have": _amount(id), "count": count(open)})
		"building":
			var site: Building = _building(id)
			if site != null:
				return String(data["site"]).format({"percent": floori(site.progress * 100.0)})
			var lacking: Dictionary = {}
			for item_id: String in _buildings[id]["cost"]:
				var rest: int = int(_buildings[id]["cost"][item_id]) - _amount(item_id)
				if rest > 0:
					lacking[item_id] = rest
			problem = "" if lacking.is_empty() else String(data["missing"]).format({"cost": BuildMode.cost_text(lacking, _items)})
		"tech":
			problem = _village.research.research_problem(id, _village, _inventory)
		"milestone":  # eine Einheit ausbilden
			var school: Building = _building(_units[step["unit"]]["trained_in"])
			if school != null and not school.train_queue.is_empty():
				return TrainWindow.queue_text(school.train_queue, school.train_seconds_left(_units), _units)
			problem = "" if school == null else school.train_problem(step["unit"], _units, _items, _inventory)
	return String(data["ready"]) if problem.is_empty() else problem


## Im Dorf-Vorrat, im Inventar und am Mauszeiger: Frisch Gemachtes hängt dort, bis man das Fenster schließt.
func _amount(item_id: String) -> int:
	return _village.get_stock(item_id) + _inventory.count(item_id) \
		+ (int(_inventory.hand["count"]) if _inventory.hand.get("item") == item_id else 0)


## Hat die Figur etwas davon bei sich, auch am Mauszeiger oder im Raster zum Herstellen?
func _carries(item_id: String) -> bool:
	return _inventory.count(item_id) > 0 or ([_inventory.hand] + _inventory.grid).any(func(slot: Dictionary) -> bool: return slot.get("item") == item_id)


## Ein eigenes Gebäude dieser Art, am liebsten ein fertiges; null = keins, auch keine Baustelle.
func _building(id: String) -> Building:
	var found: Building = null
	for building: Building in _village.buildings:
		if building.building_id == id and (found == null or building.is_finished()):
			found = building
	return found
