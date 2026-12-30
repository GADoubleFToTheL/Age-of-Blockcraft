class_name ActionCard
extends PanelContainer
## Karte für etwas, das man hier bekommt: großes Bild, Name, wofür es gut ist, und unten der Preis gleich neben dem Knopf (Ausbilden, wo es nur
## eine oder zwei Einheiten gibt, und Verzaubern). Geht es nicht, steht neben dem Namen, warum. Wo viel zur Wahl steht, nimmt man Kacheln: PictureButton.

const BUTTON := Vector2(152, 40)

var picture: TextureRect
var head := BoxContainer.new()  ## Name und Grund; vertical: untereinander, wo beides nicht in eine Zeile passt
var title := Label.new()
var reason := KeyText.new()  ## warum es gerade nicht geht, Tasten als Platzhalter
var about := Label.new()
var lines := VBoxContainer.new()  ## Name, Erklärung, Preis; dazwischen passt noch mehr (move_child)
var last := HBoxContainer.new()  ## Preis und Knopf
var cost := CostRow.new(24.0, 17, true)
var button := Button.new()


func _init(shown: Texture2D, side: float, title_text: String, about_text: String, action: String) -> void:
	theme_type_variation = &"Slot"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	add_child(row)
	picture = WindowFrame.image(shown, side)
	row.add_child(picture)
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lines)
	row.add_child(Control.new())  # leer: Vom Knopf bis zum Rand bleibt derselbe Abstand wie beim Bild
	title.theme_type_variation = &"ColumnLabel"
	title.text = title_text
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reason.font_size = 15
	reason.ink = WindowFrame.MISSING
	reason.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_theme_constant_override("separation", 2)
	about.text = about_text
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	last.alignment = BoxContainer.ALIGNMENT_END
	last.add_theme_constant_override("separation", 14)
	button.text = action
	button.theme_type_variation = &"MainButton"
	button.custom_minimum_size = BUTTON
	for part: Control in [title, reason]:
		head.add_child(part)
	for part: Control in [cost, button]:
		last.add_child(part)
	for part: Control in [head, about, last]:
		lines.add_child(part)


## why: leer = es geht. have wie bei CostRow.
func show_state(costs: Dictionary, have: Callable, why: String) -> void:
	cost.show_cost(costs, have)
	reason.say(why)
	reason.visible = not why.is_empty()
	button.disabled = reason.visible
	picture.modulate.a = PictureButton.PALE if button.disabled else 1.0
