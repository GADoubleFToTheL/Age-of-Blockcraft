class_name ConvertWindow
extends Control
## Umwandeln an einem Gebäude (Taste E, z. B. Kristallschrein): „1 Kristall → 10 Mana“ und „Alle umwandeln“.
## Was umgewandelt wird, steht in buildings.json unter "convert"; siehe Building.convert_items.

var _village: Village
var _inventory: Inventory
var _items: Dictionary
var _building: Building
var _title: Label
var _stock: Label
var _once: Button
var _all: Button
var _refresh_queued: bool = false


func setup(village: Village, inventory: Inventory, items: Dictionary) -> void:
	_village = village
	_inventory = inventory
	_items = items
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
	_title = Label.new()
	box.add_child(_title)
	box.add_child(HSeparator.new())
	_stock = Label.new()
	box.add_child(_stock)
	var row := HBoxContainer.new()
	box.add_child(row)
	_once = Button.new()
	_once.focus_mode = Control.FOCUS_NONE  # sonst löst die Leertaste (Springen) den Knopf aus
	_once.pressed.connect(func() -> void: _convert(1))
	row.add_child(_once)
	_all = Button.new()
	_all.text = "Alle umwandeln"
	_all.focus_mode = Control.FOCUS_NONE
	_all.pressed.connect(func() -> void: _convert(-1))
	row.add_child(_all)
	box.add_child(HSeparator.new())
	var help := Label.new()
	help.text = "E oder Esc: schließen"
	box.add_child(help)
	village.changed.connect(_queue_refresh)
	inventory.changed.connect(_queue_refresh)


func _convert(times: int) -> void:
	if is_instance_valid(_building):  # das Gebäude kann inzwischen zerstört sein
		_building.convert_items(times, _village, _inventory)


func show_building(building: Building) -> void:
	_building = building
	_title.text = String(building.data.get("name", "?"))
	var recipe: Dictionary = building.data.get("convert", {})
	_once.text = "%s → %s" % [BuildMode.cost_text(recipe.get("input", {}), _items),
		BuildMode.cost_text(recipe.get("output", {}), _items)]


func open() -> void:
	visible = true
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
