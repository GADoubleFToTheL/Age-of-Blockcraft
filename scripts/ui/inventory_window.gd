class_name InventoryWindow
extends Control
## Inventar-Fenster (Taste I) und zugleich das Herstellen: links oben das Raster mit dem Ergebnisfeld, darunter Schnellleiste,
## Inventar und Rüstungsfeld, rechts alle Rezepte als Bilder. Ein angeklicktes Rezept liegt blass im Raster und im Ergebnisfeld,
## daneben steht, was es braucht und was noch fehlt. Was von etwas anderem noch im Raster liegt, kommt dabei zurück ins Inventar.
## Unterwegs ist das Raster 2×2 Felder groß, an Werkbank und Schmiede (Taste E) 3×3.
## Linksklick nimmt einen Stapel an den Mauszeiger bzw. legt ihn ab, Rechtsklick legt ein Stück ab bzw. nimmt die Hälfte.
## Mit gehaltener Taste gezogen, liegt er beim Loslassen im Feld unter dem Zeiger.
## Das Rüstungsfeld nimmt nur Rüstung an.

signal hint(text: String)

const COLUMNS: int = 9
const RECIPE_COLUMNS: int = 5
const GAP: int = 2  ## zwischen zwei Feldern: So ist das Fenster schmal genug für den Kasten „Nächster Schritt“ daneben
const ARROW: float = 32.0  ## Bild zwischen Raster und Ergebnis
const RESULT_SIZE := Vector2(56, 56)
const PALE: float = 0.45  ## Rezepte, die hier nicht gehen
const ARMOR: int = Inventory.ARMOR  ## Nummer des Rüstungsfelds für click_slot
const RESULT: int = -3  ## Nummer des Ergebnisfelds für click_slot
const HELP: String = "Linksklick: Stapel nehmen oder ablegen · Rechtsklick: ein Stück ablegen oder die Hälfte nehmen"
const HOW: String = "Rezept anklicken: zeigt, wie es gelegt wird"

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
var _grid: GridContainer
var _grid_slots: Array[ItemSlot] = []
var _result_slot: ItemSlot
var _name: Label  ## von welchem Rezept die Rede ist
var _needs: Label  ## seine Zutaten
var _problem: Label  ## warum es nicht geht
var _book: VBoxContainer  ## rechts: je Gruppe ein Raster mit Rezepten
var _recipe_slots: Dictionary[String, ItemSlot] = {}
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
	_frame.show_help(HELP)
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override("separation", 16)
	_frame.body.add_child(halves)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 12)
	halves.add_child(left)
	_book = VBoxContainer.new()
	_book.add_theme_constant_override("separation", GAP)
	halves.add_child(_book)
	_add_crafting(left)
	var hotbar_grid := _add_grid(left, COLUMNS)
	var bag_grid := _add_grid(left, COLUMNS)
	for i: int in inventory.size():
		_slots.append(_add_slot(hotbar_grid if i < inventory.hotbar_size else bag_grid, i))
	var armor_row := HBoxContainer.new()
	armor_row.add_theme_constant_override("separation", 12)
	left.add_child(armor_row)
	var armor_label := Label.new()
	armor_label.text = "Rüstung:"
	armor_row.add_child(armor_label)
	_armor_slot = _add_slot(armor_row, ARMOR)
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
	var rows: Dictionary[String, GridContainer] = {}  # jede Gruppe beginnt eine neue Reihe
	for recipe_id: String in recipes:
		var group: String = recipes[recipe_id].get("group", "")
		if not rows.has(group):
			rows[group] = _add_grid(_book, RECIPE_COLUMNS)
		var slot := ItemSlot.new()
		slot.mouse_filter = Control.MOUSE_FILTER_STOP
		slot.gui_input.connect(func(event: InputEvent) -> void:
			if event.is_action_pressed("inventory_select"):
				if not (event as InputEventMouseButton).double_click:  # der zweite Druck nähme die Wahl gleich wieder weg
					choose(recipe_id)
				slot.accept_event())
		slot.mouse_entered.connect(_point_at.bind(recipe_id))
		slot.mouse_exited.connect(_point_at.bind(""))
		rows[group].add_child(slot)
		_recipe_slots[recipe_id] = slot
	if research != null:
		research.changed.connect(_refresh)


## Das Fenster gleich an diesem Gebäude öffnen (großes Raster). Vor open() aufrufen; close() vergisst es wieder.
func show_station(building_id: String) -> void:
	_station = building_id


func open() -> void:
	var station: Dictionary = _buildings.get(_station, {})
	_frame.show_title("Inventar" if _station.is_empty() else String(station.get("name", "?")), ItemSlot.icon_of(station))
	_chosen = ""
	_pointed = ""
	visible = true
	_refresh()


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
		return
	Sounds.ui("unselected" if _chosen == recipe_id else "selected")
	_chosen = "" if _chosen == recipe_id else recipe_id
	_refresh()


func _point_at(recipe_id: String) -> void:
	_pointed = recipe_id
	_describe()


func _add_crafting(parent: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var place := CenterContainer.new()  # so groß wie das ganze Raster: Unterwegs und mit einem großen Rezept bleibt alles daneben stehen
	place.custom_minimum_size = ItemSlot.SLOT_SIZE * Crafting.SIZE + Vector2.ONE * GAP * (Crafting.SIZE - 1)
	row.add_child(place)
	_grid = _add_grid(place, Crafting.SIZE)
	for i: int in Crafting.SIZE * Crafting.SIZE:
		_grid_slots.append(_add_slot(_grid, Inventory.GRID + i))
	row.add_child(WindowFrame.image(load("res://assets/ui/arrow.png"), ARROW))
	_result_slot = _add_slot(row, RESULT)
	_result_slot.custom_minimum_size = RESULT_SIZE
	_result_slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var about := VBoxContainer.new()
	about.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(about)
	_name = _add_line(about, &"")
	_needs = _add_line(about, &"QuietLabel")
	_problem = _add_line(about, &"QuietLabel")
	_problem.add_theme_color_override("font_color", WindowFrame.MISSING)


func _add_line(parent: Control, kind: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = kind
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


func _add_grid(parent: Control, columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", GAP)
	grid.add_theme_constant_override("v_separation", GAP)
	parent.add_child(grid)
	return grid


func _add_slot(parent: Control, index: int) -> ItemSlot:
	var slot := ItemSlot.new()
	slot.mouse_filter = Control.MOUSE_FILTER_STOP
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


## Gezogen und losgelassen: Der Stapel kommt in das Feld unter der Maus. Dasselbe Feld, das Ergebnisfeld, alles daneben und ein Klick, bei
## dem die Maus nur etwas gerutscht ist, zählen nicht: Dann bleibt er am Zeiger.
func _drop(at: Vector2) -> void:
	for slot: ItemSlot in _numbers:
		if slot.is_visible_in_tree() and slot.get_global_rect().has_point(at) and not slot in [_drag_from, _result_slot] \
				and at.distance_to(_drag_at) > get_viewport().gui_drag_threshold:
			click_slot(_numbers[slot])
	_drag_from = null


## Der Stapel in der Hand hängt am Mauszeiger.
func _process(_delta: float) -> void:
	if _hand != null and _hand.visible:
		_hand.position = get_local_mouse_position() - ItemSlot.SLOT_SIZE / 2.0


## Nur solange man es sieht: Beim Abbauen ändert sich das Inventar oft, und es sind über sechzig Felder.
func _refresh() -> void:
	if not visible:
		return
	for i: int in _slots.size():
		_slots[i].show_slot(_inventory.get_slot(i), _items, _enchantments)
	_armor_slot.show_slot(_inventory.armor, _items, _enchantments)
	if _inventory.armor.is_empty():
		_armor_slot.tooltip_text = "Rüstungsfeld: Rüstung hier hineinlegen"
	_hand.show_slot(_inventory.hand, _items, _enchantments)
	_hand.visible = not _inventory.hand.is_empty()
	for recipe_id: String in _recipe_slots:
		var result: Dictionary = _recipes[recipe_id]["result"]
		var items: Dictionary = _items
		if _recipes[recipe_id].has("icon"):  # zwei Rezepte für dasselbe Ding: Ihr Bild zeigt, woraus
			items = {result["item"]: _items[result["item"]].merged({"icon": _recipes[recipe_id]["icon"]}, true)}
		if _problem_of(recipe_id).is_empty():
			_recipe_slots[recipe_id].show_slot(result, items)
		else:  # geht hier (noch) nicht
			_recipe_slots[recipe_id].show_ghost(result["item"], items, PALE)
		_recipe_slots[recipe_id].set_highlighted(recipe_id == _chosen)
	_refresh_grid()


## Unterwegs nur die linken oberen 2×2 Felder. Braucht das gewählte Rezept mehr oder liegt (nach einem vollen Inventar) noch etwas in
## den übrigen, ist das ganze Raster zu sehen. Ein echtes Stück verdeckt das blasse.
func _refresh_grid() -> void:
	var plan: Array = Crafting.rows_of(_recipes.get(_chosen, {}))
	var small: bool = _station.is_empty() and Crafting.fits(_recipes.get(_chosen, {}), Crafting.SMALL)
	for i: int in _grid_slots.size():
		small = small and (_is_small_cell(i) or _inventory.grid[i].is_empty())
	_grid.columns = Crafting.SMALL if small else Crafting.SIZE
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
	if result.is_empty() or (not _laid.is_empty() and _problem_of(_laid).is_empty()):
		_result_slot.show_slot(result, _items)
	else:
		_result_slot.show_ghost(result["item"], _items)
	_describe()


## Name, Zutaten und Grund: vom Rezept unter der Maus, sonst vom angeklickten, sonst von dem, das im Raster liegt.
## Geht das im Raster hier nicht, kommt es vor dem angeklickten: Sonst bliebe der Klick auf sein Ergebnis ohne Erklärung.
func _describe() -> void:
	var recipe_id: String = _pointed if not _pointed.is_empty() \
		else _laid if _chosen.is_empty() or not _problem_of(_laid).is_empty() else _chosen
	_name.visible = not recipe_id.is_empty()
	if recipe_id.is_empty():
		_needs.text = HOW
		_problem.text = ""
		return
	var recipe: Dictionary = _recipes[recipe_id]
	var result: Dictionary = recipe["result"]
	var amount: int = int(result.get("count", 1))
	_name.text = String(_items.get(result["item"], {}).get("name", result["item"])) + (" ×%d" % amount if amount > 1 else "")
	_needs.text = Crafting.ingredients_text(recipe, _items)
	var lacking: Dictionary = Crafting.lacking(recipe, _inventory)
	_problem.text = _problem_of(recipe_id)
	if _problem.text.is_empty():
		_problem.text = BuildMode.missing_text(lacking, _items)
		if _village != null and lacking.keys().any(func(item_id: String) -> bool: return _village.get_stock(item_id) > 0):
			_problem.text += GameData.say(" – Vorrat erst am Lager holen")  # oben links steht er, hier zählt er aber nicht
		else:
			for item_id: String in lacking:
				if _items[item_id].has("source"):  # nur, wo der Name nicht verrät, wovon es kommt
					_problem.text += " – " + _items[item_id]["source"]


## Warum dieses Rezept hier (noch) nicht geht; leer = es geht (oder es gibt keins).
func _problem_of(recipe_id: String) -> String:
	return "" if recipe_id.is_empty() else Crafting.problem(_recipes[recipe_id], _station, _research, _buildings)


static func _is_small_cell(index: int) -> bool:
	return index % Crafting.SIZE < Crafting.SMALL and index / Crafting.SIZE < Crafting.SMALL
