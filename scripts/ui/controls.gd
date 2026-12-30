class_name Controls
extends RefCounted
## Tasten: welche Eingaben es gibt (data/controls.json), auf welcher Taste jede liegt (InputMap), wie die heißt und was beim Umlegen gilt.
## Eine Taste ist hier eine Zahl: ihre Lage auf der Tastatur (KEY_…, benannt nach der US-Tastatur) oder, unter 32, eine Maustaste.
## Texte für den Spieler nennen nie eine Taste, sondern die Eingabe: fill("{interact}: öffnen").

const WHEEL: Array[int] = [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]

static var _data: Dictionary


## Eingabe -> "name", "group" (Block auf der Seite „Steuerung“), "scope" (wo sie gilt: "everywhere", "figure", "map", "inventory"),
## "hold" (man hält sie gedrückt), "fixed" (nicht umlegbar), "text" (steht statt der Taste da). Die Reihenfolge ist die auf der Seite.
static func actions() -> Dictionary:
	return _read("actions")


static func is_fixed(action: String) -> bool:
	return actions()[action].has("fixed") or actions()[action].has("text")


## Die Taste, auf der eine Eingabe gerade liegt; 0 = keine.
static func code_of(action: String) -> int:
	return code_in(InputMap.action_get_events(action)[0]) if InputMap.has_action(action) else 0


## Die Taste, auf der sie ohne Zutun des Spielers liegt.
static func default_of(action: String) -> int:
	return code_in(ProjectSettings.get_setting("input/" + action)["events"][0])


## Die Taste in einem Ereignis; 0 = etwas anderes, z. B. eine Mausbewegung.
static func code_in(event: InputEvent) -> int:
	if event is InputEventMouseButton:
		return (event as InputEventMouseButton).button_index
	return (event as InputEventKey).physical_keycode if event is InputEventKey else 0


## Was für eine Eingabe dasteht: die Taste, auf der sie liegt, oder ihr fester "text". form: siehe name_of.
static func text_of(action: String, form: String = "name") -> String:
	return actions()[action]["text"] if actions()[action].has("text") else name_of(code_of(action), form)


## Was auf der Taste steht. form: "name", "short" (höchstens vier Zeichen, für kleine Kästchen) oder "on" (nach „liegt auf“).
## "^" und "´" einer deutschen Tastatur meldet Godot als die US-Tasten an dieser Stelle.
static func name_of(code: int, form: String = "name") -> String:
	var label: int = code
	# Nur Schriftzeichen liegen je nach Tastatur woanders. Ohne Bildschirm (Tests) kennt Godot keine und meldet jedes Mal einen Fehler.
	if code >= KEY_SPACE and code < KEY_SPECIAL and DisplayServer.get_name() != "headless":
		label = DisplayServer.keyboard_get_label_from_physical(code)
	var english: String = "Mouse %d" % code if code < KEY_SPACE else OS.get_keycode_string(label)
	var entry: Dictionary = _read("keys").get(english, {})
	return entry.get(form, entry.get("name", english if label >= KEY_SPECIAL else String.chr(label)))


## Setzt Tasten in einen Text ein: {interact} wird zu dem, was auf der Taste für „Benutzen“ steht. Andere Platzhalter bleiben stehen.
## Mit mark steht jede Taste zwischen Marken, samt ihrem Bild aus "pictures": So findet KeyText sie wieder und zeichnet sie.
static func fill(text: String, mark: bool = false) -> String:
	if not text.contains("{"):
		return text
	text = GameData.say(text)
	var put := func(key: String, label: String) -> String:
		return "\uE000%s\uE001%s\uE002" % [_read("pictures").get(key, ""), label] if mark else label
	for action: String in actions():
		var gap: String = "{%s}" % action
		if text.contains(gap):
			text = text.replace(gap, put.call("" if actions()[action].has("text") else "Mouse %d" % code_of(action), text_of(action)))
	for keys: String in _read("together"):  # „Mausrad hoch/Mausrad runter“ heißt einfach „Mausrad“
		var names: Array = Array(keys.split("/")).map(func(key: String) -> String: return put.call(key, _read("keys")[key]["name"]))
		text = text.replace("/".join(names), put.call(keys, _read("together")[keys]))
	return text


## Liegt auf derselben Taste noch etwas, das zugleich gilt? Das gibt es nur, wenn eine neue Fassung eine Eingabe dorthin legt.
static func is_double(action: String) -> bool:
	return not _rivals(action, code_of(action)).is_empty()


## Legt eine Eingabe auf eine andere Taste. Was dort schon liegt, bekommt dafür die alte: So bleibt nichts ohne Taste.
## Ergebnis: ein Satz für den Spieler. Geht es nicht, bleibt alles, wie es war, und der Satz sagt, warum.
static func rebind(action: String, code: int) -> String:
	var problem: String = _refusal(action, code)
	if not problem.is_empty():
		return problem
	var old: int = code_of(action)
	var codes: Dictionary = {action: code}
	var moved: PackedStringArray = []
	for other: String in [] if code == old else _rivals(action, code):
		var other_name: String = actions()[other]["name"]
		if not _refusal(other, old).is_empty() or _rivals(other, old) != [action]:
			return GameData.say("Auf %s liegt schon %s. Lege zuerst %s um.") % [name_of(code, "on"), other_name, other_name]
		codes[other] = old
		moved.append(other_name)
	Options.set_keys(codes)
	if moved.is_empty():
		return GameData.say("%s liegt jetzt auf %s.") % [actions()[action]["name"], name_of(code, "on")]
	return GameData.say("%s liegt jetzt auf %s, %s dafür auf %s.") % [actions()[action]["name"], name_of(code, "on"),
		GameData.say(" und ").join(moved), name_of(old, "on")]


## Legt die Tasten des Spielers über die Vorgaben. stored: Eingabe -> Taste als Text, wie in options.cfg. Was nicht passt, zählt nicht.
static func apply(stored: Dictionary) -> void:
	InputMap.load_from_project_settings()
	for action: String in stored:
		var text: String = str(stored[action])
		if not text.is_valid_int() or not actions().has(action) or is_fixed(action) or not _refusal(action, text.to_int()).is_empty():
			continue
		var code: int = text.to_int()
		var event: InputEvent = InputEventMouseButton.new() if code < KEY_SPACE else InputEventKey.new()
		event.set("button_index" if code < KEY_SPACE else "physical_keycode", code)
		InputMap.action_erase_events(action)
		InputMap.action_add_event(action, event)
	for action: String in InputMap.get_actions():
		Input.action_release(action)  # das Loslassen der alten Taste käme nicht mehr an: Die Figur liefe von selbst weiter


## Warum diese Eingabe nicht auf dieser Taste liegen kann; "" = es geht, notfalls im Tausch.
static func _refusal(action: String, code: int) -> String:
	if code == KEY_META:
		return "Diese Taste gehört Windows. Nimm eine andere."
	if not _is_key(code):
		return "Diese Taste kennt das Spiel nicht. Nimm eine andere."
	if code in WHEEL and actions()[action].has("hold"):
		return "Das Mausrad geht hier nicht: Diese Taste muss man halten können."
	for other: String in _rivals(action, code):
		if is_fixed(other):
			return GameData.say("%s liegt fest auf %s. Nimm eine andere Taste.") % [actions()[other]["name"], name_of(code, "on")]
	return ""


## Schriftzeichen, F-Tasten und alles, was in der Datei einen deutschen Namen hat. Lautstärke- und Medientasten gehören nicht dazu.
static func _is_key(code: int) -> bool:
	if code < KEY_SPACE:
		return _read("keys").has("Mouse %d" % code)
	var english: String = OS.get_keycode_string(code)
	return code < KEY_UNKNOWN and OS.find_keycode_from_string(english) == code \
		and (code < KEY_SPECIAL or (code >= KEY_F1 and code <= KEY_F35) or _read("keys").has(english))


## Andere Eingaben auf dieser Taste, die zugleich gelten. Q dreht die Karte und löst eine Fähigkeit aus, das stört sich nicht.
static func _rivals(action: String, code: int) -> Array:
	var scope: String = actions()[action]["scope"]
	return actions().keys().filter(func(other: String) -> bool:
		return other != action and code_of(other) == code and (actions()[other]["scope"] == scope or "everywhere" in [scope, actions()[other]["scope"]]))


static func _read(part: String) -> Dictionary:
	if _data.is_empty():
		_data = GameData.load_json(GameData.CONTROLS_PATH)
	return _data[part]
