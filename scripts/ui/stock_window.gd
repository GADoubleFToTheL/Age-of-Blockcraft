class_name StockWindow
extends Control
## Dorf-Vorrat am Lager (Taste E): je Sorte ein Feld mit Bild und Zahl, in der Reihenfolge von items.json. Linksklick nimmt einen Stapel
## ins Inventar der Figur, Rechtsklick ein Stück (Enter und Leertaste auf dem mit den Pfeiltasten gewählten). Gebraucht wird das zum
## Herstellen: Ins Raster kann nur, was im Inventar liegt.

const COLUMNS: int = 12  ## so passen alle Sorten auch bei der größten Oberfläche ohne Rollbalken ins Fenster
const SLOT := Vector2(54, 66)
const PICTURE: float = 40.0

var _village: Village
var _inventory: Inventory
var _items: Dictionary
var _grid: GridContainer
var _slots: Dictionary[String, ItemSlot] = {}  ## Gegenstand-id -> sein Feld
var _info: Label
var _pointed: String = ""  ## Gegenstand unter der Maus
var _full: bool = false  ## der letzte Klick ging nicht: kein Platz im Inventar
var _refresh_queued: bool = false
var _frame: WindowFrame


## picture: das Lager, für den Fensterkopf.
func setup(village: Village, inventory: Inventory, items: Dictionary, picture: Texture2D = null) -> void:
	_village = village
	_inventory = inventory
	_items = items
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame = WindowFrame.open_in(self, "Dorf-Vorrat", picture)
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.custom_minimum_size.x = (SLOT.x + InventoryWindow.GAP) * COLUMNS - InventoryWindow.GAP
	for side: String in ["h_separation", "v_separation"]:
		_grid.add_theme_constant_override(side, InventoryWindow.GAP)
	var shelf := FittedScroll.new(_grid)
	shelf.follow_focus = true
	_frame.body.add_child(shelf)
	_info = Label.new()
	_frame.body.add_child(_info)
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


func _queue_refresh() -> void:
	if visible and not _refresh_queued:
		_refresh_queued = true
		_refresh.call_deferred()


## Was ausgeht, bleibt blass stehen, bis das Fenster zugeht: Sonst rückt die nächste Sorte unter die Maus und der nächste Klick nimmt sie.
func _refresh() -> void:
	_refresh_queued = false
	if not visible:
		return
	var ids: Array = _items.keys().filter(func(id: String) -> bool: return _slots.has(id) or _village.get_stock(id) > 0)
	if ids != _slots.keys():
		_rebuild(ids)
	for item_id: String in _slots:
		if _village.get_stock(item_id) > 0:
			_slots[item_id].show_slot({"item": item_id, "count": _village.get_stock(item_id)}, _items)
		else:
			_slots[item_id].show_ghost(item_id, _items)
	_describe()


func _rebuild(ids: Array) -> void:
	for child: Node in _grid.get_children():
		child.free()
	_slots.clear()
	for item_id: String in ids:
		var slot := ItemSlot.new()
		slot.custom_minimum_size = SLOT
		slot.count_below(PICTURE)
		slot.choosable()
		slot.gui_input.connect(_on_slot_input.bind(item_id))
		for entered: Signal in [slot.mouse_entered, slot.focus_entered]:
			entered.connect(_point_at.bind(item_id))
		slot.mouse_exited.connect(_point_at.bind(""))
		_grid.add_child(slot)
		_slots[item_id] = slot


## Die Zeile unter den Feldern: was unter der Maus liegt, warum der Klick nichts nahm oder wofür das Ganze gut ist.
func _describe() -> void:
	_info.add_theme_color_override("font_color", WindowFrame.MISSING if _full else WindowFrame.QUIET if _pointed.is_empty() else WindowFrame.TEXT)
	if _full:
		_info.text = "Inventar voll"
	elif not _pointed.is_empty():
		_info.text = GameData.say("%s: %d im Dorf, %d bei dir") % [_items[_pointed].get("name", _pointed), _village.get_stock(_pointed), _inventory.count(_pointed)]
	else:
		_info.text = "Der Vorrat ist leer." if _slots.is_empty() else "Zum Herstellen muss es in deinem Inventar liegen: Hol es dir hier."
