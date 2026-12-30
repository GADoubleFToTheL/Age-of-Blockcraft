class_name HintBand
extends PanelContainer
## Dunkler Streifen, der an den Enden ausläuft, mit einem Hinweis: So liest man ihn vor jedem Hintergrund. Tasten sind gezeichnet (KeyText).

const WIDEST: float = 700.0

var text: String:  ## was gerade dasteht
	get: return _words.text
var _words := KeyText.new()


func _init() -> void:
	theme_type_variation = &"HintBand"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words.centered = true
	add_child(_words)


func _ready() -> void:
	_words.max_width = WIDEST - get_theme_stylebox(&"panel").get_minimum_size().x


func say(raw: String) -> void:
	_words.say(raw)
