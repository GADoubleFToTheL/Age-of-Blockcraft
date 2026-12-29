class_name EnchantWindow
extends Control
## Runentisch (Taste E): links die verzauberbaren Gegenstände aus Schnellleiste, Inventar und Rüstungsfeld als Kacheln, rechts für den
## gewählten die passenden Verzauberungen, auf jeder Kachel der Preis und daneben der Grund, falls es (noch) nicht geht.
## Die Logik steckt in Enchanting; hier wird nur angezeigt und geklickt.

const NONE: int = -100  ## kein Gegenstand gewählt
const ITEM_TILE := Vector2(260, 52)
const ITEM_PICTURE: float = 40.0
const TILE := Vector2(300, 52)

var _village: Village
var _inventory: Inventory
var _items: Dictionary
var _enchantments: Dictionary
var _item_list: VBoxContainer
var _item_tiles: Dictionary[int, PictureButton] = {}  ## Feld-Nummer -> Kachel
var _shown: Dictionary[int, String] = {}  ## Feld-Nummer -> Gegenstand-id in der linken Liste
var _selected: int = NONE
var _detail: Label
var _tiles: Dictionary[String, PictureButton] = {}  ## Verzauberung-id -> Kachel
var _reasons: Dictionary = {}  ## Verzauberung-id -> Label mit dem Grund einer Sperre
var _rows: Dictionary = {}  ## Verzauberung-id -> Zeile (nur sichtbar, wenn sie zum Gegenstand passt)
var _refresh_queued: bool = false
var _frame: WindowFrame


## picture: der Runentisch, für den Fensterkopf.
func setup(village: Village, inventory: Inventory, items: Dictionary, enchantments: Dictionary, picture: Texture2D = null) -> void:
	_village = village
	_inventory = inventory
	_items = items
	_enchantments = enchantments
	_frame = WindowFrame.open_in(self, "Runentisch", picture)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 16)
	_frame.body.add_child(columns)
	_item_list = VBoxContainer.new()
	columns.add_child(FittedScroll.new(_item_list))
	columns.add_child(VSeparator.new())
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 520.0
	columns.add_child(right)
	_detail = Label.new()
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_detail)
	for id: String in enchantments:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		right.add_child(row)
		var tile := PictureButton.new(null, "", TILE, 0.0, true)  # Bilder für Verzauberungen gibt es nicht
		tile.pressed.connect(func() -> void:
			if Enchanting.enchant(_selected, id, _items, _enchantments, _village, _inventory):
				Sounds.ui("enchant"))
		row.add_child(tile)
		var reason := Label.new()
		reason.theme_type_variation = &"QuietLabel"
		reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # sonst verschöbe ein langer Grund das ganze Fenster
		reason.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(reason)
		_rows[id] = row
		_tiles[id] = tile
		_reasons[id] = reason
	village.changed.connect(_queue_refresh)
	inventory.changed.connect(_queue_refresh)
	if village.research != null:
		village.research.changed.connect(_queue_refresh)


func open() -> void:
	visible = true
	_frame.show_help("Links Gegenstand wählen, rechts verzaubern · {interact} oder Esc: schließen")
	_refresh()


func close() -> void:
	visible = false


## Felder mit verzauberbarer Ausrüstung (mindestens ein Platz): Schnellleiste, Inventar, dann das Rüstungsfeld.
static func enchantable(inventory: Inventory, items: Dictionary) -> Array[int]:
	var result: Array[int] = []
	for index: int in range(inventory.size()) + [Inventory.ARMOR]:
		var slot: Dictionary = inventory.slot_at(index)
		if not slot.is_empty() and int(items.get(slot["item"], {}).get("equipment", {}).get("enchant_slots", 0)) > 0:
			result.append(index)
	return result


func select(index: int) -> void:
	_selected = index
	_refresh()


func get_selected() -> int:
	return _selected


func get_button(enchantment_id: String) -> Button:
	return _tiles.get(enchantment_id)


func _queue_refresh() -> void:
	if visible and not _refresh_queued:
		_refresh_queued = true
		_refresh.call_deferred()


## Linke Liste nur neu bauen, wenn dort etwas anderes liegt; sonst alles an Ort und Stelle aktualisieren.
func _refresh() -> void:
	_refresh_queued = false
	if not visible:
		return
	var there: Dictionary[int, String] = {}
	for index: int in enchantable(_inventory, _items):
		there[index] = _inventory.slot_at(index)["item"]
	if there != _shown:
		_rebuild_item_list(there)
	if not _selected in there:
		_selected = NONE if there.is_empty() else there.keys()[0]
	for index: int in _item_tiles:
		var tile: PictureButton = _item_tiles[index]
		var slot: Dictionary = _inventory.slot_at(index)
		var magic: String = Enchanting.summary(slot, _enchantments)
		tile.show_note(magic if index != Inventory.ARMOR else GameData.say("angezogen") if magic.is_empty() else GameData.say("angezogen · %s") % magic)
		tile.set_pressed_no_signal(index == _selected)
	var slot: Dictionary = {} if _selected == NONE else _inventory.slot_at(_selected)
	_detail.text = _detail_text(slot)
	var kind: String = "" if slot.is_empty() else Equipment.slot_type(slot["item"], _items)
	for id: String in _tiles:
		var enchantment: Dictionary = _enchantments[id]
		(_rows[id] as Control).visible = kind in enchantment.get("applies_to", [])
		if not (_rows[id] as Control).visible:
			continue
		var levels: Array = enchantment.get("levels", [])
		var level: int = Enchanting.next_level(slot, id)
		var done: bool = level > levels.size()
		var tile: PictureButton = _tiles[id]
		tile.title.text = Enchanting.level_name(enchantment, mini(level, levels.size()))
		tile.tooltip_text = Controls.fill(String(enchantment.get("description", "")))
		if not done:
			tile.show_cost((levels[level - 1] as Dictionary).get("cost", {}), CostRow.stock_of(_village, _inventory))
		tile.cost.visible = not done
		var reason: String = Enchanting.problem(slot, id, _items, _enchantments, _village, _inventory)
		tile.set_state(PictureButton.State.DONE if done else PictureButton.State.OPEN)
		tile.disabled = not reason.is_empty()
		(_reasons[id] as Label).text = reason
		(_reasons[id] as Label).add_theme_color_override("font_color", WindowFrame.DONE if done else WindowFrame.MISSING)


func _rebuild_item_list(there: Dictionary[int, String]) -> void:
	_shown = there
	for child: Node in _item_list.get_children():
		child.queue_free()
	_item_tiles.clear()
	for index: int in there:
		var item: Dictionary = _items[there[index]]
		var tile := PictureButton.new(ItemSlot.icon_of(item), String(item.get("name", "?")), ITEM_TILE, ITEM_PICTURE, true)
		tile.toggle_mode = true
		tile.pressed.connect(select.bind(index))
		_item_list.add_child(tile)
		_item_tiles[index] = tile


func _detail_text(slot: Dictionary) -> String:
	if slot.is_empty():
		return "Nichts dabei, was sich verzaubern lässt. Holz und Stein haben keinen Platz dafür, ab Bronze geht es."
	var places: int = int(_items[slot["item"]]["equipment"].get("enchant_slots", 0))
	var used: int = slot.get("enchantments", {}).size()
	var magic: String = Enchanting.summary(slot, _enchantments)
	return GameData.say("%s · Plätze: %d von %d belegt") % [String(_items[slot["item"]].get("name", "?")), used, places] \
		+ ("" if magic.is_empty() else " · " + magic)
