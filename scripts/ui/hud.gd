class_name Hud
extends CanvasLayer
## Anzeige im Spiel: Fadenkreuz, Abbau-Fortschritt, kurze Hinweise, Schnellleiste, Dorf-Vorrat und Inventar-Fenster.

const HINT_SECONDS: float = 2.0

var _inventory: Inventory
var _items: Dictionary
var _slots: Array[ItemSlot] = []
var _hint_time_left: float = 0.0
var _village: Village

@onready var _mining_bar: ProgressBar = $MiningBar
@onready var _hint: Label = $Hint
@onready var _hotbar: HBoxContainer = $Hotbar
@onready var _village_label: Label = $Village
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


## Hinweis unten einblenden; seconds = INF bleibt stehen, leerer Text blendet aus.
func show_hint(text: String, seconds: float = HINT_SECONDS) -> void:
	_hint.text = text
	_hint.visible = not text.is_empty()
	_hint_time_left = seconds if _hint.visible else 0.0


## Auswahlrahmen in der Kartenansicht; leeres Rechteck blendet ihn aus.
func show_selection_box(rect: Rect2) -> void:
	var box: ReferenceRect = $SelectionBox
	box.visible = rect.has_area()
	box.position = rect.position
	box.size = rect.size


## Kartenansicht: Fadenkreuz und Schnellleiste aus, Bedienung als Hinweis.
func set_map_mode(on: bool) -> void:
	$Crosshair.visible = not on
	_hotbar.visible = not on
	set_mining_progress(0.0)
	show_hint("Kartenansicht – W A S D: verschieben, Mausrad: zoomen, Q/E: drehen, Tab: zurück" if on else "", 4.0)


func show_village(village: Village) -> void:
	_village = village
	village.changed.connect(_refresh_village)
	_refresh_village()


## Vorrat als Text, z. B. „Dorf: Holz 12 · Stein 5“.
static func stock_text(stock: Dictionary, items: Dictionary) -> String:
	if stock.is_empty():
		return "Dorf: noch leer"
	var parts: PackedStringArray = []
	for item_id: String in stock:
		parts.append("%s %d" % [String(items.get(item_id, {}).get("name", item_id)), int(stock[item_id])])
	return "Dorf: " + " · ".join(parts)


func _process(delta: float) -> void:
	if _hint_time_left > 0.0:
		_hint_time_left -= delta
		_hint.visible = _hint_time_left > 0.0


func _refresh_village() -> void:
	_village_label.text = stock_text(_village.stock, _items)


func _refresh() -> void:
	for i: int in _slots.size():
		_slots[i].show_slot(_inventory.get_slot(i), _items)
		_slots[i].set_highlighted(i == _inventory.selected)
