class_name ActionCard
extends PanelContainer
## Karte für etwas, das man hier bekommt: großes Bild, Name, wofür es gut ist, der Preis oder warum es nicht geht, und ein heller Knopf
## (Ausbilden, wo es nur eine oder zwei Einheiten gibt, und Verzaubern). Wo viel zur Wahl steht, nimmt man Kacheln: PictureButton.

const BUTTON := Vector2(152, 40)

var picture: TextureRect
var title := Label.new()
var about := Label.new()
var lines := VBoxContainer.new()  ## Name, Erklärung, Preis; dazwischen passt noch mehr (move_child)
var price := BoxContainer.new()  ## Preis und Grund neben dem Knopf; vertical: untereinander, wo es hoch genug ist
var cost := CostRow.new(24.0, 17, true)
var reason := Label.new()  ## warum es gerade nicht geht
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
	about.text = about_text
	var last := HBoxContainer.new()
	last.custom_minimum_size.y = 42.0  # zwei Zeilen Grund: Das Fenster springt nicht, wenn er kommt oder geht
	for box: Control in [last, price]:
		box.add_theme_constant_override("separation", 12)
	for part: Control in [title, about, last]:
		lines.add_child(part)
	for text: Label in [about, reason]:
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reason.theme_type_variation = &"QuietLabel"
	reason.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reason.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	reason.add_theme_color_override("font_color", WindowFrame.MISSING)
	button.text = action
	button.theme_type_variation = &"MainButton"
	button.custom_minimum_size = BUTTON
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	price.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for part: Control in [cost, reason]:
		price.add_child(part)
	for part: Control in [price, button]:
		last.add_child(part)


## why: leer = es geht. have wie bei CostRow.
func show_state(costs: Dictionary, have: Callable, why: String) -> void:
	cost.show_cost(costs, have)
	reason.text = why.replace(" (", "\u00a0(")  # die Klammer bleibt beim Wort davor, sonst steht „(M)“ allein in der zweiten Zeile
	reason.visible = not why.is_empty()
	button.disabled = reason.visible
	picture.modulate.a = PictureButton.PALE if button.disabled else 1.0
