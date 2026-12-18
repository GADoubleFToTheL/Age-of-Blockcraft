class_name EndWindow
extends Control
## Spielende: „Gewonnen“ oder „Verloren“ mit dem Knopf „Zum Startbildschirm“ (dort beginnt man ein neues Spiel –
## mit Warnung, bevor ein Spielstand überschrieben wird). Esc schließt das Fenster, dann geht das Spiel einfach weiter.

signal menu_requested

var _title: Label
var _text: Label


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background := ColorRect.new()
	background.color = Color(0, 0, 0, 0.6)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 32)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title)
	_text = Label.new()
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_text)
	var button := Button.new()
	button.text = "Speichern und zum Startbildschirm"
	button.focus_mode = Control.FOCUS_NONE  # sonst löst die Leertaste (Springen) den Knopf aus
	button.pressed.connect(func() -> void: menu_requested.emit())
	box.add_child(button)
	var help := Label.new()
	help.text = "Esc: weiterspielen"
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(help)


## result: "won" oder "lost" (GameMode.outcome); text: ein Satz, warum.
func show_result(result: String, text: String) -> void:
	_title.text = "Gewonnen!" if result == "won" else "Verloren"
	_text.text = text


func open() -> void:
	visible = true


func close() -> void:
	visible = false
