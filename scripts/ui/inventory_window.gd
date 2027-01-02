class_name InventoryWindow
extends Control
## Inventar-Fenster (Taste I) und zugleich das Herstellen. Links oben die Platte: Mulden als Raster, daneben das Tuch für das Ergebnis und die
## Schiefertafel, auf der steht, was ein Rezept braucht und was noch fehlt. Darunter Rucksack, Figur mit Rüstungsfeld und Schnellleiste. Rechts die
## Rezepte, ein Reiter je Gruppe ("group" in recipes.json). Ein angeklicktes liegt blass im Raster und auf dem Tuch; was von etwas anderem noch im
## Raster liegt, kommt dabei zurück ins Inventar.
## Unterwegs ist das Raster 2×2 Felder groß, an Werkbank und Schmiede (Taste E) 3×3.
## Linksklick nimmt einen Stapel an den Mauszeiger bzw. legt ihn ab, Rechtsklick legt ein Stück ab bzw. nimmt die Hälfte. Auf dem Feld, das die
## Pfeiltasten gewählt haben, tun das Enter und Leertaste.
## Mit gehaltener Taste gezogen, liegt er beim Loslassen im Feld unter dem Zeiger.
## Das Rüstungsfeld nimmt nur Rüstung an.

signal hint(text: String)

const GAP: int = 4  ## zwischen zwei Feldern oder Kacheln
const SLOT := Vector2(46, 46)
const BAG_COLUMNS: int = 6
const ON_BOARD: int = 3  ## Felder der Schnellleiste zwischen zwei Seilen, wie unten in der Anzeige
const BENCH := Vector2(464, 176)  ## die Platte. Sie ist ein Bild aus tools/malen/werkbank.py, dort stehen dieselben Maße: …
const HOLLOW := Vector2(13, 9)  ## … die erste Mulde …
const HOLLOW_STEP: float = 52.0  ## … und von einer zur nächsten …
const CLOTH := Rect2(177, 70, 72, 72)  ## … das Tuch für das Ergebnis …
const SLATE := Rect2(278, 21, 162, 132)  ## … und die Schrift auf der Schiefertafel
const NICHE := Vector2(154, 146)  ## Nische der Figur
const TAB := Vector2(56, 58)  ## ein langes Wort bekommt mehr
const PAGE := Vector2(336, 386)  ## Seite mit Rezepten …
const ROWS: int = 6  ## … so viele stehen darauf untereinander, mehr in zwei Spalten
const NEEDS: float = 140.0  ## stehen sie untereinander, gehört dieser Rest der Zeile den Zutaten oder dem, was noch fehlt
const ARMOR: int = Inventory.ARMOR  ## Nummer des Rüstungsfelds für click_slot
const RESULT: int = -3  ## Nummer des Ergebnisfelds für click_slot
const HELP: String = "{inventory_select} Stapel · {inventory_one} ein Stück oder die Hälfte · {%s} oder {release_mouse}: schließen"
const HOW: String = "Rezept anklicken: zeigt, wie es gelegt wird"
const MORE: String = "Alle neun Mulden hast du an der Werkbank"  ## unterwegs, wo in fünf davon Stopfen stecken

var _inventory: Inventory
var _items: Dictionary
var _enchantments: Dictionary
var _recipes: Dictionary
var _buildings: Dictionary
var _research: Research
var _village: Village  ## null = es gibt keinen Vorrat
var _station: String = ""  ## Gebäude, an dem das Fenster offen ist ("" = Inventar unterwegs, kleines Raster)
var _slots: Array[ItemSlot] = []
var _armor_slot: ItemSlot
var _frame: WindowFrame
var _title: Label
var _bench: TextureRect
var _grid_slots: Array[ItemSlot] = []
var _result_slot: ItemSlot
var _mark: TextureRect  ## aufs leere Tuch gestickt: Hier liegt nachher, was du herstellst
var _name: Label  ## von welchem Rezept die Rede ist
var _needs: Label  ## seine Zutaten
var _problem: Label  ## warum es nicht geht
var _niche: TextureRect  ## darin steht die Figur
var _figure: Figure  ## null, solange show_hero noch nicht kam
var _book: VBoxContainer  ## rechts: Reiter, darunter die Seiten
var _tab_row: HBoxContainer
var _tabs: Dictionary[String, PictureButton] = {}  ## Gruppe -> Reiter
var _pages: Dictionary[String, GridContainer] = {}  ## Gruppe -> ihre Rezepte
var _tiles: Dictionary[String, PictureButton] = {}  ## Rezept-id -> Kachel
var _locks: Dictionary[String, HBoxContainer] = {}  ## Rezept-id -> rechts in einer breiten Zeile, was noch fehlt: Bild, was es ist, Name
var _chosen: String = ""  ## angeklicktes Rezept, es liegt blass im Raster
var _pointed: String = ""  ## Rezept unter der Maus
var _laid: String = ""  ## Rezept, das im Raster liegt
var _hand: ItemSlot  ## Stapel am Mauszeiger
var _numbers: Dictionary[ItemSlot, int] = {}  ## Feld -> Nummer für click_slot
var _drag_from: ItemSlot  ## hier hat die noch gehaltene Maustaste etwas aufgenommen …
var _drag_at: Vector2  ## … und zwar an dieser Stelle


func setup(inventory: Inventory, items: Dictionary, enchantments: Dictionary = {}) -> void:
	_inventory = inventory
	_items = items
	_enchantments = enchantments
	_frame = WindowFrame.open_in(self, "Inventar")
	_title = _frame.title
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override("separation", 14)
	_frame.body.add_child(halves)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 14)
	halves.add_child(left)
	_book = VBoxContainer.new()
	_book.add_theme_constant_override("separation", 8)
	halves.add_child(_book)
	_tab_row = HBoxContainer.new()
	_book.add_child(_tab_row)
	_tab_row.add_theme_constant_override("separation", GAP)
	_build_bench(left)
	var middle := HBoxContainer.new()
	middle.add_theme_constant_override("separation", 14)
	left.add_child(middle)
	var bag := GridContainer.new()
	bag.columns = BAG_COLUMNS
	for direction: String in ["h_separation", "v_separation"]:
		bag.add_theme_constant_override(direction, GAP)
	_add_area(middle, "Rucksack", bag)
	_niche = WindowFrame.image(load("res://assets/ui/niche.png"), 0.0)
	_niche.custom_minimum_size = NICHE
	_add_area(middle, "Rüstung", _niche)
	_armor_slot = _add_slot(_niche, ARMOR)
	_armor_slot.position = NICHE - SLOT - Vector2(6, 6)
	var belt := HBoxContainer.new()
	belt.add_theme_constant_override("separation", GAP)
	_add_area(left, "Schnellleiste", belt)
	for i: int in inventory.size():
		if i > 0 and i < inventory.hotbar_size and i % ON_BOARD == 0:
			_add_rope(belt)
		_slots.append(_add_slot(belt if i < inventory.hotbar_size else bag, i))
	_hand = ItemSlot.new()  # zuletzt angehängt: liegt über allem; fängt selbst keine Klicks
	_hand.self_modulate = Color(1, 1, 1, 0)  # nur das Bild, ohne Feld-Rahmen
	_hand.visible = false
	add_child(_hand)
	inventory.changed.connect(_refresh)


## Rezepte (data/recipes.json), Gebäude (für Namen in den Sperr-Gründen), die Forschung des Dorfes und das Dorf selbst (für den Hinweis auf
## seinen Vorrat). Ohne diesen Aufruf bleibt das Raster ohne Wirkung.
func setup_crafting(recipes: Dictionary, buildings: Dictionary, research: Research, village: Village = null) -> void:
	_recipes = recipes
	_buildings = buildings
	_research = research
	_village = village
	var one := ButtonGroup.new()
	var groups: Dictionary[String, Array] = BuildBoard.groups(recipes)
	for group: String in groups:
		var page := GridContainer.new()
		page.columns = 1 if groups[group].size() <= ROWS else 2
		page.custom_minimum_size = PAGE
		page.visible = false
		for direction: String in ["h_separation", "v_separation"]:
			page.add_theme_constant_override(direction, GAP)
		_book.add_child(page)
		_pages[group] = page
		for recipe_id: String in groups[group]:
			_add_recipe(page, recipe_id)
		var tab := PictureButton.new(_picture_of(groups[group][0]), group, TAB, 26.0)
		tab.toggle_mode = true
		tab.button_group = one
		tab.focus_mode = Control.FOCUS_ALL
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.toggled.connect(func(on: bool) -> void:
			page.visible = on
			_sort(page)
			if on:
				_frame.first = tab)
		_tab_row.add_child(tab)
		tab.custom_minimum_size.x = maxf(TAB.x, tab.title.get_minimum_size().x + 2.0 * PictureButton.INSET)
		_tabs[group] = tab
	_tab_row.visible = _tabs.size() > 1
	_tabs.values()[0].button_pressed = true
	if research != null:
		research.changed.connect(_refresh)


## Die eigene Figur neben ihrer Rüstung, mit dem in der Hand, was gerade gewählt ist.
func show_hero(hero: Hero) -> void:
	var own: Dictionary = GameData.load_json(GameData.PLAYER_PATH)
	var view := FigureView.new(String(hero.info("model", own["model"])), "", Color.html(String(own["cloth"])))
	view.position = Vector2(4, 0)
	view.size = Vector2(112, 138)
	_niche.add_child(view)
	_niche.move_child(view, 0)
	_figure = view.figure


## Das Fenster gleich an diesem Gebäude öffnen (großes Raster). Vor open() aufrufen; close() vergisst es wieder.
func show_station(building_id: String) -> void:
	_station = building_id


func open() -> void:
	var station: Dictionary = _buildings.get(_station, {})
	_frame.show_title("Inventar" if _station.is_empty() else String(station.get("name", "?")),
		ItemSlot.icon_of(_items.get("backpack", {}) if _station.is_empty() else station))
	_frame.show_help(GameData.say(HELP) % ("inventory" if _station.is_empty() else "interact"))
	_chosen = ""
	_pointed = ""
	visible = true
	_refresh()
	for page: GridContainer in _pages.values():
		_sort(page)


func close() -> void:
	visible = false
	_station = ""
	if not _inventory.stow():
		var places: PackedStringArray = []
		if not _inventory.hand.is_empty():
			places.append(GameData.say("am Mauszeiger"))
		if _inventory.grid.any(func(cell: Dictionary) -> bool: return not cell.is_empty()):
			places.append(GameData.say("im Raster"))
		hint.emit(GameData.say("Inventar voll – der Rest wartet %s") % GameData.say(" und ").join(places))


## Klick auf ein Feld (Nummer wie in Inventory.click, dazu RESULT für das Ergebnisfeld).
func click_slot(index: int, one: bool = false) -> void:
	if index == RESULT:
		var made: bool = Crafting.craft(_inventory, _recipes, _station, _research, _buildings)
		Sounds.ui("craft" if made else "denied")
		if made and _research != null:
			_research.notice("craft", String(_inventory.hand["item"]))
		elif not made and not _laid.is_empty() and _problem_of(_laid).is_empty():
			_problem.text = "Leg erst ab, was am Mauszeiger hängt"
		elif not (made or _chosen.is_empty()) and _problem.text.is_empty():  # fehlt etwas, steht das schon da
			_problem.text = "Leg erst alles ins Raster, wo es blass zu sehen ist"
		return
	var before: Dictionary = _inventory.hand.duplicate()
	_inventory.click(index, one)
	if _inventory.hand != before:
		Sounds.ui("item_take" if before.is_empty() else "armor" if index == ARMOR else "item_put")
	elif not before.is_empty():
		Sounds.ui("denied")  # passt nicht dorthin


## Klick auf ein Rezept: legt es blass ins Raster, ein zweiter nimmt es wieder weg. Liegt dort noch etwas anderes, macht es Platz: Sonst
## gehörten Text und Ergebnis weiter dazu.
func choose(recipe_id: String) -> void:
	if not recipe_id in [_chosen, _laid] and not _inventory.clear_grid():
		Sounds.ui("denied")
		_problem.text = "Kein Platz im Inventar für das, was noch im Raster liegt"
		_tiles[recipe_id].set_pressed_no_signal(false)
		return
	Sounds.ui("unselected" if _chosen == recipe_id else "selected")
	_chosen = "" if _chosen == recipe_id else recipe_id
	_refresh()


func _point_at(recipe_id: String) -> void:
	_pointed = recipe_id
	_describe()


## Die Platte ist gemalt, samt Mulden, Tuch und Tafel; darauf liegen die Felder ohne eigenen Rahmen.
func _build_bench(parent: Control) -> void:
	_bench = WindowFrame.image(null, 0.0)
	_bench.custom_minimum_size = BENCH
	parent.add_child(_bench)
	for i: int in Crafting.SIZE * Crafting.SIZE:
		_grid_slots.append(_add_slot(_bench, Inventory.GRID + i, 24))
		_grid_slots[i].position = HOLLOW + HOLLOW_STEP * Vector2(i % Crafting.SIZE, i / Crafting.SIZE)
		_grid_slots[i].size = ItemSlot.SLOT_SIZE
	_mark = WindowFrame.image(load("res://assets/ui/cloth_mark.png"), 0.0)
	_mark.position = CLOTH.position
	_mark.size = CLOTH.size
	_bench.add_child(_mark)
	_result_slot = _add_slot(_bench, RESULT)
	_result_slot.position = CLOTH.position
	_result_slot.size = CLOTH.size
	for slot: ItemSlot in _grid_slots + [_result_slot]:
		slot.self_modulate = Color(1, 1, 1, 0)
	var about := VBoxContainer.new()
	about.add_theme_constant_override("separation", 2)
	about.mouse_filter = Control.MOUSE_FILTER_IGNORE
	about.position = SLATE.position
	about.size = SLATE.size
	_bench.add_child(about)
	_name = _add_line(about, &"ColumnLabel")
	_needs = _add_line(about, &"QuietLabel")
	_problem = _add_line(about, &"QuietLabel")


func _add_line(parent: Control, kind: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = kind
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


## Ein Bereich mit seiner Überschrift.
func _add_area(parent: Control, title: String, content: Control) -> void:
	var area := VBoxContainer.new()
	area.add_theme_constant_override("separation", 4)
	parent.add_child(area)
	var label := Label.new()
	label.text = title
	label.theme_type_variation = &"QuietLabel"
	area.add_child(label)
	area.add_child(content)


## Seil zwischen zwei Dreiergruppen, wie an der Leiste unten im Bild. Es liegt über den Rändern der Felder links und rechts davon.
func _add_rope(belt: Control) -> void:
	var place := Control.new()
	place.custom_minimum_size.x = 5.0
	place.z_index = 1
	place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	belt.add_child(place)
	var rope: TextureRect = WindowFrame.image(load("res://assets/ui/tie.png"), 0.0)
	rope.position = Vector2(-7, -2)
	rope.size = Vector2(19, 50)
	place.add_child(rope)


## Zeile eines Rezepts: Bild, Name und Zutaten, bei einem gesperrten ein Schloss und statt der Zutaten, was fehlt. Stehen die Rezepte einer Seite
## untereinander, kommt das groß in die rechte Hälfte, sonst unter den Namen.
func _add_recipe(page: GridContainer, recipe_id: String) -> void:
	var wide: bool = page.columns == 1
	var tile_size := Vector2((PAGE.x - (page.columns - 1) * GAP) / page.columns, floorf((PAGE.y - (ROWS - 1) * GAP) / ROWS))
	var picture: float = 46.0 if wide else 35.0  # größer stieße „Bronze-Spitzhacke“ rechts an den Rand
	var tile := PictureButton.new(_picture_of(recipe_id), _title_of(recipe_id), tile_size, picture, true, 28.0 if wide else 22.0)
	tile.note.add_theme_font_size_override("font_size", 14)
	if wide:
		tile.title.theme_type_variation = &"ColumnLabel"
		var aside := HBoxContainer.new()
		aside.custom_minimum_size.x = NEEDS
		aside.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.lines.add_sibling(aside)
		tile.cost.reparent(aside, false)
		_locks[recipe_id] = HBoxContainer.new()
		_locks[recipe_id].mouse_filter = Control.MOUSE_FILTER_IGNORE
		aside.add_child(_locks[recipe_id])
		_locks[recipe_id].add_child(WindowFrame.image(null, 28.0))
		var words := VBoxContainer.new()
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.add_theme_constant_override("separation", -4)
		_locks[recipe_id].add_child(words)
		var kind := Label.new()
		kind.theme_type_variation = &"TileNote"
		kind.add_theme_font_size_override("font_size", 14)
		words.add_child(kind)
		tile.note.reparent(words, false)
	else:
		(tile.lines.get_parent() as BoxContainer).add_theme_constant_override("separation", 2)  # so hat „Bronze-Spitzhacke“ rechts so viel Luft wie links
	tile.toggle_mode = true
	tile.explain(func(on: bool) -> void: _point_at(recipe_id if on else ""))
	tile.pressed.connect(choose.bind(recipe_id))
	tile.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).double_click:  # der zweite Druck nähme die Wahl gleich wieder weg
			tile.accept_event())
	page.add_child(tile)
	_tiles[recipe_id] = tile


func _add_slot(parent: Control, index: int, corner: int = 6) -> ItemSlot:
	var slot := ItemSlot.new()
	slot.custom_minimum_size = SLOT
	slot.choosable(corner)
	slot.gui_input.connect(_on_slot_input.bind(slot))
	parent.add_child(slot)
	_numbers[slot] = index
	return slot


## Das Loslassen meldet Godot dem Feld, auf dem gedrückt wurde, auch wenn die Maus längst woanders ist.
func _on_slot_input(event: InputEvent, slot: ItemSlot) -> void:
	for action: String in ["inventory_select", "inventory_one"]:
		if event.is_action_pressed(action):
			var before: Dictionary = _inventory.hand
			click_slot(_numbers[slot], action == "inventory_one")
			_drag_from = slot if _inventory.hand != before and (before.is_empty() or slot == _result_slot) else null
			_drag_at = (event as InputEventMouse).global_position
			accept_event()
		elif event.is_action_released(action) and _drag_from != null:
			_drop((event as InputEventMouse).global_position)
	if event.is_action_pressed("ui_accept"):
		click_slot(_numbers[slot], event.is_action_pressed("ui_select"))  # Leertaste wie Rechtsklick, Enter wie Linksklick
		accept_event()


## Gezogen und losgelassen: Der Stapel kommt in das Feld unter der Maus. Dasselbe Feld, das Ergebnisfeld, alles daneben und ein Klick, bei
## dem die Maus nur etwas gerutscht ist, zählen nicht: Dann bleibt er am Zeiger.
func _drop(at: Vector2) -> void:
	for slot: ItemSlot in _numbers:
		if slot.is_visible_in_tree() and slot.get_global_rect().has_point(at) and not slot in [_drag_from, _result_slot] \
				and at.distance_to(_drag_at) > get_viewport().gui_drag_threshold:
			click_slot(_numbers[slot])
	_drag_from = null


## Der Stapel in der Hand hängt am Mauszeiger oder an dem Feld, das die Pfeiltasten gewählt haben.
func _process(_delta: float) -> void:
	if _hand != null and _hand.visible:
		var chosen := get_viewport().gui_get_focus_owner() as ItemSlot
		_hand.position = chosen.global_position - global_position + Vector2(14, -18) if chosen != null and chosen.has_focus(true) \
			else get_local_mouse_position() - ItemSlot.SLOT_SIZE / 2.0


## Nur solange man es sieht: Beim Abbauen ändert sich das Inventar oft, und es sind über sechzig Felder.
func _refresh() -> void:
	if not visible:
		return
	for i: int in _slots.size():
		_slots[i].show_slot(_inventory.get_slot(i), _items, _enchantments)
	_armor_slot.show_slot(_inventory.armor, _items, _enchantments)
	if _inventory.armor.is_empty():
		var some: Array = _items.keys().filter(func(id: String) -> bool: return Equipment.slot_type(id, _items) == "armor")
		if not some.is_empty():
			_armor_slot.show_ghost(some[0], _items)
		_armor_slot.tooltip_text = "Rüstungsfeld: Rüstung hier hineinlegen"
	if _figure != null:
		var held: Dictionary = _items.get(_inventory.get_selected().get("item", ""), {}).get("equipment", {})
		_figure.hold(String(held.get("model", "")), held.has("ranged"))
		_figure.play(Figure.animation_for(false, false, false, _figure.is_armed()))
	_hand.show_slot(_inventory.hand, _items, _enchantments)
	_hand.visible = not _inventory.hand.is_empty()
	for recipe_id: String in _tiles:
		var tile: PictureButton = _tiles[recipe_id]
		var locked: bool = not _problem_of(recipe_id).is_empty()
		tile.show_locked(locked)
		if _locks.has(recipe_id):
			_locks[recipe_id].visible = locked
		if locked:
			_show_lock(recipe_id)
		else:
			tile.show_cost(Crafting.ingredients(_recipes[recipe_id]), Crafting.at_hand.bind(_inventory))
			tile.show_lacking(not Crafting.lacking(_recipes[recipe_id], _inventory).is_empty())
		tile.set_pressed_no_signal(recipe_id == _chosen)
	_refresh_grid()


## Unterwegs nur die linken oberen 2×2 Felder. Braucht das gewählte Rezept mehr oder liegt (nach einem vollen Inventar) noch etwas in
## den übrigen, ist das ganze Raster zu sehen. Ein echtes Stück verdeckt das blasse.
func _refresh_grid() -> void:
	var plan: Array = Crafting.rows_of(_recipes.get(_chosen, {}))
	var small: bool = _station.is_empty() and Crafting.fits(_recipes.get(_chosen, {}), Crafting.SMALL)
	for i: int in _grid_slots.size():
		small = small and (_is_small_cell(i) or _inventory.grid[i].is_empty())
	_bench.texture = load("res://assets/ui/bench_small.png" if small else "res://assets/ui/bench.png")
	for i: int in _grid_slots.size():
		var row: Array = plan[i / Crafting.SIZE] if i / Crafting.SIZE < plan.size() else []
		var wanted: String = row[i % Crafting.SIZE] if i % Crafting.SIZE < row.size() else ""
		_grid_slots[i].visible = not small or _is_small_cell(i)
		if wanted.is_empty() or not _inventory.grid[i].is_empty():
			_grid_slots[i].show_slot(_inventory.grid[i], _items, _enchantments)
		else:
			_grid_slots[i].show_ghost(wanted, _items)
	_laid = Crafting.find(_inventory.grid_items(), Crafting.SIZE, _recipes)
	var result: Dictionary = _recipes.get(_chosen if _laid.is_empty() else _laid, {}).get("result", {})
	_mark.visible = result.is_empty()
	if result.is_empty() or (not _laid.is_empty() and _problem_of(_laid).is_empty()):
		_result_slot.show_slot(result, _items)
	else:
		_result_slot.show_ghost(result["item"], _items, 0.55)  # auf dem Blau wäre es sonst kaum zu sehen
	_describe()


## Name, Zutaten und Grund: vom Rezept unter der Maus, sonst vom angeklickten, sonst von dem, das im Raster liegt.
## Geht das im Raster hier nicht, kommt es vor dem angeklickten: Sonst bliebe der Klick auf sein Ergebnis ohne Erklärung.
func _describe() -> void:
	var recipe_id: String = _pointed if not _pointed.is_empty() \
		else _laid if _chosen.is_empty() or not _problem_of(_laid).is_empty() else _chosen
	_name.visible = not recipe_id.is_empty()
	_problem.add_theme_color_override("font_color", WindowFrame.QUIET if _is_full_only(recipe_id) else WindowFrame.MISSING)  # Orange hieße: Das fehlt dir noch
	if recipe_id.is_empty():
		_needs.text = GameData.say(HOW) + ("" if _grid_slots.back().visible else "\n\n" + GameData.say(MORE))
		_problem.text = ""
		return
	var recipe: Dictionary = _recipes[recipe_id]
	_name.text = _title_of(recipe_id)
	_needs.text = Crafting.ingredients_text(recipe, _items)
	var lacking: Dictionary = Crafting.lacking(recipe, _inventory)
	_problem.text = _problem_of(recipe_id)
	if _problem.text.is_empty():
		_problem.text = BuildMode.missing_text(lacking, _items)
		if _village != null and lacking.keys().any(func(item_id: String) -> bool: return _village.get_stock(item_id) > 0):
			_problem.text += GameData.say(" – Vorrat erst am Lager holen")  # hier zählt er nicht
		else:
			for item_id: String in lacking:
				if _items[item_id].has("source"):  # nur, wo der Name nicht verrät, wovon es kommt
					_problem.text += " – " + _items[item_id]["source"]


## Warum dieses Rezept hier (noch) nicht geht; leer = es geht (oder es gibt keins).
func _problem_of(recipe_id: String) -> String:
	return "" if recipe_id.is_empty() else Crafting.problem(_recipes[recipe_id], _station, _research, _buildings)


## Probefassung: Braucht es eine Forschung, die es hier nie gibt?
func _is_full_only(recipe_id: String) -> bool:
	return _research != null and _research.is_full_only(int(_research.get_techs().get(_research.missing_tech(_recipes.get(recipe_id, {})), {}).get("age", 1)))


## Dasselbe kurz für die Kachel: welche Forschung fehlt, sonst welches Gebäude. Eine schmale hat in der Probefassung nur Platz für „Im vollen
## Spiel“. Der ganze Satz steht beim Zeigen auf der Tafel.
func _show_lock(recipe_id: String) -> void:
	var recipe: Dictionary = _recipes[recipe_id]
	var tech: String = "" if _research == null else _research.missing_tech(recipe)
	var lacking: Dictionary = _research.get_techs()[tech] if not tech.is_empty() \
		else _buildings[recipe["at"]] if recipe.has("at") else Crafting.bench(_buildings)
	_tiles[recipe_id].show_note("Im vollen Spiel" if _is_full_only(recipe_id) and not _locks.has(recipe_id) else String(lacking.get("name", "?")))
	if _locks.has(recipe_id):
		# nicht das eigene Bild der Forschung: „Fackel“ mit einer Fackel daneben läse sich, als koste sie eine
		(_locks[recipe_id].get_child(0) as TextureRect).texture = ItemSlot.icon_of(lacking) if tech.is_empty() else load("res://assets/ui/points.png")
		(_locks[recipe_id].get_child(1).get_child(0) as Label).text = "Gebäude" if tech.is_empty() \
			else "Im vollen Spiel" if _is_full_only(recipe_id) else "Forschung"


## Was gerade geht, steht vorn, dann, wofür nur Zutaten fehlen, zuletzt das Gesperrte. Nur beim Öffnen und Blättern: Sonst wanderten die Kacheln
## unter der Maus weg.
func _sort(page: GridContainer) -> void:
	var order: Array = _tiles.keys().filter(func(id: String) -> bool: return _tiles[id].get_parent() == page)
	for rank: int in 3:
		for recipe_id: String in order:
			if rank == (2 if not _problem_of(recipe_id).is_empty() else 0 if Crafting.lacking(_recipes[recipe_id], _inventory).is_empty() else 1):
				page.move_child(_tiles[recipe_id], -1)


## Name des Ergebnisses, z. B. „Bretter ×3“.
func _title_of(recipe_id: String) -> String:
	var result: Dictionary = _recipes[recipe_id]["result"]
	var amount: int = int(result.get("count", 1))
	return String(_items.get(result["item"], {}).get("name", result["item"])) + (" ×%d" % amount if amount > 1 else "")


## Bild eines Rezepts: sein eigenes (zwei ergeben Glas: Es zeigt, woraus), sonst das vom Ergebnis.
func _picture_of(recipe_id: String) -> Texture2D:
	return ItemSlot.icon_of(_recipes[recipe_id] if _recipes[recipe_id].has("icon") else _items.get(_recipes[recipe_id]["result"]["item"], {}))


static func _is_small_cell(index: int) -> bool:
	return index % Crafting.SIZE < Crafting.SMALL and index / Crafting.SIZE < Crafting.SMALL
