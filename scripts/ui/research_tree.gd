class_name ResearchTree
extends Control
## Seite „Forschung“ (Taste R): je Zeitalter eine Spalte, darin eine Kachel je Forschung, ihre Folgen eingerückt direkt darunter. Ein Klick
## erforscht. „Aufsteigen“ ist die oberste Kachel der nächsten Spalte. Die Anordnung kommt von selbst aus data/techs.json (siehe layout).
## Mit magic = true ist es die Seite „Magie“ (Taste M): nur Magie-Forschungen, kein Aufstieg, im Kopf auch Mana und Kristall, darunter die
## Verzauberungen, für die man das alles erforscht.
## Mit hero ist es die Seite „Klasse“ (Taste K, data/classes.json): Spalten nach Stufe, darunter Erfahrung und Umlernen.
## Alle Seiten sind gleich groß und haben dieselben Reiter im Tuch: So bleiben die Reiter beim Wechseln unter der Maus.

signal page_chosen(id: String)  ## Klick auf einen anderen Reiter (PAGES)
signal advanced  ## Klick auf „Aufsteigen“ hat geklappt; Research.changed war schon

const PAGES: Dictionary[String, String] = {"research": "Forschung", "magic": "Magie", "class_tree": "Klasse", "goals": "Ziele"}  ## Ziele: GoalsWindow
const WINDOW := Vector2(1128, 624)  ## mehr passt nicht in 1152 × 648 Punkte
const AREA := Vector2(1060, 478)  ## davon innen frei, über der Fußzeile mit der Erklärung
const TILE := Vector2(240, 52)  ## ab fünf Spalten werden sie schmaler
const TILES: Dictionary[String, Vector2] = {"research": TILE, "magic": Vector2(338, 72), "class_tree": Vector2(338, 86)}  ## wenige Spalten: große Bilder
const AROUND: float = 16.0  ## um so viel ist ein Bild kleiner als seine Kachel hoch
const PRICES: Dictionary[String, float] = {"research": 16.0, "magic": 24.0, "class_tree": 16.0}  ## Bilder im Preis
const GAP := Vector2(17, 8)
const HEADER: float = 34.0
const MARGIN: float = 6.0  ## so weit reicht das Feld einer Spalte über ihre Kacheln hinaus …
const BELOW: float = 12.0  ## … und auf der Seite „Magie“ unter die letzte
const FADED: float = 0.75  ## Schrift auf gesperrten Kacheln: noch 4,5 : 1
const INDENT: float = 12.0
const LANE: float = 4.0  ## Abstand der Linien im Zwischenraum
const LINE_COLOR := Color("7d6f5c")
const SIGN := Vector2(46, 17)  ## Schild „oder“ auf der Fuge zwischen den beiden Seiten einer Wahl …
const SIGN_FROM_RIGHT: float = 58.0  ## … seine Mitte: dort verdeckt es weder Preis noch Schloss
const EXPLAIN: float = 44.0  ## Höhe der Fußzeile, immer zwei Zeilen: Sonst springt der Baum beim Zeigen unter der Maus weg
const HELP: String = "Kästchen anklicken: %s · {%s} oder {release_mouse}: schließen"
const ADVANCE: String = "advance"  ## die Maus zeigt auf „Aufsteigen“ …
const RESPEC: String = "respec"  ## … oder auf „Punkte neu verteilen“

@export var magic: bool = false

var _village: Village
var _inventory: Inventory
var _items: Dictionary
var _research: Research
var _hero: Hero  ## nur auf der Seite „Klasse“
var _techs: Dictionary  ## was diese Seite zeigt
var _tile: Vector2  ## aus TILES
var _ages: Array[int] = []  ## Zeitalter (Klasse: Stufe) je Spalte
var _next: int = -1  ## Zeitalter, in dessen Spalte „Aufsteigen“ steht; 0 = in keiner, -1 = noch nichts angeordnet
var _lines: Array[Array] = []  ## siehe lines
var _frame: WindowFrame
var _points: Label
var _amounts: Dictionary[String, Label] = {}  ## Mana und Kristall im Kopf der Seite „Magie“
var _canvas: Control  ## Fläche mit den Kacheln; zeichnet die Felder der Spalten und die Linien
var _headers: Array[Label] = []
var _marks: Array[TextureRect] = []  ## Haken oder Schloss rechts neben der Überschrift
var _tiles: Dictionary[String, PictureButton] = {}
var _keys: Dictionary[String, Label] = {}  ## Fähigkeit -> ihre Taste, auf der Kachel
var _energies: Dictionary[String, Label] = {}  ## Fähigkeit -> ihre Energie, dahinter
var _signs: Dictionary[String, Label] = {}  ## obere Seite einer Wahl -> ihr Schild „oder“
var _buys: Dictionary[String, Label] = {}  ## nur auf der Seite „Klasse“: Feld -> sein Schild „1 Punkt“, zu sehen, solange man es lernen kann
var _advances: Dictionary[int, PictureButton] = {}  ## Zeitalter -> „Aufsteigen“ in seiner Spalte; zu sehen ist nur das nächste
var _levels: Array[Array] = []  ## nur auf der Seite „Magie“: je Stufe einer Verzauberung [nötige Forschung, Zeichen, Wirkung]
var _status: Label  ## Klasse, Stufe und Erfahrung
var _respec: PictureButton
var _news: Dictionary[String, String] = {}  ## Forschung -> news_of
var _pointed: String = ""  ## Kachel unter der Maus: id, ADVANCE oder RESPEC
var _asked: String = ""  ## Seite einer Wahl, die schon einmal angeklickt ist: Der nächste Klick gilt für immer
var _asked_at: int = 0  ## Uhrzeit des letzten Klicks darauf in Millisekunden
var _refresh_queued: bool = false


func setup(village: Village, inventory: Inventory, items: Dictionary, hero: Hero = null) -> void:
	_village = village
	_inventory = inventory
	_items = items
	_hero = hero
	_research = village.research if hero == null else hero
	_techs = filter_techs(_research.get_techs(), magic)
	_tile = TILES[page()]
	_ages = ages_of(_techs)
	if page() == "research":  # auch ohne eine Forschung: Dort steht „Aufsteigen“
		var number: int = 1
		while not _research.age_data(number).is_empty():
			if not _ages.has(number):
				_ages.append(number)
			number += 1
		_ages.sort()
	_frame = WindowFrame.open_in(self, PAGES[page()])
	_frame.custom_minimum_size = WINDOW
	if hero == null:
		var rare: Array = items.values().filter(func(item: Dictionary) -> bool: return float(item.get("research_value", 0.0)) > 0.0)
		_points = _add_amount(GameData.say("Forschungspunkte bringen Denkerhütte, Schreibstube, Ziele\nund seltene Rohstoffe im Dorf-Vorrat (%s)") % ", ".join(
			rare.map(func(item: Dictionary) -> String: return item["name"])), load("res://assets/ui/points.png"))
		for item_id: String in ["mana", "crystal"] if magic else []:
			_amounts[item_id] = _add_amount(items[item_id]["name"], ItemSlot.icon_of(items[item_id]))
		var data: Array = [GameData.BUILDINGS_PATH, GameData.UNITS_PATH, GameData.RECIPES_PATH].map(GameData.load_json)
		for id: String in _techs:
			_news[id] = news_of(id, data[0], data[1], data[2], items)
	else:
		_points = _add_text(_frame.head)
	_canvas = Control.new()
	_canvas.custom_minimum_size.x = AREA.x
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_tree)
	_frame.body.add_child(_canvas)
	_build()
	if magic:
		var rows: int = layout(_techs, _ages).values().map(func(cell: Vector3i) -> int: return cell.y + 1).max()
		_canvas.size_flags_vertical = Control.SIZE_FILL
		_canvas.custom_minimum_size.y = HEADER + rows * (_tile.y + GAP.y) - GAP.y + BELOW
		_add_enchantments(GameData.load_game(GameData.ENCHANTMENTS_PATH))
	if hero != null:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_frame.body.add_child(row)
		row.add_child(WindowFrame.image(ItemSlot.icon_of({"icon": hero.info("icon", "")}), TILE.y))
		_status = _add_text(row)
		_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_respec = _add_board(row, null, "Punkte neu verteilen", RESPEC)
		_respec.pressed.connect(func() -> void:
			if hero.respec(village, inventory):
				Sounds.ui("enchant"))
		_respec.theme_type_variation = &"QuietButton"
	_frame.show_help("")
	_frame.foot.custom_minimum_size.y = EXPLAIN
	_research.changed.connect(_queue_refresh)
	village.changed.connect(_queue_refresh)
	inventory.changed.connect(_queue_refresh)


## Welche der PAGES diese hier ist. So heißt auch die Taste, die sie öffnet und schließt.
func page() -> String:
	return "class_tree" if _hero != null else "magic" if magic else "research"


## Reiter statt des Titels. Ob es eine Klasse gibt, weiß erst die Figur (Player.setup).
func show_tabs(has_class: bool) -> void:
	if _frame != null:  # ohne Forschung oder Klasse gibt es diese Seite nicht
		tabs(_frame, page(), has_class, page_chosen.emit)


## Die Reiter der vier Seiten. chosen(id) wird beim Klick auf einen anderen gerufen.
static func tabs(frame: WindowFrame, current: String, has_class: bool, chosen: Callable) -> void:
	var names: Dictionary = PAGES.duplicate()
	if not has_class:
		names.erase("class_tree")
	frame.show_tabs(names, chosen)
	frame.choose_tab(current)


func open() -> void:
	visible = true
	_point_at("")
	_refresh()


func close() -> void:
	visible = false


## Nur Technik-Forschungen; Magie (category "magic") hat ihre eigene Seite.
static func filter_techs(techs: Dictionary, magic: bool) -> Dictionary:
	var result: Dictionary = {}
	for id: String in techs:
		if (String(techs[id].get("category", "")) == "magic") == magic:
			result[id] = techs[id]
	return result


## Jedes Zeitalter, in dem etwas zu erforschen ist, in der richtigen Reihenfolge.
static func ages_of(techs: Dictionary) -> Array[int]:
	var ages: Array[int] = []
	for tech: Dictionary in techs.values():
		if not ages.has(int(tech.get("age", 1))):
			ages.append(int(tech.get("age", 1)))
	ages.sort()
	return ages


## Platz je Forschung: x = Spalte (Zeitalter), y = Zeile, z = wie oft eingerückt. Folgen stehen direkt unter ihrer Voraussetzung, bei zweien in
## derselben Spalte unter der letzten. In der Spalte des Zeitalters next bleibt oben eine Zeile für „Aufsteigen“ frei.
static func layout(techs: Dictionary, ages: Array[int], next: int = 0) -> Dictionary[String, Vector3i]:
	var cells: Dictionary[String, Vector3i] = {}
	for column: int in ages.size():
		var here: Array = techs.keys().filter(func(id: String) -> bool: return int(techs[id].get("age", 1)) == ages[column])
		var first: int = int(ages[column] == next) - cells.size()
		for circle: bool in [false, true]:  # was im Kreis voneinander abhängt, hat keinen Anfang und kommt zuletzt (test_data meldet es)
			for id: String in here:
				if not cells.has(id) and (circle or not _requires(techs[id]).any(func(needed: String) -> bool: return needed in here)):
					_place(id, Vector3i(column, first, 0), here, techs, cells)
	return cells


## at.y zählt von der Zahl aller schon gesetzten Forschungen aus.
static func _place(id: String, at: Vector3i, here: Array, techs: Dictionary, cells: Dictionary[String, Vector3i]) -> void:
	cells[id] = at + Vector3i(0, cells.size(), 0)
	for follower: String in here:
		var needed: Array = _requires(techs[follower]).filter(func(other: String) -> bool: return other in here)
		if not cells.has(follower) and id in needed and needed.all(func(other: String) -> bool: return cells.has(other)):
			_place(follower, at + Vector3i(0, 0, 1), here, techs, cells)


static func _requires(tech: Dictionary) -> Array:
	return tech.get("requires", [])


## Lage und Größe einer Kachel auf der Fläche. Die Spalten stehen mittig.
static func node_rect(cell: Vector3i, columns: int, tile: Vector2 = TILE) -> Rect2:
	var step: float = floorf(minf(tile.x + GAP.x, (AREA.x - 2.0 * MARGIN + GAP.x) / columns))
	var left: float = floorf((AREA.x - columns * step + GAP.x) / 2.0)
	var inset: float = cell.z * INDENT
	return Rect2(left + cell.x * step + inset, HEADER + cell.y * (tile.y + GAP.y), step - GAP.x - inset, tile.y)


## Linien von den Voraussetzungen, je [Voraussetzung, Forschung, Punkte]: in derselben Spalte ein Winkel links an den Kacheln entlang, aus der
## Spalte davor durch den Zwischenraum, jede Voraussetzung in eigener Spur. Wo kein Weg frei ist, nennt sie nur die Zeile unten.
static func lines(techs: Dictionary, cells: Dictionary[String, Vector3i], columns: int, tile: Vector2 = TILE) -> Array[Array]:
	var result: Array[Array] = []
	for id: String in cells:
		for needed: String in _requires(techs[id]):
			if cells.has(needed) and _is_way_free(cells[needed], cells[id], cells):
				result.append([needed, id])
	for line: Array in result:
		var from: Rect2 = node_rect(cells[line[0]], columns, tile)
		var to: Rect2 = node_rect(cells[line[1]], columns, tile)
		var end := Vector2(to.position.x, to.get_center().y)
		if cells[line[0]].x == cells[line[1]].x:
			var side: float = from.position.x + INDENT / 2.0
			line.append(PackedVector2Array([Vector2(side, from.end.y), Vector2(side, end.y), end]))
		else:
			var start := Vector2(from.end.x, from.get_center().y)
			var sources: Array = _lanes(cells[line[1]].x, result, cells)
			var apart: float = minf(LANE, (GAP.x - LANE) / maxi(1, sources.size() - 1))
			var lane: float = start.x + GAP.x / 2.0 + (sources.find(line[0]) - (sources.size() - 1) / 2.0) * apart
			line.append(PackedVector2Array([start, Vector2(lane, start.y), Vector2(lane, end.y), end]))
	return result


## Voraussetzungen, deren Linien von links in diese Spalte führen, in der Reihenfolge ihrer Spuren. Steht eine auf der Höhe einer Kachel, zu der
## eine andere führt, kommt sie weiter links: Sonst sähen beide Linien aus wie eine.
static func _lanes(column: int, all: Array[Array], cells: Dictionary[String, Vector3i]) -> Array:
	var rest: Array = cells.keys().filter(func(id: String) -> bool:
		return cells[id].x == column - 1 and all.any(func(line: Array) -> bool: return line[0] == id and cells[line[1]].x == column))
	var result: Array = []
	while not rest.is_empty():
		var free: Array = rest.filter(func(id: String) -> bool:
			return not all.any(func(line: Array) -> bool: return line[0] == id and cells[line[1]].x == column \
				and rest.any(func(other: String) -> bool: return other != id and cells[other].y == cells[line[1]].y)))
		result.append(rest[0] if free.is_empty() else free[0])
		rest.erase(result.back())
	return result


## Aus der Spalte davor immer. In derselben Spalte nur, wenn alles dazwischen weiter eingerückt ist.
static func _is_way_free(from: Vector3i, to: Vector3i, cells: Dictionary[String, Vector3i]) -> bool:
	return to.x == from.x + 1 or (to.x == from.x and cells.values().all(func(cell: Vector3i) -> bool:
		return cell.x != from.x or cell.y <= from.y or cell.y > to.y or cell.z > from.z))


## Bild einer Forschung oder eines Feldes im Klassenbaum: das genannte, sonst das der Fähigkeit, sonst das der Fähigkeit, die es verbessert
## (Wirkung auf einen Wert wie "fireball.radius").
static func picture_of(tech: Dictionary, techs: Dictionary) -> Texture2D:
	if tech.has("icon"):
		return ItemSlot.icon_of(tech)
	var ability: Dictionary = tech.get("ability", {})
	for effect: Dictionary in tech.get("effects", []):
		if ability.is_empty() and "." in effect["stat"]:
			ability = techs.get(effect["stat"].get_slice(".", 0), {}).get("ability", {})
	return AbilitySlot.icon_of(ability)


## Was diese Forschung freischaltet: Gebäude, Einheiten und Rezepte, die sie nennen ("requires_tech"), z. B. „Neu: Schmiede, Speerträger,
## Bronze-Spitzhacke und vier weitere Rezepte.“ mit einem Leerzeichen davor; "" = nichts davon.
static func news_of(tech_id: String, buildings: Dictionary, units: Dictionary, recipes: Dictionary, items: Dictionary) -> String:
	const NUMBERS: Array[String] = ["zwei", "drei", "vier", "fünf", "sechs", "sieben", "acht", "neun", "zehn", "elf", "zwölf"]
	var needs_it := func(entry: Dictionary) -> bool: return entry.get("requires_tech", "") == tech_id
	var names: Array = (buildings.values() + units.values()).filter(needs_it).map(func(entry: Dictionary) -> String: return entry["name"])
	var made: Array = []
	for recipe: Dictionary in recipes.values().filter(needs_it):
		var item_name: String = items[recipe["result"]["item"]]["name"]
		if not item_name in made:  # Glas gibt es auf zwei Arten
			made.append(item_name)
	var rest: int = made.size() - 1
	if rest > 3:  # alle fünf Werkzeuge einer Stufe füllten die Zeile
		made = [made[0], GameData.say("%s weitere Rezepte") % (GameData.say(NUMBERS[rest - 2]) if rest - 2 < NUMBERS.size() else str(rest))]
	return "" if names.is_empty() and made.is_empty() else " " + GameData.say("Neu: %s.") % Research.listed(names + made)


## Wie viel davon im Dorf-Vorrat und im Inventar ist (so wird auch bezahlt).
func _have(id: String) -> int:
	return floori(_research.points) if id == CostRow.POINTS else _village.get_stock(id) + _inventory.count(id)


## Mehrere Änderungen in einem Bild (z. B. Bezahlen) zeigen den Baum nur einmal neu, und nie mitten im Knopfdruck.
func _queue_refresh() -> void:
	if visible and not _refresh_queued:
		_refresh_queued = true
		_refresh.call_deferred()


func _refresh() -> void:
	_refresh_queued = false
	if not visible:
		return
	_points.text = str(floori(_research.points)) if _hero == null else GameData.say("Freie Klassenpunkte: %d") % floori(_research.points)
	for item_id: String in _amounts:
		_amounts[item_id].text = str(_have(item_id))
	_refresh_columns()
	var next: int = _research.age + 1 if _advances.has(_research.age + 1) else 0
	if next != _next:
		_next = next
		_arrange()
	for id: String in _tiles:
		_refresh_tile(id)
	if next > 0:
		_refresh_advance()
	if _hero != null:
		_refresh_hero()
	for level: Array in _levels:
		var known: bool = _research.researched.has(level[0])
		level[1].texture = load("res://assets/ui/%s.png" % ("check" if known else "lock"))
		level[2].add_theme_color_override("font_color", WindowFrame.DONE if known else WindowFrame.TEXT)
	_describe()
	_canvas.queue_redraw()


## Nur einmal: Ein Neubau mitten im Klick (z. B. weil gerade ein Dorfbewohner abliefert) würde ihn verschlucken. Danach ändert _refresh nur
## Lage, Zahlen und Farben.
func _build() -> void:
	for column: int in _ages.size():
		var top: Rect2 = node_rect(Vector3i(column, 0, 0), _ages.size(), _tile)
		var header := Label.new()
		header.text = _research.age_name(_ages[column])
		header.theme_type_variation = &"ColumnLabel"
		header.position = Vector2(top.position.x + 2.0, 5.0)
		_canvas.add_child(header)
		_headers.append(header)
		var mark: TextureRect = WindowFrame.image(null, 18.0)
		mark.position = Vector2(top.end.x - 22.0, 9.0)
		_canvas.add_child(mark)
		_marks.append(mark)
		if page() == "research" and _ages[column] > 1:
			var board: PictureButton = _add_board(_canvas, ItemSlot.icon_of(_research.age_data(_ages[column])), "Aufsteigen", ADVANCE)
			board.custom_minimum_size = top.size  # bei fünf Spalten ist sie schmaler
			board.position = top.position
			board.size = top.size
			board.pressed.connect(func() -> void:
				if _research.advance(_village, _inventory):
					Sounds.ui("new_age")
					advanced.emit())
			_advances[_ages[column]] = board
	for id: String in _techs:
		var tile := PictureButton.new(picture_of(_techs[id], _techs), String(_techs[id].get("name", id)), Vector2.ZERO, _tile.y - AROUND, true, PRICES[page()])
		tile.title.add_theme_font_size_override("font_size", 14 if _tile == TILE else 17)  # auf der schmalen stößt ein langer Name sonst ans Schloss
		if _tile != TILE:  # neben einem großen Bild braucht die Schrift mehr Abstand
			(tile._picture.get_parent() as BoxContainer).add_theme_constant_override("separation", 10)
		_explain_at(tile, id)
		tile.pressed.connect(_choose.bind(id))
		_canvas.add_child(tile)
		_tiles[id] = tile
		if _hero != null:
			tile.note.add_theme_font_size_override("font_size", 14)
			tile.show_note(_techs[id].get("brief", ""))
			_buys[id] = _add_text(tile, 0, &"PointSign")
			_buys[id].text = "1 Punkt"
			_buys[id].set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 8)
			if _techs[id].has("ability"):  # darunter: mit welcher Taste und wie viel Energie
				tile.cost.visible = true
				tile.cost.get_parent().move_child(tile.cost, -1)
				_keys[id] = _add_text(tile.cost, 0, &"KeyCap")
				tile.cost.add_child(WindowFrame.image(load("res://assets/ui/energy.png"), 18.0))
				_energies[id] = _add_text(tile.cost, 14)
	for id: String in _techs:
		if _research.rivals(id).any(func(rival: String) -> bool: return _tiles.has(rival) and not _signs.has(rival)):
			var board: Label = _add_text(_canvas)
			board.text = GameData.say("oder")
			board.theme_type_variation = &"SignLabel"
			board.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			board.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			board.size = SIGN
			_signs[id] = board


## Beim ersten Öffnen und nach jedem Aufstieg: „Aufsteigen“ rückt eine Spalte weiter, und dort rutscht alles eine Zeile nach unten.
func _arrange() -> void:
	var cells: Dictionary[String, Vector3i] = layout(_techs, _ages, _next)
	_lines = lines(_techs, cells, _ages.size(), _tile)
	for id: String in _tiles:
		var rect: Rect2 = node_rect(cells[id], _ages.size(), _tile)
		_tiles[id].position = rect.position
		_tiles[id].custom_minimum_size = rect.size  # ohne sie hält die Kachel sich für winzig und verkleinert die Bilder im Preis (CostRow.fit)
		_tiles[id].size = rect.size
		if _signs.has(id):
			_signs[id].position = rect.end + Vector2(-SIGN_FROM_RIGHT, GAP.y / 2.0) - SIGN / 2.0
	for number: int in _advances:
		_advances[number].visible = number == _next


## Das laufende Zeitalter ist gold, frühere sind hell, künftige leise mit Schloss. Den Haken bekommt ein früheres erst, wenn darin nichts mehr
## offen ist. Bei der Klasse läuft die höchste erreichte Stufe.
func _refresh_columns() -> void:
	var now: int = _research.age if _hero == null else _ages.filter(func(level: int) -> bool: return level <= _hero.age).max()
	for column: int in _ages.size():
		var age: int = _ages[column]
		_headers[column].add_theme_color_override("font_color", WindowFrame.GOLD if age == now else WindowFrame.TEXT if age < now else WindowFrame.QUIET)
		_marks[column].texture = load("res://assets/ui/lock.png") if age > now else load("res://assets/ui/check.png") if age < now and _is_done(age) else null


## Ist in diesem Zeitalter alles erforscht? Die andere Seite einer Wahl zählt nicht mit, sie geht ja nicht mehr.
func _is_done(age: int) -> bool:
	return _techs.keys().all(func(id: String) -> bool:
		return int(_techs[id].get("age", 1)) != age or _research.researched.has(id) or _research.rivals(id).any(func(rival: String) -> bool: return _research.researched.has(rival)))


## Drei Zustände (PictureButton.set_state): fertig, gesperrt, und was jetzt geht. Das bleibt auch blau, wenn nur am Preis etwas fehlt, die Zahl
## ist dann orange. Fehlt das Zeitalter, steht das Schloss über der Spalte. In der Klasse geht nur etwas, solange Punkte frei sind.
func _refresh_tile(id: String) -> void:
	var tile: PictureButton = _tiles[id]
	var tech: Dictionary = _techs[id]
	var done: bool = _research.researched.has(id)
	var later: bool = int(tech.get("age", 1)) > _research.age
	var lost: bool = not done and _research.rivals(id).any(func(rival: String) -> bool: return _research.researched.has(rival))
	var closed: bool = lost or not done and (later or not _requires(tech).all(func(needed: String) -> bool: return _research.researched.has(needed)))
	var now: bool = _hero == null or _hero.points >= 1.0
	tile.set_state(PictureButton.State.DONE if done else PictureButton.State.LOCKED if closed else PictureButton.State.READY if now else PictureButton.State.OPEN,
		done or not later)
	tile.disabled = not _research.research_problem(id, _village, _inventory).is_empty()
	tile.cost.modulate.a = FADED if closed else 1.0
	tile.note.modulate.a = tile.cost.modulate.a
	if _hero == null:
		tile.show_cost(tech.get("cost", {}), func(item_id: String) -> int: return 1 << 30 if done or closed else _have(item_id), int(tech.get("points", 0)))
		tile.cost.visible = not done  # bezahlt ist bezahlt
		if lost:
			tile.show_note("nicht gewählt")
			tile.note.modulate.a = 1.0  # der Grund, kein blasser Preis
		elif _asked == id and not tile.disabled:
			tile.show_note("noch einmal klicken", true)
		if _signs.has(id):
			_signs[id].self_modulate = WindowFrame.QUIET if done or closed else WindowFrame.GOLD
	else:
		_buys[id].visible = now and not done and not closed
	if _keys.has(id):  # Verbesserungen ändern die Energie, die Einstellungen die Taste
		var ability: Dictionary = _hero.ability(id)
		_keys[id].text = Controls.text_of("ability_%d" % int(ability["slot"]), "short")
		_energies[id].text = str(roundi(ability["energy"]))


## Fehlt eine Forschung, hängt ein Schloss daran: Mit Sammeln allein geht es dann nicht weiter. Welche, steht beim Zeigen in der Zeile unten.
func _refresh_advance() -> void:
	var board: PictureButton = _advances[_next]
	var next: Dictionary = _research.next_age()
	_enable_board(board, _research.advance_problem(_village, _inventory).is_empty())
	board.show_cost(next.get("advance_cost", {}), _have)
	board.show_badge("" if next.get("required_techs", []).all(func(needed: String) -> bool: return _research.researched.has(needed)) else "lock")


func _refresh_hero() -> void:
	_status.text = "%s, %s · %s" % [_hero.info("name", "?"), _hero.age_name(_hero.age), _hero.advance_problem(_village, _inventory)]
	var problem: String = _hero.respec_problem(_village, _inventory)
	_enable_board(_respec, problem.is_empty())
	if _hero.respec_cost().values().any(func(amount: int) -> bool: return amount > 0):
		_respec.show_cost(_hero.respec_cost(), _have)
	else:
		_respec.show_note(problem)


## Auf dem hellen Brett ist die Schrift dunkel, auf dem dunklen und dem gesperrten hell.
func _enable_board(board: PictureButton, on: bool) -> void:
	board.disabled = not on
	board.cost.ink = board.get_theme_color("font_color" if on else "font_disabled_color")
	board.title.add_theme_color_override("font_color", board.cost.ink)


## Ein Klick erforscht. „Eins von beiden“ gilt für immer und braucht zwei, ein Doppelklick zählt als einer.
func _choose(id: String) -> void:
	var sure: bool = _asked == id and Time.get_ticks_msec() - _asked_at >= BuildMode.DOUBLE_CLICK
	_asked_at = Time.get_ticks_msec()  # auch wer schnell weiterklickt, hat die Frage noch nicht gelesen
	if sure or _research.rivals(id).is_empty():
		if _research.research(id, _village, _inventory):
			Sounds.ui("research_done")
	elif _asked != id:
		Sounds.ui("click")
		_ask(id)


## Die Frage steht auf der Kachel und in der Zeile unten. "" = vergessen.
func _ask(id: String) -> void:
	var before: String = _asked
	_asked = id
	for side: String in [before, id]:
		if _tiles.has(side):
			_refresh_tile(side)
	_describe()


## Die Zeile unten erklärt, worauf die Maus zeigt oder was mit den Pfeiltasten gewählt ist.
func _explain_at(tile: PictureButton, id: String) -> void:
	tile.mouse_entered.connect(_point_at.bind(id))
	tile.mouse_exited.connect(_point_at.bind(""))
	tile.focus_mode = Control.FOCUS_ALL
	tile.focus_entered.connect(func() -> void:
		if tile.has_focus(true):  # ein Klick vergäße sonst die Frage „noch einmal klicken“
			_point_at(id))
	tile.focus_exited.connect(func() -> void:
		if not tile.is_hovered():
			_point_at(""))


func _point_at(id: String) -> void:
	_pointed = id
	_ask("")


## Zeile unten: was die Kachel unter der Maus bringt und was ihr noch im Weg steht, sonst leise die Hilfe.
func _describe() -> void:
	var text: String = GameData.say(HELP) % [GameData.say("erforschen" if _hero == null else "lernen"), page()]
	var problem: String = ""
	if _pointed == ADVANCE:
		text = GameData.say("Aufsteigen: %s") % _research.next_age().get("name", "?")
		problem = _research.advance_problem(_village, _inventory)
		if problem.is_empty():
			problem = "bereit zum Aufstieg"
	elif _pointed == RESPEC:
		text = GameData.say("Punkte neu verteilen: Alle Klassenpunkte sind wieder frei, die Rohstoffe sind weg.")
		problem = _hero.respec_problem(_village, _inventory)
	elif not _pointed.is_empty():
		var tech: Dictionary = _techs[_pointed]
		text = "%s: %s" % [tech.get("name", _pointed), tech.get("description", "") + _news[_pointed] if _hero == null else _hero.description(_pointed)]
		var rivals: Array = _research.rivals(_pointed)
		var sides: Array = _techs.keys().filter(func(id: String) -> bool: return id == _pointed or id in rivals)  # von oben nach unten
		if sides.size() > 1 and not sides.any(func(id: String) -> bool: return _research.researched.has(id)):
			text += " " + GameData.say("Nur eins von beiden: %s.") % GameData.say(" oder ").join(sides.map(func(id: String) -> String: return _techs[id]["name"]))
		problem = _research.research_problem(_pointed, _village, _inventory)
		if _research.researched.has(_pointed):
			problem = GameData.say("erforscht" if _hero == null else "gelernt")
	if not problem.is_empty():  # „(Nur im Kampf · Ab Stufe 4)“ statt zwei Klammern hintereinander
		text = "%s · %s)" % [text.trim_suffix(")"), GameData.say(problem)] if text.ends_with(")") else "%s (%s)" % [text, GameData.say(problem)]
	var asks: bool = not _asked.is_empty() and problem.is_empty()
	if asks:
		text = GameData.say("Noch einmal klicken: %s gilt für immer, %s fällt weg.") % [_techs[_asked]["name"], _techs[_research.rivals(_asked)[0]]["name"]]
	_frame.foot.font_size = 14 if _pointed.is_empty() else 15
	_frame.foot.ink = WindowFrame.MISSING if asks else WindowFrame.QUIET if _pointed.is_empty() else WindowFrame.TEXT
	_frame.foot.say(text)


func _draw_tree() -> void:
	var field: StyleBox = get_theme_stylebox("panel", "Slot")
	for column: int in _ages.size():
		var top: Rect2 = node_rect(Vector3i(column, 0, 0), _ages.size(), _tile)
		_canvas.draw_style_box(field, Rect2(top.position.x - MARGIN, 0.0, top.size.x + 2.0 * MARGIN, _canvas.size.y))
	for done: bool in [false, true]:  # die grünen liegen oben
		for line: Array in _lines:
			if _research.researched.has(line[0]) == done:
				_canvas.draw_polyline(line[2], WindowFrame.DONE if done else LINE_COLOR, 2.0)


func _add_text(parent: Control, font_size: int = 0, kind: StringName = &"", text: String = "") -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = kind
	if font_size > 0:
		label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


## Wie viel davon da ist, rechts im Tuch: Bild und Zahl, beim Zeigen auch der Name.
func _add_amount(text: String, icon: Texture2D) -> Label:
	var pair := HBoxContainer.new()
	pair.tooltip_text = text
	pair.add_child(WindowFrame.image(icon, 22.0))
	_frame.head.add_child(pair)
	return _add_text(pair)


## Unter den Forschungen steht, was sie bringen: je Verzauberung eine Karte mit Bild, wohin sie passt und was jede Stufe bringt.
func _add_enchantments(enchantments: Dictionary) -> void:
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 10)
	_frame.body.add_child(heading)
	_add_text(heading, 0, &"ColumnLabel", "Verzauberungen")
	_add_text(heading, 0, &"QuietLabel", "Damit verzauberst du deine Ausrüstung am Runentisch.")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(GAP.x - 2.0 * MARGIN))
	_frame.body.add_child(row)
	for enchantment: Dictionary in enchantments.values():
		var card := PanelContainer.new()
		card.theme_type_variation = &"SaveCard"
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(card)
		var lines_box := VBoxContainer.new()
		lines_box.add_theme_constant_override("separation", 6)
		card.add_child(lines_box)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 10)
		lines_box.add_child(top)
		top.add_child(WindowFrame.image(ItemSlot.icon_of(enchantment), 64.0))
		var names := VBoxContainer.new()
		names.alignment = BoxContainer.ALIGNMENT_CENTER
		names.add_theme_constant_override("separation", 0)
		top.add_child(names)
		_add_text(names, 17, &"", enchantment["name"])
		_add_text(names, 14, &"QuietLabel", GameData.say("passt auf: %s") % ", ".join(
			enchantment["applies_to"].map(func(kind: String) -> String: return GameData.say(Equipment.SLOT_NAMES[kind]))))
		var about: Label = _add_text(lines_box, 14, &"", enchantment["description"])
		about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		about.custom_minimum_size.y = 44.0  # zwei Zeilen: So fangen die Stufen auf jeder Karte gleich hoch an
		for level: int in enchantment["levels"].size():
			var step: Dictionary = enchantment["levels"][level]
			var line := HBoxContainer.new()
			lines_box.add_child(line)
			var mark: TextureRect = WindowFrame.image(null, 18.0)
			line.add_child(mark)
			_add_text(line, 14, &"", Enchanting.NUMERALS[level]).custom_minimum_size.x = 20.0
			var effect: Label = _add_text(line, 14, &"", Enchanting.effect_text(step))
			effect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_add_text(line, 14, &"QuietLabel", _techs.get(step["requires_tech"], {}).get("name", ""))
			_levels.append([step["requires_tech"], mark, effect])


## Eine Kachel, die wie ein Brett aussieht.
func _add_board(parent: Control, icon: Texture2D, text: String, id: String) -> PictureButton:
	var board := PictureButton.new(icon, text, TILE, TILE.y - AROUND if icon != null else 0.0, true, PRICES[page()])
	board.theme_type_variation = &""
	board.title.add_theme_font_size_override("font_size", 15)
	_explain_at(board, id)
	parent.add_child(board)
	return board
