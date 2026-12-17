class_name PauseMenu
extends Control
## Menü im Spiel (Esc): weiterspielen, speichern, zum Startbildschirm, beenden. Das Spiel läuft dabei weiter.
## Vor dem Verlassen wird gespeichert, wenn ein Speicherplatz gewählt ist (GameSession.slot).

signal chosen(action: String)  ## "resume", "save", "menu" oder "quit"


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Color(0, 0, 0, 0.6)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var title := Label.new()
	title.text = "Menü"
	title.add_theme_font_size_override("font_size", 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var saves: bool = GameSession.slot > 0
	_add_button(box, "Weiterspielen", "resume")
	_add_button(box, "Speichern", "save").disabled = not saves
	_add_button(box, "Speichern und zum Startbildschirm" if saves else "Zum Startbildschirm", "menu")
	_add_button(box, "Speichern und beenden" if saves else "Beenden", "quit")
	var help := Label.new()
	help.text = "Esc: weiterspielen" if saves else "Ohne Speicherplatz gestartet: es wird nicht gespeichert"
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(help)


func _add_button(box: VBoxContainer, text: String, action: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE  # sonst löst die Leertaste (Springen) den Knopf aus
	button.pressed.connect(func() -> void: chosen.emit(action))
	box.add_child(button)
	return button


func open() -> void:
	visible = true


func close() -> void:
	visible = false
