class_name ConvertWindow
extends Control
## Umwandeln an einem Gebäude (Taste E, z. B. Kristallschrein): ein gemalter Stein mit zwei Schalen, links „1 Kristall“, rechts „10 Mana“, dazwischen
## läuft es durch eine Rinne hinüber. Unter jeder Schale steht, wie viel man davon hat (Dorf und Inventar zusammen), genau darunter liegen die Knöpfe
## „Umwandeln“ und „Alle: 12 → 120 Mana“. Was umgewandelt wird, steht in buildings.json unter "convert"; siehe Building.convert_items.
## shortcut: Der Stein zeigt die Farben des Kristallschreins. Wandelt einmal ein anderes Gebäude etwas um, braucht es sein eigenes Bild.

const SLAB := Vector2(500, 196)  ## Wo auf dem Stein was liegt, steht in tools/malen/werkbank.py (MASSE)
const SIDE: float = 210.0  ## So breit sind eine Schale mit ihrem Schriftfeld und der Knopf darunter
const PICTURE := Vector2(86, 128)  ## mitten in der Schale; wo das aufhört, beginnt das Schriftfeld

var _village: Village
var _inventory: Inventory
var _items: Dictionary
var _building: Building
var _frame: WindowFrame
var _about: Label
var _into: HBoxContainer  ## was hineinkommt …
var _out: HBoxContainer  ## … und was herauskommt
var _owned: Dictionary[String, Label] = {}  ## Gegenstand-id -> „Du hast 12“
var _once: Button
var _all: Button
var _sum: HBoxContainer  ## auf dem zweiten Knopf, solange es geht: was dabei herauskommt. Den Pfeil haben die Schriften nicht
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
	var slab: TextureRect = WindowFrame.image(load("res://assets/ui/shrine_slab.png"), 0.0)
	slab.custom_minimum_size = SLAB
	_into = _add_side(slab, 0.0)
	_out = _add_side(slab, SLAB.x - SIDE)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(SLAB.x - 2.0 * SIDE))
	for part: Control in [slab, row]:
		part.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(part)
	_once = _add_button(row, "Umwandeln", 1)
	_once.theme_type_variation = &"BlueButton"
	_all = _add_button(row, "", -1)
	_sum = HBoxContainer.new()
	_sum.alignment = BoxContainer.ALIGNMENT_CENTER
	_sum.add_theme_constant_override("separation", 5)
	_sum.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_all.add_child(_sum)
	_sum.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sum.offset_bottom = -4.0  # unten sieht man die Dicke des Bretts
	for part: Control in [Label.new(), WindowFrame.image(load("res://assets/ui/arrow.png"), 18.0), Label.new()]:
		_sum.add_child(part)
	(_sum.get_child(1) as Control).modulate = _all.get_theme_color("font_color")  # der sandfarbene Pfeil verschwände auf dem hellen Brett
	village.changed.connect(_queue_refresh)
	inventory.changed.connect(_queue_refresh)


func _add_side(slab: Control, x: float) -> HBoxContainer:
	var side := HBoxContainer.new()
	side.position.x = x
	side.size = Vector2(SIDE, SLAB.y)
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	slab.add_child(side)
	return side


## times: wie oft, -1 = so oft es geht.
func _add_button(row: Container, text: String, times: int) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(SIDE, 40)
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
	_owned.clear()
	var recipe: Dictionary = building.data.get("convert", {})
	_add_fields(_into, recipe.get("input", {}))
	_add_fields(_out, recipe.get("output", {}))


## Je Rohstoff sein Bild in der Schale und darunter der Text, z. B. „10 Mana“.
func _add_fields(side: Container, amounts: Dictionary) -> void:
	for old: Node in side.get_children():
		old.free()
	for item_id: String in amounts:
		var lines := VBoxContainer.new()
		lines.add_theme_constant_override("separation", 0)
		side.add_child(lines)
		var picture: TextureRect = WindowFrame.image(ItemSlot.icon_of(_items.get(item_id, {})), 0.0)
		picture.custom_minimum_size = PICTURE
		picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER  # sonst wüchse es mit „Du hast 1003“
		lines.add_child(picture)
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
		(_owned[item_id].get_parent().get_child(0) as Control).modulate = PictureButton.PALE if missing.has(item_id) else Color.WHITE
	_once.disabled = not missing.is_empty()
	_all.disabled = _once.disabled
	_all.text = "Alle umwandeln" if _all.disabled else ""
	_sum.visible = not _all.disabled
	if _all.disabled:
		return
	var recipe: Dictionary = _building.data["convert"]
	var times: int = _building.convert_times(_village, _inventory)
	var result: Dictionary = {}
	for item_id: String in recipe["output"]:
		result[item_id] = int(recipe["output"][item_id]) * times
	(_sum.get_child(0) as Label).text = GameData.say("Alle: %d") % (int(recipe["input"].values()[0]) * times)
	(_sum.get_child(2) as Label).text = BuildMode.cost_text(result, _items)
	for text: Label in [_sum.get_child(0), _sum.get_child(2)]:  # wie die Schrift des Knopfs, die er selbst nicht mehr trägt
		text.add_theme_font_override("font", _all.get_theme_font("font"))
		text.add_theme_font_size_override("font_size", 16)
		PictureButton.ink(text, _all.get_theme_color("font_color"))
