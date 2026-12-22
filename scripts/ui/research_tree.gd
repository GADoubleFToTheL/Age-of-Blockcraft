class_name ResearchTree
extends Control
## Forschungsbaum (Taste R): ein Kästchen je Forschung, Linien von den Voraussetzungen, Spalten nach Zeitalter.
## Klick auf ein Kästchen erforscht es; oben der Knopf zum Aufstieg ins nächste Zeitalter.
## Die Anordnung kommt automatisch aus data/techs.json (siehe layout).
## Mit magic = true ist es das Magie-Fenster (Taste M): nur Magie-Forschungen, kein Aufstieg, oben Mana und Kristall.
## Mit hero ist es der Klassenbaum (Taste K, data/classes.json): Spalten nach Stufe, statt des Aufstiegs das Umlernen.

const NODE_SIZE := Vector2(280, 58)  ## breit genug für den längsten Preis (test_research_tree prüft es)
const GAP := Vector2(46, 16)
const HEADER_HEIGHT: float = 26.0
const COLOR_DONE := Color(0.45, 0.85, 0.45)
const COLOR_LOCKED := Color(1, 1, 1, 0.45)
const LINE_COLOR := Color(1, 1, 1, 0.35)
const LINE_DONE := Color(0.45, 0.85, 0.45, 0.9)
const HELP: String = "Kästchen anklicken = %s · %s oder Esc: schließen"

@export var magic: bool = false

var _village: Village
var _inventory: Inventory
var _items: Dictionary
var _research: Research
var _hero: Hero  ## null im Forschungs- und im Magie-Fenster
var _respec_button: Button  ## nur im Klassenbaum
var _points_label: Label
var _advance_button: Button
var _advance_label: Label
var _canvas: Control  ## Fläche mit den Kästchen; zeichnet die Linien
var _scroll: ScrollContainer  ## Rollbalken, wenn der Baum größer als das Fenster ist
var _info: Label
var _positions: Dictionary = {}  ## id -> Position des Kästchens auf der Fläche
var _buttons: Dictionary = {}  ## id -> Kästchen
var _infos: Dictionary = {}  ## id -> Text für die Info-Zeile (Beschreibung und Grund einer Sperre)
var _refresh_queued: bool = false
var _help: String


func setup(village: Village, inventory: Inventory, items: Dictionary, hero: Hero = null) -> void:
	_village = village
	_hero = hero
	_research = village.research if hero == null else hero
	_inventory = inventory
	_items = items
	_help = HELP % (["lernen", "K"] if hero != null else ["erforschen", "M" if magic else "R"])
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
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var top := HBoxContainer.new()
	box.add_child(top)
	var title := Label.new()
	title.text = "Klasse: " + String(hero.info("name", "?")) if hero != null else "Magie" if magic else "Forschung"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	_points_label = Label.new()
	top.add_child(_points_label)
	var age_row := HBoxContainer.new()
	age_row.visible = not magic  # Aufsteigen nur im Forschungsbaum
	box.add_child(age_row)
	_advance_button = Button.new()
	_advance_button.focus_mode = Control.FOCUS_NONE  # sonst löst die Leertaste (Springen) den Knopf aus
	_advance_button.pressed.connect(func() -> void:
		if _research.advance(_village, _inventory):
			Sounds.ui("new_age"))
	age_row.add_child(_advance_button)
	_advance_label = Label.new()
	age_row.add_child(_advance_label)
	if hero != null:
		_advance_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_respec_button = Button.new()
		_respec_button.focus_mode = Control.FOCUS_NONE
		_respec_button.pressed.connect(func() -> void:
			if hero.respec(village, inventory):
				Sounds.ui("enchant"))
		age_row.add_child(_respec_button)
	box.add_child(HSeparator.new())
	_canvas = Control.new()
	_canvas.draw.connect(_draw_lines)
	_scroll = ScrollContainer.new()
	_scroll.add_child(_canvas)
	box.add_child(_scroll)
	box.add_child(HSeparator.new())
	_info = Label.new()
	_info.text = _help
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size.y = 52.0  # immer zwei Zeilen: sonst springt der Baum beim Zeigen unter der Maus weg
	box.add_child(_info)
	_research.changed.connect(_queue_refresh)
	village.changed.connect(_queue_refresh)
	inventory.changed.connect(_queue_refresh)


func open() -> void:
	visible = true
	_info.text = _help
	_refresh()


func close() -> void:
	visible = false


## Nur Technik-Forschungen; Magie (category "magic") hat ihr eigenes Fenster.
static func filter_techs(techs: Dictionary, magic: bool) -> Dictionary:
	var result: Dictionary = {}
	for id: String in techs:
		if (String(techs[id].get("category", "")) == "magic") == magic:
			result[id] = techs[id]
	return result


func _techs() -> Dictionary:
	return filter_techs(_research.get_techs(), magic)


## Spalte und Zeile je Forschung: rechts von der spätesten Voraussetzung, Zeitalter von links nach rechts.
static func layout(techs: Dictionary) -> Dictionary:
	var depth: Dictionary = {}  # Stufe innerhalb des eigenen Zeitalters
	for id: String in techs:
		_depth_of(id, techs, depth, {})
	var ages: Array[int] = []
	var widths: Dictionary = {}  # Zeitalter -> Anzahl Spalten
	for id: String in techs:
		var age: int = int(techs[id].get("age", 1))
		if not ages.has(age):
			ages.append(age)
		widths[age] = maxi(int(widths.get(age, 0)), int(depth[id]) + 1)
	ages.sort()
	var offset: Dictionary = {}
	var column: int = 0
	for age: int in ages:
		offset[age] = column
		column += int(widths[age])
	var rows: Dictionary = {}  # Spalte -> nächste freie Zeile
	var result: Dictionary = {}
	for id: String in techs:
		var col: int = int(offset[int(techs[id].get("age", 1))]) + int(depth[id])
		result[id] = Vector2i(col, int(rows.get(col, 0)))
		rows[col] = int(rows.get(col, 0)) + 1
	return result


static func _depth_of(id: String, techs: Dictionary, depth: Dictionary, visiting: Dictionary) -> int:
	if depth.has(id):
		return int(depth[id])
	if visiting.has(id):
		return 0  # Kreis in den Daten: nicht endlos suchen (test_data meldet ihn)
	visiting[id] = true
	var age: int = int(techs[id].get("age", 1))
	var result: int = 0
	for required: String in techs[id].get("requires", []):
		if techs.has(required) and int(techs[required].get("age", 1)) == age:
			result = maxi(result, _depth_of(required, techs, depth, visiting) + 1)
	depth[id] = result
	return result


## Text eines Kästchens: Name, darunter Forschungspunkte und Rohstoffe.
static func node_text(tech: Dictionary, items: Dictionary) -> String:
	var cost: String = BuildMode.cost_text(tech.get("cost", {}), items)
	var price: String = "%d FP" % int(tech.get("points", 0))
	return "%s\n%s" % [String(tech.get("name", "?")), price if cost.is_empty() else price + " · " + cost]


## Dasselbe im Klassenbaum: Name, darunter Taste und Energie einer Fähigkeit; alles andere ist eine Verbesserung.
static func hero_text(hero: Hero, id: String) -> String:
	var ability: Dictionary = hero.ability(id)
	return "%s\n%s" % [String(hero.get_techs()[id].get("name", "?")), "Verbesserung" if ability.is_empty() \
		else "Fähigkeit %s · %d Energie" % [Hero.KEYS[int(ability["slot"]) - 1], roundi(ability["energy"])]]


## Wie viel davon im Dorf-Vorrat und im Inventar ist (so wird auch bezahlt).
func _have(item_id: String) -> int:
	return _village.get_stock(item_id) + _inventory.count(item_id)


## Mehrere Änderungen in einem Bild (z. B. Bezahlen) bauen den Baum nur einmal neu, und nie mitten im Knopfdruck.
func _queue_refresh() -> void:
	if visible and not _refresh_queued:
		_refresh_queued = true
		_refresh.call_deferred()


func _refresh() -> void:
	_refresh_queued = false
	if not visible:
		return
	_points_label.text = ("%d Forschungspunkte" if _hero == null else "Freie Klassenpunkte: %d") % floori(_research.points)
	if magic:
		_points_label.text += " · Mana %d · Kristall %d" % [_have("mana"), _have("crystal")]
	var next: Dictionary = _research.next_age()
	var problem: String = _research.advance_problem(_village, _inventory)
	_advance_button.visible = not next.is_empty() and not magic
	if not next.is_empty():
		var cost: String = BuildMode.cost_text(next.get("advance_cost", {}), _items)
		_advance_button.text = "Aufsteigen: %s (%s)" % [String(next.get("name", "?")), cost]
		_advance_button.disabled = not problem.is_empty()
	_advance_label.text = "%s – %s" % [_research.age_name(_research.age), problem if not problem.is_empty() else "bereit zum Aufstieg"]
	if _hero != null:
		_advance_label.text = "%s – %s" % [_hero.age_name(_hero.age), problem]
		var respec_problem: String = _hero.respec_problem(_village, _inventory)
		var price: String = BuildMode.cost_text(_hero.respec_cost(), _items)
		_respec_button.text = "Punkte neu verteilen (%s)" % (price if respec_problem != "Noch nichts gelernt" else respec_problem)
		_respec_button.disabled = not respec_problem.is_empty()
		_respec_button.tooltip_text = respec_problem
	if _buttons.is_empty():
		_build_nodes()
	for id: String in _buttons:
		_update_node(id)
	_canvas.queue_redraw()


## Kästchen und Überschriften nur einmal anlegen: Ein Neubau mitten im Klick (z. B. weil gerade ein Dorfbewohner
## abliefert) würde den Klick verschlucken. Danach ändert _update_node nur Text, Farbe, Sperre und Info.
func _build_nodes() -> void:
	var techs: Dictionary = _techs()
	var cells: Dictionary = layout(techs)
	var size_cells := Vector2i.ZERO
	var first_column: Dictionary = {}  # Zeitalter -> erste Spalte, für die Überschrift
	for id: String in cells:
		var cell: Vector2i = cells[id]
		size_cells = size_cells.max(cell + Vector2i.ONE)
		var age: int = int(techs[id].get("age", 1))
		first_column[age] = mini(int(first_column.get(age, cell.x)), cell.x)
	for age: int in first_column:
		var header := Label.new()
		header.text = _research.age_name(age)
		header.position = Vector2(int(first_column[age]) * (NODE_SIZE.x + GAP.x), 0)
		_canvas.add_child(header)
	for id: String in cells:
		var cell: Vector2i = cells[id]
		var at := Vector2(cell.x * (NODE_SIZE.x + GAP.x), HEADER_HEIGHT + cell.y * (NODE_SIZE.y + GAP.y))
		_positions[id] = at
		var button := Button.new()
		button.position = at
		button.size = NODE_SIZE
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_entered.connect(func() -> void: _info.text = _infos.get(id, _help))
		button.mouse_exited.connect(func() -> void: _info.text = _help)
		button.pressed.connect(func() -> void:
			if _research.research(id, _village, _inventory):
				Sounds.ui("research_done"))
		_buttons[id] = button
		_canvas.add_child(button)
	_canvas.custom_minimum_size = Vector2(size_cells.x * (NODE_SIZE.x + GAP.x) - GAP.x,
		HEADER_HEIGHT + size_cells.y * (NODE_SIZE.y + GAP.y) - GAP.y)
	# Ein ScrollContainer meldet die Größe seines Inhalts nicht weiter: selbst setzen, höchstens 90 % des Fensters.
	var room: Vector2 = get_viewport_rect().size * Vector2(0.9, 0.6)
	_scroll.custom_minimum_size = Vector2(minf(_canvas.custom_minimum_size.x, room.x), minf(_canvas.custom_minimum_size.y + 12.0, room.y))


## Farbe: erforscht grün, gesperrt grau, möglich hell. Der Info-Text nennt den Grund einer Sperre.
func _update_node(id: String) -> void:
	var button: Button = _buttons[id]
	var tech: Dictionary = _techs()[id]
	var problem: String = _research.research_problem(id, _village, _inventory)
	button.text = node_text(tech, _items) if _hero == null else hero_text(_hero, id)  # Verbesserungen ändern die Energie
	button.modulate = Color.WHITE
	button.remove_theme_color_override("font_disabled_color")
	if _research.researched.has(id):
		button.modulate = COLOR_DONE
		button.add_theme_color_override("font_disabled_color", Color.WHITE)  # gut lesbar grün statt dunkelgrau
		problem = "erforscht" if _hero == null else "gelernt"
	elif not problem.is_empty():
		button.modulate = COLOR_LOCKED
	button.disabled = not problem.is_empty()
	var info: String = "%s: %s" % [String(tech.get("name", id)), String(tech.get("description", "")) if _hero == null else _hero.description(id)]
	if not problem.is_empty():
		info += " (" + problem + ")"
	_infos[id] = info
	if button.is_hovered():
		_info.text = info


func _draw_lines() -> void:
	var techs: Dictionary = _techs()
	for id: String in _positions:
		for required: String in techs[id].get("requires", []):
			if not _positions.has(required):
				continue
			var done: bool = _research.researched.has(required)
			_canvas.draw_polyline(line_points(_positions[required], _positions[id]), LINE_DONE if done else LINE_COLOR, 2.0, true)


## Linie zwischen zwei Kästchen (linke obere Ecken). Nachbarspalten: gerade. Überspringt sie Spalten,
## läuft sie im Zwischenraum unter der Zielzeile, damit sie nicht durch andere Kästchen geht.
static func line_points(from_corner: Vector2, to_corner: Vector2) -> PackedVector2Array:
	var from: Vector2 = from_corner + Vector2(NODE_SIZE.x, NODE_SIZE.y / 2.0)
	var to: Vector2 = to_corner + Vector2(0.0, NODE_SIZE.y / 2.0)
	if to.x - from.x <= GAP.x + 1.0:
		return PackedVector2Array([from, to])
	var lane: float = to_corner.y + NODE_SIZE.y + GAP.y / 2.0
	var out_x: float = from.x + GAP.x / 2.0
	var in_x: float = to.x - GAP.x / 2.0
	return PackedVector2Array([from, Vector2(out_x, from.y), Vector2(out_x, lane), Vector2(in_x, lane), Vector2(in_x, to.y), to])
