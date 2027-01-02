class_name GameData
extends RefCounted
## Liest die JSON-Dateien aus data/ und übersetzt: assets/texte/en.po hat zu jedem deutschen Text den englischen (TECHNIK.md, „Sprachen“).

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
		if Program.demo:
			_lay_demo_over(data)
		return data if TranslationServer.get_locale().begins_with("de") else _translated(data, path.get_file().get_basename())
	push_error("Datei fehlt oder ist kein gültiges JSON-Objekt: %s" % path)
	return {}


## In der Probefassung gilt, was ein Eintrag unter "demo" anders sagt, zum Beispiel ohne das Große Portal (modes.json).
static func _lay_demo_over(entry: Dictionary) -> void:
	for inner: Variant in entry.values():
		if inner is Dictionary:
			_lay_demo_over(inner)
	entry.merge(entry.get("demo", {}), true)


## Ein Text in der Sprache des Spielers. Steht er für sich allein in einem Label oder Knopf, übersetzt Godot ihn selbst. Nötig ist say,
## wo etwas in ihn eingesetzt oder an ihn gehängt wird, und zwar vorher: GameData.say("Stufe %d") % level. Außerdem um jedes kleine
## Wort für sich: tools/texte.py hielte es für eine Kennung. context trennt gleiche Wörter, die Verschiedenes meinen.
static func say(text: String, context: String = "") -> String:
	return TranslationServer.translate(text, context)


## Eine Zahl mit Bruchteil, wie man sie hier schreibt: aus „3.5“ wird auf Deutsch „3,5“, aus „3.0“ eine „3“.
static func decimal(number: String) -> String:
	return number.trim_suffix(".0").replace(".", say(",", "Dezimalzeichen"))


## Tage in einem Text, wie man sie hier schreibt. Gespeichert sind sie immer wie auf Deutsch: „24.12.2026 14:03“.
static func dated(text: String) -> String:
	return RegEx.create_from_string("(\\d\\d)\\.(\\d\\d)\\.(\\d{4})").sub(text, say("$1.$2.$3", "Datum"))


## Übersetzt jeden Text, der in der Tabelle steht, auch mit dem Namen der Datei als Zusatz. Kennungen stehen nicht darin, das prüft
## tools/texte.py. Heißen Einzahl und Mehrzahl auf Deutsch gleich („Splitter“), hat die zweite den Zusatz „Mehrzahl“, und "short" hat immer
## den Zusatz „Kurzname“: „Pos1“ heißt auf Englisch „Home“, und das passt nicht ins kleine Kästchen.
static func _translated(value: Variant, context: String) -> Variant:
	if value is String:
		var own: String = say(value, context)
		return say(value) if own == value else own
	if value is Dictionary:
		for key: Variant in value:
			value[key] = _translated(value[key], "Kurzname" if str(key) == "short" else context)
	elif value is Array:
		var same: bool = value.size() == 2 and value[0] is String and value[1] is String and value[0] == value[1]
		for i: int in value.size():
			value[i] = _translated(value[i], "Mehrzahl" if same and i == 1 else context)
	return value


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
		data["plan"] += data.get("plan_more", [])  # nur in der Probefassung: Ersatz für die Soldaten späterer Zeitalter
	for chosen: Dictionary in [mode, load_json(DIFFICULTIES_PATH).get(difficulty_id, {})]:
		data = GameMode.scaled(path, data, chosen.get("factors", {}))
	return Options.over(data) if path == SETTINGS_PATH else data
