class_name EndWindow
extends Control
## Spielende: „Gewonnen!“ oder „Verloren“, der Grund und die Bilanz dieser Partie. Esc schließt das Fenster, dann geht das Spiel
## einfach weiter. Ebenso am Ende der Probefassung: Dort steht statt der Bilanz, was im vollen Spiel kommt. Da gibt niemand auf, also
## hält dieses Fenster das Spiel an wie das Esc-Menü.

signal menu_requested(action: String)  ## "again" = noch eine Partie, "menu" = zum Startbildschirm (vorher wird gespeichert)
signal resumed  ## Esc am Ende der Probefassung: Die Figur ist angehalten und hört die Taste nicht

const WIDTH: float = 620.0
const BUTTON := Vector2(380, 44)
const AGE := Vector2(322, 0)  ## so breit ist am Ende der Probefassung das Feld eines Zeitalters

var _title: Label
var _text: Label
var _summary := HBoxContainer.new()
var _columns: Array[GridContainer] = []  ## Bilanz links und rechts, je Zeile Name und Wert
var _ages := HBoxContainer.new()  ## nur am Ende der Probefassung: je Zeitalter, das noch kommt, ein Feld
var _note: Label
var _again: Button  ## „Noch eine Partie“ …
var _again_line: Label  ## … und in welchem Modus auf welchem Grad
var _to_menu: Button
var _frame: WindowFrame


func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS  # am Ende der Probefassung steht das Spiel
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame = WindowFrame.open_in(self, "")  # ohne Tuch: „Gewonnen!“ steht groß in der Mitte
	_frame.custom_minimum_size.x = WIDTH
	_frame.body.add_theme_constant_override("separation", 16)
	_title = _add_line(_frame.body, &"TitleLabel")
	_title.add_theme_font_size_override("font_size", 52)
	_text = _add_line(_frame.body, &"")
	_summary.add_theme_constant_override("separation", 40)
	_frame.body.add_child(_summary)
	for side: int in 2:
		var column := GridContainer.new()
		column.columns = 2
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_summary.add_child(column)
		_columns.append(column)
	_ages.visible = false
	_ages.alignment = BoxContainer.ALIGNMENT_CENTER
	_ages.add_theme_constant_override("separation", 12)
	_frame.body.add_child(_ages)
	_note = _add_line(_frame.body, &"QuietLabel")
	var pair := VBoxContainer.new()
	pair.add_theme_constant_override("separation", 0)
	_frame.body.add_child(pair)
	_again = _add_button(pair, "again")
	_again.theme_type_variation = &"MainButton"
	_again_line = _add_line(pair, &"QuietLabel")
	_to_menu = _add_button(_frame.body, "menu")
	_frame.show_help("{release_mouse}", "Weiterspielen")


## result: "won" oder "lost" (GameMode.outcome); text: ein Satz, warum; rows: linke und rechte Spalte der Bilanz, je Zeile [Name, Wert];
## note: was man zu den Zahlen wissen muss, "" = nichts; again: Knopf für die nächste Partie und die Zeile darunter.
func show_result(result: String, text: String, rows: Array, note: String, again: Array) -> void:
	_title.text = "Gewonnen!" if result == "won" else "Verloren"
	_title.add_theme_color_override("font_color", WindowFrame.GOLD if result == "won" else WindowFrame.TEXT)
	_text.text = text
	for side: int in _columns.size():
		for child: Node in _columns[side].get_children():
			child.free()
		for row: Array in rows[side]:
			var name_of := Label.new()
			name_of.text = row[0]
			name_of.theme_type_variation = &"QuietLabel"
			_columns[side].add_child(name_of)
			var value := Label.new()
			value.text = row[1]
			value.add_theme_font_override("font", get_theme_font("font", "Button"))  # die fette
			value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			_columns[side].add_child(value)
	_note.text = note
	_note.visible = not note.is_empty()
	_again.text = again[0]
	_again_line.text = again[1]
	_show_parts(false)


## Ende der Probefassung: die Leistung, und was im vollen Spiel noch kommt, je Zeitalter ein Feld.
func show_demo_end(research: Research) -> void:
	_title.text = "Geschafft!"
	_title.add_theme_color_override("font_color", WindowFrame.GOLD)
	_text.text = GameData.say("%s gemeistert: Dein Dorf ist bereit für das nächste Zeitalter.\nHier endet die Demo. Das kommt im vollen Spiel:") \
		% Research.listed(range(1, research.age + 1).map(research.age_name))
	for child: Node in _ages.get_children():
		child.free()
	for number: int in range(research.age + 1, research.age + 4):  # mehr als drei passen nicht nebeneinander
		if not research.age_data(number).is_empty():
			_ages.add_child(_age_field(research.age_data(number)))
	_note.text = "Im vollen Spiel machst du mit diesem Spielstand genau hier weiter."
	_note.visible = GameSession.slot > 0
	_show_parts(true)


func _show_parts(demo: bool) -> void:
	_ages.visible = demo
	_summary.visible = not demo
	(_again.get_parent() as Control).visible = not demo
	_to_menu.text = "Speichern und zum Startbildschirm" if GameSession.slot > 0 else "Zum Startbildschirm"


## Bild und Name eines Zeitalters, darunter, worauf man sich dort freuen kann ("outlook" in ages.json). Die "news" vom Banner sind dafür zu
## genau: Sie sagen, was zu tun ist.
func _age_field(age: Dictionary) -> PanelContainer:
	var field := PanelContainer.new()
	field.theme_type_variation = &"SaveCard"
	field.custom_minimum_size = AGE
	var lines := VBoxContainer.new()
	field.add_child(lines)
	var head := HBoxContainer.new()
	head.add_child(WindowFrame.image(ItemSlot.icon_of(age), 44.0))
	lines.add_child(head)
	var name_of := Label.new()
	name_of.text = age["name"]
	name_of.theme_type_variation = &"ColumnLabel"
	head.add_child(name_of)
	for entry: Dictionary in age.get("outlook", []):
		var line: HBoxContainer = AgeBanner.news_line(entry)
		(line.get_child(0) as Control).custom_minimum_size = Vector2(40, 40)
		lines.add_child(line)
	return field


## Der Sieg fällt mitten im Kampf: Wie im OverwriteWindow soll der nächste Klick daraus noch keine Antwort sein.
func open() -> void:
	visible = true
	get_tree().paused = _ages.visible
	for button: Button in [_again, _to_menu, _frame.back]:
		button.disabled = true
		get_tree().create_timer(OverwriteWindow.lock_seconds).timeout.connect(button.set_disabled.bind(false))


func close() -> void:
	visible = false
	get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if _ages.is_visible_in_tree() and event.is_action_pressed("release_mouse"):
		resumed.emit()


func _add_line(box: VBoxContainer, type: StringName) -> Label:
	var line := Label.new()
	line.theme_type_variation = type
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(line)
	return line


func _add_button(box: VBoxContainer, action: String) -> Button:
	var button := Button.new()
	button.theme_type_variation = &"BigButton"
	button.custom_minimum_size = BUTTON
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(menu_requested.emit.bind(action))
	box.add_child(button)
	return button
