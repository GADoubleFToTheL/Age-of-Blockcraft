class_name MainMenu
extends Control
## Startbildschirm: drei Speicherplätze (weiterspielen oder neues Spiel mit Wahl des Spielmodus) und Beenden.
## Die Wahl geht über GameSession an die Welt.

const WORLD_SCENE: String = "res://scenes/world.tscn"

var _modes: Dictionary
var _block_names: Array
var _slots_box: VBoxContainer  ## Seite 1: die Speicherplätze
var _mode_box: VBoxContainer  ## Seite 2: Spielmodus wählen
var _status: Label


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE  # aus dem Spiel kommend ist die Maus noch gefangen
	Sounds.start_music()
	theme = load(Hud.THEME_PATH) as Theme
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modes = GameData.load_json(GameData.MODES_PATH)
	_block_names = WorldAccess.block_names(GameData.load_json(GameData.BLOCKS_PATH))
	var background := ColorRect.new()
	background.color = Color("#2f3b2a")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	var title := Label.new()
	title.text = "Age of Blockcraft"
	title.add_theme_font_size_override("font_size", 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	_slots_box = VBoxContainer.new()
	_slots_box.add_theme_constant_override("separation", 8)
	box.add_child(_slots_box)
	_mode_box = VBoxContainer.new()
	_mode_box.add_theme_constant_override("separation", 6)
	box.add_child(_mode_box)
	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_status)
	_show_slots()


## Zeile eines Speicherplatzes, z. B. „Platz 1 – Normal · 42 min · 17.12.2026 14:03“.
## problem: warum er nicht geladen werden kann (SaveGame.problem), leer = er kann.
static func slot_text(slot: int, header: Dictionary, modes: Dictionary, problem: String) -> String:
	if problem == SaveGame.NO_SAVE:
		return "Platz %d – leer" % slot
	if not problem.is_empty():
		return "Platz %d – nicht ladbar: %s" % [slot, problem]
	return "Platz %d – %s · %s · %s" % [slot, String(modes[header["mode"]].get("name", header["mode"])),
		SaveGame.play_time_text(float(header.get("play_time", 0.0))), String(header.get("saved_at", ""))]


func _show_slots() -> void:
	_clear(_mode_box)
	_clear(_slots_box)
	for slot: int in range(1, SaveGame.SLOTS + 1):
		var header: Dictionary = SaveGame.read_header(slot)
		var problem: String = SaveGame.slot_problem(slot, _block_names, _modes)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_slots_box.add_child(row)
		var label := Label.new()
		label.text = slot_text(slot, header, _modes, problem)
		label.custom_minimum_size.x = 420
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		if problem.is_empty():
			_add_button(row, "Weiterspielen", _start.bind(slot, String(header["mode"]), true))
		_add_button(row, "Neues Spiel", _show_modes.bind(slot, SaveGame.exists(slot)))
	_add_button(_slots_box, "Beenden", func() -> void: get_tree().quit())


func _show_modes(slot: int, occupied: bool) -> void:
	_clear(_slots_box)
	var title := Label.new()
	title.text = "Neues Spiel auf Platz %d – wähle einen Spielmodus" % slot
	_mode_box.add_child(title)
	if occupied:
		var warning := Label.new()
		warning.text = "Achtung: Der vorhandene Spielstand auf diesem Platz wird überschrieben."
		warning.add_theme_color_override("font_color", Color("#ffb060"))
		_mode_box.add_child(warning)
	for mode_id: String in _modes:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_mode_box.add_child(row)
		_add_button(row, String(_modes[mode_id].get("name", mode_id)), _start.bind(slot, mode_id, false)).custom_minimum_size.x = 230
		var text := Label.new()
		text.text = String(_modes[mode_id].get("description", ""))
		text.custom_minimum_size.x = 520
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(text)
	_add_button(_mode_box, "Zurück", _show_slots)


func _start(slot: int, mode_id: String, load_save: bool) -> void:
	GameSession.slot = slot
	GameSession.mode_id = mode_id
	GameSession.load_save = load_save
	_clear(_slots_box)
	_clear(_mode_box)
	_status.text = "Die Welt wird geladen …"
	await get_tree().process_frame  # erst den Text zeigen, das Laden hält das Bild kurz an
	await get_tree().process_frame
	get_tree().change_scene_to_file(WORLD_SCENE)


func _add_button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _clear(box: Control) -> void:
	for child: Node in box.get_children():
		box.remove_child(child)
		child.queue_free()
