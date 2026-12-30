class_name SaveCard
extends PanelContainer
## Karte eines Speicherplatzes: Bild der Klasse, wer und was darin steckt, rechts wann gespeichert wurde und darunter Platz für Knöpfe. Liegt
## dort noch ein zweites Spiel, steht es kleiner auf derselben Karte. Für die Liste der Spielstände und die Fragen vor dem Löschen und
## Überschreiben.

const PORTRAIT := Vector2(64, 64)
const SMALL_PORTRAIT: float = 34.0  ## so hoch wie ein Knopf
const BUTTON: float = 176.0  ## alle gleich breit, auch „Vorigen Stand laden“ passt …
const DANGER: float = 116.0  ## … nur der rote ist kleiner

var box := VBoxContainer.new()  ## je Stand eine Reihe, darüber vielleicht eine Meldung
var _modes: Dictionary
var _classes: Dictionary
var _difficulties: Dictionary


func _init(modes: Dictionary, classes: Dictionary, difficulties: Dictionary) -> void:
	_modes = modes
	_classes = classes
	_difficulties = difficulties
	theme_type_variation = &"SaveCard"
	box.add_theme_constant_override("separation", 6)  # sonst passen drei volle Plätze mit je einer Meldung nicht in die kleinste Bildhöhe
	add_child(box)


## Kopfdaten eines Stands, der lädt, zerlegt: [Modus und Gegner, Klasse und Stufe (leer: von früher), Spielzeit, wann].
static func facts(header: Dictionary, modes: Dictionary, classes: Dictionary, difficulties: Dictionary) -> PackedStringArray:
	var mode: Dictionary = modes[header["mode"]]
	var difficulty: Dictionary = difficulties.get(header.get("difficulty", GameSession.DEFAULT_DIFFICULTY), {}) if mode.get("enemy", true) else {}
	var hero: Dictionary = classes.get(header.get("class", ""), {})
	return [String(mode.get("name", header["mode"])) + ("" if difficulty.is_empty() else " · " + GameData.say("Gegner: %s") % difficulty["name"]),
		"" if hero.is_empty() else GameData.say("%s, Stufe %d") % [hero["name"], int(header.get("level", 1))],
		SaveGame.play_time_text(float(header.get("play_time", 0.0))), GameData.dated(String(header.get("saved_at", "")))]


## Was mit dem Platz nicht stimmt, über allem.
func warn(text: String) -> void:
	var line: Label = _add_label(box, text, &"HelpLabel", WindowFrame.MISSING)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


## Ein Stand. place: „Platz 1“; problem: warum er nicht lädt (SaveGame.problem); extra: noch ein Wort dazu; small: das zweite Spiel auf dem
## Platz, in einer Zeile. Ergebnis: die Reihe für Knöpfe (add_button), der wichtigste kommt zuletzt.
func add_save(place: String, header: Dictionary, problem: String, extra: String = "", small: bool = false) -> HBoxContainer:
	var empty: bool = problem == SaveGame.NO_SAVE
	var who: String = GameData.say("Leer" if empty else "Nicht ladbar")
	var what: String = "" if empty else GameData.say(problem)
	var when: String = ""
	var color: Color = WindowFrame.TEXT if empty else WindowFrame.MISSING
	var flat: bool = small or empty  # eine Zeile genügt
	if problem.is_empty():
		var parts: PackedStringArray = facts(header, _modes, _classes, _difficulties)
		who = parts[0] if parts[1].is_empty() else parts[1]
		what = (parts[2] if parts[1].is_empty() else parts[0] + " · " + parts[2]) + extra
		when = parts[3]
		color = WindowFrame.TEXT
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var face: Texture2D = ItemSlot.icon_of(_classes.get(header.get("class", ""), {})) if problem.is_empty() else null
	var portrait: TextureRect = WindowFrame.image(face if face != null else load("res://assets/ui/nobody.png"), 0.0)
	portrait.custom_minimum_size = Vector2(PORTRAIT.x, SMALL_PORTRAIT if flat else PORTRAIT.y)
	row.add_child(portrait)
	var lines: BoxContainer = HBoxContainer.new() if flat else VBoxContainer.new()
	lines.alignment = BoxContainer.ALIGNMENT_BEGIN if flat else BoxContainer.ALIGNMENT_CENTER
	lines.add_theme_constant_override("separation", 12 if flat else 0)
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lines)
	var right := VBoxContainer.new()
	row.add_child(right)
	if small:
		_add_label(lines, "%s: %s" % [GameData.say(place), who], &"", color)
		_add_label(lines, what + (" · " + when if not when.is_empty() else ""), &"HelpLabel")
	else:
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 8)
		lines.add_child(head)
		_add_label(head, place, &"HelpLabel")
		_add_age(head, header)
		_add_label(lines, who, &"ColumnLabel", color)
		if not what.is_empty():
			_add_label(lines, what, &"HelpLabel")
		if not when.is_empty():
			_add_label(right, when, &"HelpLabel").horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var buttons := HBoxContainer.new()
	buttons.size_flags_vertical = Control.SIZE_EXPAND | (Control.SIZE_SHRINK_END if right.get_child_count() > 0 else Control.SIZE_SHRINK_CENTER)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 8)
	right.add_child(buttons)
	return buttons


## Hinter „Platz 1“ steht das Zeitalter mit seinem Zeichen. Stände von früher kennen es nicht, dann bleibt die Stelle leer.
func _add_age(head: HBoxContainer, header: Dictionary) -> void:
	for age: Dictionary in GameData.load_json(GameData.AGES_PATH).values():
		if header.get("age") is int and header["age"] == age["number"]:
			head.add_child(WindowFrame.image(ItemSlot.icon_of(age), 26.0))
			_add_label(head, age["name"], &"HelpLabel")


## kind: „BlueButton“ = was man hier meistens will, „“ = gewöhnlich, „QuietButton“ = Nebensache, „DangerButton“ = zerstört etwas.
static func add_button(row: HBoxContainer, text: String, action: Callable, kind: StringName) -> void:
	var button := Button.new()
	button.text = text
	button.theme_type_variation = kind
	button.custom_minimum_size.x = DANGER if kind == &"DangerButton" else BUTTON
	button.pressed.connect(action)
	row.add_child(button)
	if kind == &"DangerButton":
		WindowFrame.keep_apart(row)


func _add_label(parent: Control, text: String, kind: StringName, color := Color.TRANSPARENT) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = kind
	if color != Color.TRANSPARENT:
		label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label
