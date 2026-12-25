class_name ConvertWindow
extends Control
## Umwandeln an einem Gebäude (Taste E, z. B. Kristallschrein): ein Feld „1 Kristall“, ein Pfeil, ein Feld „10 Mana“, darunter, was davon da
## ist, und die Knöpfe „Umwandeln“ und „Alle umwandeln“.
## Was umgewandelt wird, steht in buildings.json unter "convert"; siehe Building.convert_items.

const PICTURE: float = 48.0
const FIELD: float = 150.0  ## Beide Felder sind gleich breit

var _village: Village
var _inventory: Inventory
var _items: Dictionary
var _building: Building
var _frame: WindowFrame
var _fields: HBoxContainer  ## was hineinkommt, Pfeil, was herauskommt
var _stock: CostRow  ## Bild und Zahl je Rohstoff aus den Feldern
var _once: Button
var _all: Button
var _refresh_queued: bool = false


func setup(village: Village, inventory: Inventory, items: Dictionary) -> void:
	_village = village
	_inventory = inventory
	_items = items
	_frame = WindowFrame.open_in(self, "")
	var box: VBoxContainer = _frame.body
	_fields = HBoxContainer.new()
	_fields.alignment = BoxContainer.ALIGNMENT_CENTER
	_fields.add_theme_constant_override("separation", 12)
	box.add_child(_fields)
	var there := HBoxContainer.new()
	there.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(there)
	var label := Label.new()
	label.text = "Vorhanden (Dorf und Inventar):"
	there.add_child(label)
	_stock = CostRow.new(24.0, 17)
	there.add_child(_stock)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	_once = _add_button(row, "Umwandeln", 1)
	_all = _add_button(row, "Alle umwandeln", -1)
	village.changed.connect(_queue_refresh)
	inventory.changed.connect(_queue_refresh)


## times: wie oft, -1 = so oft es geht.
func _add_button(row: Container, text: String, times: int) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE  # sonst löst die Leertaste (Springen) den Knopf aus
	button.pressed.connect(_convert.bind(times))
	row.add_child(button)
	return button


func _convert(times: int) -> void:
	if is_instance_valid(_building) and _building.convert_items(times, _village, _inventory) > 0:  # es kann inzwischen zerstört sein
		Sounds.ui("convert")


func show_building(building: Building) -> void:
	_building = building
	_frame.show_title(String(building.data.get("name", "?")), ItemSlot.icon_of(building.data))
	for old: Node in _fields.get_children():
		old.free()
	var recipe: Dictionary = building.data.get("convert", {})
	_add_fields(recipe.get("input", {}))
	_fields.add_child(WindowFrame.image(load("res://assets/ui/arrow.png"), 36.0))
	_add_fields(recipe.get("output", {}))


## Je Rohstoff ein Feld mit Bild und Text, z. B. „10 Mana“.
func _add_fields(amounts: Dictionary) -> void:
	for item_id: String in amounts:
		var field := PanelContainer.new()
		field.theme_type_variation = &"Slot"
		field.custom_minimum_size.x = FIELD
		_fields.add_child(field)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		field.add_child(row)
		row.add_child(WindowFrame.image(ItemSlot.icon_of(_items.get(item_id, {})), PICTURE))
		var text := Label.new()
		text.text = BuildMode.cost_text({item_id: amounts[item_id]}, _items)
		row.add_child(text)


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
	var have: Callable = CostRow.stock_of(_village, _inventory)
	var there: Dictionary = {}
	for item_id: String in recipe.get("input", {}).keys() + recipe.get("output", {}).keys():
		there[item_id] = have.call(item_id)
	_stock.show_cost(there, have)
	var possible: bool = _village.missing(recipe.get("input", {}), _inventory).is_empty()
	_once.disabled = not possible
	_all.disabled = not possible
