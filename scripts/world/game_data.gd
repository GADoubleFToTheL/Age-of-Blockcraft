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
const WORLD_PATH: String = "res://data/world.json"


static func load_json(path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is Dictionary:
		return data
	push_error("Datei fehlt oder ist kein gültiges JSON-Objekt: %s" % path)
	return {}
