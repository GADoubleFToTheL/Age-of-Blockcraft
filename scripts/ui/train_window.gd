class_name TrainWindow
extends Control
## Ausbilden an einem Gebäude (Taste E, z. B. an der Kaserne): eine Zeile je Einheit, deren "trained_in"
## dieses Gebäude ist, mit Kosten, Knopf „Ausbilden“ und dem Grund, falls es (noch) nicht geht.
## Darunter steht, wer gerade ausgebildet wird. Die Regeln selbst stehen in Building.train_problem und train.

var _village: Village
var _inventory: Inventory
var _items: Dictionary
var _units: Dictionary
var _building: Building
var _title: Label
var _rows: VBoxContainer
var _queue: Label
var _shown_id: String = ""
var _buttons: Dictionary = {}  ## Einheiten-id -> Knopf
var _reasons: Dictionary = {}  ## Einheiten-id -> Label mit dem Grund einer Sperre
var _refresh_queued: bool = false


func setup(village: Village, inventory: Inventory, items: Dictionary, units: Dictionary) -> void:
	_village = village
	_inventory = inventory
	_items = items
	_units = units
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
	_rows = VBoxContainer.new()
	box.add_child(_rows)
	_queue = Label.new()
	box.add_child(_queue)
	box.add_child(HSeparator.new())
	var help := Label.new()
	help.text = "E oder Esc: schließen"
	box.add_child(help)
	village.changed.connect(_queue_refresh)
	inventory.changed.connect(_queue_refresh)
	if village.research != null:
		village.research.changed.connect(_queue_refresh)


## Einheiten, die in diesem Gebäude ausgebildet werden (Reihenfolge wie in units.json).
static func units_at(building_id: String, units: Dictionary) -> Array[String]:
	var result: Array[String] = []
	for unit_id: String in units:
		if String(units[unit_id].get("trained_in", "")) == building_id:
			result.append(unit_id)
	return result


## Wer gerade ausgebildet wird, z. B. „In Ausbildung: Keulenkämpfer – noch 9 s · 2 weitere warten“.
static func queue_text(queue: Array[String], seconds_left: float, units: Dictionary) -> String:
	if queue.is_empty():
		return "Niemand in Ausbildung"
	var text: String = "In Ausbildung: %s – noch %d s" % [String(units.get(queue[0], {}).get("name", queue[0])), ceili(seconds_left)]
	return text if queue.size() == 1 else "%s · %d weitere warten" % [text, queue.size() - 1]


## Zeilen für dieses Gebäude anlegen (nur wenn es eine andere Art ist als zuletzt).
func show_building(building: Building) -> void:
	_building = building
	_title.text = String(building.data.get("name", "?"))
	if building.building_id == _shown_id:
		return
	_shown_id = building.building_id
	for child: Node in _rows.get_children():
		child.queue_free()
	_buttons.clear()
	_reasons.clear()
	for unit_id: String in units_at(building.building_id, _units):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		_rows.add_child(row)
		var label := Label.new()
		label.custom_minimum_size.x = 340.0
		label.text = "%s (%s)" % [String(_units[unit_id].get("name", unit_id)), BuildMode.cost_text(_units[unit_id].get("cost", {}), _items)]
		row.add_child(label)
		var button := Button.new()
		button.text = "Ausbilden"
		button.focus_mode = Control.FOCUS_NONE  # sonst löst die Leertaste (Springen) den Knopf aus
		button.pressed.connect(func() -> void:
			if is_instance_valid(_building):  # das Gebäude kann inzwischen zerstört sein
				_building.train(unit_id, _units, _items, _inventory))
		row.add_child(button)
		var reason := Label.new()
		reason.modulate = Color(1, 1, 1, 0.6)
		row.add_child(reason)
		_buttons[unit_id] = button
		_reasons[unit_id] = reason


func open() -> void:
	visible = true
	_refresh()


func close() -> void:
	visible = false


func get_button(unit_id: String) -> Button:
	return _buttons.get(unit_id)


func _process(_delta: float) -> void:
	if visible and is_instance_valid(_building):
		_queue.text = queue_text(_building.train_queue, _building.train_seconds_left(_units), _units)


func _queue_refresh() -> void:
	if visible and not _refresh_queued:
		_refresh_queued = true
		_refresh.call_deferred()


## Knöpfe nur aktualisieren, nicht neu bauen (ein Neubau mitten im Klick würde ihn verschlucken).
func _refresh() -> void:
	_refresh_queued = false
	if not visible:
		return
	for unit_id: String in _buttons:
		var reason: String = "Gebäude zerstört" if not is_instance_valid(_building) \
			else _building.train_problem(unit_id, _units, _items, _inventory)
		(_buttons[unit_id] as Button).disabled = not reason.is_empty()
		(_reasons[unit_id] as Label).text = reason
