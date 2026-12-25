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
	var frame: WindowFrame = WindowFrame.open_in(self, "")  # ohne Tuch: „Gewonnen!“ steht groß in der Mitte
	var box: VBoxContainer = frame.body
	_title = Label.new()
	_title.theme_type_variation = &"TitleLabel"
	_title.add_theme_font_size_override("font_size", 52)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title)
	_text = Label.new()
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_text)
	var button := Button.new()
	button.text = "Speichern und zum Startbildschirm"
	button.theme_type_variation = &"BigButton"
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.focus_mode = Control.FOCUS_NONE  # sonst löst die Leertaste (Springen) den Knopf aus
	button.pressed.connect(func() -> void: menu_requested.emit())
	box.add_child(button)
	frame.show_help("Esc: weiterspielen")
	frame.foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


## result: "won" oder "lost" (GameMode.outcome); text: ein Satz, warum.
func show_result(result: String, text: String) -> void:
	_title.text = "Gewonnen!" if result == "won" else "Verloren"
	_title.add_theme_color_override("font_color", WindowFrame.GOLD if result == "won" else WindowFrame.TEXT)
	_text.text = text


func open() -> void:
	visible = true


func close() -> void:
	visible = false
