class_name PauseMenu
extends Control
## Menü im Spiel (Esc): Lautstärke, Schwierigkeitsgrad, weiterspielen, speichern, zum Startbildschirm, beenden.
## Solange es offen ist, steht das Spiel still (alles außer diesem Menü ist angehalten) – deshalb schließt es sich mit Esc auch selbst.
## Vor dem Verlassen wird gespeichert, wenn ein Speicherplatz gewählt ist (GameSession.slot).

signal chosen(action: String)  ## "resume", "save", "menu", "quit" oder "difficulty" (umgestellt, dabei bleibt das Menü offen)

var _difficulty: Button  ## null im Modus ohne Gegner
var _save: Button
var _to_menu: Button
var _quit: Button
var _help: Label


func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS  # das Menü selbst muss im angehaltenen Spiel weiter reagieren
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
	_add_slider(box, "Geräusche", "effects")
	_add_slider(box, "Musik", "music")
	if bool(GameData.mode().get("enemy", true)):
		_difficulty = _add_button(box, "", _next_difficulty)
		_show_difficulty()
	_add_button(box, "Weiterspielen", chosen.emit.bind("resume"))
	_save = _add_button(box, "Speichern", chosen.emit.bind("save"))
	_to_menu = _add_button(box, "", chosen.emit.bind("menu"))
	_quit = _add_button(box, "", chosen.emit.bind("quit"))
	_help = _add_line(box, "")
	_add_line(box, "Version %s" % Program.version())
	visibility_changed.connect(_show_saving)
	_show_saving()


## Bei jedem Öffnen: Ob diese Partie gespeichert wird, weiß die Welt erst nach dem Laden (einen beschädigten Stand überschreibt sie nie).
func _show_saving() -> void:
	var saves: bool = GameSession.slot > 0
	_save.disabled = not saves
	_to_menu.text = "Speichern und zum Startbildschirm" if saves else "Zum Startbildschirm"
	_quit.text = "Speichern und beenden" if saves else "Beenden"
	_help.text = "Esc: weiterspielen" if saves else "Diese Partie wird nicht gespeichert"


func _add_line(box: VBoxContainer, text: String) -> Label:
	var line := Label.new()
	line.text = text
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(line)
	return line


func _add_button(box: VBoxContainer, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE  # sonst löst die Leertaste (Springen) den Knopf aus
	button.pressed.connect(action)
	box.add_child(button)
	return button


## Lautstärke-Regler; gemerkt wird sie sofort, damit sie auch bleibt, wenn das Fenster bei offenem Menü geschlossen wird.
func _add_slider(box: VBoxContainer, text: String, kind: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = 110
	row.add_child(label)
	var slider := HSlider.new()
	slider.name = kind
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = Sounds.volume(kind)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_NONE
	slider.value_changed.connect(func(value: float) -> void:
		Sounds.set_volume(kind, value)
		Sounds.save_volumes())
	row.add_child(slider)


## Der nächste Schwierigkeitsgrad, nach dem letzten wieder der erste.
func _next_difficulty() -> void:
	var ids: Array = GameData.load_json(GameData.DIFFICULTIES_PATH).keys()
	GameSession.difficulty_id = ids[(ids.find(GameSession.difficulty_id) + 1) % ids.size()]
	_show_difficulty()
	chosen.emit("difficulty")


func _show_difficulty() -> void:
	var entry: Dictionary = GameData.load_json(GameData.DIFFICULTIES_PATH).get(GameSession.difficulty_id, {})
	_difficulty.text = "Schwierigkeitsgrad: %s" % String(entry.get("name", "?"))
	# Ein Satz je Zeile: Godot bricht Hinweise nicht um, der Text liefe aus dem Bild.
	_difficulty.tooltip_text = GameMode.difficulty_text(GameSession.mode_id, GameSession.difficulty_id).replace(". ", ".\n")


func open() -> void:
	visible = true
	get_tree().paused = true


func close() -> void:
	visible = false
	get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("release_mouse"):  # die Figur ist angehalten und hört Esc gerade nicht
		get_viewport().set_input_as_handled()
		chosen.emit("resume")
