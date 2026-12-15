class_name EnchantWindow
extends Control
## Runentisch (Taste E): links die verzauberbaren Gegenstände aus Schnellleiste, Inventar und Rüstungsfeld,
## rechts für den gewählten Gegenstand die passenden Verzauberungen mit Kosten und dem Grund, falls gesperrt.
## Die Logik steckt in Enchanting; hier wird nur angezeigt und geklickt.

const NONE: int = -100  ## kein Gegenstand gewählt

var _village: Village
var _inventory: Inventory
var _items: Dictionary
var _enchantments: Dictionary
var _item_list: VBoxContainer
var _item_buttons: Dictionary = {}  ## Feld-Nummer -> Knopf
var _shown: Array[int] = []  ## Feld-Nummern in der linken Liste
var _selected: int = NONE
var _detail: Label
var _buttons: Dictionary = {}  ## Verzauberung-id -> Knopf
var _reasons: Dictionary = {}  ## Verzauberung-id -> Label mit dem Grund einer Sperre
var _rows: Dictionary = {}  ## Verzauberung-id -> Zeile (nur sichtbar, wenn sie zum Gegenstand passt)
var _refresh_queued: bool = false


func setup(village: Village, inventory: Inventory, items: Dictionary, enchantments: Dictionary) -> void:
	_village = village
	_inventory = inventory
	_items = items
	_enchantments = enchantments
	var background := ColorRect.new()
	background.color = Color(0, 0, 0, 0.6)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.12, 0.14, 0.97)
	style.set_content_margin_all(16.0)
	style.set_corner_radius_all(4)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var title := Label.new()
	title.text = "Runentisch"
	box.add_child(title)
	box.add_child(HSeparator.new())
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 16)
	box.add_child(columns)
	_item_list = VBoxContainer.new()
	_item_list.custom_minimum_size.x = 260.0
	columns.add_child(_item_list)
	columns.add_child(VSeparator.new())
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 520.0
	columns.add_child(right)
	_detail = Label.new()
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_detail)
	for id: String in enchantments:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		right.add_child(row)
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE  # sonst löst die Leertaste (Springen) den Knopf aus
		button.tooltip_text = String(enchantments[id].get("description", ""))
		button.pressed.connect(func() -> void: Enchanting.enchant(_selected, id, _items, _enchantments, _village, _inventory))
		row.add_child(button)
		var reason := Label.new()
		reason.modulate = Color(1, 1, 1, 0.6)
		row.add_child(reason)
		_rows[id] = row
		_buttons[id] = button
		_reasons[id] = reason
	box.add_child(HSeparator.new())
	var help := Label.new()
	help.text = "Links Gegenstand wählen, rechts verzaubern · E oder Esc: schließen"
	box.add_child(help)
	village.changed.connect(_queue_refresh)
	inventory.changed.connect(_queue_refresh)
	if village.research != null:
		village.research.changed.connect(_queue_refresh)


func open() -> void:
	visible = true
	_refresh()


func close() -> void:
	visible = false


## Felder mit verzauberbarer Ausrüstung (mindestens ein Platz): Schnellleiste, Inventar, dann das Rüstungsfeld.
static func enchantable(inventory: Inventory, items: Dictionary) -> Array[int]:
	var result: Array[int] = []
	for index: int in range(inventory.size()) + [Inventory.ARMOR]:
		var slot: Dictionary = inventory.slot_at(index)
		if not slot.is_empty() and int(items.get(slot["item"], {}).get("equipment", {}).get("enchant_slots", 0)) > 0:
			result.append(index)
	return result


func select(index: int) -> void:
	_selected = index
	_refresh()


func get_selected() -> int:
	return _selected


func get_button(enchantment_id: String) -> Button:
	return _buttons.get(enchantment_id)


func _queue_refresh() -> void:
	if visible and not _refresh_queued:
		_refresh_queued = true
		_refresh.call_deferred()


## Linke Liste nur neu bauen, wenn sich die Felder ändern; sonst alles an Ort und Stelle aktualisieren.
func _refresh() -> void:
	_refresh_queued = false
	if not visible:
		return
	var indices: Array[int] = enchantable(_inventory, _items)
	if indices != _shown:
		_rebuild_item_list(indices)
	if not _selected in indices:
		_selected = indices[0] if not indices.is_empty() else NONE
	for index: int in _item_buttons:
		var button: Button = _item_buttons[index]
		var slot: Dictionary = _inventory.slot_at(index)
		var magic: String = Enchanting.summary(slot, _enchantments)
		button.text = String(_items[slot["item"]].get("name", "?")) + (" (angezogen)" if index == Inventory.ARMOR else "") \
			+ ("" if magic.is_empty() else " – " + magic)
		button.set_pressed_no_signal(index == _selected)
	var slot: Dictionary = {} if _selected == NONE else _inventory.slot_at(_selected)
	_detail.text = _detail_text(slot)
	var kind: String = "" if slot.is_empty() else Equipment.slot_type(slot["item"], _items)
	for id: String in _buttons:
		var enchantment: Dictionary = _enchantments[id]
		(_rows[id] as Control).visible = kind in enchantment.get("applies_to", [])
		if not (_rows[id] as Control).visible:
			continue
		var levels: Array = enchantment.get("levels", [])
		var level: int = Enchanting.next_level(slot, id)
		var button: Button = _buttons[id]
		if level > levels.size():
			button.text = Enchanting.level_name(enchantment, levels.size())
		else:
			button.text = "%s – %s" % [Enchanting.level_name(enchantment, level),
				BuildMode.cost_text((levels[level - 1] as Dictionary).get("cost", {}), _items)]
		var reason: String = Enchanting.problem(slot, id, _items, _enchantments, _village, _inventory)
		button.disabled = not reason.is_empty()
		(_reasons[id] as Label).text = reason


func _rebuild_item_list(indices: Array[int]) -> void:
	_shown = indices
	for child: Node in _item_list.get_children():
		child.queue_free()
	_item_buttons.clear()
	for index: int in indices:
		var button := Button.new()
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(select.bind(index))
		_item_list.add_child(button)
		_item_buttons[index] = button


func _detail_text(slot: Dictionary) -> String:
	if slot.is_empty():
		return "Keine Werkzeuge, Waffen oder Rüstungen dabei. Herstellen kannst du sie in der Schmiede."
	var places: int = int(_items[slot["item"]]["equipment"].get("enchant_slots", 0))
	var used: int = slot.get("enchantments", {}).size()
	var magic: String = Enchanting.summary(slot, _enchantments)
	return "%s · Plätze: %d von %d belegt%s" % [String(_items[slot["item"]].get("name", "?")), used, places,
		"" if magic.is_empty() else " · " + magic]
