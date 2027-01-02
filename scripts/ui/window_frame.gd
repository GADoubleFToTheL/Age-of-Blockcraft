class_name WindowFrame
extends PanelContainer
## Rahmen aller Fenster: vier Rundhölzer, darauf ein blaues Tuch mit Bild, Titel und Kreuz, innen ruhiges Holz, unten die Fußzeile mit
## „Zurück“ und Hilfe links und dem, was weiterführt, rechts. Dazu die Farben der Oberfläche.
## open_in(self, "Titel") baut ihn auf. Der Inhalt kommt in body, die Fußzeile über show_help, weitere Knöpfe dort in actions, Reiter über
## show_tabs, Leben oder Punkte rechts in head. Kreuz und „Zurück“ tun, was Esc tut: Das Fenster muss nur auf „release_mouse“ hören.

const FIELD := Color("#1c140e")  ## Grund eines dunklen Felds (assets/ui/field.png)
const TEXT := Color("f4ead6")
const QUIET := Color("c9b79c")  ## Erklärung; nie auf dem Tuch
const MISSING := Color("ffb060")  ## fehlt oder Warnung, immer mit Worten; nie auf dem Tuch oder einem hellen Brett
const DONE := Color("9ad672")  ## erledigt, immer mit Haken oder Worten
const GOLD := Color("ffd76a")

const HEAD := Rect2(14, 0, -28, 44)  ## das Tuch: links, oben, so viel schmaler als der Rahmen, Höhe
const PICTURE := Vector2(64, 64)
const PICTURE_UP: float = 22.0  ## so weit ragt das Bild oben über den Rahmen
const CROSS := Vector2(28, 28)
const TAB_GAP: float = 16.0  ## Luft zwischen Titel und Reitern
const BACK: float = 136.0  ## so breit ist „Zurück“ mindestens
const APART: float = 60.0  ## so weit steht ein roter Knopf vom nächsten weg
const EDGE: float = 12.0  ## näher rückt das Fenster nicht an den Rand
const GAP: float = 10.0  ## so viel bleibt bis zum Kasten „Nächster Schritt“ frei
const GROUP: StringName = &"window_frame"  ## so findet ihn die Anzeige (Hud) und macht ihm Platz

var shade := ColorRect.new()  ## dunkler Grund; lässt Klicks durch
var title := Label.new()
var head := HBoxContainer.new()
var tabs: Dictionary[String, Button] = {}  ## siehe show_tabs
var cross := Button.new()
var body := VBoxContainer.new()
var foot := KeyText.new()  ## Hilfe unten links
var actions := HBoxContainer.new()  ## weitere Knöpfe der Fußzeile, rechts
var back := Button.new()
var first: Control  ## hier beginnt die Auswahl mit den Pfeiltasten; null = beim ersten, was sich wählen lässt
var keeps_choice: bool = false  ## Startbildschirm: Was angeklickt ist, bleibt gewählt. Im Spiel löste sonst die Leertaste (Springen) es aus.
var _foot_row := HBoxContainer.new()
var _tab: String = ""  ## der gewählte Reiter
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


## Große Knöpfe, die in column übereinander hängen, sind reihum drei verschiedene Bretter: Sonst säße jede Kerbe an derselben Stelle.
static func mix_boards(column: Control) -> void:
	var boards: Array = column.find_children("*", "Button", true, false).filter(func(button: Button) -> bool: return button.theme_type_variation == &"BigButton")
	for i: int in boards.size():
		boards[i].theme_type_variation = [&"BigButton", &"BigButton2", &"BigButton3"][i % 3]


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
	head.add_theme_constant_override("separation", 14)
	row.add_child(head)
	row.add_theme_constant_override("separation", 14)
	cross.theme_type_variation = &"CloseButton"
	cross.icon = load("res://assets/ui/close.png")
	cross.expand_icon = true
	cross.custom_minimum_size = CROSS
	cross.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cross.tooltip_text = "Schließen"
	cross.pressed.connect(_close)
	row.add_child(cross)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	add_child(column)
	add_child(_cloth)  # nach dem Inhalt: So kommt das Kreuz beim Durchgehen mit Tab zuletzt
	body.add_theme_constant_override("separation", 10)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)
	_foot_row.add_theme_constant_override("separation", 12)
	_foot_row.visible = false
	column.add_child(_foot_row)
	foot.font_size = 14
	foot.ink = QUIET
	foot.wraps = true
	foot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.custom_minimum_size.x = BACK
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.theme_type_variation = &"QuietButton"
	back.pressed.connect(_close)
	_foot_row.add_child(back)
	_foot_row.add_child(foot)
	actions.add_theme_constant_override("separation", 12)
	actions.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_foot_row.add_child(actions)
	_center.sort_children.connect(_make_room)


## Ohne Titel hängt kein Tuch da, dann beginnt der Inhalt weiter oben.
func show_title(text: String, picture: Texture2D = null) -> void:
	title.text = text
	_picture.texture = picture
	_picture_place.visible = picture != null
	_cloth.visible = not text.is_empty()
	theme_type_variation = &"WindowFrame" if _cloth.visible else &""


## Das Fenster, dessen Rahmen er ist.
func window() -> Node:
	return _center.get_parent()


## Die Fußzeile: leise, welche Taste was tut (Platzhalter wie {interact}). leave: Führt Esc auf eine andere Seite, steht links davor ein
## dunkler Knopf dafür, meist „Zurück“. Schließt es nur, reichen Kreuz und Taste. Ist back blau, steht er rechts: Dort geht es weiter.
func show_help(text: String, leave: String = "") -> void:
	foot.say(text)
	back.text = leave
	back.visible = not leave.is_empty()
	_foot_row.move_child(back, -1 if back.theme_type_variation == &"BlueButton" else 0)
	_foot_row.show()


## Eine Frage, die sich nicht zurücknehmen lässt: ganz rechts in Blau die sichere Antwort no, direkt davor die Taste, die dasselbe tut (Esc),
## und mit Abstand links davon in Rot yes. Ergebnis: der Knopf für yes.
func ask(yes: String, no: String) -> Button:
	back.theme_type_variation = &"BlueButton"
	show_help("", no)
	var button := Button.new()
	button.text = yes
	button.theme_type_variation = &"DangerButton"
	button.custom_minimum_size.x = BACK
	actions.add_child(button)
	keep_apart(actions)
	var key := KeyText.new()
	key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	actions.add_child(key)
	key.say("{release_mouse}")
	return button


## Lücke hinter einem roten Knopf: So trifft ihn niemand aus Versehen.
static func keep_apart(row: BoxContainer) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.x = APART - 2.0 * row.get_theme_constant("separation")
	row.add_child(gap)


## Reiter stehen immer links im Tuch, anstelle des Titels, mit keep_title rechts neben ihm. names: Kennung -> Aufschrift; choose(Kennung)
## kommt beim Klick auf einen anderen. Welcher das helle Brett ist, sagt choose_tab.
func show_tabs(names: Dictionary, choose: Callable, keep_title: bool = false) -> void:
	title.visible = keep_title
	title.size_flags_horizontal = Control.SIZE_FILL
	title.custom_minimum_size.x = title.get_minimum_size().x + TAB_GAP if keep_title else 0.0
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(row)
	head.move_child(row, 0)
	for id: String in names:
		var tab := Button.new()
		tab.text = names[id]
		tab.theme_type_variation = &"TabButton"
		tab.toggle_mode = true
		tab.pressed.connect(func() -> void:
			var other: bool = id != _tab
			choose_tab(_tab)  # der Klick hat ihn umgeschaltet; ob wirklich gewechselt wird, entscheidet das Fenster
			if other:
				choose.call(id))
		row.add_child(tab)
		tabs[id] = tab


func choose_tab(id: String) -> void:
	_tab = id
	for other: String in tabs:
		tabs[other].set_pressed_no_signal(other == id)


## Kreuz und „Zurück“ drücken Esc: So geht jedes Fenster auf dem einen Weg zu, den es ohnehin hat.
func _close() -> void:
	var escape := InputEventAction.new()
	escape.action = &"release_mouse"
	escape.pressed = true
	get_viewport().push_input(escape)


## Die Maus nimmt weg, was mit den Pfeiltasten gewählt war, aber erst beim Loslassen: Beim Drücken bräche das den Klick ab.
## Esc nimmt einen offenen Tipp gleich mit: Sonst schlösse Godot erst nur ihn und gäbe die Taste nicht weiter (Viewport::_gui_input_event).
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and is_visible_in_tree():
		for tip: Window in get_window().get_embedded_subwindows():
			tip.free()
	var click := event as InputEventMouseButton
	if click != null and not click.pressed and not keeps_choice and is_visible_in_tree() and not get_viewport().gui_get_focus_owner() is LineEdit:
		get_viewport().gui_release_focus.call_deferred()


## Die erste Pfeiltaste wählt etwas aus, danach führen die Pfeile weiter und Enter löst aus.
func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or get_viewport().gui_get_focus_owner() != null \
			or not ["ui_up", "ui_down", "ui_left", "ui_right"].any(func(arrow: String) -> bool: return event.is_action_pressed(arrow)):
		return
	var able: Array = find_children("*", "Control", true, false).filter(func(part: Control) -> bool:
		return part.focus_mode == FOCUS_ALL and part.is_visible_in_tree())
	if first != null and first.is_visible_in_tree():
		able.push_front(first)
	if not able.is_empty():
		able[0].grab_focus()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:  # das Tuch hängt über dem oberen Rundholz, nicht innen
		fit_child_in_rect(_cloth, Rect2(HEAD.position, Vector2(size.x + HEAD.size.x, HEAD.size.y)))


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		_make_room()


## Rückt nach links, bis der Kasten „Nächster Schritt“ daneben frei ist, falls er hier stehen bleibt. Reicht der Platz nicht, bleibt es in der Mitte, und der Kasten geht.
## Die Mitte ist die des Fensters: _center bleibt zu hoch hängen, wenn Inhalt und Bildgröße im selben Bild wechseln (test_screen).
func _make_room() -> void:
	var at: Vector2 = ((_center.get_parent_area_size() - size) / 2.0).floor()
	var card := get_tree().get_first_node_in_group(GuideCard.GROUP) as GuideCard
	if card != null and card.stays_beside(window()) and card.area().intersects(Rect2(at.x - GAP, at.y, size.x + 2.0 * GAP, size.y)):
		var beside: float = card.area().position.x - GAP - size.x
		at.x = beside if beside >= EDGE else at.x
	position = at
