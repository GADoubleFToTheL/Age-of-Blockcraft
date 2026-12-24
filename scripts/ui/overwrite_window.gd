class_name OverwriteWindow
extends Control
## Frage vor dem Speichern: Auf dem Platz liegt inzwischen ein Stand, den dieses Spiel nicht kennt (SaveGame.other_save).
## Beide stehen mit Klasse, Spielzeit und Datum da. Solange die Frage offen ist, steht das Spiel still.

signal answered(answer: String)  ## "overwrite", "skip" (nicht speichern) oder "back" (Esc)


## header: Kopfdaten des laufenden Spiels; leaving: wer jetzt nicht speichert, verlässt das Spiel ohne Speichern.
static func ask(hud: Node, header: Dictionary, leaving: bool) -> String:
	var window := OverwriteWindow.new()
	hud.add_child(window)
	window._build(header, leaving)
	var mouse: Input.MouseMode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	window.get_tree().paused = true
	var answer: String = await window.answered
	window.get_tree().paused = false
	Input.mouse_mode = mouse
	window.queue_free()
	return answer


func _build(header: Dictionary, leaving: bool) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # das Fenster selbst muss im angehaltenen Spiel weiter reagieren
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
	var modes: Dictionary = GameData.load_json(GameData.MODES_PATH)
	var classes: Dictionary = GameData.load_json(GameData.CLASSES_PATH).get("classes", {})
	var difficulties: Dictionary = GameData.load_json(GameData.DIFFICULTIES_PATH)
	var slot: int = GameSession.slot
	var problem: String = SaveGame.slot_problem(slot, header["block_names"], modes)
	_add_line(box, "Anderen Spielstand überschreiben?").add_theme_font_size_override("font_size", 28)
	_add_line(box, "Auf deinem Platz liegt inzwischen ein anderer Spielstand.\nVielleicht läuft das Spiel noch in einem zweiten Fenster.")
	_add_line(box, MainMenu.slot_text(slot, SaveGame.read_header(slot), modes, problem, classes, difficulties)) \
		.add_theme_color_override("font_color", MainMenu.WARNING_COLOR)
	_add_line(box, "Dieses Spiel – %s" % MainMenu.save_text(header, modes, classes, difficulties))
	_add_button(box, "Überschreiben", "overwrite")
	_add_button(box, "Ohne Speichern gehen" if leaving else "Nicht speichern", "skip")
	_add_line(box, "Esc: weiterspielen")


func _add_line(box: VBoxContainer, text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(label)
	return label


func _add_button(box: VBoxContainer, text: String, answer: String) -> void:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE  # sonst löst die Leertaste (Springen) den Knopf aus
	button.pressed.connect(answered.emit.bind(answer))
	box.add_child(button)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("release_mouse"):  # die Figur ist angehalten und hört Esc gerade nicht
		get_viewport().set_input_as_handled()
		answered.emit("back")
