class_name Options
extends Node
## Die Einstellungen des Spielers. Die Vorgaben stehen in data/settings.json, in user://options.cfg nur, was er anders haben will: So
## kommen bessere Vorgaben aus einer neuen Fassung auch bei ihm an. GameData.load_game legt beides übereinander (over).
## Was am Fenster hängt, stellt dieser Knoten selbst ein; Figur und Welt hören auf changed.
## Kein Autoload, wie Sounds: Er entsteht beim ersten Start und bleibt beim Wechsel zwischen Startbildschirm und Welt.

signal changed(settings: Dictionary)  ## etwas ist umgestellt; settings wie aus GameData.load_game

const SCREEN_FPS: float = -1.0  ## so viele Bilder je Sekunde, wie der Bildschirm zeigt
const UNLIMITED_FPS: float = 0.0
## Was der Spieler einstellen darf, je Abschnitt der Datei: eine Auswahl oder ein Bereich. Steht dort etwas anderes, gilt die Vorgabe.
const CHOICES: Dictionary = {
	"language": {"locale": ["de", "en", "auto"]},  # "auto": wie der PC, siehe over
	"display": {"fullscreen": [true, false], "ui_scale": [0.8, 0.9, 1.0, 1.1], "fov": {"from": 60.0, "to": 90.0},
		"night_brightness": {"from": 0.7, "to": 2.0}, "guide": [true, false]},
	"mouse": {"sensitivity": {"from": 0.05, "to": 2.0}, "invert": [true, false]},
	"volume": {"master": {"from": 0.0, "to": 1.0}, "effects": {"from": 0.0, "to": 1.0}, "music": {"from": 0.0, "to": 1.0}},
	"graphics": {"view_distance": [96.0, 128.0, 160.0, 192.0], "shadows": ["off", "simple", "fine"], "smooth": [false, true],
		"resolution": [0.5, 0.75, 1.0], "max_fps": [30.0, 60.0, 120.0, SCREEN_FPS, UNLIMITED_FPS]},
}
const DEFAULT_PRESET: String = "medium"  ## diese Grafik-Stufe gilt, solange der Spieler keine wählt
const WINDOW_SIZE := Vector2i(1280, 720)  ## ohne Vollbild
const SAVE_DELAY: float = 0.5  ## Sekunden: Ein gezogener Regler ändert sich viele Male, geschrieben wird erst danach

static var path: String = "user://options.cfg"  ## Tests schreiben woanders hin
static var _node: Options
static var _unsaved: Dictionary = {}  ## Abschnitt -> Name -> Wert als Text, noch nicht in der Datei; null = wieder die Vorgabe
static var _fullscreen: bool = true  ## so startet das Spiel (project.godot)
static var _system: String = language_of(TranslationServer.get_locale())  ## Sprache des PCs, gelesen vor dem ersten Umstellen

var _save_in: float = 0.0


static func start(tree: SceneTree) -> Options:
	if not is_instance_valid(_node):
		_node = Options.new()
		_node.name = "Options"
		_node.process_mode = Node.PROCESS_MODE_ALWAYS  # F11 und das Speichern auch im Esc-Menü
		tree.root.add_child.call_deferred(_node)  # beim Start ist die Wurzel noch beschäftigt
		var settings: Dictionary = GameData.load_game(GameData.SETTINGS_PATH)
		for section: String in ["language", "display", "graphics", "keys"]:
			_apply(section, settings)
	return _node


## Deutsch bleibt Deutsch, auch in Österreich und der Schweiz. Für alle anderen gibt es bisher nur Englisch.
static func language_of(locale: String) -> String:
	return "de" if locale.begins_with("de") else "en"


## Legt die Werte des Spielers über die Vorgaben: erst die Grafik-Stufe, dann, was er einzeln eingestellt hat. "preset" und "name" bei
## "graphics" nennen danach die Stufe; hat er davon abweichende Werte, ist "preset" leer.
static func over(settings: Dictionary) -> Dictionary:
	var stored: Dictionary = _stored()
	var graphics: Dictionary = settings["graphics"]
	var preset: Variant = _parsed(stored, "graphics", "preset")
	graphics["preset"] = preset if settings["graphics_presets"].has(preset) else DEFAULT_PRESET
	graphics.merge(settings["graphics_presets"][graphics["preset"]], true)
	for section: String in CHOICES:
		var values: Dictionary = _values(settings, section)
		for key: String in CHOICES[section]:
			var value: Variant = _parsed(stored, section, key)
			if not _is_allowed(CHOICES[section][key], value) or value == values[key]:
				continue
			values[key] = value
			if section == "graphics" and key != "max_fps":  # die Bildrate gehört zu keiner Stufe
				graphics.merge({"preset": "", "name": "Eigene Werte"}, true)
	if settings["language"]["locale"] == "auto":
		settings["language"]["locale"] = _system
	return settings


## Stellt einen Wert um. Er wirkt sofort und steht kurz danach in der Datei, die Vorgabe selbst nie.
static func set_value(section: String, key: String, value: Variant) -> void:
	_put(section, key, null)
	if _values(GameData.load_game(GameData.SETTINGS_PATH), section)[key] != value:
		_put(section, key, var_to_str(value))
	_announce(section)


## Wählt eine Grafik-Stufe. Was der Spieler einzeln eingestellt hat, gilt dann nicht mehr, nur die Bildrate bleibt.
static func set_preset(id: String) -> void:
	for key: String in CHOICES["graphics"]:
		if key != "max_fps":
			_put("graphics", key, null)
	_put("graphics", "preset", null if id == DEFAULT_PRESET else var_to_str(id))
	_announce("graphics")


## Legt Eingaben auf andere Tasten (Eingabe -> Taste, siehe Controls.rebind).
static func set_keys(codes: Dictionary) -> void:
	for action: String in codes:
		_put("keys", action, null if codes[action] == Controls.default_of(action) else str(codes[action]))
	_announce("keys")


## Zurück zur Vorgabe.
static func reset(section: String) -> void:
	for key: String in _stored().get(section, {}):
		_put(section, key, null)
	_announce(section)


## Schreibt, was noch nicht in der Datei steht. false = hat nicht geklappt, dann bleibt es vorgemerkt.
static func save() -> bool:
	if _unsaved.is_empty():
		return true
	var stored: Dictionary = _stored()
	# Lässt sie sich gerade nicht lesen (ein Virenwächter hält sie fest), fehlte beim Schreiben alles, was schon drinsteht.
	var readable: bool = FileAccess.get_open_error() == OK or not FileAccess.file_exists(path)
	var lines: PackedStringArray = []
	for section: String in stored:
		lines.append("[%s]" % section)
		for key: String in stored[section]:
			if stored[section][key] != null:
				lines.append("%s=%s" % [key, stored[section][key]])
	if not (readable and SaveGame.write_file(path + ".tmp", "\n".join(lines).to_utf8_buffer()) and SaveGame.move(path + ".tmp", path)):
		Program.note("Die Einstellungen ließen sich nicht speichern")
		return false
	_unsaved.clear()
	return true


func _process(delta: float) -> void:
	_save_in -= delta
	if _save_in <= 0.0 and not save():
		_save_in = 60.0  # Laufwerk voll: nicht in jedem Bild versuchen


func _exit_tree() -> void:
	save()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("fullscreen"):
		set_value("display", "fullscreen", not _fullscreen)
		get_viewport().set_input_as_handled()


## Datei und Ungeschriebenes zusammen: Abschnitt -> Name -> Wert als Text. Zeile für Zeile, denn ConfigFile hört an der ersten kaputten
## auf und verlöre alles danach. Als Text, damit beim Schreiben auch erhalten bleibt, was diese Fassung nicht kennt.
static func _stored() -> Dictionary:
	var result: Dictionary = {}
	var section: Dictionary = {}
	# Ohne die Datei gilt die Zwischendatei: Windows löscht beim Ersetzen erst die alte, dazwischen kann der Strom ausfallen.
	for line: String in FileAccess.get_file_as_string(path if FileAccess.file_exists(path) else path + ".tmp").split("\n"):
		line = line.strip_edges()
		if line.begins_with("["):
			section = result.get_or_add(line.trim_prefix("[").trim_suffix("]"), {})
		elif line.contains("="):
			section[line.get_slice("=", 0).strip_edges()] = line.substr(line.find("=") + 1).strip_edges()
	for name_of: String in _unsaved:
		(result.get_or_add(name_of, {}) as Dictionary).merge(_unsaved[name_of], true)
	return result


## Zahlen immer mit Komma, wie aus JSON; null = nichts gespeichert oder nicht lesbar.
static func _parsed(stored: Dictionary, section: String, key: String) -> Variant:
	var text: Variant = stored.get(section, {}).get(key)
	var value: Variant = null if text == null else str_to_var(text)
	return float(value) if value is int else value


static func _is_allowed(choice: Variant, value: Variant) -> bool:
	if choice is Array:
		return choice.has(value)
	return value is float and value >= choice["from"] and value <= choice["to"]


## Die Lautstärke heißt in data/settings.json "sound".
static func _values(settings: Dictionary, section: String) -> Dictionary:
	return settings["sound" if section == "volume" else section]


static func _put(section: String, key: String, text: Variant) -> void:
	(_unsaved.get_or_add(section, {}) as Dictionary)[key] = text


static func _announce(section: String) -> void:
	var node: Options = start(Engine.get_main_loop() as SceneTree)
	var settings: Dictionary = GameData.load_game(GameData.SETTINGS_PATH)
	_apply(section, settings)
	node._save_in = SAVE_DELAY
	node.changed.emit(settings)


static func _apply(section: String, settings: Dictionary) -> void:
	var window: Window = (Engine.get_main_loop() as SceneTree).root
	match section:
		"language":
			TranslationServer.set_locale(settings["language"]["locale"])
			Controls._data = {}  # die Namen der Tasten liest es dann neu, in der neuen Sprache
		"display":
			window.content_scale_factor = settings["display"]["ui_scale"]
			if settings["display"]["fullscreen"] != _fullscreen:
				_fullscreen = not _fullscreen
				_show_fullscreen(window)
		"volume":
			Sounds.load_volumes(settings["sound"])
		"keys":
			Controls.apply(_stored().get("keys", {}))
		"graphics":
			var graphics: Dictionary = settings["graphics"]
			# Nicht mit MSAA: Das zeichnet helle Linien an jede Blockkante.
			window.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if graphics["smooth"] else Viewport.SCREEN_SPACE_AA_DISABLED
			window.scaling_3d_scale = graphics["resolution"]
			Engine.max_fps = maxi(int(graphics["max_fps"]), 0)
			var vsync: DisplayServer.VSyncMode = DisplayServer.VSYNC_DISABLED if graphics["max_fps"] == UNLIMITED_FPS else DisplayServer.VSYNC_ENABLED
			if DisplayServer.window_get_vsync_mode() != vsync:  # neu setzen baut den Bildspeicher neu auf, das ruckelt
				DisplayServer.window_set_vsync_mode(vsync)


static func _show_fullscreen(window: Window) -> void:
	window.mode = Window.MODE_EXCLUSIVE_FULLSCREEN if _fullscreen else Window.MODE_WINDOWED
	var room: Rect2i = DisplayServer.screen_get_usable_rect(window.current_screen)
	if not _fullscreen and room.has_area():  # ohne Bildschirm (Tests) gibt es keinen Platz
		window.borderless = false  # das Vollbild schaltet den Rahmen ab
		window.size = WINDOW_SIZE.min(Vector2i(room.size * 0.9))
		window.position = room.position + (room.size - window.size) / 2
