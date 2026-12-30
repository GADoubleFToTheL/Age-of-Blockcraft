class_name ConvertWindow
extends Control
## Umwandeln an einem Gebäude (Taste E, z. B. Kristallschrein): links groß „1 Kristall“, ein Pfeil, rechts „10 Mana“, unter jedem, wie viel man
## davon hat (Dorf und Inventar zusammen), und die Knöpfe „Umwandeln“ und „Alle umwandeln“.
## Was umgewandelt wird, steht in buildings.json unter "convert"; siehe Building.convert_items.

const FIELD := Vector2(210, 172)  ## Beide Felder sind gleich groß
const PICTURE: float = 96.0
const BUTTON := Vector2(190, 40)

var _village: Village
var _inventory: Inventory
var _items: Dictionary
var _building: Building
var _frame: WindowFrame
var _about: Label
var _fields: HBoxContainer  ## was hineinkommt, Pfeil, was herauskommt
var _owned: Dictionary[String, Label] = {}  ## Gegenstand-id -> „Du hast 12“
var _once: Button
var _all: Button
var _refresh_queued: bool = false


func setup(village: Village, inventory: Inventory, items: Dictionary) -> void:
	_village = village
	_inventory = inventory
	_items = items
	_frame = WindowFrame.open_in(self, "")
	var box: VBoxContainer = _frame.body
	_about = Label.new()
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_about)
	_fields = HBoxContainer.new()
	_fields.alignment = BoxContainer.ALIGNMENT_CENTER
	_fields.add_theme_constant_override("separation", 16)
	box.add_child(_fields)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	_once = _add_button(row, "Umwandeln", 1)
	_once.theme_type_variation = &"MainButton"
	_all = _add_button(row, "Alle umwandeln", -1)
	village.changed.connect(_queue_refresh)
	inventory.changed.connect(_queue_refresh)


## times: wie oft, -1 = so oft es geht.
func _add_button(row: Container, text: String, times: int) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = BUTTON
	button.pressed.connect(_convert.bind(times))
	row.add_child(button)
	return button


func _convert(times: int) -> void:
	if is_instance_valid(_building) and _building.convert_items(times, _village, _inventory) > 0:  # es kann inzwischen zerstört sein
		Sounds.ui("convert")


func show_building(building: Building) -> void:
	_building = building
	_frame.show_title(String(building.data.get("name", "?")), ItemSlot.icon_of(building.data))
	_about.text = Hud.about_text(building.data, _items, building.village)
	for old: Node in _fields.get_children():
		old.free()
	_owned.clear()
	var recipe: Dictionary = building.data.get("convert", {})
	_add_fields(recipe.get("input", {}))
	_fields.add_child(WindowFrame.image(load("res://assets/ui/arrow.png"), 48.0))
	_add_fields(recipe.get("output", {}))


## Je Rohstoff ein Feld mit Bild und Text, z. B. „10 Mana“.
func _add_fields(amounts: Dictionary) -> void:
	for item_id: String in amounts:
		var field := PanelContainer.new()
		field.theme_type_variation = &"Slot"
		field.custom_minimum_size = FIELD
		_fields.add_child(field)
		var lines := VBoxContainer.new()
		lines.alignment = BoxContainer.ALIGNMENT_CENTER
		field.add_child(lines)
		lines.add_child(WindowFrame.image(ItemSlot.icon_of(_items.get(item_id, {})), PICTURE))
		var amount := Label.new()
		amount.text = BuildMode.cost_text({item_id: amounts[item_id]}, _items)
		amount.theme_type_variation = &"ColumnLabel"
		_owned[item_id] = Label.new()
		_owned[item_id].theme_type_variation = &"QuietLabel"
		for text: Label in [amount, _owned[item_id]]:
			text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lines.add_child(text)


func open() -> void:
	visible = true
	_frame.show_help("{interact} oder {release_mouse}: schließen")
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
	var have: Callable = CostRow.stock_of(_village, _inventory)
	var missing: Dictionary = _village.missing(_building.data.get("convert", {}).get("input", {}), _inventory)
	for item_id: String in _owned:
		_owned[item_id].text = GameData.say("Du hast %d") % have.call(item_id)
		_owned[item_id].add_theme_color_override("font_color", WindowFrame.MISSING if missing.has(item_id) else WindowFrame.QUIET)
	_once.disabled = not missing.is_empty()
	_all.disabled = _once.disabled
