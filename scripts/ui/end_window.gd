class_name EndWindow
extends Control
## Spielende: „Gewonnen“ oder „Verloren“ mit dem Knopf „Neues Spiel“ (lädt die Welt neu).
## Esc schließt das Fenster, dann geht das Spiel einfach weiter.

var _title: Label
var _text: Label


## Wie steht das Spiel? "won": das Hauptlager des Gegners ist zerstört. "lost": es gab eigene Lager und keines
## steht mehr. "" = es läuft noch. Wer nie ein Lager gebaut hat, kann nicht verlieren.
static func outcome(enemy_main_destroyed: bool, had_storehouse: bool, has_storehouse: bool) -> String:
	if enemy_main_destroyed:
		return "won"
	return "lost" if had_storehouse and not has_storehouse else ""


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
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.12, 0.14, 0.97)
	style.set_content_margin_all(24.0)
	style.set_corner_radius_all(4)
	panel.add_theme_stylebox_override("panel", style)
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
	button.text = "Neues Spiel"
	button.focus_mode = Control.FOCUS_NONE  # sonst löst die Leertaste (Springen) den Knopf aus
	button.pressed.connect(func() -> void: get_tree().reload_current_scene())
	box.add_child(button)
	var help := Label.new()
	help.text = "Esc: weiterspielen"
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(help)


## result: "won" oder "lost" (siehe outcome).
func show_result(result: String) -> void:
	_title.text = "Gewonnen!" if result == "won" else "Verloren"
	_text.text = "Das Hauptlager des Gegners ist zerstört." if result == "won" else "Dein letztes Lager ist zerstört."


func open() -> void:
	visible = true


func close() -> void:
	visible = false
