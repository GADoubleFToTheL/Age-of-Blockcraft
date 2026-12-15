class_name InventoryWindow
extends Control
## Inventar-Fenster (Taste I): zeigt alle Felder, oben die Schnellleiste.
## Feld anklicken markiert es, ein zweites Feld anklicken tauscht die beiden; dasselbe Feld nochmal hebt die Markierung auf.
## Darunter das Rüstungsfeld: Es nimmt nur Rüstung an (sonst bleibt alles, wie es ist).

const COLUMNS: int = 9
const ARMOR: int = Inventory.ARMOR  ## Nummer des Rüstungsfelds für click_slot

var _inventory: Inventory
var _items: Dictionary
var _enchantments: Dictionary
var _slots: Array[ItemSlot] = []
var _marked: int = -1  ## markiertes Feld, -1 = keins
var _armor_slot: ItemSlot


func setup(inventory: Inventory, items: Dictionary, enchantments: Dictionary = {}) -> void:
	_inventory = inventory
	_items = items
	_enchantments = enchantments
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
	box.add_child(HSeparator.new())
	var armor_row := HBoxContainer.new()
	box.add_child(armor_row)
	var armor_label := Label.new()
	armor_label.text = "Rüstung:"
	armor_row.add_child(armor_label)
	_armor_slot = ItemSlot.new()
	_armor_slot.mouse_filter = Control.MOUSE_FILTER_STOP
	_armor_slot.gui_input.connect(_on_slot_input.bind(ARMOR))
	armor_row.add_child(_armor_slot)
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
		if first == ARMOR or index == ARMOR:
			_inventory.swap_armor(index if first == ARMOR else first)  # lehnt alles ab, was keine Rüstung ist
		else:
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
		_slots[i].show_slot(_inventory.get_slot(i), _items, _enchantments)
		_slots[i].set_highlighted(i == _marked)
	_armor_slot.show_slot(_inventory.armor, _items, _enchantments)
	_armor_slot.set_highlighted(_marked == ARMOR)
	if _inventory.armor.is_empty():
		_armor_slot.tooltip_text = "Rüstungsfeld: Rüstung hier hineinlegen"
