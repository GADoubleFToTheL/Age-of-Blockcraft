class_name OverwriteWindow
extends Control
## Frage vor dem Speichern: Auf dem Platz liegt inzwischen ein Stand, den dieses Spiel nicht kennt (SaveGame.other_save).
## Beide stehen mit Klasse, Spielzeit und Datum da, dazu das Spiel, das dadurch keinen Platz mehr hat. Solange die Frage offen ist, steht
## das Spiel still.

signal answered(answer: String)  ## "overwrite", "skip" (nicht speichern) oder "back" (Esc)

## So lange nimmt das Fenster keine Antwort an. Es geht mitten im Spiel auf: Der nächste Klick aus dem Kampf wäre sonst eine.
static var lock_seconds: float = 1.0

var _buttons: Array[Button] = []
var _frame: WindowFrame


## header: Kopfdaten des laufenden Spiels; leaving: wer jetzt nicht speichert, verlässt das Spiel ohne Speichern; again: Während
## der letzten Frage kam noch ein neuerer Stand auf den Platz.
static func ask(hud: Node, header: Dictionary, leaving: bool, again: bool) -> String:
	var window := OverwriteWindow.new()
	for behind: WindowFrame in hud.get_tree().get_nodes_in_group(WindowFrame.GROUP):
		if behind.is_visible_in_tree():  # z. B. das Esc-Menü: Die Pfeiltasten sprängen sonst hinüber
			behind.hide()
			window.tree_exited.connect(behind.show)
	hud.add_child(window)
	window._build(header, leaving, again)
	var mouse: Input.MouseMode = Input.mouse_mode
	var paused: bool = window.get_tree().paused  # das Esc-Menü kann schon offen sein
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	window.get_tree().paused = true
	window.get_tree().create_timer(lock_seconds).timeout.connect(window._unlock)
	var answer: String = await window.answered
	window.get_tree().paused = paused
	Input.mouse_mode = mouse
	window.hide()  # sonst gälte sie bis zum Ende des Bilds als offen, und „Gespeichert“ wartete auf sie
	window.queue_free()
	return answer


func _build(header: Dictionary, leaving: bool, again: bool) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # das Fenster selbst muss im angehaltenen Spiel weiter reagieren
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame = WindowFrame.open_in(self, "Anderen Spielstand überschreiben?")
	var box: VBoxContainer = _frame.body
	var modes: Dictionary = GameData.load_json(GameData.MODES_PATH)
	var classes: Dictionary = GameData.load_json(GameData.CLASSES_PATH).get("classes", {})
	var difficulties: Dictionary = GameData.load_json(GameData.DIFFICULTIES_PATH)
	var slot: int = GameSession.slot
	var problem: String = SaveGame.slot_problem(slot, header["block_names"], modes)
	_add_line(box, "Eben kam noch ein neuerer Spielstand auf deinen Platz.\nVielleicht läuft das Spiel noch in einem zweiten Fenster." if again
		else "Auf deinem Platz liegt inzwischen ein anderer Spielstand.\nVielleicht läuft das Spiel noch in einem zweiten Fenster.")
	for save: Array in [[GameData.say("Platz %d") % slot, SaveGame.read_header(slot), problem], ["Dieses Spiel", header, ""]]:
		var card := SaveCard.new(modes, classes, difficulties)
		card.custom_minimum_size.x = MainMenu.QUESTION_WIDTH
		card.add_save(save[0], save[1], save[2])
		box.add_child(card)
	var displaced: String = MainMenu.displaced_text(slot, header, header["block_names"], modes, classes, difficulties)
	if not displaced.is_empty():
		_add_line(box, "Auf einen Platz passen nur zwei Spiele. Überschreibst du, verschwindet aus deiner Liste:") \
			.add_theme_color_override("font_color", WindowFrame.MISSING)
		_add_line(box, displaced).add_theme_font_size_override("font_size", 14)
	var yes: Button = _frame.ask("Überschreiben", "Weiterspielen")
	_frame.first = _frame.back  # die erste Pfeiltaste wählt die Antwort, bei der nichts verloren geht
	yes.pressed.connect(answered.emit.bind("overwrite"))
	var skip := Button.new()
	skip.text = "Ohne Speichern gehen" if leaving else "Nicht speichern"
	skip.pressed.connect(answered.emit.bind("skip"))
	_frame.actions.add_child(skip)
	_frame.actions.move_child(skip, -2)  # vor die Taste: Sie gehört zu „Weiterspielen“
	_buttons = [yes, skip, _frame.back]
	for button: Button in _buttons:
		button.disabled = true
	_frame.actions.get_child(-1).modulate.a = 0.4


func _unlock() -> void:
	_frame.actions.get_child(-1).modulate.a = 1.0
	for button: Button in _buttons:
		button.disabled = false


func _add_line(box: VBoxContainer, text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(label)
	return label


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("release_mouse"):  # die Figur ist angehalten und hört Esc gerade nicht
		get_viewport().set_input_as_handled()
		if not _buttons[0].disabled:
			Sounds.ui("book_close")
			answered.emit("back")
