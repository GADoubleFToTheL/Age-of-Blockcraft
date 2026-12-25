class_name EndWindow
extends Control
## Spielende: „Gewonnen!“ oder „Verloren“, der Grund und die Bilanz dieser Partie. Esc schließt das Fenster, dann geht das Spiel
## einfach weiter.

signal menu_requested(action: String)  ## "again" = noch eine Partie, "menu" = zum Startbildschirm (vorher wird gespeichert)

const WIDTH: float = 620.0
const BUTTON := Vector2(380, 44)

var _title: Label
var _text: Label
var _columns: Array[GridContainer] = []  ## Bilanz links und rechts, je Zeile Name und Wert
var _note: Label
var _again: Button  ## „Noch eine Partie“ …
var _again_line: Label  ## … und in welchem Modus auf welchem Grad
var _to_menu: Button


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame: WindowFrame = WindowFrame.open_in(self, "")  # ohne Tuch: „Gewonnen!“ steht groß in der Mitte
	frame.custom_minimum_size.x = WIDTH
	frame.body.add_theme_constant_override("separation", 16)
	_title = _add_line(frame.body, &"TitleLabel")
	_title.add_theme_font_size_override("font_size", 52)
	_text = _add_line(frame.body, &"")
	var summary := HBoxContainer.new()
	summary.add_theme_constant_override("separation", 40)
	frame.body.add_child(summary)
	for side: int in 2:
		var column := GridContainer.new()
		column.columns = 2
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		summary.add_child(column)
		_columns.append(column)
	_note = _add_line(frame.body, &"QuietLabel")
	var pair := VBoxContainer.new()
	pair.add_theme_constant_override("separation", 0)
	frame.body.add_child(pair)
	_again = _add_button(pair, "again")
	_again.theme_type_variation = &"MainButton"
	_again_line = _add_line(pair, &"QuietLabel")
	_to_menu = _add_button(frame.body, "menu")
	frame.show_help("Esc: weiterspielen")
	frame.foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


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
	_to_menu.text = "Speichern und zum Startbildschirm" if GameSession.slot > 0 else "Zum Startbildschirm"


## Der Sieg fällt mitten im Kampf: Wie im OverwriteWindow soll der nächste Klick daraus noch keine Antwort sein.
func open() -> void:
	visible = true
	for button: Button in [_again, _to_menu]:
		button.disabled = true
		get_tree().create_timer(OverwriteWindow.lock_seconds).timeout.connect(button.set_disabled.bind(false))


func close() -> void:
	visible = false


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
	button.focus_mode = Control.FOCUS_NONE  # sonst löst die Leertaste (Springen) den Knopf aus
	button.pressed.connect(menu_requested.emit.bind(action))
	box.add_child(button)
	return button
