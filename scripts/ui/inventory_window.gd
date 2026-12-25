class_name InventoryWindow
extends Control
## Inventar-Fenster (Taste I) und zugleich das Herstellen: oben das Raster mit dem Ergebnisfeld und der Liste
## aller Rezepte, darunter Schnellleiste mit Rüstungsfeld und Inventar.
## Unterwegs ist das Raster 2×2 Felder groß, an Werkbank und Schmiede (Taste E) 3×3.
## Linksklick nimmt einen Stapel an den Mauszeiger bzw. legt ihn ab, Rechtsklick legt ein Stück ab bzw. nimmt die Hälfte.
## Das Rüstungsfeld nimmt nur Rüstung an.

signal hint(text: String)

const COLUMNS: int = 9
const ARROW: float = 32.0  ## Bild zwischen Raster und Ergebnis
const ARMOR: int = Inventory.ARMOR  ## Nummer des Rüstungsfelds für click_slot
const RESULT: int = -3  ## Nummer des Ergebnisfelds für click_slot
const HELP: String = "Linksklick: Stapel nehmen oder ablegen · Rechtsklick: ein Stück ablegen oder die Hälfte nehmen"

var _inventory: Inventory
var _items: Dictionary
var _enchantments: Dictionary
var _recipes: Dictionary
var _buildings: Dictionary
var _research: Research
var _station: String = ""  ## Gebäude, an dem das Fenster offen ist ("" = Inventar unterwegs, kleines Raster)
var _slots: Array[ItemSlot] = []
var _armor_slot: ItemSlot
var _frame: WindowFrame
var _title: Label
var _grid: GridContainer
var _grid_slots: Array[ItemSlot] = []
var _result_slot: ItemSlot
var _problem: Label
var _recipe_list: ItemList
var _recipe_ids: Array[String] = []  ## Rezept-ids in der Reihenfolge der Liste
var _pattern: Label
var _hand: ItemSlot  ## Stapel am Mauszeiger


func setup(inventory: Inventory, items: Dictionary, enchantments: Dictionary = {}) -> void:
	_inventory = inventory
	_items = items
	_enchantments = enchantments
	_frame = WindowFrame.open_in(self, "Inventar")
	_title = _frame.title
	_frame.show_help(HELP)
	var box: VBoxContainer = _frame.body
	_add_crafting(box)
	box.add_child(HSeparator.new())
	var hotbar_row := HBoxContainer.new()
	box.add_child(hotbar_row)
	var hotbar_grid := _add_grid(hotbar_row, COLUMNS)
	box.add_child(HSeparator.new())
	var bag_grid := _add_grid(box, COLUMNS)
	for i: int in inventory.size():
		_slots.append(_add_slot(hotbar_grid if i < inventory.hotbar_size else bag_grid, i))
	var armor_label := Label.new()  # neben der Schnellleiste: in einer eigenen Zeile passt das Fenster nicht in 648
	armor_label.text = "Rüstung:"
	armor_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	armor_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hotbar_row.add_child(armor_label)
	_armor_slot = _add_slot(hotbar_row, ARMOR)
	_hand = ItemSlot.new()  # zuletzt angehängt: liegt über allem; fängt selbst keine Klicks
	_hand.self_modulate = Color(1, 1, 1, 0)  # nur das Bild, ohne Feld-Rahmen
	_hand.visible = false
	add_child(_hand)
	inventory.changed.connect(_refresh)
	_refresh()


## Rezepte (data/recipes.json), Gebäude (für Namen in den Sperr-Gründen) und die Forschung des Dorfes.
## Ohne diesen Aufruf bleibt das Raster ohne Wirkung.
func setup_crafting(recipes: Dictionary, buildings: Dictionary, research: Research) -> void:
	_recipes = recipes
	_buildings = buildings
	_research = research
	for recipe_id: String in recipes:
		var result: Dictionary = recipes[recipe_id]["result"]
		var item: Dictionary = _items.get(result["item"], {})
		var amount: int = int(result.get("count", 1))
		_recipe_list.add_item(String(item.get("name", result["item"])) + (" ×%d" % amount if amount > 1 else ""), ItemSlot.icon_of(item))
		_recipe_ids.append(recipe_id)
	if research != null:
		research.changed.connect(_refresh)
	_refresh()


## Das Fenster gleich an diesem Gebäude öffnen (großes Raster). Vor open() aufrufen; close() vergisst es wieder.
func show_station(building_id: String) -> void:
	_station = building_id


func open() -> void:
	var station: Dictionary = _buildings.get(_station, {})
	_frame.show_title("Inventar" if _station.is_empty() else String(station.get("name", "?")), ItemSlot.icon_of(station))
	_recipe_list.deselect_all()
	_pattern.text = "Rezept anklicken: zeigt, wie es gelegt wird"
	visible = true
	_refresh()


func close() -> void:
	visible = false
	_station = ""
	if not _inventory.stow():
		hint.emit("Inventar voll – der Rest bleibt im Raster liegen")


## Klick auf ein Feld (Nummer wie in Inventory.click, dazu RESULT für das Ergebnisfeld).
func click_slot(index: int, one: bool = false) -> void:
	if index == RESULT:
		Sounds.ui("craft" if Crafting.craft(_inventory, _recipes, _station, _research, _buildings) else "denied")
		return
	var before: Dictionary = _inventory.hand.duplicate()
	_inventory.click(index, one)
	if _inventory.hand != before:
		Sounds.ui("item_take" if before.is_empty() else "armor" if index == ARMOR else "item_put")
	elif not before.is_empty():
		Sounds.ui("denied")  # passt nicht dorthin


func _add_crafting(parent: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	_grid = _add_grid(row, Crafting.SIZE)
	_grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for i: int in Crafting.SIZE * Crafting.SIZE:
		_grid_slots.append(_add_slot(_grid, Inventory.GRID + i))
	row.add_child(WindowFrame.image(load("res://assets/ui/arrow.png"), ARROW))
	var result_box := CenterContainer.new()
	row.add_child(result_box)
	_result_slot = _add_slot(result_box, RESULT)
	_problem = Label.new()
	_problem.custom_minimum_size.x = 150.0
	_problem.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_problem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_problem)
	row.add_child(VSeparator.new())
	var book := VBoxContainer.new()
	book.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(book)
	var field := PanelContainer.new()  # der Rahmen liegt um die Liste: Sie malt angeschnittene Zeilen bis an ihren eigenen Rand
	field.theme_type_variation = &"Slot"
	book.add_child(field)
	_recipe_list = ItemList.new()
	_recipe_list.custom_minimum_size = Vector2(220, 125)  # fünf ganze Zeilen
	_recipe_list.fixed_icon_size = Vector2i(20, 20)
	_recipe_list.focus_mode = Control.FOCUS_NONE  # sonst schluckt die Liste die Tasten zum Schließen
	_recipe_list.item_selected.connect(func(_index: int) -> void:
		Sounds.ui("click")
		_refresh())
	field.add_child(_recipe_list)
	_pattern = Label.new()
	_pattern.custom_minimum_size.y = 141.0  # sechs Zeilen: das Fenster soll beim Anklicken nicht springen
	_pattern.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # ein langer Hinweis bricht um, statt das Fenster breiter zu machen
	book.add_child(_pattern)


func _add_grid(parent: Control, columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	parent.add_child(grid)
	return grid


func _add_slot(parent: Control, index: int) -> ItemSlot:
	var slot := ItemSlot.new()
	slot.mouse_filter = Control.MOUSE_FILTER_STOP
	slot.gui_input.connect(_on_slot_input.bind(index))
	parent.add_child(slot)
	return slot


func _on_slot_input(event: InputEvent, index: int) -> void:
	for action: String in ["inventory_select", "inventory_one"]:
		if event.is_action_pressed(action):
			click_slot(index, action == "inventory_one")
			accept_event()


## Der Stapel in der Hand hängt am Mauszeiger.
func _process(_delta: float) -> void:
	if _hand != null and _hand.visible:
		_hand.position = get_local_mouse_position() - ItemSlot.SLOT_SIZE / 2.0


func _refresh() -> void:
	for i: int in _slots.size():
		_slots[i].show_slot(_inventory.get_slot(i), _items, _enchantments)
	_armor_slot.show_slot(_inventory.armor, _items, _enchantments)
	if _inventory.armor.is_empty():
		_armor_slot.tooltip_text = "Rüstungsfeld: Rüstung hier hineinlegen"
	_hand.show_slot(_inventory.hand, _items, _enchantments)
	_hand.visible = not _inventory.hand.is_empty()
	_refresh_grid()
	_refresh_recipes()


## Unterwegs nur die linken oberen 2×2 Felder. Liegt (nach einem vollen Inventar) noch etwas in den übrigen,
## bleibt das ganze Raster sichtbar, damit nichts unerreichbar wird.
func _refresh_grid() -> void:
	var leftover: bool = false
	for i: int in _grid_slots.size():
		leftover = leftover or (not _is_small_cell(i) and not _inventory.grid[i].is_empty())
	var small: bool = _station.is_empty() and not leftover
	_grid.columns = Crafting.SMALL if small else Crafting.SIZE
	for i: int in _grid_slots.size():
		_grid_slots[i].visible = not small or _is_small_cell(i)
		_grid_slots[i].show_slot(_inventory.grid[i], _items, _enchantments)
	var recipe_id: String = Crafting.find(_inventory.grid_items(), Crafting.SIZE, _recipes)
	var reason: String = "" if recipe_id.is_empty() else Crafting.problem(_recipes[recipe_id], _station, _research, _buildings)
	_result_slot.show_slot({} if recipe_id.is_empty() else _recipes[recipe_id]["result"], _items)
	_result_slot.modulate.a = 1.0 if reason.is_empty() else 0.35
	_problem.text = reason


static func _is_small_cell(index: int) -> bool:
	return index % Crafting.SIZE < Crafting.SMALL and index / Crafting.SIZE < Crafting.SMALL


## Rezepte, die hier (noch) nicht gehen, stehen blass in der Liste; der Grund steht beim angeklickten Rezept.
func _refresh_recipes() -> void:
	for i: int in _recipe_ids.size():
		var recipe: Dictionary = _recipes[_recipe_ids[i]]
		var reason: String = Crafting.problem(recipe, _station, _research, _buildings)
		_recipe_list.set_item_custom_fg_color(i, WindowFrame.TEXT if reason.is_empty() else Color(WindowFrame.QUIET, 0.6))
		if _recipe_list.is_selected(i):
			_pattern.text = Crafting.pattern_text(recipe, _items) + ("" if reason.is_empty() else "\n" + reason)
