class_name GameData
extends RefCounted
## Liest die JSON-Dateien aus data/.

const BLOCKS_PATH: String = "res://data/blocks.json"
const SETTINGS_PATH: String = "res://data/settings.json"
const ITEMS_PATH: String = "res://data/items.json"
const BUILDINGS_PATH: String = "res://data/buildings.json"
const UNITS_PATH: String = "res://data/units.json"
const PLAYER_PATH: String = "res://data/player.json"
const TECHS_PATH: String = "res://data/techs.json"
const AGES_PATH: String = "res://data/ages.json"
const MILESTONES_PATH: String = "res://data/milestones.json"
const ENCHANTMENTS_PATH: String = "res://data/enchantments.json"
const AI_PATH: String = "res://data/ai.json"
const WORK_PATH: String = "res://data/work.json"
const MODES_PATH: String = "res://data/modes.json"
const DIFFICULTIES_PATH: String = "res://data/difficulties.json"
const WORLD_PATH: String = "res://data/world.json"
const DAYLIGHT_PATH: String = "res://data/daylight.json"
const RECIPES_PATH: String = "res://data/recipes.json"
const SOUNDS_PATH: String = "res://data/sounds.json"
const CLASSES_PATH: String = "res://data/classes.json"
const CONTROLS_PATH: String = "res://data/controls.json"
const GUIDE_PATH: String = "res://data/guide.json"
const MENU_PATH: String = "res://data/menu.json"


static func load_json(path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is Dictionary:
		return data
	push_error("Datei fehlt oder ist kein gültiges JSON-Objekt: %s" % path)
	return {}


## Der gewählte Spielmodus aus data/modes.json (ohne Startbildschirm: "normal").
static func mode() -> Dictionary:
	return load_json(MODES_PATH).get(GameSession.mode_id, {})


## Wie load_json, aber mit den Faktoren von Spielmodus und Schwierigkeitsgrad verrechnet (GameMode). So liest das Spiel seine
## Daten. Ohne Angabe gelten die gewählten; ein unbekannter Schwierigkeitsgrad ändert nichts, das ist dann „Mittel“.
## Beim Gegner liegt vorher über dem, was für alle gilt, was sein Volk anders macht ("nations"). Kennt diese Fassung es nicht, sind es die Eberleute.
## Ein Modus kann das Volk festlegen ("nation"): „Schnell“ ist nach einer Viertelstunde aus, und so früh kommen nur die Eberleute.
## Bei den Einstellungen gilt zuletzt, was der Spieler selbst eingestellt hat (Options).
static func load_game(path: String, mode_id: String = GameSession.mode_id, difficulty_id: String = GameSession.difficulty_id) -> Dictionary:
	var data: Dictionary = load_json(path)
	var mode: Dictionary = load_json(MODES_PATH).get(mode_id, {})
	if path == AI_PATH:
		var nation: Dictionary = data["nations"].get(mode.get("nation", GameSession.nation), data["nations"][GameSession.DEFAULT_NATION])
		nation["attack"].merge(data["attack"])
		data.merge(nation, true)
	for chosen: Dictionary in [mode, load_json(DIFFICULTIES_PATH).get(difficulty_id, {})]:
		data = GameMode.scaled(path, data, chosen.get("factors", {}))
	return Options.over(data) if path == SETTINGS_PATH else data
