class_name WindowFrame
extends PanelContainer
## Rahmen aller Fenster: vier Rundhölzer, darauf ein blaues Tuch mit Bild und Titel, innen ruhiges Holz. Dazu die Farben der Oberfläche.
## open_in(self, "Titel") baut ihn auf. Der Inhalt kommt in body, Reiter oder Leben rechts in head, die Hilfezeile über show_help.
## Er muss der erste PanelContainer im Fenster sein: Daran erkennt ihn der Kasten „Nächster Schritt“ (GuideCard).

const TEXT := Color("f4ead6")
const QUIET := Color("c9b79c")  ## Erklärung; nie auf dem Tuch
const MISSING := Color("ffb060")  ## fehlt oder Warnung, immer mit Worten; nie auf dem Tuch oder einem hellen Brett
const DONE := Color("9ad672")  ## erledigt, immer mit Haken oder Worten
const GOLD := Color("ffd76a")
const DANGER := Color("ff8f78")  ## löscht etwas für immer; nur auf einer Kachel

const HEAD := Rect2(14, 0, -28, 44)  ## das Tuch: links, oben, so viel schmaler als der Rahmen, Höhe
const PICTURE := Vector2(64, 64)
const PICTURE_UP: float = 22.0  ## so weit ragt das Bild oben über den Rahmen
const EDGE: float = 12.0  ## näher rückt das Fenster nicht an den Rand
const GAP: float = 10.0  ## so viel bleibt bis zum Kasten „Nächster Schritt“ frei
const GROUP: StringName = &"window_frame"  ## so findet ihn die Anzeige und räumt weg, was er anschneidet

var shade := ColorRect.new()  ## dunkler Grund; lässt Klicks durch
var title := Label.new()
var head := HBoxContainer.new()
var body := VBoxContainer.new()
var foot := Label.new()
var _center := CenterContainer.new()
var _cloth := PanelContainer.new()
var _picture: TextureRect = image(null, PICTURE.x)
var _picture_place := Control.new()


static func open_in(window: Control, title_text: String, picture: Texture2D = null) -> WindowFrame:
	var frame := WindowFrame.new()
	for part: Control in [frame.shade, frame._center]:
		part.set_anchors_preset(Control.PRESET_FULL_RECT)
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		window.add_child(part)
	frame._center.add_child(frame)
	frame.show_title(title_text, picture)
	return frame


## Das gemeinsame Aussehen. Godot zeichnet den Knauf eines Reglers in voller Bildgröße, das wären 96 statt 24. Gewählt ist er heller.
static func look() -> Theme:
	var theme_of_all := load("res://assets/ui/theme.tres") as Theme
	if theme_of_all.get_icon("grabber", "HSlider") is not ImageTexture:
		for state: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
			var picture: Image = (load("res://assets/ui/knob.png") as Texture2D).get_image()
			if state == "grabber_highlight":
				picture.adjust_bcs(1.3, 1.0, 1.0)
			var knob := ImageTexture.create_from_image(picture)
			knob.set_size_override(Vector2i(24, 24))
			theme_of_all.set_icon(state, "HSlider", knob)
	return theme_of_all


## Ein Bild in fester Größe, das keine Klicks abfängt.
static func image(texture: Texture2D, side: float) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(side, side)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _init() -> void:
	add_to_group(GROUP)
	shade.color = Color(0, 0, 0, 0.55)
	_cloth.theme_type_variation = &"WindowHead"
	_cloth.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cloth)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cloth.add_child(row)
	_picture_place.custom_minimum_size.x = PICTURE.x
	_picture_place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.size = PICTURE
	_picture.position.y = -PICTURE_UP
	_picture_place.add_child(_picture)
	row.add_child(_picture_place)
	title.theme_type_variation = &"TitleLabel"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(head)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	add_child(column)
	body.add_theme_constant_override("separation", 10)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)
	foot.theme_type_variation = &"HelpLabel"
	foot.visible = false
	column.add_child(foot)
	_center.sort_children.connect(_make_room)


## Ohne Titel hängt kein Tuch da, dann beginnt der Inhalt weiter oben.
func show_title(text: String, picture: Texture2D = null) -> void:
	title.text = text
	_picture.texture = picture
	_picture_place.visible = picture != null
	_cloth.visible = not text.is_empty()
	theme_type_variation = &"WindowFrame" if _cloth.visible else &""


## Was er auf dem Bildschirm bedeckt: er selbst und das Bild, das oben hinausragt.
func areas() -> Array[Rect2]:
	var result: Array[Rect2] = [get_global_rect()]
	if _picture_place.is_visible_in_tree():
		result.append(_picture.get_global_rect())
	return result


## Unterste Zeile, leise: welche Taste was tut (Platzhalter wie {interact}).
func show_help(text: String) -> void:
	foot.text = Controls.fill(text)
	foot.visible = not text.is_empty()


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:  # das Tuch hängt über dem oberen Rundholz, nicht innen
		fit_child_in_rect(_cloth, Rect2(HEAD.position, Vector2(size.x + HEAD.size.x, HEAD.size.y)))


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		_make_room()


## Rückt nach links, bis der Kasten „Nächster Schritt“ daneben frei ist. Reicht der Platz nicht, bleibt es in der Mitte, und der Kasten geht.
## Die Mitte ist die des Fensters: _center bleibt zu hoch hängen, wenn Inhalt und Bildgröße im selben Bild wechseln (test_screen).
func _make_room() -> void:
	var at: Vector2 = ((_center.get_parent_area_size() - size) / 2.0).floor()
	var card := get_tree().get_first_node_in_group(GuideCard.GROUP) as GuideCard
	if card != null and card.is_due() and card.area().intersects(Rect2(at.x - GAP, at.y, size.x + 2.0 * GAP, size.y)):
		var beside: float = card.area().position.x - GAP - size.x
		at.x = beside if beside >= EDGE else at.x
	position = at
