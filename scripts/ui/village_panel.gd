class_name VillagePanel
extends PanelContainer
## Dorf-Tafel oben links: Zeitalter, Forschungspunkte, Leute und darunter der Vorrat, je Rohstoff ein Fach mit Bild und Zahl. Da steht nur, was
## das Dorf hat, so wächst sie mit den Zeitaltern. Klicks gehen hindurch, sonst wählt man darunter in der Karte nichts aus.

const WIDTH: float = 340.0
const COLUMNS: int = 4
const GAP: int = 4
const CELL := Vector2(76, 30)  ## Bild und vier Ziffern: Die Spalten springen nicht, wenn eine Zahl wächst
const FLATTEST: float = 20.0  ## Mit Dutzenden Sorten werden die Fächer flacher, bis hierher
const REST: float = 222.0  ## so viel Höhe brauchen der Kopf der Tafel und unten das Brett des Helden

var _village: Village
var _counts: Dictionary[String, Label] = {}  ## Gegenstand-id -> Zahl neben seinem Bild
var _age_picture: TextureRect = WindowFrame.image(null, 40.0)
var _age := Label.new()
var _points := Label.new()
var _people := Label.new()
var _waiting := Label.new()  ## wer noch keinen Platz hat
var _stock := GridContainer.new()
var _unsaved := Label.new()


func _init() -> void:
	theme_type_variation = &"HudBoard"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.x = WIDTH
	var lines := VBoxContainer.new()
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_theme_constant_override("separation", 6)
	add_child(lines)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 8)
	_age.theme_type_variation = &"ColumnLabel"
	_age.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_age_picture)
	head.add_child(_age)
	for part: Array in [["points", _points], ["people", _people]]:
		var pair := HBoxContainer.new()
		pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pair.add_theme_constant_override("separation", 2)  # wie unten im Vorrat: Bild und Zahl gehören sichtbar zusammen
		pair.add_child(WindowFrame.image(load("res://assets/ui/%s.png" % part[0]), 24.0))
		pair.add_child(part[1])
		head.add_child(pair)
	_stock.columns = COLUMNS
	_stock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stock.add_theme_constant_override("h_separation", GAP)
	_stock.add_theme_constant_override("v_separation", GAP)
	_unsaved.text = "Wird gerade nicht gespeichert! Zum Speichern: Esc, dann „Speichern“"
	_unsaved.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for line: Label in [_waiting, _unsaved]:
		line.theme_type_variation = &"QuietLabel"
		line.add_theme_color_override("font_color", WindowFrame.MISSING)
		line.hide()
	for part: Control in [head, _waiting, _stock, _unsaved]:
		lines.add_child(part)


## Alle Gegenstände auf einmal, in der Reihenfolge von items.json: So behält jeder Rohstoff seine Stelle.
func show_village(village: Village, items: Dictionary) -> void:
	_village = village
	for item_id: String in items:
		var cell := PanelContainer.new()
		cell.theme_type_variation = &"HudCell"
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pair := HBoxContainer.new()
		pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pair.add_theme_constant_override("separation", 2)
		cell.add_child(pair)
		pair.add_child(WindowFrame.image(ItemSlot.icon_of(items[item_id]), 0.0))
		var count := Label.new()
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pair.add_child(count)
		_counts[item_id] = count
		_stock.add_child(cell)
	village.changed.connect(_refresh)
	if village.research != null:
		village.research.changed.connect(_refresh)
	get_viewport().size_changed.connect(_refresh)
	_refresh()


func show_unsaved(on: bool) -> void:
	_unsaved.visible = on


func _refresh() -> void:
	var research: Research = _village.research
	if research != null:
		_age.text = research.age_name(research.age)
		_age_picture.texture = ItemSlot.icon_of(research.age_data(research.age))
		_points.text = str(floori(research.points))
	(_points.get_parent() as Control).visible = research != null
	_people.text = "%d/%d" % [_village.head_count(), _village.unit_capacity()]
	_fit_name()
	_waiting.text = waiting_text(_village)
	_waiting.visible = not _waiting.text.is_empty()
	var kinds: int = 0
	for item_id: String in _counts:
		var amount: int = _village.get_stock(item_id)
		_counts[item_id].text = str(amount)
		_counts[item_id].theme_type_variation = &"" if amount < 10000 else &"TileNote"  # fünf Ziffern passen nur kleiner
		_cell_of(item_id).visible = amount > 0
		kinds += int(amount > 0)
	_stock.visible = kinds > 0
	var room: float = (get_viewport_rect().size.y - REST) / maxf(1.0, ceilf(kinds / float(COLUMNS))) - GAP
	var height: float = clampf(floorf(room), FLATTEST, CELL.y)
	for item_id: String in _counts:
		_cell_of(item_id).custom_minimum_size = Vector2(CELL.x, height)
		(_counts[item_id].get_parent().get_child(0) as Control).custom_minimum_size = Vector2.ONE * (height - 2.0)


## Passt ein langer Name („Gunpowder Age“) nicht neben große Zahlen, wird er kleiner: Breiter als WIDTH stieße die Tafel an den Kompass.
func _fit_name() -> void:
	var head: Control = _age.get_parent_control()
	var room: float = WIDTH - get_theme_stylebox(&"panel").get_minimum_size().x
	_age.remove_theme_font_size_override(&"font_size")
	var font_size: int = _age.get_theme_font_size(&"font_size")
	while font_size > 13 and head.get_combined_minimum_size().x > room:
		font_size -= 1
		_age.add_theme_font_size_override(&"font_size", font_size)


func _cell_of(item_id: String) -> Control:
	return _counts[item_id].get_parent().get_parent()


## „2 warten auf eine Hütte“: fertige Leute, für die noch kein Platz ist; "" = alle haben einen.
static func waiting_text(village: Village) -> String:
	var waiting: int = village.waiting_units()
	if waiting == 0:
		return ""
	if village.can_grow():
		return GameData.say("%d wartet auf eine Hütte" if waiting == 1 else "%d warten auf eine Hütte") % waiting
	return GameData.say("%d wartet auf Platz" if waiting == 1 else "%d warten auf Platz") % waiting
