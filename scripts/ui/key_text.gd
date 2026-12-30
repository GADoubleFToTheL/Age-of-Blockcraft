class_name KeyText
extends Control
## Text, in dem Tasten gezeichnet sind: Aus „{interact}: öffnen“ wird eine Kappe mit dem Buchstaben, dahinter „öffnen“. Eine Maustaste ist ein
## Bild der Maus. Legt der Spieler Tasten um, während er dasteht, stimmt er danach wieder.

const CAP: float = 22.0  ## Höhe einer Kappe; so breit ist sie mindestens
const SPACE: float = 2.0  ## Luft links und rechts einer Taste

var text: String = ""  ## was dasteht, ohne Bilder: „E: öffnen“
var max_width: float = 0.0:  ## länger wird keine Zeile; 0 = nie umbrechen
	set(width):
		if width != max_width:
			max_width = width
			_build()
var font_size: int = 17
var ink: Color = WindowFrame.TEXT:
	set(color):
		ink = color
		queue_redraw()
var centered: bool = false
var wraps: bool = false  ## bricht an der eigenen Breite um und steht in der Mitte seiner Höhe, wie ein Label: So macht er kein Fenster breiter

var _raw: String = ""
var _lines := TextParagraph.new()
var _keys: Array[PackedStringArray] = []  ## je Taste: Bild (leer = Kappe), Aufschrift
var _pictures: Dictionary[String, Texture2D] = {}  ## festgehalten, solange sie dastehen: Ein Bild, das nur _draw kennt, ist beim Zeichnen schon weg


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	Options.start(get_tree()).changed.connect(func(_settings: Dictionary) -> void: _build())


## Tasten stehen im Text als Platzhalter wie {interact}.
func say(raw: String) -> void:
	if raw != _raw:
		_raw = raw
		_build()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		_build()
	elif what == NOTIFICATION_RESIZED and wraps:
		max_width = size.x


func _get_minimum_size() -> Vector2:
	var needed: Vector2 = _lines.get_size().ceil() if not text.is_empty() else Vector2.ZERO
	return Vector2(0.0, needed.y) if wraps else needed


## Zerlegt einen Text mit Marken (Controls.fill) in Stücke: String = Schrift, PackedStringArray = Taste (Bild, Aufschrift). Zeichen, die sonst
## nur die Taste hervorheben, fallen weg: „[E]“, „(E)“, der Doppelpunkt in „E: öffnen“ und was zwischen zwei Tasten steht: „W/A“, „W A“.
static func pieces(marked: String) -> Array:
	const KEY: String = "(\uE000[^\uE002]*\uE002)"
	for around: String in ["\\[%s\\]", "\\(%s\\)", "%s:", "%s[/ ](?=\uE000)"]:
		marked = RegEx.create_from_string(around % KEY).sub(marked, "$1", true)
	var result: Array = []
	for part: String in marked.split("\uE000"):
		var end: int = part.find("\uE002")
		if end >= 0:
			result.append(part.left(end).split("\uE001"))
		if end + 1 < part.length():
			result.append(part.substr(end + 1))
	return result


func _build() -> void:
	text = GameData.say(Controls.fill(_raw))
	_keys.clear()
	_lines.clear()
	_lines.width = -1.0
	_lines.alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	for piece: Variant in pieces(GameData.say(Controls.fill(_raw, true))):
		if piece is String:
			_lines.add_string(piece, get_theme_font(&"font", &"Label"), font_size)
		else:
			_lines.add_object(_keys.size(), _size_of(piece) + Vector2(2.0 * SPACE, 0.0))
			_keys.append(piece)
	if max_width > 0.0 and _lines.get_size().x > max_width:
		_lines.width = max_width
		var count: int = _lines.get_line_count()
		# Schmaler, solange es nicht mehr Zeilen werden: Sonst bliebe unten oft ein Wort allein. Unter der Hälfte ist nichts zu holen, und ein
		# einzelnes überlanges Wort bekäme nie eine zweite Zeile.
		while centered and _lines.width > max_width / 2.0 and _lines.get_line_count() == count:
			_lines.width -= 12.0
		if centered:
			_lines.width += 12.0
	update_minimum_size()
	queue_redraw()


func _size_of(key: PackedStringArray) -> Vector2:
	if not key[0].is_empty():
		return Vector2(_picture_of(key).get_size() / SharpBox.DENSITY)
	var words: float = get_theme_font(&"font", &"KeyCap").get_string_size(key[1], HORIZONTAL_ALIGNMENT_LEFT, -1.0, get_theme_font_size(&"font_size", &"KeyCap")).x
	return Vector2(maxf(CAP, ceilf(words) + get_theme_stylebox(&"normal", &"KeyCap").get_minimum_size().x), CAP)


func _picture_of(key: PackedStringArray) -> Texture2D:
	if not _pictures.has(key[0]):
		_pictures[key[0]] = load("res://assets/ui/%s.png" % key[0])
	return _pictures[key[0]]


func _draw() -> void:
	var free: Vector2 = ((size - _lines.get_size()) / 2.0).floor()
	var at := Vector2(free.x if centered else 0.0, maxf(0.0, free.y) if wraps else 0.0)
	_lines.draw(get_canvas_item(), at, ink)
	for line: int in _lines.get_line_count():
		for index: int in _lines.get_line_objects(line):
			var place: Rect2 = _lines.get_line_object_rect(line, index)
			_draw_key(_keys[index], Rect2(at + place.position + Vector2(SPACE, 0.0), place.size - Vector2(2.0 * SPACE, 0.0)))


func _draw_key(key: PackedStringArray, place: Rect2) -> void:
	if not key[0].is_empty():
		draw_texture_rect(_picture_of(key), place, false)
		return
	draw_style_box(get_theme_stylebox(&"normal", &"KeyCap"), place)
	var font: Font = get_theme_font(&"font", &"KeyCap")
	var font_height: int = get_theme_font_size(&"font_size", &"KeyCap")
	draw_string(font, place.position + Vector2(0.0, 15.0), key[1], HORIZONTAL_ALIGNMENT_CENTER, place.size.x, font_height, get_theme_color(&"font_color", &"KeyCap"))
