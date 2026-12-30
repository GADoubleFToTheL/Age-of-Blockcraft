class_name WarningCloth
extends PanelContainer
## Tuch unter dem Kompass: Bild, kurzer Text und dahinter eine Zahl, so weit oder so lange noch. Rot droht etwas, golden ist etwas Gutes.

const INK := Color("2a180c")  ## Schrift auf dem goldenen Tuch
const WIDTH: float = 288.0  ## so breit ist jedes mindestens: Untereinander hängen sie dann bündig

var text: String:  ## was gerade dasteht, ohne die Zahl
	get: return _words.text
var number := Label.new()
var image: TextureRect
var _words := KeyText.new()


func _init(picture: Texture2D, gold: bool = false) -> void:
	theme_type_variation = &"GoldCloth" if gold else &"RedCloth"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	visible = false
	custom_minimum_size.x = WIDTH
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	number.theme_type_variation = &"BarLabel"
	number.add_theme_font_size_override(&"font_size", 17)
	number.add_theme_constant_override(&"outline_size", 0)  # das Tuch ist ruhig genug
	_words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if gold:
		_words.ink = INK
		number.add_theme_color_override(&"font_color", INK)
	image = WindowFrame.image(picture, 26.0)
	for part: Control in [image, _words, number]:
		row.add_child(part)


func say(raw: String, amount: String = "") -> void:
	_words.say(raw)
	number.text = amount
	number.visible = not amount.is_empty()
