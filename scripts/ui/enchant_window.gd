class_name EnchantWindow
extends Control
## Runentisch (Taste E): links die verzauberbaren Gegenstände aus Schnellleiste, Inventar und Rüstungsfeld mit ihren Plätzen. Der gewählte
## liegt rechts in der Schale der gemalten Steinplatte, daneben seine Plätze (eine leere Fassung oder die Rune darin), was er kann und was die
## nächste Stufe daraus macht. Darunter je passender Verzauberung eine Karte mit Bild, Wirkung je Stufe, Preis und dem Knopf „Verzaubern“, neben
## dem Namen steht, was noch fehlt. Hat man nichts dabei, was sich verzaubern lässt, stehen dort alle Verzauberungen zum Ansehen. Die Logik
## steckt in Enchanting; hier wird nur angezeigt und geklickt.

const NONE: int = -100  ## kein Gegenstand gewählt
const ITEM_TILE := Vector2(228, 56)  ## breiter, und mit Rollbalken verdeckte das Fenster bei der größten Oberfläche den Kasten „Nächster Schritt“
const ITEM_PICTURE: float = 44.0
const SLAB := Vector2(544, 164)  ## die gemalte Platte; wo darauf was liegt, steht in tools/malen/werkbank.py (MASSE)
const BOWL := Rect2(38, 33, 92, 92)  ## in der Schale liegt der Gegenstand …
const FIELD := Rect2(186, 23, 328, 110)  ## … im dunklen Feld stehen sein Name, seine Plätze und was er kann
const PLACE: float = 40.0
const SMALL_PLACE: float = 24.0  ## auf der Kachel links
const RUNE: float = 0.88  ## so viel von der Fassung füllt eine Rune
const LINE: float = 26.0  ## Rune vor dem, was sie verbessert …
const ARROW: float = 20.0  ## … und der Pfeil von jetzt zu danach
const SEAM: int = 14  ## zwischen zwei Verbesserungen, dort sitzt „oder“
const GLOW := Color("8ff0f2")  ## Schrift in der Farbe der Zeichen auf dem Stein: So gut wird das Stück
const CARDS := Vector2(SLAB.x, 292)  ## zwei Karten; eine allein füllt den Platz auch, mit größerem Bild und den Stufen untereinander
const PICTURE: float = 92.0
const LARGE_PICTURE: float = 156.0
const LEVEL := Vector2(112, 30)

var _village: Village
var _inventory: Inventory
var _items: Dictionary
var _enchantments: Dictionary
var _frame: WindowFrame
var _stock: CostRow  ## rechts im Kopf: was man von dem hat, womit Verzaubern bezahlt wird
var _list: PanelContainer
var _item_list: VBoxContainer
var _item_tiles: Dictionary[int, PictureButton] = {}  ## Feld-Nummer -> Kachel
var _item_places: Dictionary[int, HBoxContainer] = {}  ## Feld-Nummer -> die Plätze auf dieser Kachel
var _shown: Dictionary[int, String] = {}  ## Feld-Nummer -> Gegenstand-id in der linken Liste
var _selected: int = NONE
var _item: TextureRect
var _name: Label
var _places: HBoxContainer
var _values: GridContainer  ## je passender Verzauberung: Rune, was sie verbessert, wie gut es jetzt ist, Pfeil, wie gut es wird
var _figure: Dictionary  ## player.json: So viel kann die bloße Hand
var _cards: Dictionary[String, ActionCard] = {}  ## Verzauberung-id -> Karte (nur sichtbar, wenn sie zum Gegenstand passt)
var _levels: Dictionary[String, BoxContainer] = {}  ## Verzauberung-id -> je Stufe eine PictureButton, nur zum Ansehen
var _overview: GridContainer  ## alle Verzauberungen, solange nichts zum Verzaubern da ist
var _refresh_queued: bool = false


## picture: der Runentisch, für den Fensterkopf.
func setup(village: Village, inventory: Inventory, items: Dictionary, enchantments: Dictionary, picture: Texture2D = null) -> void:
	_village = village
	_inventory = inventory
	_items = items
	_enchantments = enchantments
	_figure = GameData.load_json(GameData.PLAYER_PATH)
	_frame = WindowFrame.open_in(self, "Runentisch", picture)
	var owned := Label.new()
	owned.text = "Du hast"
	_stock = CostRow.new(24.0, 17)
	for part: Control in [owned, _stock]:
		_frame.head.add_child(part)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 16)
	_frame.body.add_child(columns)
	_item_list = VBoxContainer.new()
	_item_list.add_theme_constant_override("separation", 4)
	_item_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL  # FittedScroll hält Platz für einen Balken frei, auch wenn dann doch alles passt
	_list = PanelContainer.new()  # ein Fach: Auch mit nur einem Gegenstand sieht die Seite nicht leer aus
	_list.theme_type_variation = &"Slot"
	var room := MarginContainer.new()
	for side: String in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		room.add_theme_constant_override(side, 4)
	var items_scroll := FittedScroll.new(_item_list)
	items_scroll.follow_focus = true
	room.add_child(items_scroll)
	_list.add_child(room)
	columns.add_child(_list)
	var right := VBoxContainer.new()
	columns.add_child(right)
	_build_slab(right)
	var cards_scroll := ScrollContainer.new()  # passen einmal mehr als zwei zu einem Gegenstand, rollen sie
	cards_scroll.custom_minimum_size = CARDS
	cards_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cards_scroll.follow_focus = true
	right.add_child(cards_scroll)
	var cards := VBoxContainer.new()
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards_scroll.add_child(cards)
	for id: String in enchantments:
		_add_card(cards, id)
	_overview = GridContainer.new()
	_overview.columns = 2
	_overview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards.add_child(_overview)
	for id: String in enchantments:
		_add_to_overview(enchantments[id])
	village.changed.connect(_queue_refresh)
	inventory.changed.connect(_queue_refresh)
	if village.research != null:
		village.research.changed.connect(_queue_refresh)


func _build_slab(parent: Control) -> void:
	var slab: TextureRect = WindowFrame.image(load("res://assets/ui/rune_slab.png"), 0.0)
	slab.custom_minimum_size = SLAB
	parent.add_child(slab)
	_item = WindowFrame.image(null, BOWL.size.x)
	_item.position = BOWL.position
	slab.add_child(_item)
	var about := VBoxContainer.new()
	about.position = FIELD.position
	about.size = FIELD.size
	about.alignment = BoxContainer.ALIGNMENT_CENTER
	slab.add_child(about)
	var top := HBoxContainer.new()
	about.add_child(top)
	_name = Label.new()
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_name)
	_places = HBoxContainer.new()
	top.add_child(_places)
	_values = GridContainer.new()
	_values.columns = 5
	_values.add_theme_constant_override("h_separation", 8)
	_values.add_theme_constant_override("v_separation", SEAM)
	about.add_child(_values)


func _add_card(parent: Control, id: String) -> void:
	var card := ActionCard.new(ItemSlot.icon_of(_enchantments[id]), PICTURE, "", "", "Verzaubern")
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.about.theme_type_variation = &"QuietLabel"
	card.button.pressed.connect(func() -> void:
		if Enchanting.enchant(_selected, id, _items, _enchantments, _village, _inventory):
			Sounds.ui("enchant"))
	card.button.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).double_click:  # sonst kaufte er gleich die nächste Stufe mit
			card.button.accept_event())
	var levels := BoxContainer.new()
	card.lines.add_child(levels)
	card.lines.move_child(levels, 2)
	var steps: Array = _enchantments[id].get("levels", [])
	for i: int in steps.size():
		var text: String = Enchanting.effect_text(steps[i])
		var level := PictureButton.new(null, text if steps.size() == 1 else "%s   %s" % [Enchanting.NUMERALS[i], text], LEVEL, 0.0, true)
		level.mouse_filter = Control.MOUSE_FILTER_IGNORE
		level.toggle_mode = true  # nur für das Aussehen: So ist die nächste Stufe hervorgehoben
		level.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if steps.size() == 1 else Control.SIZE_FILL  # ein einzelnes breites sähe aus wie ein leeres Eingabefeld
		levels.add_child(level)
	parent.add_child(card)
	_cards[id] = card
	_levels[id] = levels


func _add_to_overview(enchantment: Dictionary) -> void:
	var field := PanelContainer.new()
	field.theme_type_variation = &"Slot"
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_overview.add_child(field)
	var row := HBoxContainer.new()
	field.add_child(row)
	row.add_child(WindowFrame.image(ItemSlot.icon_of(enchantment), PICTURE))
	var lines := VBoxContainer.new()
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lines)
	for text: Array in [[String(enchantment.get("name", "?")), &"ColumnLabel"], [String(enchantment.get("description", "")), &"QuietLabel"]]:
		var label := Label.new()
		label.text = text[0]
		label.theme_type_variation = text[1]
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lines.add_child(label)


func open() -> void:
	visible = true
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
	return _cards[enchantment_id].button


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
		_item_tiles[index].set_pressed_no_signal(index == _selected)
		_item_tiles[index].tooltip_text = ItemSlot.tooltip(_inventory.slot_at(index), _items, _enchantments)
		_show_places(_item_places[index], _inventory.slot_at(index), SMALL_PLACE)
	_list.visible = not there.is_empty()
	_overview.visible = there.is_empty()
	_frame.show_help("{interact} oder {release_mouse}: schließen" if there.is_empty()
		else "Links Gegenstand wählen, rechts verzaubern · {interact} oder {release_mouse}: schließen")
	var paid: Dictionary = {}
	for enchantment: Dictionary in _enchantments.values():
		for step: Dictionary in enchantment.get("levels", []):
			paid.merge(step.get("cost", {}))
	_stock.show_stock(paid.keys(), CostRow.stock_of(_village, _inventory))
	var slot: Dictionary = {} if _selected == NONE else _inventory.slot_at(_selected)
	var item: Dictionary = {} if slot.is_empty() else _items[slot["item"]]
	_item.texture = ItemSlot.icon_of(item)
	_name.theme_type_variation = &"" if slot.is_empty() else &"ColumnLabel"
	_name.text = "Nichts dabei, was sich verzaubern lässt. Holz und Stein haben keinen Platz dafür, ab Bronze geht es." if slot.is_empty() \
		else String(item.get("name", "?"))
	_show_places(_places, slot, PLACE)
	var kind: String = "" if slot.is_empty() else Equipment.slot_type(slot["item"], _items)
	var fitting: Array = _enchantments.keys().filter(func(id: String) -> bool: return kind in _enchantments[id].get("applies_to", []))
	_show_values(slot, fitting)
	for id: String in _cards:
		_cards[id].visible = id in fitting
		if _cards[id].visible:
			_cards[id].picture.custom_minimum_size = Vector2.ONE * (LARGE_PICTURE if fitting.size() == 1 else PICTURE)
			for box: BoxContainer in [_levels[id], _cards[id].head]:
				box.vertical = fitting.size() == 1
			_refresh_card(id, slot)


## Was das Stück jetzt kann und, solange noch eine Stufe daraufpasst, was daraus wird. Ob Rohstoffe oder Forschung reichen, sagt die Karte darunter.
## Ist für zwei neue Runen nur ein Platz frei, steht „oder“ dazwischen.
func _show_values(slot: Dictionary, fitting: Array) -> void:
	for child: Node in _values.get_children():
		child.free()
	var free_places: int = 0 if slot.is_empty() else Enchanting.free_places(slot, _items)
	var fresh: Array = fitting.filter(func(id: String) -> bool: return Enchanting.next_level(slot, id) == 1)  # braucht einen eigenen Platz
	for id: String in fitting:
		var next: int = Enchanting.next_level(slot, id)
		var grows: bool = next <= _enchantments[id]["levels"].size() and (next > 1 or free_places > 0)
		var words: Array[Label] = []
		for text: String in [String(_enchantments[id].get("measure", "")), Enchanting.value_text(slot, id, next - 1, _items, _enchantments, _figure),
				Enchanting.value_text(slot, id, next, _items, _enchantments, _figure) if grows else ""]:
			words.append(Label.new())
			words[-1].text = text
		words[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words[0].size_flags_vertical = Control.SIZE_FILL  # so hoch wie die Zeile, darüber beginnt die Fuge
		words[0].vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		for number: Label in words.slice(1):
			number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		words[2].add_theme_color_override("font_color", GLOW)
		for part: Control in [WindowFrame.image(ItemSlot.icon_of(_enchantments[id]), LINE), words[0], words[1],
				WindowFrame.image(load("res://assets/ui/arrow.png") if grows else null, ARROW), words[2]]:
			_values.add_child(part)
		if free_places in range(1, fresh.size()) and fresh.find(id) > 0:
			var either: Label = ResearchTree.or_sign(words[0])
			either.self_modulate = WindowFrame.GOLD
			either.position.y = -(SEAM + ResearchTree.SIGN.y) / 2.0


## Der Preis steht immer da, auch wenn die Forschung noch fehlt. Ist die höchste Stufe erreicht, leuchtet die Rune weiter.
func _refresh_card(id: String, slot: Dictionary) -> void:
	var card: ActionCard = _cards[id]
	var steps: Array = _enchantments[id].get("levels", [])
	var next: int = Enchanting.next_level(slot, id)
	var done: bool = next > steps.size()
	var cost: Dictionary = steps[mini(next, steps.size()) - 1].get("cost", {})
	var why: String = Enchanting.problem(slot, id, _items, _enchantments, _village, _inventory)
	card.title.text = Enchanting.level_name(_enchantments[id], mini(next, steps.size()))
	card.about.text = Controls.fill(String(_enchantments[id].get("description", "")))
	card.show_state(cost, CostRow.stock_of(_village, _inventory), why)
	card.last.visible = not done
	card.reason.ink = WindowFrame.DONE if done else WindowFrame.MISSING
	if done:
		card.picture.modulate = Color.WHITE
	for i: int in steps.size():
		var level: PictureButton = _levels[id].get_child(i)
		level.set_state(PictureButton.State.DONE if i + 1 < next else PictureButton.State.OPEN if i + 1 == next else PictureButton.State.LOCKED)
		level.set_pressed_no_signal(i + 1 == next and not card.button.disabled)


func _rebuild_item_list(there: Dictionary[int, String]) -> void:
	_shown = there
	for child: Node in _item_list.get_children():
		child.queue_free()
	_item_tiles.clear()
	_item_places.clear()
	for index: int in there:
		var item: Dictionary = _items[there[index]]
		var tile := PictureButton.new(ItemSlot.icon_of(item), String(item.get("name", "?")), ITEM_TILE, ITEM_PICTURE, true)
		tile.toggle_mode = true
		tile.focus_mode = Control.FOCUS_ALL
		tile.pressed.connect(select.bind(index))
		if index == Inventory.ARMOR:
			tile.show_note(GameData.say("angezogen"))
		var places := HBoxContainer.new()
		places.add_theme_constant_override("separation", 2)
		places.mouse_filter = Control.MOUSE_FILTER_IGNORE
		places.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		tile.add_child(places)
		places.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE, Control.PRESET_MODE_MINSIZE, 8)
		_item_list.add_child(tile)
		_item_tiles[index] = tile
		_item_places[index] = places


## Je Platz eine Fassung, in einem belegten die Rune. Neben den großen steht auch, wie viele noch frei sind.
func _show_places(row: HBoxContainer, slot: Dictionary, side: float) -> void:
	for child: Node in row.get_children():
		child.free()
	var on_item: Dictionary = slot.get("enchantments", {})
	var places: int = 0 if slot.is_empty() else int(_items[slot["item"]]["equipment"].get("enchant_slots", 0))
	var left: int = places - on_item.size()
	if side == PLACE and left > 0:
		var words := Label.new()
		words.text = "1 Platz frei" if left == 1 else GameData.say("%d Plätze frei") % left
		words.theme_type_variation = &"QuietLabel"
		words.add_theme_font_size_override("font_size", 14)
		row.add_child(words)
	for i: int in maxi(places, on_item.size()):
		var id: String = on_item.keys()[i] if i < on_item.size() else ""
		var place: TextureRect = WindowFrame.image(load("res://assets/ui/socket.png"), side)
		place.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(place)
		if not id.is_empty():
			var rune: TextureRect = WindowFrame.image(ItemSlot.icon_of(_enchantments.get(id, {})), side * RUNE)
			rune.position = Vector2.ONE * side * (1.0 - RUNE) / 2.0
			place.add_child(rune)
