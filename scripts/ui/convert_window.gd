class_name ConvertWindow
extends Control
## Umwandeln an einem Gebäude (Taste E, z. B. Kristallschrein): „1 Kristall“, ein Pfeil, „10 Mana“, dazu „Umwandeln“ und „Alle umwandeln“.
## Was umgewandelt wird, steht in buildings.json unter "convert"; siehe Building.convert_items.

var _village: Village
var _inventory: Inventory
var _items: Dictionary
var _building: Building
var _frame: WindowFrame
var _stock: Label
var _input: Label
var _output: Label
var _once: Button
var _all: Button
var _refresh_queued: bool = false


func setup(village: Village, inventory: Inventory, items: Dictionary) -> void:
	_village = village
	_inventory = inventory
	_items = items
	_frame = WindowFrame.open_in(self, "")
	var box: VBoxContainer = _frame.body
	_stock = Label.new()
	box.add_child(_stock)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	_input = Label.new()
	row.add_child(_input)
	row.add_child(WindowFrame.image(load("res://assets/ui/arrow.png"), 28.0))
	_output = Label.new()
	_output.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_output)
	_once = Button.new()
	_once.text = "Umwandeln"
	_once.focus_mode = Control.FOCUS_NONE  # sonst löst die Leertaste (Springen) den Knopf aus
	_once.pressed.connect(func() -> void: _convert(1))
	row.add_child(_once)
	_all = Button.new()
	_all.text = "Alle umwandeln"
	_all.focus_mode = Control.FOCUS_NONE
	_all.pressed.connect(func() -> void: _convert(-1))
	row.add_child(_all)
	village.changed.connect(_queue_refresh)
	inventory.changed.connect(_queue_refresh)


func _convert(times: int) -> void:
	if is_instance_valid(_building) and _building.convert_items(times, _village, _inventory) > 0:  # es kann inzwischen zerstört sein
		Sounds.ui("convert")


func show_building(building: Building) -> void:
	_building = building
	_frame.show_title(String(building.data.get("name", "?")), ItemSlot.icon_of(building.data))
	var recipe: Dictionary = building.data.get("convert", {})
	_input.text = BuildMode.cost_text(recipe.get("input", {}), _items)
	_output.text = BuildMode.cost_text(recipe.get("output", {}), _items)


func open() -> void:
	visible = true
	_frame.show_help("{interact} oder Esc: schließen")
	_refresh()


func close() -> void:
	visible = false


func _queue_refresh() -> void:
	if visible and not _refresh_queued:
		_refresh_queued = true
		_refresh.call_deferred()


func _refresh() -> void:
	_refresh_queued = false
	if not visible or not is_instance_valid(_building):
		return
	var recipe: Dictionary = _building.data.get("convert", {})
	var parts: PackedStringArray = []
	for item_id: String in recipe.get("input", {}).keys() + recipe.get("output", {}).keys():
		parts.append("%s %d" % [String(_items.get(item_id, {}).get("name", item_id)),
			_village.get_stock(item_id) + _inventory.count(item_id)])
	_stock.text = "Vorhanden (Dorf und Inventar): " + " · ".join(parts)
	var possible: bool = _village.missing(recipe.get("input", {}), _inventory).is_empty()
	_once.disabled = not possible
	_all.disabled = not possible
