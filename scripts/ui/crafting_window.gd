class_name CraftingWindow
extends Control
## Herstellen an einem Gebäude (Taste E, z. B. an der Schmiede): eine Zeile je Gegenstand, dessen "craft.at"
## dieses Gebäude ist, mit Kosten, Knopf „Herstellen“ und dem Grund, falls es (noch) nicht geht.
## Bezahlt wird wie beim Bauen: erst aus dem Dorf-Vorrat, dann aus dem Inventar.

const HELP: String = "E oder Esc: schließen"

var _village: Village
var _inventory: Inventory
var _items: Dictionary
var _title: Label
var _rows: VBoxContainer
var _building_id: String = ""
var _buttons: Dictionary = {}  ## Gegenstand-id -> Knopf
var _reasons: Dictionary = {}  ## Gegenstand-id -> Label mit dem Grund einer Sperre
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
	_rows = VBoxContainer.new()
	box.add_child(_rows)
	box.add_child(HSeparator.new())
	var help := Label.new()
	help.text = HELP
	box.add_child(help)
	village.changed.connect(_queue_refresh)
	inventory.changed.connect(_queue_refresh)
	if village.research != null:
		village.research.changed.connect(_queue_refresh)


## Zeilen für dieses Gebäude anlegen (nur wenn es ein anderes ist als zuletzt).
func show_building(building_id: String, building_name: String) -> void:
	_title.text = building_name
	if building_id == _building_id:
		return
	_building_id = building_id
	for child: Node in _rows.get_children():
		child.queue_free()
	_buttons.clear()
	_reasons.clear()
	for item_id: String in recipes_at(building_id, _items):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		_rows.add_child(row)
		var label := Label.new()
		label.custom_minimum_size.x = 340.0
		label.text = "%s (%s)" % [String(_items[item_id].get("name", item_id)),
			BuildMode.cost_text(_items[item_id]["craft"].get("cost", {}), _items)]
		row.add_child(label)
		var button := Button.new()
		button.text = "Herstellen"
		button.focus_mode = Control.FOCUS_NONE  # sonst löst die Leertaste (Springen) den Knopf aus
		button.pressed.connect(func() -> void: craft(item_id, _items, _village, _inventory))
		row.add_child(button)
		var reason := Label.new()
		reason.modulate = Color(1, 1, 1, 0.6)
		row.add_child(reason)
		_buttons[item_id] = button
		_reasons[item_id] = reason


func open() -> void:
	visible = true
	_refresh()


func close() -> void:
	visible = false


## Gegenstände, die an diesem Gebäude hergestellt werden (Reihenfolge wie in items.json).
static func recipes_at(building_id: String, items: Dictionary) -> Array[String]:
	var result: Array[String] = []
	for item_id: String in items:
		if String(items[item_id].get("craft", {}).get("at", "")) == building_id:
			result.append(item_id)
	return result


## Warum dieser Gegenstand (noch) nicht hergestellt werden kann; leer = es geht.
static func problem(item_id: String, items: Dictionary, village: Village, inventory: Inventory) -> String:
	var recipe: Dictionary = items.get(item_id, {}).get("craft", {})
	if recipe.is_empty():
		return "Lässt sich nicht herstellen"
	if village.research != null:
		var locked: String = village.research.building_problem({"requires_tech": recipe.get("requires_tech", "")})
		if not locked.is_empty():
			return locked
	if inventory.free_space_for(item_id) < 1:
		return "Inventar voll"
	var lacking: Dictionary = village.missing(recipe.get("cost", {}), inventory)
	return "" if lacking.is_empty() else "Es fehlen: " + BuildMode.cost_text(lacking, items)


## Bezahlt und legt einen Gegenstand ins Inventar. Gibt false zurück (und zahlt nichts), wenn es nicht geht.
static func craft(item_id: String, items: Dictionary, village: Village, inventory: Inventory) -> bool:
	if not problem(item_id, items, village, inventory).is_empty():
		return false
	if not village.pay(items[item_id]["craft"].get("cost", {}), inventory):
		return false
	inventory.add(item_id, 1)
	return true


func get_button(item_id: String) -> Button:
	return _buttons.get(item_id)


func _queue_refresh() -> void:
	if visible and not _refresh_queued:
		_refresh_queued = true
		_refresh.call_deferred()


## Knöpfe nur aktualisieren, nicht neu bauen (ein Neubau mitten im Klick würde ihn verschlucken).
func _refresh() -> void:
	_refresh_queued = false
	if not visible:
		return
	for item_id: String in _buttons:
		var reason: String = problem(item_id, _items, _village, _inventory)
		(_buttons[item_id] as Button).disabled = not reason.is_empty()
		(_reasons[item_id] as Label).text = reason
