class_name InventoryWindow
extends Control
## Inventar-Fenster (Taste I): zeigt alle Felder, oben die Schnellleiste.
## Feld anklicken markiert es, ein zweites Feld anklicken tauscht die beiden; dasselbe Feld nochmal hebt die Markierung auf.

const COLUMNS: int = 9

var _inventory: Inventory
var _items: Dictionary
var _slots: Array[ItemSlot] = []
var _marked: int = -1  ## markiertes Feld, -1 = keins


func setup(inventory: Inventory, items: Dictionary) -> void:
	_inventory = inventory
	_items = items
	var background := ColorRect.new()  # dunkelt das Spiel ab; die Klicks fängt das Fenster selbst
	background.color = Color(0, 0, 0, 0.5)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	var title := Label.new()
	title.text = "Inventar"
	box.add_child(title)
	var hotbar_grid := _add_grid(box)
	box.add_child(HSeparator.new())
	var bag_grid := _add_grid(box)
	for i: int in inventory.size():
		var slot := ItemSlot.new()
		slot.mouse_filter = Control.MOUSE_FILTER_STOP
		slot.gui_input.connect(_on_slot_input.bind(i))
		(hotbar_grid if i < inventory.hotbar_size else bag_grid).add_child(slot)
		_slots.append(slot)
	inventory.changed.connect(_refresh)
	_refresh()


func open() -> void:
	_marked = -1
	_refresh()
	visible = true


func close() -> void:
	visible = false
	_marked = -1


func click_slot(index: int) -> void:
	if _marked == -1:
		_marked = index
	elif _marked == index:
		_marked = -1
	else:
		var first: int = _marked
		_marked = -1
		_inventory.swap(first, index)
	_refresh()


func get_marked() -> int:
	return _marked


func _on_slot_input(event: InputEvent, index: int) -> void:
	if event.is_action_pressed("inventory_select"):
		click_slot(index)
		accept_event()


func _add_grid(parent: Control) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	parent.add_child(grid)
	return grid


func _refresh() -> void:
	for i: int in _slots.size():
		_slots[i].show_slot(_inventory.get_slot(i), _items)
		_slots[i].set_highlighted(i == _marked)
