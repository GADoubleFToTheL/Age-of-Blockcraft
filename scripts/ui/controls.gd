class_name Controls
extends RefCounted
## Tasten: welche Eingaben es gibt (data/controls.json) und wie die Taste heißt, auf der jede gerade liegt (InputMap).
## Eine Taste ist hier eine Zahl: ihre Lage auf der Tastatur (KEY_…, benannt nach der US-Tastatur) oder, unter 32, eine Maustaste.

static var _data: Dictionary


## Eingabe -> "name", "group" (Block auf der Seite „Steuerung“), "scope" (wo sie gilt: "everywhere", "figure", "map", "inventory"),
## "hold" (man hält sie gedrückt), "fixed" (nicht umlegbar), "text" (steht statt der Taste da). Die Reihenfolge ist die auf der Seite.
static func actions() -> Dictionary:
	return _read("actions")


## Die Taste, auf der eine Eingabe gerade liegt; 0 = keine.
static func code_of(action: String) -> int:
	var events: Array[InputEvent] = InputMap.action_get_events(action) if InputMap.has_action(action) else ([] as Array[InputEvent])
	return 0 if events.is_empty() else code_in(events[0])


## Die Taste in einem Ereignis; 0 = etwas anderes, z. B. eine Mausbewegung.
static func code_in(event: InputEvent) -> int:
	if event is InputEventMouseButton:
		return (event as InputEventMouseButton).button_index
	return (event as InputEventKey).physical_keycode if event is InputEventKey else 0


## Was für eine Eingabe dasteht: die Taste, auf der sie liegt, oder ihr fester "text".
static func text_of(action: String) -> String:
	return actions()[action].get("text", name_of(code_of(action)))


## Was auf der Taste steht, auf Deutsch. "^" und "´" einer deutschen Tastatur meldet Godot als die US-Tasten an dieser Stelle.
static func name_of(code: int) -> String:
	var names: Dictionary = _read("keys")
	if code < KEY_SPACE:
		return names.get("Mouse %d" % code, "?")
	# Nur Schriftzeichen liegen je nach Tastatur woanders. Ohne Bildschirm (Tests) kennt Godot keine und meldet jedes Mal einen Fehler.
	var is_sign: bool = code < KEY_SPECIAL
	var label: int = DisplayServer.keyboard_get_label_from_physical(code) if is_sign and DisplayServer.get_name() != "headless" else code
	var english: String = OS.get_keycode_string(label)
	return names.get(english, String.chr(label) if is_sign else english)


static func _read(part: String) -> Dictionary:
	if _data.is_empty():
		_data = GameData.load_json(GameData.CONTROLS_PATH)
	return _data[part]
