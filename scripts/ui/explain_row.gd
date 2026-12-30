class_name ExplainRow
extends PanelContainer
## Die Zeile unten auf den Seiten „Forschung“, „Magie“, „Klasse“ und „Ziele“: links das Bild, groß der Name, dahinter, was noch fehlt oder dass es
## fertig ist, darunter, was es bringt. Rechts oben leise die Tasten. Sie ist nie leer und immer gleich hoch: Sonst spränge die Seite beim
## Zeigen unter der Maus weg.

const HEIGHT: float = 72.0  ## Platz für zwei Zeilen Satz
const PICTURE: float = 54.0

var title := Label.new()
var state := Label.new()
var text := Label.new()
var keys := KeyText.new()
var _picture: TextureRect = WindowFrame.image(null, PICTURE)


func _init() -> void:
	theme_type_variation = &"ColumnField"
	custom_minimum_size.y = HEIGHT
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	row.add_child(_picture)
	var lines := VBoxContainer.new()
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.add_theme_constant_override("separation", -3)
	row.add_child(lines)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	lines.add_child(top)
	title.theme_type_variation = &"ColumnLabel"
	title.add_theme_font_size_override("font_size", 18)
	top.add_child(title)
	state.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(state)
	keys.font_size = 14
	keys.ink = WindowFrame.QUIET
	keys.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(keys)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_constant_override("line_spacing", -2)
	lines.add_child(text)
	for line: Label in [state, text]:
		line.add_theme_font_size_override("font_size", 15)


## Leer bleibt nur weg, was es nicht gibt. Nicht „say“: So heißt das Übersetzen (GameData.say), und tools/texte.py übersähe den Namen.
func tell(picture: Texture2D, name_text: String, sentence: String, problem: String = "", color: Color = WindowFrame.QUIET) -> void:
	_picture.texture = picture
	title.text = name_text
	state.text = problem
	PictureButton.ink(state, color)
	text.text = sentence
	text.visible = not sentence.is_empty()
