class_name HintBand
extends PanelContainer
## Dunkler Streifen, der an den Enden ausläuft, mit einem Hinweis: So liest man ihn vor jedem Hintergrund. Tasten sind gezeichnet (KeyText).
## Davor kann ein Bild stehen.

const WIDEST: float = 700.0
const PICTURE: float = 48.0

var text: String:  ## was gerade dasteht
	get: return _words.text
var _picture: TextureRect = WindowFrame.image(null, PICTURE)
var _words := KeyText.new()


func _init() -> void:
	theme_type_variation = &"HintBand"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words.centered = true
	_words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	_picture.visible = false
	row.add_child(_picture)
	row.add_child(_words)
	add_child(row)


func _ready() -> void:
	_words.max_width = WIDEST - get_theme_stylebox(&"panel").get_minimum_size().x


func say(raw: String, picture: Texture2D = null) -> void:
	_picture.texture = picture
	_picture.visible = picture != null
	_words.say(raw)
