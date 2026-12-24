class_name StockWindow
extends Control
## Dorf-Vorrat am Lager (Taste E): je Rohstoff eine Zeile mit „1 nehmen“ und „Stapel nehmen“ – ins Inventar der Figur.
## Gebraucht wird das zum Herstellen: ins Raster kann nur, was im Inventar liegt.

var _village: Village
var _inventory: Inventory
var _items: Dictionary
var _rows: VBoxContainer
var _shown: Array = []  ## Gegenstand-ids, für die gerade Zeilen stehen
var _labels: Dictionary = {}  ## Gegenstand-id -> Label mit Name und Menge
var _buttons: Dictionary = {}  ## Gegenstand-id -> [Knopf „1 nehmen“, Knopf „Stapel nehmen“ (nur bei Dingen, die sich stapeln)]
var _refresh_queued: bool = false
var _help: Label


func setup(village: Village, inventory: Inventory, items: Dictionary) -> void:
	_village = village
	_inventory = inventory
	_items = items
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background := ColorRect.new()
	background.color = Color(0, 0, 0, 0.6)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var title := Label.new()
	title.text = "Dorf-Vorrat"
	box.add_child(title)
	box.add_child(HSeparator.new())
	_rows = VBoxContainer.new()
	_rows.custom_minimum_size.x = 420.0
	box.add_child(FittedScroll.new(_rows))
	box.add_child(HSeparator.new())
	_help = Label.new()
	box.add_child(_help)
	village.changed.connect(_queue_refresh)
	inventory.changed.connect(_queue_refresh)


func open() -> void:
	visible = true
	_help.text = Controls.fill("Nehmen legt die Rohstoffe ins Inventar · {interact} oder Esc: schließen")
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


func get_buttons(item_id: String) -> Array:
	return _buttons.get(item_id, [])


func _queue_refresh() -> void:
	if visible and not _refresh_queued:
		_refresh_queued = true
		_refresh.call_deferred()


## Zeilen nur neu bauen, wenn ein Rohstoff dazukommt oder ausgeht (ein Neubau mitten im Klick würde ihn verschlucken).
func _refresh() -> void:
	_refresh_queued = false
	if not visible:
		return
	if _village.stock.keys() != _shown:
		_shown = _village.stock.keys()
		_rebuild()
	for item_id: String in _shown:
		(_labels[item_id] as Label).text = "%s: %d" % [String(_items.get(item_id, {}).get("name", item_id)), _village.get_stock(item_id)]
		for button: Button in _buttons[item_id]:
			button.disabled = _inventory.free_space_for(item_id) < 1
			button.tooltip_text = "Inventar voll" if button.disabled else ""


func _rebuild() -> void:
	for child: Node in _rows.get_children():
		child.queue_free()
	_labels.clear()
	_buttons.clear()
	if _shown.is_empty():
		var empty := Label.new()
		empty.text = "Der Vorrat ist leer."
		_rows.add_child(empty)
	for item_id: String in _shown:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		_rows.add_child(row)
		var icon := TextureRect.new()
		icon.texture = ItemSlot.icon_of(_items.get(item_id, {}))
		icon.custom_minimum_size = Vector2(24, 24)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(icon)
		var label := Label.new()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		_labels[item_id] = label
		var stack: int = maxi(1, int(_items.get(item_id, {}).get("stack_size", 1)))
		_buttons[item_id] = []
		for amount: int in ([1] if stack == 1 else [1, stack]):
			var button := Button.new()
			button.text = "1 nehmen" if amount == 1 else "Stapel nehmen (%d)" % stack
			button.focus_mode = Control.FOCUS_NONE  # sonst löst die Leertaste (Springen) den Knopf aus
			button.pressed.connect(func() -> void: take(item_id, amount, _village, _inventory))
			row.add_child(button)
			(_buttons[item_id] as Array).append(button)
