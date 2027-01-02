class_name Research
extends RefCounted
## Forschung des Dorfes: Zeitalter, erforschte Techniken, Forschungspunkte und die Werte, die sich dadurch ändern.
## Alle Inhalte kommen aus data/techs.json, data/ages.json und data/milestones.json.

signal changed  ## nicht bei jedem Bruchteil eines Punkts, erst wenn sich die ganze Zahl ändert
signal milestone(title: String, points: int)

## Werte, die Forschung ändern kann ("stat" in techs.json).
## luck und move_speed kommen bisher nur von Ausrüstung und Verzauberungen (data/items.json, data/enchantments.json).
## tower_damage: Schaden der Türme. toughness: So viel mal mehr halten alle Gebäude aus, ihre Lebenszahl bleibt.
## train_speed: So viel mal schneller ist jede Ausbildung.
const STATS: Array[String] = ["mining_speed", "carry_capacity", "unit_speed", "population", "build_speed", "research_speed",
	"luck", "move_speed", "damage", "armor", "tower_damage", "toughness", "train_speed"]
## Die Zeitalter von Ständen, in denen nur eine Nummer steht (bis zum Mittelalter): Nummer 1 ist das erste. Hier ändert sich nie etwas.
const OLD_AGES: Array[String] = ["stone_age", "bronze_age", "iron_age", "powder_age"]

var age: int = 1  ## Nummer des aktuellen Zeitalters
var points: float = 0.0  ## Forschungspunkte
var researched: Dictionary = {}  ## id -> true
var _sums: Dictionary = {}  ## Wert -> sum_effects: Jeder Mensch im Dorf fragt in jedem Schritt danach. Gilt, solange …
var _sums_of: int = 0  ## … Zeitalter und Forschungen dieselben sind (hash)
var reached: Dictionary = {}  ## Meilenstein-id -> true

var _techs: Dictionary
var _ages: Dictionary
var _items: Dictionary
var _milestones: Dictionary


func _init(techs: Dictionary, ages: Dictionary, items: Dictionary, milestones: Dictionary = {}) -> void:
	_techs = techs
	_ages = ages
	_items = items
	_milestones = milestones


func save_state() -> Dictionary:
	return {"age": age, "age_id": age_id(age), "points": points, "researched": researched.duplicate(), "reached": reached.duplicate()}


## Es zählt die Kennung des Zeitalters: Kommt später eins dazwischen, bleibt jeder, wo er war, auch wenn die Nummer dann eine andere ist.
func load_state(state: Dictionary) -> void:
	var number: int = int(state.get("age", 1))
	var id: String = state.get("age_id", OLD_AGES[clampi(number, 1, OLD_AGES.size()) - 1])
	age = int(_ages.get(id, {}).get("number", number))
	points = float(state.get("points", 0.0))
	researched = (state.get("researched", {}) as Dictionary).duplicate()
	reached = (state.get("reached", {}) as Dictionary).duplicate()
	for milestone_id: String in _milestones:  # kam ein Zeitalter später ins Spiel, gilt es hier still als erreicht: ohne Meldung und Punkte
		var trigger: Dictionary = _milestones[milestone_id].get("trigger", {})
		if trigger.get("type", "") == "age" and int(_ages.get(trigger.get("id", ""), {}).get("number", age + 1)) <= age:
			reached[milestone_id] = true
	changed.emit()


func add_points(amount: float) -> void:
	if amount <= 0.0:
		return
	var before: int = floori(points)
	points += amount
	if floori(points) != before:
		changed.emit()


## Etwas ist im Dorf-Vorrat angekommen: "research_value" je Stück aus items.json als Punkte.
func stock_added(item_id: String, amount: int) -> void:
	add_points(float(_items.get(item_id, {}).get("research_value", 0.0)) * amount)
	notice("item", item_id)


## Meldet ein Ereignis (type "item", "building", "age", "enchant", "craft", "unit" = ausgebildeter Kämpfer, "people" oder was Village.count
## zählt). Passende Meilensteine zählen genau einmal. Ein Auslöser ohne "id" passt zu jedem Ereignis dieser Art (z. B. „Erste Verzauberung“).
## count: wie viele es jetzt sind, beim Verzaubern die Stufe. Hat der Auslöser "count", müssen es mindestens so viele sein.
func notice(type: String, id: String, count: int = 1) -> void:
	for milestone_id: String in _milestones:
		var entry: Dictionary = _milestones[milestone_id]
		var trigger: Dictionary = entry.get("trigger", {})
		if reached.has(milestone_id) or trigger.get("type", "") != type or String(trigger.get("id", id)) != id or count < int(trigger.get("count", 1)):
			continue
		reached[milestone_id] = true
		var gained: int = ceili(float(entry.get("points", 0)))  # ein Modus-Faktor kann halbe Punkte ergeben: aufrunden
		milestone.emit(String(entry.get("name", milestone_id)), gained)  # vor changed: Das kann die Partie beenden (siehe advance)
		add_points(gained)
		changed.emit()


func get_techs() -> Dictionary:
	return _techs


## Daten des Zeitalters mit dieser Nummer; {} wenn es keins gibt.
func age_data(number: int) -> Dictionary:
	return _ages.get(age_id(number), {})


func age_name(number: int) -> String:
	return String(age_data(number).get("name", GameData.say("Zeitalter %d") % number))


func next_age() -> Dictionary:
	return age_data(age + 1)


## Probefassung: Kommt man hier nie in dieses Zeitalter? Ihr letztes trägt "demo_ends" in ages.json. Wer mit einem Stand aus dem vollen Spiel
## schon weiter ist, behält seins.
func is_full_only(number: int) -> bool:
	return Program.demo and number > age and _ages.values().any(func(entry: Dictionary) -> bool:
		return entry.get("demo_ends", false) and number > int(entry["number"]))


## „Ab Eisenzeit“: warum etwas aus einem späteren Zeitalter noch nicht geht.
func from_age(number: int) -> String:
	return GameData.say("Ab %s, im vollen Spiel" if is_full_only(number) else "Ab %s") % age_name(number)


## Die anderen Seiten derselben Wahl ("choice" in techs.json: alle Seiten nennen denselben Namen). Von ihnen geht nur eine, und die gilt für
## immer. Leer = keine Wahl.
func rivals(id: String) -> Array:
	var choice: String = _techs.get(id, {}).get("choice", "")
	return [] if choice.is_empty() else _techs.keys().filter(func(other: String) -> bool:
		return other != id and _techs[other].get("choice", "") == choice)


## Warum diese Forschung (noch) nicht geht; leer = sie geht.
func research_problem(id: String, village: Village, inventory: Inventory) -> String:
	var tech: Dictionary = _techs.get(id, {})
	if tech.is_empty():
		return "Unbekannte Forschung"
	if researched.has(id):
		return "Schon erforscht"
	for rival: String in rivals(id):
		if researched.has(rival):
			return GameData.say("Du hast „%s“ gewählt") % _tech_name(rival)
	if int(tech.get("age", 1)) > age:
		return from_age(int(tech.get("age", 1)))
	var required: String = _requires_problem(tech.get("requires", []))
	return required if not required.is_empty() else _price_problem(tech, village, inventory)


## Erforscht sofort: zieht Punkte ab und bezahlt (erst Dorf-Vorrat, dann Inventar). false, wenn es nicht geht.
func research(id: String, village: Village, inventory: Inventory) -> bool:
	if not research_problem(id, village, inventory).is_empty():
		return false
	var tech: Dictionary = _techs[id]
	village.pay(tech.get("cost", {}), inventory)
	points -= float(tech.get("points", 0))
	researched[id] = true
	changed.emit()
	return true


## Warum der Aufstieg ins nächste Zeitalter (noch) nicht geht; leer = er geht.
func advance_problem(village: Village, inventory: Inventory) -> String:
	var next: Dictionary = next_age()
	if next.is_empty():
		return "Letztes Zeitalter erreicht"
	return ". ".join([_requires_problem(next.get("required_techs", [])), _cost_problem(next.get("advance_cost", {}), village, inventory)]
		.filter(func(problem: String) -> bool: return not problem.is_empty()))


## false, wenn es nicht geht, auch am Ende der Probefassung (is_full_only). Bezahlt ist dann nichts.
func advance(village: Village, inventory: Inventory) -> bool:
	if is_full_only(age + 1) or not advance_problem(village, inventory).is_empty():
		return false
	village.pay(next_age().get("advance_cost", {}), inventory)
	age += 1
	notice("age", age_id(age))  # zuerst: Endet mit dem Aufstieg die Partie, gehört seine Erfahrung noch in die Bilanz
	changed.emit()
	return true


## id des Zeitalters (Schlüssel in ages.json) mit dieser Nummer; leer, wenn es keins gibt.
func age_id(number: int) -> String:
	for id: String in _ages:
		if int(_ages[id].get("number", 0)) == number:
			return id
	return ""


## Wert nach allen erforschten Effekten: erst alle "add" dazu, dann mit allen "mul" malnehmen.
func stat(stat_name: String, base: float) -> float:
	var known: int = hash([age, researched])
	if known != _sums_of:
		_sums.clear()
		_sums_of = known
	if not _sums.has(stat_name):
		_sums[stat_name] = sum_effects(_effects(), stat_name)
	var sum: Array = _sums[stat_name]
	return (base + float(sum[0])) * float(sum[1])


## Alle Wirkungen, die gerade gelten.
func _effects() -> Array:
	var effects: Array = []
	for id: String in researched:
		effects.append_array(_techs.get(id, {}).get("effects", []))
	return effects


static func apply_effects(effects: Array, stat_name: String, base: float) -> float:
	var sum: Array = sum_effects(effects, stat_name)
	return (base + float(sum[0])) * float(sum[1])


## Was alle Wirkungen zusammen mit diesem Wert machen: [so viel dazu, danach so oft].
static func sum_effects(effects: Array, stat_name: String) -> Array:
	var added: float = 0.0
	var factor: float = 1.0
	for effect: Dictionary in effects:
		if effect.get("stat", "") != stat_name:
			continue
		match String(effect.get("op", "")):
			"add":
				added += float(effect.get("value", 0.0))
			"mul":
				factor *= float(effect.get("value", 1.0))
	return [added, factor]


## Platz für Dorfbewohner ohne Gebäude: "population" des höchsten Zeitalters bis jetzt, das einen Wert hat.
func base_population() -> int:
	for number: int in range(age, 0, -1):
		if age_data(number).has("population"):
			return int(age_data(number)["population"])
	return 0


## Warum dieser Block noch nicht abbaubar ist; leer = er ist es.
func mine_problem(block_data: Dictionary, needs_tech: bool = true) -> String:
	var block_age: int = int(block_data.get("age", 1))
	if block_age > age:
		return from_age(block_age)
	var tool: String = String(block_data.get("required_tool", "none"))
	if needs_tech and tool != "none" and not researched.has(tool):
		return _tech_problem(tool)
	return ""


## Warum dieses Gebäude noch nicht gebaut werden kann; leer = es geht.
func building_problem(building_data: Dictionary) -> String:
	var building_age: int = int(building_data.get("age", 1))
	if building_age > age:
		return from_age(building_age)
	var tech: String = String(building_data.get("requires_tech", ""))
	if not tech.is_empty() and not researched.has(tech):
		return _tech_problem(tech)
	return ""


## Außerhalb des Forschungsfensters: Hier muss man sehen, dass eine Forschung gemeint ist und mit welcher Taste man hinkommt (Magie hat ihr eigenes Fenster).
func _tech_problem(id: String) -> String:
	var tech_age: int = int(_techs.get(id, {}).get("age", 1))
	if is_full_only(tech_age):
		return from_age(tech_age)
	var text: String = GameData.say("Braucht die Forschung „%s“ ({research})") % _tech_name(id)
	return Controls.fill(text.replace("{research}", "{magic}") if String(_techs.get(id, {}).get("category", "")) == "magic" else text)


## Die Forschung, die dafür noch fehlt ("requires_tech"); "" = keine.
func missing_tech(data: Dictionary) -> String:
	var tech: String = String(data.get("requires_tech", ""))
	return "" if researched.has(tech) else tech


## Dasselbe wie _tech_problem in kurz, neben dem Namen der Sache: „Braucht Runenkunde ({magic})“. Die Taste bleibt Platzhalter, für KeyText.
func short_problem(data: Dictionary) -> String:
	var tech: String = missing_tech(data)
	return "" if tech.is_empty() else "%s ({%s})" % [GameData.say("Braucht %s") % _tech_name(tech),
		"magic" if String(_techs.get(tech, {}).get("category", "")) == "magic" else "research"]


## Alle diese Forschungen, die noch fehlen, fürs Forschungsfenster selbst: „Braucht Steinwerkzeug und Feuer“.
func _requires_problem(ids: Array) -> String:
	var lacking: Array = ids.filter(func(id: String) -> bool: return not researched.has(id)).map(_tech_name)
	return "" if lacking.is_empty() else GameData.say("Braucht %s") % listed(lacking)


## Was am Preis dieser Forschung fehlt, Punkte und Rohstoffe zusammen.
func _price_problem(tech: Dictionary, village: Village, inventory: Inventory) -> String:
	var lacking: Dictionary = {}
	if float(tech.get("points", 0)) > points:
		lacking[CostRow.POINTS] = ceili(float(tech["points"]) - points)
	lacking.merge(village.missing(tech.get("cost", {}), inventory))
	return BuildMode.missing_text(lacking, _items)


## „Feuer“, „Feuer und Schmelzen“, „Feuer, Schmelzen und Bronzewerkzeug“.
static func listed(names: Array) -> String:
	return names[0] if names.size() == 1 else GameData.say("%s und %s") % [", ".join(names.slice(0, -1)), names[-1]]


func _tech_name(id: String) -> String:
	return String(_techs.get(id, {}).get("name", id))


func _cost_problem(cost: Dictionary, village: Village, inventory: Inventory) -> String:
	return BuildMode.missing_text(village.missing(cost, inventory), _items)
