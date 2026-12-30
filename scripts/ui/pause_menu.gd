class_name PauseMenu
extends Control
## Menü im Spiel (Esc): weiterspielen, Einstellungen, Schwierigkeitsgrad, speichern, zum Startbildschirm, beenden.
## Solange es offen ist, steht das Spiel still (alles außer diesem Menü ist angehalten) – deshalb schließt es sich mit Esc auch selbst.
## Vor dem Verlassen wird gespeichert, wenn ein Speicherplatz gewählt ist (GameSession.slot).

const BUTTON_WIDTH: float = 320.0
const EXIT_GAP: float = 12.0  ## Luft vor den beiden Ausgängen

signal chosen(action: String)  ## "resume", "save", "menu", "quit" oder "difficulty" (umgestellt, dabei bleibt das Menü offen)

var _difficulty: Button  ## null im Modus ohne Gegner
var _save: Button
var _to_menu: Button
var _quit: Button
var _version := Label.new()  ## … des Spiels und die Zahl der Welt
var _frame: WindowFrame


func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS  # das Menü selbst muss im angehaltenen Spiel weiter reagieren
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame = WindowFrame.open_in(self, "Menü")
	var box: VBoxContainer = _frame.body
	_add_button(box, "Weiterspielen", chosen.emit.bind("resume")).theme_type_variation = &"MainButton"
	_add_button(box, "Einstellungen", SettingsWindow.open_over.bind(self, _frame))
	if bool(GameData.mode().get("enemy", true)):
		_difficulty = _add_button(box, "", _next_difficulty)
		_show_difficulty()
	_save = _add_button(box, "Speichern", chosen.emit.bind("save"))
	WindowFrame.mix_boards(box)
	var gap := Control.new()  # danach kommen die beiden Ausgänge
	gap.custom_minimum_size.y = EXIT_GAP
	box.add_child(gap)
	_to_menu = _add_button(box, "", chosen.emit.bind("menu"))
	_quit = _add_button(box, "", chosen.emit.bind("quit"))
	for exit: Button in [_to_menu, _quit]:
		exit.theme_type_variation = &"QuietButton"
	_version.theme_type_variation = &"HelpLabel"
	_version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_version)
	_frame.foot.centered = true
	visibility_changed.connect(_show_saving)
	_show_saving()


## Bei jedem Öffnen: Ob diese Partie gespeichert wird und welche Zahl ihre Welt hat, weiß man erst nach dem Laden (einen beschädigten Stand
## überschreibt sie nie).
func _show_saving() -> void:
	var saves: bool = GameSession.slot > 0
	_save.disabled = not saves
	_to_menu.text = "Speichern und zum Startbildschirm" if saves else "Zum Startbildschirm"
	_quit.text = "Speichern und beenden" if saves else "Beenden"
	_version.text = GameData.say("Version %s") % Program.shown_version() \
		+ ("\n" + GameData.say("Welt %d") % GameSession.world_seed if GameSession.world_seed > 0 else "")
	_frame.show_help("{release_mouse}: weiterspielen" if saves else "Diese Partie wird nicht gespeichert", "")
	_frame.foot.ink = WindowFrame.QUIET if saves else WindowFrame.MISSING


func _add_button(box: VBoxContainer, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.theme_type_variation = &"BigButton"
	button.custom_minimum_size.x = BUTTON_WIDTH
	button.pressed.connect(action)
	box.add_child(button)
	return button


## Der nächste Schwierigkeitsgrad, nach dem letzten wieder der erste.
func _next_difficulty() -> void:
	var ids: Array = GameData.load_json(GameData.DIFFICULTIES_PATH).keys()
	GameSession.difficulty_id = ids[(ids.find(GameSession.difficulty_id) + 1) % ids.size()]
	_show_difficulty()
	chosen.emit("difficulty")


func _show_difficulty() -> void:
	var entry: Dictionary = GameData.load_json(GameData.DIFFICULTIES_PATH).get(GameSession.difficulty_id, {})
	_difficulty.text = GameData.say("Schwierigkeitsgrad: %s") % String(entry.get("name", "?"))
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
		Sounds.ui("book_close")
		chosen.emit("resume")
