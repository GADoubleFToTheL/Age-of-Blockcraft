class_name Hud
extends CanvasLayer
## Anzeige im Spiel: Fadenkreuz, Abbau-Fortschritt, kurze Hinweise, Schnellleiste und Inventar-Fenster.

const HINT_SECONDS: float = 2.0

var _inventory: Inventory
var _items: Dictionary
var _slots: Array[ItemSlot] = []
var _hint_time_left: float = 0.0

@onready var _mining_bar: ProgressBar = $MiningBar
@onready var _hint: Label = $Hint
@onready var _hotbar: HBoxContainer = $Hotbar
@onready var inventory_window: InventoryWindow = $InventoryWindow


func setup(inventory: Inventory, items: Dictionary) -> void:
	_inventory = inventory
	_items = items
	for i: int in inventory.hotbar_size:
		var slot := ItemSlot.new()
		_hotbar.add_child(slot)
		_slots.append(slot)
	inventory.changed.connect(_refresh)
	_refresh()
	inventory_window.setup(inventory, items)


func set_mining_progress(progress: float) -> void:
	_mining_bar.visible = progress > 0.0
	_mining_bar.value = progress


func show_hint(text: String) -> void:
	_hint.text = text
	_hint.visible = true
	_hint_time_left = HINT_SECONDS


func _process(delta: float) -> void:
	if _hint_time_left > 0.0:
		_hint_time_left -= delta
		_hint.visible = _hint_time_left > 0.0


func _refresh() -> void:
	for i: int in _slots.size():
		_slots[i].show_slot(_inventory.get_slot(i), _items)
		_slots[i].set_highlighted(i == _inventory.selected)
