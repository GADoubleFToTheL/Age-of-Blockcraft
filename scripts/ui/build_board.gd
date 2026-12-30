class_name BuildBoard
extends PanelContainer
## Bau-Brett der Karte: Reiter für die Gruppen ("group" in buildings.json), darunter eine Kachel je Gebäude, das man bauen darf. Zeigt die Maus
## auf eine Kachel, steht im Kasten darüber, was das Gebäude bringt und was fehlt.

signal chosen(id: String)

const TILE := Vector2(136, 114)  ## drei Preise wie 800, 60 und 200 passen hinein, und fünf Kacheln in eine Reihe
const PICTURE: float = 60.0
const PRICE: float = 18.0  ## Bild eines Rohstoffs im Preis

var about := PanelContainer.new()  ## Name, Preis und Nutzen des Gebäudes, auf dessen Kachel die Maus zeigt; hängt die Anzeige über das Brett

var _village: Village
var _inventory: Inventory
var _items: Dictionary
var _buildings: Dictionary
var _tiles: Dictionary[String, PictureButton] = {}  ## Gebäude-id -> Kachel
var _tabs: Dictionary[String, Button] = {}  ## Gruppe -> Reiter
var _rows: Dictionary[String, HBoxContainer] = {}  ## Gruppe -> ihre Kacheln
var _pointed: String = ""  ## Gebäude, auf dessen Kachel die Maus zeigt
var _tab_row := HBoxContainer.new()
var _lines := VBoxContainer.new()
var _about_name := Label.new()
var _about_text := KeyText.new()
var _about_missing := Label.new()
var _about_cost := CostRow.new(20.0, 17, true)


func _init() -> void:
	theme_type_variation = &"HudBoard"
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_lines)
	_tab_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_lines.add_child(_tab_row)
	_build_about()


func setup(buildings: Dictionary, items: Dictionary, inventory: Inventory) -> void:
	_buildings = buildings
	_items = items
	_inventory = inventory
	var one := ButtonGroup.new()
	for group: String in groups(buildings):
		var tab := Button.new()
		tab.text = group
		tab.theme_type_variation = &"TabButton"
		tab.toggle_mode = true
		tab.button_group = one
		tab.focus_mode = Control.FOCUS_NONE  # sonst schluckt er Tab und Leertaste
		tab.toggled.connect(func(on: bool) -> void:
			_rows[group].visible = on
			point_at(""))
		_tab_row.add_child(tab)
		_tabs[group] = tab
		_rows[group] = HBoxContainer.new()
		_rows[group].alignment = BoxContainer.ALIGNMENT_CENTER
		_rows[group].visible = false
		_lines.add_child(_rows[group])
	rebuild()


func show_village(village: Village) -> void:
	_village = village
	village.changed.connect(refresh)
	if village.research != null:
		village.research.changed.connect(refresh)
		village.research.changed.connect(rebuild)
	rebuild()


## Gruppe -> ids ihrer Gebäude, beides in der Reihenfolge von buildings.json. Ohne "group" kommt ein Gebäude in die erste.
static func groups(buildings: Dictionary) -> Dictionary[String, Array]:
	var named: Array = buildings.values().filter(func(data: Dictionary) -> bool: return data.has("group"))
	var result: Dictionary[String, Array] = {}
	for id: String in buildings:
		result.get_or_add(String(buildings[id].get("group", "" if named.is_empty() else named[0]["group"])), []).append(id)
	return result


## Neu nur, wenn sich die Auswahl ändert (z. B. nach dem Aufstieg). Eine Gruppe, aus der man noch nichts bauen darf, hat keinen Reiter.
func rebuild() -> void:
	var ids: Array[String] = Hud.buildable_ids(_buildings, _village.research if _village != null else null)
	if ids == _tiles.keys():
		return
	for tile: PictureButton in _tiles.values():
		tile.free()
	_tiles.clear()
	var parts: Dictionary[String, Array] = groups(_buildings)
	for building_id: String in ids:
		var data: Dictionary = _buildings[building_id]
		var tile := PictureButton.new(ItemSlot.icon_of(data), String(data.get("name", "?")), TILE, PICTURE, false, PRICE)
		tile.mouse_entered.connect(point_at.bind(building_id))
		tile.mouse_exited.connect(point_at.bind(""))
		tile.pressed.connect(func() -> void: chosen.emit(building_id))
		_tiles[building_id] = tile
		for group: String in parts:
			if building_id in parts[group]:
				_rows[group].add_child(tile)
	for group: String in _tabs:
		_tabs[group].visible = _rows[group].get_child_count() > 0
	var widest: int = maxi(3, _rows.values().map(func(row: HBoxContainer) -> int: return row.get_child_count()).max())
	_lines.custom_minimum_size.x = widest * (TILE.x + 4.0) - 4.0  # in jedem Reiter gleich breit; drei Kacheln Platz braucht auch der Kasten
	var open: Array = _tabs.keys().filter(func(group: String) -> bool: return _tabs[group].visible)
	_tab_row.visible = open.size() > 1
	if not open.is_empty() and not open.any(func(group: String) -> bool: return _tabs[group].button_pressed):
		_tabs[open[0]].button_pressed = true
	point_at("")
	refresh()


## Preise auf den Kacheln und der Kasten. Was fehlt, ist auf der Kachel orange und das Bild dunkler, im Kasten steht es auch in Worten.
func refresh() -> void:
	if not visible or _village == null:
		return
	var have: Callable = CostRow.stock_of(_village, _inventory)
	for building_id: String in _tiles:
		var cost: Dictionary = _buildings[building_id].get("cost", {})
		var full: String = BuildMode.limit_problem(building_id, _buildings[building_id], _village)
		_tiles[building_id].set_state(PictureButton.State.OPEN if full.is_empty() else PictureButton.State.LOCKED, false)
		_tiles[building_id].show_cost(cost, have)
		_tiles[building_id].show_lacking(not full.is_empty() or not _village.missing(cost, _inventory).is_empty())
		if not full.is_empty():
			_tiles[building_id].show_note(full.get_slice(" (", 0))  # „Kein Platz“; wie viele es sind und was hilft, steht im Kasten
	if not _pointed.is_empty():
		var cost: Dictionary = _buildings[_pointed].get("cost", {})
		var lacking: Dictionary = _village.missing(cost, _inventory)
		var full: String = BuildMode.limit_problem(_pointed, _buildings[_pointed], _village)
		_about_cost.show_cost(cost, have)
		_about_cost.visible = full.is_empty()
		_about_missing.text = BuildMode.missing_text(lacking, _items) if full.is_empty() else full
		_about_missing.visible = not (full.is_empty() and lacking.is_empty())


## Eigener Kasten statt tooltip_text: Godots Hinweis-Kästchen verdeckt die Meldungen unten, und Esc schließt erst nur das Kästchen.
func point_at(building_id: String) -> void:
	_pointed = building_id
	about.visible = not building_id.is_empty()
	if about.visible:
		about.custom_minimum_size.x = size.x  # bündig mit dem Brett
		_about_text.max_width = size.x - about.get_theme_stylebox(&"panel").get_minimum_size().x
		_about_name.text = String(_buildings[building_id].get("name", "?"))
		_about_text.say(Hud.about_text(_buildings[building_id], _items, _village))
		refresh()


func _build_about() -> void:
	about.theme_type_variation = &"HudNote"
	about.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	about.z_index = 1
	about.visible = false
	var lines := VBoxContainer.new()
	var head := HBoxContainer.new()
	_about_name.theme_type_variation = &"ColumnLabel"
	_about_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_about_name)
	head.add_child(_about_cost)
	_about_missing.add_theme_color_override("font_color", WindowFrame.MISSING)
	_about_missing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for part: Control in [head, _about_text, _about_missing]:
		lines.add_child(part)
	about.add_child(lines)
	for part: Control in [about, lines, head]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
