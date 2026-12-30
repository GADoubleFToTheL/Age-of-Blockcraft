class_name AgeBanner
extends Control
## Feier zum neuen Zeitalter: Oben in der Mitte rollt ein Banner auf, darauf der Name und drei Zeilen, was jetzt geht ("news" in ages.json).
## Danach rollt es wieder ein und ist weg. Klicks gehen hindurch, und steht das Spiel, steht auch das Banner.
## Bewusst ohne Funktion close: Sonst hielte GuideCard es für ein Fenster.

signal gone

const CLOTH: Texture2D = preload("res://assets/ui/banner.png")  ## gleich beim Start geladen: Erst beim Klick kostete es rund 50 ms
const AREA := Vector2(560, 200)
const TOP: float = 108.0  ## unter Kompass und Warnung; endet bei 308, das Fadenkreuz bleibt frei
const TEXT := Rect2(40, 20, 480, 148)  ## zwischen Rundholz und Saum; breiter darf eine Zeile samt Bild nicht sein (test_data)
const PICTURE: float = 24.0
const UNROLL: float = 0.45
const SECONDS: float = 10.0
const ROLL_UP: float = 0.3

var _tween: Tween


## age: ein Eintrag aus ages.json.
func _init(age: Dictionary) -> void:
	theme = WindowFrame.look()
	clip_contents = true  # nur der Ausschnitt wächst, gestaucht wird nichts
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	offset_left = -AREA.x / 2.0
	offset_right = AREA.x / 2.0
	offset_top = TOP
	offset_bottom = TOP
	var cloth: TextureRect = WindowFrame.image(CLOTH, 0.0)
	cloth.size = AREA
	add_child(cloth)
	var lines := VBoxContainer.new()
	lines.position = TEXT.position
	lines.size = TEXT.size
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_theme_constant_override("separation", -8)  # die große Schrift bringt oben und unten viel Luft mit
	cloth.add_child(lines)
	var small := Label.new()
	small.text = "Ein neues Zeitalter"
	small.add_theme_font_size_override("font_size", 15)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = age["name"]
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", WindowFrame.GOLD)
	for line: Label in [small, title]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lines.add_child(line)
	var news := VBoxContainer.new()
	news.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	news.mouse_filter = Control.MOUSE_FILTER_IGNORE
	news.add_theme_constant_override("separation", 0)
	lines.add_child(news)
	for entry: Dictionary in age.get("news", []):
		news.add_child(news_line(entry))


## Bild und Satz einer Neuigkeit, z. B. „Kupfer und Zinn abbauen. Die Stein-Spitzhacke reicht.“
static func news_line(entry: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	row.add_child(WindowFrame.image(ItemSlot.icon_of(entry), PICTURE))
	var text := Label.new()
	text.text = entry["text"]
	row.add_child(text)
	return row


func _ready() -> void:
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC)
	_tween.tween_property(self, "offset_bottom", TOP + AREA.y, UNROLL).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "offset_bottom", TOP, ROLL_UP).set_ease(Tween.EASE_IN).set_delay(SECONDS)
	_tween.tween_callback(func() -> void:
		gone.emit()
		queue_free())
