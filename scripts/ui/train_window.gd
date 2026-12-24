class_name TrainWindow
extends Control
## Gebäude-Fenster: Name, Leben oder Baufortschritt und was es bringt. In der Karte öffnet es ein Klick auf jedes Gebäude, auch auf
## Baustellen, vor Ort die Taste E dort, wo ausgebildet wird ("opens": "training", z. B. an der Kaserne): eine Zeile je Einheit, deren
## "trained_in" dieses Gebäude ist, mit Kosten, Knopf „Ausbilden“ und dem Grund, falls es (noch) nicht geht. Darunter steht, wer gerade
## ausgebildet wird. Die Regeln selbst stehen in Building.train_problem und train.

const TEXT_WIDTH: float = 616.0  ## Punkte: So passt jeder Satz aus buildings.json in eine Zeile, und der Kasten „Nächster Schritt“ daneben
## "opens" -> wofür es die Hände der Figur braucht: Aus der Karte geht es nicht.
const ON_SITE: Dictionary = {"stock": "Rohstoffe herausnehmen", "crafting": "Herstellen", "enchanting": "Verzaubern", "convert": "Umwandeln"}

var _village: Village
var _inventory: Inventory
var _items: Dictionary
var _units: Dictionary
var _building: Building
var _from_map: bool = false
var _shade: ColorRect
var _title: Label
var _state: Label
var _about: Label
var _on_site: Label
var _rows: GridContainer  ## Name und Kosten, Knopf, Grund einer Sperre
var _queue: Label
var _shown: Array = []  ## Gebäude-Art und ihr "opens" (leer: Baustelle), wofür gerade Zeilen stehen
var _buttons: Dictionary = {}  ## Einheiten-id -> Knopf
var _reasons: Dictionary = {}  ## Einheiten-id -> Label mit dem Grund einer Sperre
var _refresh_queued: bool = false
var _help: Label


func setup(village: Village, inventory: Inventory, items: Dictionary, units: Dictionary) -> void:
	_village = village
	_inventory = inventory
	_items = items
	_units = units
	mouse_filter = Control.MOUSE_FILTER_IGNORE  # ein Klick daneben kommt bis zur Karte (siehe MapView._unhandled_input)
	_shade = ColorRect.new()
	_shade.color = Color(0, 0, 0, 0.6)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	_title = Label.new()
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_state = Label.new()
	head.add_child(_state)
	box.add_child(HSeparator.new())
	_about = _add_text(box)
	_on_site = _add_text(box)
	_rows = GridContainer.new()
	_rows.columns = 3
	_rows.add_theme_constant_override("h_separation", 12)
	box.add_child(_rows)
	_queue = Label.new()
	box.add_child(_queue)
	box.add_child(HSeparator.new())
	_help = Label.new()
	box.add_child(_help)
	village.changed.connect(_queue_refresh)
	inventory.changed.connect(_queue_refresh)
	if village.research != null:
		village.research.changed.connect(_queue_refresh)


func _add_text(box: VBoxContainer) -> Label:
	var text := Label.new()
	text.custom_minimum_size.x = TEXT_WIDTH
	text.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(text)
	return text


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
	return text if queue.size() == 1 else text + (" · 1 weiterer wartet" if queue.size() == 2 else " · %d weitere warten" % (queue.size() - 1))


## Welches Gebäude open() zeigt. from_map: in der Karte angeklickt, statt mit der Figur davorzustehen.
func show_building(building: Building, from_map: bool = false) -> void:
	_building = building
	_from_map = from_map
	_title.text = String(building.data.get("name", "?"))
	_about.text = Hud.about_text(building.data, _items)


## Zeilen zum Ausbilden, eine je Einheit.
func _rebuild(trains: bool) -> void:
	for child: Node in _rows.get_children():
		child.queue_free()
	_buttons.clear()
	_reasons.clear()
	_rows.visible = trains
	_queue.visible = trains
	if not trains:
		return
	for unit_id: String in units_at(_building.building_id, _units):
		var label := Label.new()
		label.text = "%s (%s)" % [String(_units[unit_id].get("name", unit_id)), BuildMode.cost_text(_units[unit_id].get("cost", {}), _items)]
		_rows.add_child(label)
		var button := Button.new()
		button.text = "Ausbilden"
		button.focus_mode = Control.FOCUS_NONE  # sonst löst die Leertaste (Springen) den Knopf aus
		button.pressed.connect(func() -> void:
			if is_instance_valid(_building):  # das Gebäude kann inzwischen zerstört sein
				_building.train(unit_id, _units, _items, _inventory))
		_rows.add_child(button)
		var reason := Label.new()
		reason.modulate = Color(1, 1, 1, 0.6)
		_rows.add_child(reason)
		_buttons[unit_id] = button
		_reasons[unit_id] = reason


func open() -> void:
	visible = true
	_shade.visible = not _from_map  # dort bleibt daneben alles bedienbar, dunkel sähe es gesperrt aus
	_help.text = Controls.fill("Esc: zurück zur Karte" if _from_map else "{interact} oder Esc: schließen")
	_refresh()


func close() -> void:
	visible = false


func get_button(unit_id: String) -> Button:
	return _buttons.get(unit_id)


func _process(_delta: float) -> void:
	if visible and is_instance_valid(_building):
		_state.text = "Leben %d von %d" % [ceili(_building.health), ceili(_building.max_health)] if _building.is_finished() \
			else "Im Bau: %d %%" % floori(_building.progress * 100.0)
		_queue.text = queue_text(_building.train_queue, _building.train_seconds_left(_units), _units)


func _queue_refresh() -> void:
	if visible and not _refresh_queued:
		_refresh_queued = true
		_refresh.call_deferred()


## Zeilen nur neu bauen, wenn es ein anderes Gebäude ist oder die Baustelle gerade fertig wurde (ein Neubau mitten im Klick würde ihn
## verschlucken).
func _refresh() -> void:
	_refresh_queued = false
	if not visible:
		return
	if is_instance_valid(_building):
		var use: String = String(_building.data.get("opens", "")) if _building.is_finished() else ""
		if _shown != [_building.building_id, use]:
			_shown = [_building.building_id, use]
			_rebuild(use == "training")
		_on_site.visible = _from_map and ON_SITE.has(use)
		_on_site.text = Controls.fill("%s geht nur vor Ort: Geh mit der Figur hin und drück {interact}." % ON_SITE.get(use, ""))
	for unit_id: String in _buttons:
		var reason: String = "Gebäude zerstört" if not is_instance_valid(_building) \
			else _building.train_problem(unit_id, _units, _items, _inventory)
		(_buttons[unit_id] as Button).disabled = not reason.is_empty()
		(_reasons[unit_id] as Label).text = reason
