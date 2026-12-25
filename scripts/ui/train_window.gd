class_name TrainWindow
extends Control
## Gebäude-Fenster: Name, Leben oder Baufortschritt und was es bringt. In der Karte öffnet es ein Klick auf jedes Gebäude, auch auf
## Baustellen, vor Ort die Taste E dort, wo ausgebildet wird ("opens": "training", z. B. an der Kaserne): eine Zeile je Einheit, deren
## "trained_in" dieses Gebäude ist, mit Kosten, Knopf „Ausbilden“ und dem Grund, falls es (noch) nicht geht. Darunter steht, wer gerade
## ausgebildet wird. Ganz unten: Abreißen, bei einer Baustelle Bau abbrechen. Die Regeln selbst stehen in Building (train_problem, train,
## demolish_problem, demolish).

signal demolished(text: String)  ## Das Gebäude ist weg; text sagt dem Spieler, was er zurückbekam

const DEMOLISH_WIDTH: float = 140.0  ## Punkte, so breit wie „Bau abbrechen“: „Nein“ liegt überall, wo eben noch „Abreißen“ stand …
const DEMOLISH_HEIGHT: float = 52.0  ## … und so hoch wie die Frage mit ihren zwei Zeilen: Das Fenster springt nicht, wenn sie erscheint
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
var _repair: Label
var _on_site: Label
var _rows: GridContainer  ## Name und Kosten, Knopf, Grund einer Sperre
var _queue: Label
var _demolish: Button  ## „Abreißen“ oder „Bau abbrechen“. Wird nachgefragt, steht hier „Nein“: Ein Doppelklick reißt also nichts ab
var _yes: Button
var _demolish_text: Label  ## was man zurückbekommt, oder warum es nicht geht
var _asking: bool = false  ## „Wirklich abreißen?“ steht da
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
	_repair = _add_text(box)
	_on_site = _add_text(box)
	_rows = GridContainer.new()
	_rows.columns = 3
	_rows.add_theme_constant_override("h_separation", 12)
	box.add_child(_rows)
	_queue = Label.new()
	box.add_child(_queue)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 12)
	box.add_child(bottom)
	_demolish = _add_button(bottom, _on_demolish.bind(false))
	_demolish.custom_minimum_size.x = DEMOLISH_WIDTH
	_yes = _add_button(bottom, _on_demolish.bind(true))
	_yes.text = "Ja, abreißen"
	_demolish_text = Label.new()
	_demolish_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_demolish_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_demolish_text.custom_minimum_size.y = DEMOLISH_HEIGHT
	_demolish_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bottom.add_child(_demolish_text)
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


func _add_button(row: Container, action: Callable) -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE  # sonst löst die Leertaste (Springen) den Knopf aus
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(action)
	row.add_child(button)
	return button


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
	_repair.visible = false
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
		var button: Button = _add_button(_rows, func() -> void:
			if is_instance_valid(_building):  # das Gebäude kann inzwischen zerstört sein
				_building.train(unit_id, _units, _items, _inventory))
		button.text = "Ausbilden"
		var reason := Label.new()
		reason.modulate = Color(1, 1, 1, 0.6)
		_rows.add_child(reason)
		_buttons[unit_id] = button
		_reasons[unit_id] = reason


func open() -> void:
	visible = true
	_asking = false
	_shade.visible = not _from_map  # dort bleibt daneben alles bedienbar, dunkel sähe es gesperrt aus
	_help.text = Controls.fill("Esc: zurück zur Karte" if _from_map else "{interact} oder Esc: schließen")
	_refresh()


func close() -> void:
	visible = false


func get_button(unit_id: String) -> Button:
	return _buttons.get(unit_id)


## Einen Bau bricht ein Klick ab, da geht nichts verloren. Bei einem fertigen Haus fragt der erste nur nach (oder nimmt die Frage zurück).
## sure: „Ja, abreißen“.
func _on_demolish(sure: bool) -> void:
	if not Combat.is_alive(_building) or not _building.demolish_problem().is_empty():
		return  # Es kann inzwischen zerstört sein oder das letzte Lager geworden
	var finished: bool = _building.is_finished()
	if finished and not sure:
		_asking = not _asking
		_refresh()
		return
	var what: String = "%s abgerissen" % _title.text if finished else "Bau abgebrochen"
	demolished.emit("%s: %s wieder im Vorrat" % [what, BuildMode.cost_text(_building.demolish(), _items)])


func _process(_delta: float) -> void:
	if visible and is_instance_valid(_building):
		_state.text = "Leben %d von %d" % [ceili(_building.health), ceili(_building.max_health)] if _building.is_finished() \
			else "Im Bau: %d %%" % floori(_building.progress * 100.0)
		_queue.text = queue_text(_building.train_queue, _building.train_seconds_left(_units), _units)
		_repair.text = _repair_text()
		_repair.visible = _repair.visible or not _repair.text.is_empty()  # wird es heil, bleibt der Platz: Sonst sprängen die Knöpfe unter der Maus


## Was das Reparieren kostet oder warum es gerade nicht geht; "" = es ist heil oder noch im Bau.
func _repair_text() -> String:
	if not _building.is_damaged():
		return ""
	var problem: String = _building.repair_problem(_items)
	if not problem.is_empty():
		return problem
	if _village.units.any(func(unit: Villager) -> bool: return unit.building_site() == _building):
		return "Wird repariert."
	var cost: String = BuildMode.cost_text(_building.repair_cost(), _items)
	return "Reparieren kostet %s. Freie Leute tun es von selbst." % ("nichts" if cost.is_empty() else cost)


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
		var problem: String = _building.demolish_problem()
		var back: String = "Du bekommst %s zurück." % BuildMode.cost_text(_building.refund(), _items)
		_asking = _asking and problem.is_empty() and _building.is_finished()
		_demolish.text = "Bau abbrechen" if not _building.is_finished() else "Nein" if _asking else "Abreißen"
		_demolish.disabled = not problem.is_empty()
		_yes.visible = _asking
		_demolish_text.text = back if not _building.is_finished() else "Wirklich abreißen? " + back if _asking else problem
	for unit_id: String in _buttons:
		var reason: String = "Gebäude zerstört" if not is_instance_valid(_building) \
			else _building.train_problem(unit_id, _units, _items, _inventory)
		(_buttons[unit_id] as Button).disabled = not reason.is_empty()
		(_reasons[unit_id] as Label).text = reason
