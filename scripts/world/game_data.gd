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
const WORLD_PATH: String = "res://data/world.json"
const RECIPES_PATH: String = "res://data/recipes.json"
const SOUNDS_PATH: String = "res://data/sounds.json"
const CLASSES_PATH: String = "res://data/classes.json"


static func load_json(path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is Dictionary:
		return data
	push_error("Datei fehlt oder ist kein gültiges JSON-Objekt: %s" % path)
	return {}


## Der gewählte Spielmodus aus data/modes.json (ohne Startbildschirm: "normal").
static func mode() -> Dictionary:
	return load_json(MODES_PATH).get(GameSession.mode_id, {})


## Wie load_json, aber mit dem Tempo des gewählten Spielmodus verrechnet (GameMode). So liest das Spiel seine Daten.
static func load_game(path: String) -> Dictionary:
	return GameMode.scaled(path, load_json(path), mode().get("factors", {}))
