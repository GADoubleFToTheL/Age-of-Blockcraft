class_name Hero
extends Research
## Klasse der Spielfigur (data/classes.json): Erfahrung, Stufen und der eigene Baum mit Fähigkeiten und Verbesserungen.
## Aufgebaut wie die Forschung des Dorfes: "age" ist hier die Stufe, "points" sind freie Klassenpunkte und "researched"
## die gelernten Felder. Alles wirkt nur auf die Figur (Player.stat), nie auf das ganze Dorf.
## Ohne Klasse (Tests, Welt ohne Startbildschirm) ändert er keinen einzigen Wert.

signal level_up(level: int)

## Werte, die es zusätzlich zu Research.STATS nur für die Figur gibt. Dazu kommen die Zahlen der Fähigkeiten als
## „Fähigkeit.Zahl“, z. B. "fireball.radius" (siehe ability).
const HERO_STATS: Array[String] = ["max_health", "health_regen", "health_regen_delay", "jump", "attack_cooldown", "reach", "wear",
	"ranged_damage", "ranged_cooldown", "ammo_saved", "recipe_speed", "energy", "energy_regen", "energy_on_hit",
	"energy_on_block", "energy_on_shot", "ability_power"]
const ABILITY_SLOTS: int = 3  ## Fähigkeiten auf Tasten ("slot" 1 bis 3): Eingaben ability_1 bis ability_3
const POWERED: Array[String] = ["damage", "heal", "repair"]  ## diese Zahlen einer Fähigkeit wachsen mit der Stufe

var class_id: String = ""  ## id aus "classes"; "" = ohne Klasse
var xp: float = 0.0  ## Erfahrung seit Beginn der Partie
var village: Village = null  ## Dorf der Figur: Mehr Schaden aus seiner Forschung gilt auch für ihre Fähigkeiten

var _config: Dictionary
var _class: Dictionary


func _init(config: Dictionary = {}, id: String = "", items: Dictionary = {}) -> void:
	_config = config
	_class = config.get("classes", {}).get(id, {})
	class_id = "" if _class.is_empty() else id
	var nodes: Dictionary = (_class.get("tree", {}) as Dictionary).duplicate(true)
	for node_id: String in nodes:
		var node: Dictionary = nodes[node_id]
		node["age"] = int(node.get("level", 1))
		node["points"] = 0 if bool(node.get("free", false)) else 1
		if bool(node.get("free", false)):
			researched[node_id] = true
	super(nodes, {}, items)


## Eine Angabe aus dem Eintrag der Klasse, z. B. "name" oder "model".
func info(key: String, fallback: Variant = null) -> Variant:
	return _class.get(key, fallback)


## Grundwert für alle Klassen, z. B. "energy".
func base(key: String) -> float:
	return float(_config.get(key, 0.0))


## Stufe und freie Punkte ergeben sich aus der Erfahrung und werden deshalb nicht gespeichert.
func save_state() -> Dictionary:
	return {"xp": xp, "learned": researched.keys()}


## Felder, die es nicht mehr gibt, fallen weg; ihr Punkt ist dann wieder frei.
func load_state(state: Dictionary) -> void:
	xp = float(state.get("xp", 0.0))
	age = level_for(xp, _config.get("levels", []))
	for id: String in state.get("learned", []):
		if _techs.has(id):
			researched[id] = true
	points = maxf(0.0, age - 1 - _spent())
	changed.emit()


static func level_for(experience: float, levels: Array) -> int:
	return maxi(1, levels.filter(func(needed: float) -> bool: return experience >= needed).size())


## Erfahrung für ein Ereignis (kind aus "experience" in classes.json); amount ist dessen Größe: Härte des Blocks,
## Bauzeit des Gebäudes, Punkte des Meilensteins, Leben des besiegten Gegners.
func gain(kind: String, amount: float) -> void:
	var gained: float = amount * float(_config.get("experience", {}).get(kind, 0.0))
	if class_id.is_empty() or gained <= 0.0:
		return
	var before: int = floori(xp)
	xp += gained
	var level: int = level_for(xp, _config.get("levels", []))
	var risen: bool = level > age
	points += level - age
	age = level
	if floori(xp) != before or risen:
		changed.emit()
	if risen:
		level_up.emit(level)


func age_name(number: int) -> String:
	return GameData.say("Stufe %d") % number


## Was bis zur nächsten Stufe fehlt (steht im Klassenbaum neben der Stufe).
func advance_problem(_village: Village, _inventory: Inventory) -> String:
	var levels: Array = _config.get("levels", [])
	return GameData.say("höchste Stufe erreicht") if age >= levels.size() else GameData.say("noch %d Erfahrung bis Stufe %d") % [ceili(float(levels[age]) - xp), age + 1]


## Zeile für die Anzeige, z. B. „Magier · Stufe 3 · Erfahrung 45/550 · 1 Punkt frei (K)“.
func status_text() -> String:
	var levels: Array = _config.get("levels", [])
	var text: String = GameData.say("%s · Stufe %d") % [info("name", "?"), age]
	if age < levels.size():
		var start: float = float(levels[age - 1])
		text += GameData.say(" · Erfahrung %d/%d") % [floori(xp - start), roundi(float(levels[age]) - start)]
	return text if points < 1.0 else Controls.fill(GameData.say("%s · %d %s frei ({class_tree})") % [text, roundi(points),
		GameData.say("Punkt" if roundi(points) == 1 else "Punkte")])


## Klasse, Stufe und alle gelernten Felder.
func _effects() -> Array:
	var effects: Array = (_class.get("effects", []) as Array).duplicate()
	for i: int in age - 1:
		effects.append_array(_config.get("per_level", []))
	for id: String in researched:
		effects.append_array(_techs.get(id, {}).get("effects", []))
	return effects


## Feld mit der Fähigkeit auf dieser Taste (1 bis 3), ob gelernt oder nicht; "" = keine.
func ability_on(slot: int) -> String:
	for id: String in _techs:
		if int(_techs[id].get("ability", {}).get("slot", 0)) == slot:
			return id
	return ""


## Die Fähigkeit dieses Feldes mit allen Zahlen, wie sie gerade gelten: Verbesserungen und Stufe sind verrechnet.
func ability(id: String) -> Dictionary:
	var result: Dictionary = (_techs.get(id, {}).get("ability", {}) as Dictionary).duplicate()
	for key: String in result:
		if result[key] is float:
			result[key] = stat("%s.%s" % [id, key], result[key]) * (stat("ability_power", 1.0) if key in POWERED else 1.0)
	if village != null and result.has("damage"):
		result["damage"] = village.stat("damage", result["damage"])
	return result


## Beschreibung eines Feldes; bei Fähigkeiten stehen für {damage}, {radius} … die Zahlen, die gerade gelten, und dahinter die Wartezeit.
func description(id: String) -> String:
	var values: Dictionary = ability(id)
	for key: String in values:
		values[key] = GameData.decimal("%.1f" % values[key]) if values[key] is float else values[key]
	var text: String = String(_techs.get(id, {}).get("description", "")).format(values)
	return text if values.is_empty() else GameData.say("%s Wartezeit: %s s.") % [text, values["cooldown"]]


## Umlernen kostet "respec_cost" für jedes gelernte Feld, das einen Punkt gekostet hat.
func respec_cost() -> Dictionary:
	var cost: Dictionary = {}
	for item_id: String in _config.get("respec_cost", {}):
		cost[item_id] = int(_config["respec_cost"][item_id]) * _spent()
	return cost


func respec_problem(village: Village, inventory: Inventory) -> String:
	return "Noch keine Punkte verteilt" if _spent() == 0 else _cost_problem(respec_cost(), village, inventory)


## Alle Punkte zurück, die Rohstoffe sind weg. false, wenn es nicht geht.
func respec(village: Village, inventory: Inventory) -> bool:
	if not respec_problem(village, inventory).is_empty() or not village.pay(respec_cost(), inventory):
		return false
	points += _spent()
	for id: String in researched.keys():
		if _is_paid(id):
			researched.erase(id)
	changed.emit()
	return true


func _is_paid(id: String) -> bool:
	return int(_techs[id]["points"]) > 0


func _spent() -> int:
	return researched.keys().filter(_is_paid).size()


func _price_problem(tech: Dictionary, _village: Village, _inventory: Inventory) -> String:
	return "Kein Klassenpunkt frei" if float(tech["points"]) > points else ""
