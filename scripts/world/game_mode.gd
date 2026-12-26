class_name GameMode
extends RefCounted
## Spielmodus (data/modes.json): Ziel und Tempo einer Partie. Schwierigkeitsgrad (data/difficulties.json): wie stark der Gegner ist.
## Beides sind Faktoren ("factors"), die beim Einlesen auf Zahlen der anderen Daten-Dateien wirken –
## so braucht kein Modus eigene Kopien von buildings.json und Co.

## Faktor -> Datei und Weg zur Zahl ("*" = jeder Eintrag; in einer Liste nennt der Weg das Feld, das ein Eintrag haben muss).
const RULES: Array = [
	["build_time", GameData.BUILDINGS_PATH, ["*", "build_time"]],
	["recipe_time", GameData.BUILDINGS_PATH, ["*", "recipe", "seconds"]],
	["research_points", GameData.BUILDINGS_PATH, ["*", "research_per_second"]],
	["train_time", GameData.UNITS_PATH, ["*", "train_time"]],
	["research_points", GameData.MILESTONES_PATH, ["*", "points"]],
	["research_points", GameData.ITEMS_PATH, ["*", "research_value"]],
	["research_points", GameData.CLASSES_PATH, ["experience", "block"]],  # "milestone" nicht: dessen Punkte sind schon verrechnet
	["research_points", GameData.CLASSES_PATH, ["experience", "building"]],
	["research_points", GameData.CLASSES_PATH, ["experience", "enemy"]],
	["research_points", GameData.CLASSES_PATH, ["experience", "enemy_building"]],
	["regrow_time", GameData.WORLD_PATH, ["trees", "regrow_seconds"]],
	["regrow_time", GameData.WORLD_PATH, ["trees", "grow_seconds"]],
	["find_time", GameData.WORLD_PATH, ["finds", "*", "minute"]],
	["research_points", GameData.WORLD_PATH, ["finds", "*", "points"]],
	["first_attack", GameData.AI_PATH, ["attack", "first_after"]],
	["attack_pause", GameData.AI_PATH, ["attack", "pause"]],
	["attack_size", GameData.AI_PATH, ["attack", "size"]],
	["attack_size", GameData.AI_PATH, ["attack", "growth"]],
	["enemy_soldiers", GameData.AI_PATH, ["plan", "train", "count"]],
	["enemy_guard", GameData.AI_PATH, ["attack", "guard"]],
	["enemy_wait", GameData.AI_PATH, ["plan", "after", "after"]],
	["enemy_tree_radius", GameData.AI_PATH, ["tree_radius"]],
]
const GOALS: Array[String] = ["main_building", "all_buildings", "age", "none"]


## Kopie von data, in der die Zahlen dieser Datei mit den Faktoren malgenommen sind.
static func scaled(path: String, data: Dictionary, factors: Dictionary) -> Dictionary:
	var result: Dictionary = data.duplicate(true)
	for rule: Array in RULES:
		if rule[1] == path and factors.has(rule[0]):
			_scale(result, rule[2], float(factors[rule[0]]))
	return result


static func _scale(node: Variant, keys: Array, factor: float) -> void:
	var key: String = keys[0]
	if node is Array:
		for entry: Dictionary in node:
			if entry.has(key):
				_scale(entry, keys.slice(1), factor)
		return
	if not node is Dictionary:
		return
	if keys.size() > 1:
		for child: Variant in (node.keys() if key == "*" else [key]):
			_scale(node.get(child), keys.slice(1), factor)
	elif node.has(key):
		node[key] = float(node[key]) * factor


## Das Ziel, wie es auf dem Ladebild und zu Beginn als Hinweis steht. Wer gewonnen hat, hat keins mehr.
static func goal_text(mode: Dictionary, won: bool) -> String:
	return "Gewonnen – du spielst weiter." if won else String(mode.get("goal_text", ""))


## Beschreibung eines Schwierigkeitsgrads mit den Minuten, die in diesem Spielmodus gelten: {attack} = so lange kein Angriff,
## {bronze} = vorher steigt der Gegner nicht in die Bronzezeit auf. Angefangene Minuten zählen nicht mit.
static func difficulty_text(mode_id: String, difficulty_id: String) -> String:
	var ai: Dictionary = GameData.load_game(GameData.AI_PATH, mode_id, difficulty_id)
	var bronze: Array = ai["plan"].filter(func(step: Dictionary) -> bool: return int(step.get("advance", 0)) == 2)
	return Controls.fill(String(GameData.load_json(GameData.DIFFICULTIES_PATH).get(difficulty_id, {}).get("description", "")).format({
		"attack": floori(float(ai["attack"]["first_after"]) / 60.0), "bronze": floori(float(bronze[0].get("after", 0.0)) / 60.0)}))


## Spielende nach dem Ziel des Modus ("goal"): "won", "lost" oder "" (läuft noch).
## - "main_building": Sieg, wenn das Hauptlager des Gegners zerstört ist.
## - "all_buildings": Sieg erst, wenn der Gegner gar kein Gebäude mehr hat.
## - "age": Sieg, wer zuerst das Zeitalter "goal_age" erreicht (das Hauptlager zu zerstören zählt auch).
##   Haben es beide erreicht, entscheidet das Zeitalter nichts mehr: es bleibt bei dem, was zuerst gemeldet wurde.
## - "none": kein Spielende.
## Bei jedem Ziel außer "none" gewinnt auch, wessen Großes Portal fünf Minuten stand (portal, enemy_portal). Das eigene zählt auch dann noch, wenn
## das des Gegners früher fertig war: Wer nach „Verloren“ weiterspielt, kann noch gewinnen.
## Niederlage (außer bei "none"): alle eigenen Lager zerstört – ohne je eins gebaut zu haben, kann man nicht verlieren.
static func outcome(mode: Dictionary, enemy_main_destroyed: bool, enemy_buildings: int, had_storehouse: bool,
		has_storehouse: bool, age: int = 1, enemy_age: int = 1, portal: bool = false, enemy_portal: bool = false) -> String:
	var goal: String = String(mode.get("goal", "main_building"))
	var goal_age: int = int(mode.get("goal_age", 2))
	if goal == "none":
		return ""
	if enemy_main_destroyed and (goal != "all_buildings" or enemy_buildings == 0):
		return "won"
	if portal or enemy_portal:
		return "won" if portal else "lost"
	if goal == "age" and (age >= goal_age) != (enemy_age >= goal_age):
		return "won" if age >= goal_age else "lost"
	return "lost" if had_storehouse and not has_storehouse else ""
