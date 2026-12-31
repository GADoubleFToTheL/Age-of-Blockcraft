class_name StockWindow
extends Control
## Dorf-Vorrat am Lager (Taste E): ein Regal, je Art ein Fach, links ihr Name, dann je Sorte ihr Bild und auf dem Brett die Zahl. Linksklick
## nimmt einen Stapel ins Inventar der Figur, Rechtsklick ein Stück (Enter und Leertaste auf dem mit den Pfeiltasten gewählten). Gebraucht wird
## das zum Herstellen: Ins Raster kann nur, was im Inventar liegt.

const RAW: String = "Rohstoffe"  ## was kein Rezept ergibt
const ABREAST: int = 12  ## so viele stehen nebeneinander, was darüber geht, auf einem zweiten Boden
## Breit genug, dass zwei kleine Arten nebeneinander stehen: So passt alles auch bei der größten Oberfläche ins Fenster. Mit 11 Punkten mehr hätte
## der Kasten „Nächster Schritt“ daneben keinen Platz.
const RACK: float = 802.0
const NAME: float = 74.0  ## Spalte mit dem Namen; bis zur ersten Ware bleiben mindestens 10 Punkte Luft
## Höhe eines Fachs. Es ist ein Bild aus tools/malen/werkbank.py: Sein Brett beginnt dort, wo PICTURE aufhört.
const SHELF: float = 82.0
const POST: float = 10.0  ## Pfosten links und rechts, mit etwas Luft
const SLOT := Vector2(51, 70)
const PICTURE: float = 40.0
const LINE: float = 28.0  ## Höhe der Zeile unter dem Regal, auch ohne Bild: Sonst spränge das Fenster unter der Maus

var _village: Village
var _inventory: Inventory
var _items: Dictionary
var _kinds: Dictionary[String, Array] = {}  ## Art -> ihre Gegenstände, siehe kinds
var _rack: HFlowContainer
var _wood: SharpBox  ## ein Fach
var _slots: Dictionary[String, ItemSlot] = {}  ## Gegenstand-id -> sein Feld
var _shown: TextureRect  ## links neben _info: das Bild des Fachs unter der Maus
var _info: Label
var _pointed: String = ""  ## Gegenstand unter der Maus
var _full: bool = false  ## der letzte Klick ging nicht: kein Platz im Inventar
var _refresh_queued: bool = false
var _frame: WindowFrame


## recipes: für die Ordnung im Regal; picture: das Lager, für den Fensterkopf.
func setup(village: Village, inventory: Inventory, items: Dictionary, recipes: Dictionary = {}, picture: Texture2D = null) -> void:
	_village = village
	_inventory = inventory
	_items = items
	_kinds = kinds(items, recipes)
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame = WindowFrame.open_in(self, "Dorf-Vorrat", picture)
	_rack = HFlowContainer.new()
	_rack.custom_minimum_size.x = RACK
	for side: String in ["h_separation", "v_separation"]:
		_rack.add_theme_constant_override(side, InventoryWindow.GAP)
	_rack.sort_children.connect(_square_up)
	var scroll := FittedScroll.new(_rack, 0.67)
	scroll.follow_focus = true
	_frame.body.add_child(scroll)
	_wood = SharpBox.new()
	_wood.texture = load("res://assets/ui/rack.png")
	_wood.edge = Vector4(16, 20, 16, 32)
	_wood.content_margin_left = POST
	_wood.content_margin_right = POST
	var line := HBoxContainer.new()
	line.custom_minimum_size.y = LINE
	_frame.body.add_child(line)
	_shown = WindowFrame.image(null, LINE)
	line.add_child(_shown)
	_info = Label.new()
	line.add_child(_info)
	village.changed.connect(_queue_refresh)
	inventory.changed.connect(_queue_refresh)


func open() -> void:
	visible = true
	_frame.show_help("{inventory_select}: Stapel nehmen · {inventory_one}: ein Stück · {interact} oder {release_mouse}: schließen")
	_rebuild([])
	_point_at("")
	_refresh()


func close() -> void:
	visible = false


## Was zusammensteht: Rohstoffe zuerst, dann die Gruppen der Rezepte in der Reihenfolge der Reiter an der Werkbank. Eine eigene "group" des
## Gegenstands geht vor (ein Beutel hat kein Rezept, ist aber kein Rohstoff).
static func kinds(items: Dictionary, recipes: Dictionary) -> Dictionary[String, Array]:
	var made: Dictionary[String, String] = {}
	var result: Dictionary[String, Array] = {RAW: []}
	var groups: Dictionary[String, Array] = BuildBoard.groups(recipes)
	for group: String in groups:
		result[group] = []
		for recipe_id: String in groups[group]:
			made.get_or_add(String(recipes[recipe_id]["result"]["item"]), group)
	for item_id: String in made.keys() + items.keys().filter(func(id: String) -> bool: return not made.has(id)):
		result.get_or_add(String(items[item_id].get("group", made.get(item_id, RAW))), []).append(item_id)
	return result


## Nimmt bis zu amount Stück aus dem Dorf-Vorrat ins Inventar. Vorrat und freier Platz begrenzen die Menge;
## gibt zurück, wie viele es wurden.
static func take(item_id: String, amount: int, village: Village, inventory: Inventory) -> int:
	var moved: int = mini(amount, mini(village.get_stock(item_id), inventory.free_space_for(item_id)))
	if moved <= 0:
		return 0
	village.pay({item_id: moved}, null)  # null: nur aus dem Vorrat
	inventory.add(item_id, moved)
	return moved


## Klick auf eine Sorte: ein Stapel, mit one nur ein Stück.
func click_item(item_id: String, one: bool = false) -> void:
	var taken: int = take(item_id, 1 if one else maxi(1, int(_items[item_id].get("stack_size", 1))), _village, _inventory)
	_full = taken == 0 and _village.get_stock(item_id) > 0
	Sounds.ui("click" if taken > 0 else "denied")
	_describe()


func _on_slot_input(event: InputEvent, item_id: String) -> void:
	for action: String in ["inventory_select", "inventory_one"]:
		if event.is_action_pressed(action):
			click_item(item_id, action == "inventory_one")
			accept_event()
	if event.is_action_pressed("ui_accept"):
		click_item(item_id, event.is_action_pressed("ui_select"))  # Leertaste wie Rechtsklick, wie im Inventar
		accept_event()


func _point_at(item_id: String) -> void:
	_pointed = item_id
	_full = false
	_describe()
	_queue_refresh()  # vielleicht wartet noch eine neue Sorte


func _queue_refresh() -> void:
	if visible and not _refresh_queued:
		_refresh_queued = true
		_refresh.call_deferred()


## Was ausgeht, bleibt blass stehen, bis das Fenster zugeht, und was neu dazukommt, wartet, bis die Maus auf keiner Sorte mehr steht: Sonst
## rückte eine andere unter sie, und der nächste Klick nähme die.
func _refresh() -> void:
	_refresh_queued = false
	if not visible:
		return
	var ids: Array = []
	for kind: String in _kinds:
		ids += _kinds[kind].filter(func(id: String) -> bool: return _slots.has(id) or _village.get_stock(id) > 0)
	if ids != _slots.keys() and _pointed.is_empty():
		_rebuild(ids)
	for item_id: String in _slots:
		if _village.get_stock(item_id) > 0:
			_slots[item_id].show_slot({"item": item_id, "count": _village.get_stock(item_id)}, _items)
		else:
			_slots[item_id].show_ghost(item_id, _items)
	_describe()


## Mehr, als nebeneinanderpasst, steht auf einem zweiten Boden darunter, ohne den Namen noch einmal. Ist nichts da, bleibt ein leeres Brett.
func _rebuild(ids: Array) -> void:
	for child: Node in _rack.get_children():
		child.free()
	_slots.clear()
	for kind: String in _kinds:
		var here: Array = _kinds[kind].filter(func(id: String) -> bool: return ids.has(id))
		for first: int in range(0, here.size(), ABREAST):
			_add_shelf(kind if first == 0 else "", here.slice(first, first + ABREAST))
	if ids.is_empty():
		_add_shelf("", [])


## Beim Verteilen geht je Fach bis zu ein Punkt verloren. Das letzte einer Reihe reicht trotzdem bis an den Rand, sonst wirkt das Regal schief.
## Ein zweiter Boden schließt ohne Lücke an den ersten an: ein Regal, nicht zwei.
func _square_up() -> void:
	for i: int in _rack.get_child_count():
		var shelf := _rack.get_child(i) as Control
		if i == _rack.get_child_count() - 1 or (_rack.get_child(i + 1) as Control).position.y > shelf.position.y:
			shelf.size.x = _rack.size.x - shelf.position.x
		if i > 0 and (shelf.get_child(0).get_child(0) as Label).text.is_empty():
			shelf.position.y -= InventoryWindow.GAP
			shelf.size.y += InventoryWindow.GAP


func _add_shelf(kind: String, ids: Array) -> void:
	var shelf := PanelContainer.new()
	shelf.custom_minimum_size.y = SHELF
	shelf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shelf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shelf.add_theme_stylebox_override("panel", _wood)
	_rack.add_child(shelf)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_SHRINK_END
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", InventoryWindow.GAP)
	shelf.add_child(row)
	var title := Label.new()  # auf halber Höhe der Bilder
	title.text = kind
	title.theme_type_variation = &"TileLabel"
	title.custom_minimum_size = Vector2(NAME, PICTURE)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(title)
	for item_id: String in ids:
		var slot := ItemSlot.new()
		slot.custom_minimum_size = SLOT
		slot.count_below(PICTURE)
		slot.choosable()
		slot.gui_input.connect(_on_slot_input.bind(item_id))
		for entered: Signal in [slot.mouse_entered, slot.focus_entered]:
			entered.connect(_point_at.bind(item_id))
		slot.mouse_exited.connect(_point_at.bind(""))
		row.add_child(slot)
		_slots[item_id] = slot


## Die Zeile unter dem Regal: was unter der Maus liegt, warum der Klick nichts nahm oder wofür das Ganze gut ist.
func _describe() -> void:
	_shown.texture = ItemSlot.icon_of(_items.get(_pointed, {}))
	_shown.visible = _shown.texture != null
	_info.add_theme_color_override("font_color", WindowFrame.MISSING if _full else WindowFrame.QUIET if _pointed.is_empty() else WindowFrame.TEXT)
	if _full:
		_info.text = "Inventar voll"
	elif not _pointed.is_empty():
		_info.text = GameData.say("%s: %d im Dorf, %d bei dir") % [_items[_pointed].get("name", _pointed), _village.get_stock(_pointed), _inventory.count(_pointed)]
	else:
		_info.text = "Der Vorrat ist leer." if _slots.is_empty() else "Zum Herstellen muss es in deinem Inventar liegen: Hol es dir hier."
