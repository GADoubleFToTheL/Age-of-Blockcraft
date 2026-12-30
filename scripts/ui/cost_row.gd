class_name CostRow
extends HBoxContainer
## Ein Preis: je Rohstoff das Bild und die nötige Zahl, zuerst die Forschungspunkte. Was fehlt, ist orange.
## Farbe allein reicht nicht jedem: Wer diese Zeile zeigt, nennt das Fehlende auch in Worten („Es fehlen: 12 Holz“, Kasten oder Infozeile).

const POINTS: String = "points"  ## mit diesem Namen fragt show_cost nach den Forschungspunkten
const PAIR_GAP: int = 0  ## zwischen Bild und Zahl; die Bilder haben selbst etwas Rand
const GAP: float = 0.25  ## zwischen zwei Preisen, mal Bildgröße: So passen drei in eine Kachel des Bau-Bretts (test_cost_row)

static var _items: Dictionary = {}  ## items.json, einmal für alle Zeilen

var ink: Color = WindowFrame.TEXT  ## Farbe der Zahlen, die reichen; auf einem hellen Brett muss sie dunkel sein
var _picture_size: float
var _font_size: int
var _both: bool
var _numbers: Dictionary[String, Label] = {}


## both: Fehlt etwas, steht „2/5“ da statt nur der nötigen 5.
func _init(picture_size: float = 13.0, font_size: int = 13, both: bool = false) -> void:
	_picture_size = picture_size
	_font_size = font_size
	_both = both
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", roundi(GAP * picture_size))


## have für show_cost: womit man im Dorf bezahlt, erst aus dem Vorrat, dann aus dem Inventar.
static func stock_of(village: Village, inventory: Inventory) -> Callable:
	return func(item_id: String) -> int: return village.get_stock(item_id) + inventory.count(item_id)


## have(id) -> wie viel davon da ist. Neu gebaut wird nur, wenn sich ändert, was es kostet; sonst ändern sich nur Zahl und Farbe.
func show_cost(cost: Dictionary, have: Callable, points: int = 0) -> void:
	var needed: Dictionary = {POINTS: points} if points > 0 else {}
	needed.merge(cost)
	if needed.keys() != _numbers.keys():
		_build(needed.keys())
	for id: String in needed:
		var there: int = int(have.call(id))
		var lacking: bool = there < int(needed[id])
		_numbers[id].text = "%d/%d" % [there, int(needed[id])] if _both and lacking else str(int(needed[id]))
		var color: Color = WindowFrame.MISSING if lacking else ink
		if _numbers[id].get_theme_color("font_color") != color:  # die Leiste fragt bei jeder Änderung im Dorf, und das Setzen ist teuer
			_numbers[id].add_theme_color_override("font_color", color)


## Wie viel davon da ist, statt was es kostet (rechts im Fensterkopf).
func show_stock(ids: Array, have: Callable) -> void:
	var there: Dictionary = {}
	for id: String in ids:
		there[id] = have.call(id)
	show_cost(there, have)


func _build(ids: Array) -> void:
	for child: Node in get_children():
		child.free()
	_numbers.clear()
	if _items.is_empty():
		_items = GameData.load_json(GameData.ITEMS_PATH)
	for id: String in ids:
		var pair := HBoxContainer.new()
		pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pair.add_theme_constant_override("separation", PAIR_GAP)
		add_child(pair)
		var icon: Texture2D = load("res://assets/ui/points.png") if id == POINTS else ItemSlot.icon_of(_items.get(id, {}))
		pair.add_child(WindowFrame.image(icon, _picture_size))
		var number := Label.new()
		number.add_theme_font_size_override("font_size", _font_size)
		pair.add_child(number)
		_numbers[id] = number


## Ein langer Preis („800 60 200“) rückt zusammen, sonst ragt er aus seiner Kachel. Die Schrift bleibt, wie sie ist.
func fit(width: float) -> void:
	if get_combined_minimum_size().x <= width:
		return
	add_theme_constant_override("separation", 3)
	for pair: Control in get_children():
		pair.add_theme_constant_override("separation", 0)
		pair.get_child(0).custom_minimum_size = Vector2.ONE * 0.8 * _picture_size
