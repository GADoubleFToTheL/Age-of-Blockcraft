class_name ResearchTree
extends Control
## Seite „Forschung“ (Taste R): je Zeitalter eine Spalte, darin eine Kachel je Forschung, ihre Folgen direkt darunter. Ein Klick erforscht.
## „Aufsteigen“, ein breites Brett, steht oben in der nächsten Spalte und ist golden, sobald der Klick etwas tut. Die Anordnung kommt von selbst aus data/techs.json (siehe layout).
## Mit magic = true ist es die Seite „Magie“ (Taste M): nur Magie-Forschungen, kein Aufstieg, im Kopf auch Mana und Kristall, darunter die
## Verzauberungen, für die man das alles erforscht.
## Mit hero ist es die Seite „Klasse“ (Taste K, data/classes.json): Spalten nach Stufe, darunter Erfahrung und Umlernen.
## Alle Seiten sind gleich groß und haben dieselben Reiter im Tuch: So bleiben die Reiter beim Wechseln unter der Maus.

signal page_chosen(id: String)  ## Klick auf einen anderen Reiter (PAGES)
signal advanced  ## Klick auf „Aufsteigen“ hat geklappt; Research.changed war schon
signal demo_ended  ## … und alles dafür war da, aber hier endet die Probefassung

const PAGES: Dictionary[String, String] = {"research": "Forschung", "magic": "Magie", "class_tree": "Klasse", "goals": "Ziele"}  ## Ziele: GoalsWindow
const WINDOW := Vector2(1128, 624)  ## mehr passt nicht in 1152 × 648 Punkte
const AREA := Vector2(1060, 452)  ## davon innen frei, über der Zeile mit der Erklärung (ExplainRow)
const TILE := Vector2(240, 52)  ## ab fünf Spalten werden sie schmaler
const TILES: Dictionary[String, Vector2] = {"research": TILE, "magic": Vector2(338, 72), "class_tree": Vector2(338, 96)}  ## wenige Spalten: große Bilder
const AROUND: float = 16.0  ## um so viel ist ein Bild kleiner als seine Kachel hoch
const ABOUT: float = 80.0  ## Seite „Magie“, stehen alle nebeneinander: Darunter ist auf der Kachel noch Platz für einen Satz
const PRICES: Dictionary[String, float] = {"research": 16.0, "magic": 24.0, "class_tree": 16.0}  ## Bilder im Preis
const GAP := Vector2(38, 8)  ## von Kachel zu Kachel; zwischen zwei Spalten so breit, dass man jeder Linie mit den Augen folgen kann
const HEADER: float = 32.0
const BEFORE: float = 14.0  ## so weit reicht das Feld einer Spalte links über ihre Kacheln hinaus, dort laufen die Klammern …
const MARGIN: float = 6.0  ## … so weit rechts …
const BELOW: float = 12.0  ## … und auf der Seite „Magie“ unter die letzte
const LINE := Color("c3b7a2")  ## heller Sand: Hier geht es gerade weiter
const SHUT := Color("6b4e35")  ## dunkelbraun: Hier geht es noch nicht weiter
const EDGE := Color("120b07")  ## dunkler Rand jeder Linie
const LINE_WIDTH: float = 4.0
const LANE: float = 10.0  ## Abstand zweier Linien, die nebeneinander laufen
const CURVE: float = 7.0  ## Ecken einer Linie sind rund: ein Weg, keine Leitung
const BOARD := Vector4(11, 5, 3, 6)  ## so weit ragt „Aufsteigen“ über den Platz einer Kachel hinaus: links, oben, rechts, unten
const LIFT: float = 3.0  ## … und so viel höher als die Mitte steht darauf alles: Unten ist das Brett dicker
const SIGN := Vector2(46, 17)  ## Schild „oder“ auf der Fuge zwischen den beiden Seiten einer Wahl …
const SIGN_FROM_RIGHT: float = 58.0  ## … seine Mitte: dort verdeckt es weder Preis noch Schloss
const OVER: int = 6  ## so weit hängen die blauen Fähnchen („1 Punkt“, „bereit“) über die Ecke ihrer Kachel oder Spalte
const KEYS: String = "{%s} oder {release_mouse}: schließen"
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
var _ways: Dictionary[String, Array] = {}  ## Voraussetzung -> ihre Linien, je [Forschung, Punkte mit runden Ecken]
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
var _full_sign: Label  ## Probefassung: „Im vollen Spiel“, quer über die Spalten, die man hier nie erreicht
var _ready_signs: Dictionary[int, Label] = {}  ## Zeitalter -> das Schild „bereit“ über seiner Spalte, dort, wo sonst das Schloss hängt
var _abouts: Dictionary[String, Label] = {}  ## nur auf der Seite „Magie“: Forschung -> der Satz auf ihrer Kachel, was sie bringt
var _stones: Array[Array] = []  ## nur dort: je Verzauberung [Runenstein, Schloss darauf, Name, Stufen], je Stufe [nötige Forschung, Haken, Nummer, Wirkung]
var _next_mark: Panel  ## goldener Beschlag auf der Kachel, die unten „Als Nächstes“ heißt
var _explain: ExplainRow
var _respec: PictureButton
var _news: Dictionary[String, String] = {}  ## Forschung -> news_of
var _up: String = ""  ## _next_up beim letzten _refresh: Es zu suchen dauert länger als alles andere beim Zeigen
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
	_ages = ages_of(_techs, magic and _techs.size() <= 4)  # vier passen nebeneinander, ab der fünften stehen sie nach Zeitalter untereinander
	if magic and _ages.size() == _techs.size():
		_tile.y += ABOUT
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
		_points = _add_amount(GameData.say("Forschungspunkte bringen Denkerhütte, Ziele\nund Bronze im Dorf-Vorrat") if Program.demo \
			else GameData.say("Forschungspunkte bringen Denkerhütte, Schreibstube, Ziele\nund seltene Rohstoffe im Dorf-Vorrat (%s)") % ", ".join(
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
	_explain = ExplainRow.new()
	_explain.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_explain.keys.say(GameData.say(KEYS) % page())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_frame.body.add_child(row)
	row.add_child(_explain)
	if hero != null:
		_respec = _add_board(row, null, "Punkte neu verteilen", RESPEC)
		_respec.theme_type_variation = &"QuietButton"
		_respec.pressed.connect(func() -> void:
			if hero.respec(village, inventory):
				Sounds.ui("enchant"))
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


## Jedes Zeitalter, in dem etwas zu erforschen ist, in der richtigen Reihenfolge: je eine Spalte. each = für jede Forschung eine eigene.
static func ages_of(techs: Dictionary, each: bool = false) -> Array[int]:
	var ages: Array[int] = []
	for tech: Dictionary in techs.values():
		if each or not ages.has(int(tech.get("age", 1))):
			ages.append(int(tech.get("age", 1)))
	ages.sort()
	return ages


## Platz je Forschung: x = Spalte (Zeitalter), y = Zeile, z = wie viele Voraussetzungen in derselben Spalte darüber stehen. Folgen stehen
## direkt unter ihrer Voraussetzung, bei zweien in derselben Spalte unter der letzten, sonst gilt die Reihenfolge der Datei. Nur in der ersten
## Spalte steht oben, was in der zweiten zuerst weitergeht: So kreuzt sich keine Linie. In der Spalte des Zeitalters next bleibt oben eine
## Zeile für „Aufsteigen“ frei. Hat ein Zeitalter mehrere Spalten, stehen seine Forschungen nebeneinander. Im Klassenbaum nennt jedes Feld seine
## Zeile selbst ("row"): Dort steht jede Folge auf der Höhe dessen, was sie braucht, auch wenn die Spalte davor weniger Felder hat.
static func layout(techs: Dictionary, ages: Array[int], next: int = 0) -> Dictionary[String, Vector3i]:
	var cells: Dictionary[String, Vector3i] = {}
	for column: int in ages.size():
		var of_age := func(number: int) -> Array: return techs.keys().filter(func(id: String) -> bool: return int(techs[id].get("age", 1)) == number)
		var here: Array = of_age.call(ages[column])
		var after: Array = of_age.call(ages[1]) if column == 0 and ages.size() > 1 else []
		var rank: Dictionary = {}
		for i: int in here.size():
			rank[here[i]] = _leads_to(here[i], here, after, techs) * here.size() + i  # gleich weit: wie in der Datei
		here.sort_custom(func(a: String, b: String) -> bool: return rank[a] < rank[b])
		var first: int = int(ages[column] == next) - cells.size()
		for circle: bool in [false, true]:  # was im Kreis voneinander abhängt, hat keinen Anfang und kommt zuletzt (test_data meldet es)
			for id: String in here:
				if not cells.has(id) and (circle or not _requires(techs[id]).any(func(needed: String) -> bool: return needed in here)):
					_place(id, Vector3i(column, first, 0), here, techs, cells)
	for id: String in cells:
		var aside: int = mini(cells[id].y, ages.count(ages[cells[id].x]) - 1)
		cells[id] += Vector3i(aside, -aside, 0)
		cells[id].y = int(techs[id].get("row", cells[id].y))
	return cells


## Die wievielte Forschung der nächsten Spalte (after) die erste ist, zu der es von dieser weitergeht, auch über Folgen in ihrer Spalte (here);
## after.size(), wenn keine. Die beiden Seiten einer Wahl zählen zusammen, sie müssen untereinander stehen.
static func _leads_to(id: String, here: Array, after: Array, techs: Dictionary) -> int:
	var choice: String = techs[id].get("choice", "")
	var family: Array = here.filter(func(other: String) -> bool: return other == id or not choice.is_empty() and techs[other].get("choice", "") == choice)
	for member: String in family:  # wächst beim Durchgehen
		for follower: String in here + after:
			if member in _requires(techs[follower]) and not follower in family:
				family.append(follower)
	for i: int in after.size():
		if after[i] in family:
			return i
	return after.size()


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
	var around: float = GAP.x - BEFORE - MARGIN
	var step: float = floorf(minf(tile.x + GAP.x, (AREA.x + around) / columns))
	var left: float = floorf((AREA.x + around - columns * step) / 2.0) + BEFORE
	return Rect2(left + cell.x * step, HEADER + cell.y * (tile.y + GAP.y), step - GAP.x, tile.y)


## Das Feld einer Spalte bis hinunter zur ersten Kachel.
static func column_rect(column: int, columns: int, tile: Vector2 = TILES["class_tree"]) -> Rect2:
	var top: Rect2 = node_rect(Vector3i(column, 0, 0), columns, tile)
	return Rect2(top.position.x - BEFORE, 0.0, top.size.x + BEFORE + MARGIN, top.end.y)


## Linien von den Voraussetzungen, je [Voraussetzung, Forschung, Punkte]: zur Kachel direkt darunter ein kurzer Steg, in derselben Spalte weiter
## unten eine Klammer links an den Kacheln entlang, aus der Spalte davor durch den Zwischenraum, jede Voraussetzung in eigener Spur. Wo kein Weg
## frei ist, nennt sie nur die Zeile unten.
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
		if cells[line[0]].x < cells[line[1]].x:
			var start := Vector2(from.end.x, from.get_center().y)
			var sources: Array = _lanes(cells[line[1]].x, result, cells)
			var free: Vector2 = Vector2(start.x + MARGIN, end.x - BEFORE)  # zwischen den Feldern
			var apart: float = minf(LANE, (free.y - free.x + LINE_WIDTH) / maxi(1, sources.size() - 1))
			var lane: float = (free.x + free.y) / 2.0 + (sources.find(line[0]) - (sources.size() - 1) / 2.0) * apart
			line.append(PackedVector2Array([start, end] if start.y == end.y else [start, Vector2(lane, start.y), Vector2(lane, end.y), end]))
		elif cells[line[0]].y + 1 == cells[line[1]].y:
			var side: float = from.position.x + PictureButton.INSET + (tile.y - AROUND) / 2.0  # von Bild zu Bild
			line.append(PackedVector2Array([Vector2(side, from.end.y), Vector2(side, to.position.y)]))
		else:  # unten hinaus und oben hinein: In der Mitte kommt die Linie aus der Spalte davor an
			var side: float = from.position.x - BEFORE + LINE_WIDTH
			line.append(PackedVector2Array([Vector2(from.position.x, from.end.y - LANE - LINE_WIDTH), Vector2(side, from.end.y - LANE - LINE_WIDTH),
				Vector2(side, to.position.y + LANE + LINE_WIDTH), Vector2(to.position.x, to.position.y + LANE + LINE_WIDTH)]))
	return result


## Dieselben Punkte mit runden Ecken.
static func _rounded(points: PackedVector2Array) -> PackedVector2Array:
	var result := PackedVector2Array([points[0]])
	for i: int in range(1, points.size() - 1):
		var before: Vector2 = points[i].move_toward(points[i - 1], minf(CURVE, points[i].distance_to(points[i - 1]) / 2.0))
		var after: Vector2 = points[i].move_toward(points[i + 1], minf(CURVE, points[i].distance_to(points[i + 1]) / 2.0))
		for step: int in 7:
			result.append(before.lerp(points[i], step / 6.0).lerp(points[i].lerp(after, step / 6.0), step / 6.0))
	result.append(points[-1])
	return result


## Voraussetzungen, deren Linien von links in diese Spalte führen, in der Reihenfolge ihrer Spuren; gerade Linien brauchen keine. Steht eine auf
## der Höhe einer Kachel, zu der eine andere führt, kommt sie weiter links: Sonst sähen beide Linien aus wie eine.
static func _lanes(column: int, all: Array[Array], cells: Dictionary[String, Vector3i]) -> Array:
	var rest: Array = cells.keys().filter(func(id: String) -> bool:
		return cells[id].x == column - 1 and all.any(func(line: Array) -> bool:
			return line[0] == id and cells[line[1]].x == column and cells[line[1]].y != cells[id].y))
	var result: Array = []
	while not rest.is_empty():
		var free: Array = rest.filter(func(id: String) -> bool:
			return not all.any(func(line: Array) -> bool: return line[0] == id and cells[line[1]].x == column \
				and rest.any(func(other: String) -> bool: return other != id and cells[other].y == cells[line[1]].y)))
		result.append(rest[0] if free.is_empty() else free[0])
		rest.erase(result.back())
	return result


## Aus der Spalte davor immer. In derselben Spalte nur, wenn alles dazwischen auch zu dieser Voraussetzung gehört.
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
	_refresh_stones()
	_up = _next_up()
	_next_mark.visible = _hero == null and _tiles.has(_up) and not _is_full_only(_up)
	if _next_mark.visible:
		_next_mark.position = _tiles[_up].position
		_next_mark.size = _tiles[_up].size
	_frame.first = _advances[_next] if _up == ADVANCE else _tiles.get(_up)
	_describe()
	_canvas.queue_redraw()


## Nur einmal: Ein Neubau mitten im Klick (z. B. weil gerade ein Dorfbewohner abliefert) würde ihn verschlucken. Danach ändert _refresh nur
## Lage, Zahlen und Farben.
func _build() -> void:
	_full_sign = _add_text(_canvas, 15, &"SignLabel", GameData.say("Im vollen Spiel"))  # vor den Kacheln: Wird eine Spalte so lang, verdecken sie es
	_full_sign.self_modulate = WindowFrame.QUIET
	_full_sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_full_sign.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for column: int in _ages.size():
		var top: Rect2 = node_rect(Vector3i(column, 0, 0), _ages.size(), _tile)
		var header := Label.new()
		header.text = _research.age_name(_ages[column]) if _ages.find(_ages[column]) == column else ""
		header.theme_type_variation = &"ColumnLabel"
		header.position = Vector2(top.position.x + 2.0, 3.0)
		_canvas.add_child(header)
		_headers.append(header)
		var mark: TextureRect = WindowFrame.image(null, 18.0)
		mark.position = Vector2(top.end.x - 22.0, 8.0)
		_canvas.add_child(mark)
		_marks.append(mark)
		if page() == "research" and _ages[column] > 1:
			_advances[_ages[column]] = _add_goal(_ages[column], top.grow_individual(BOARD.x, BOARD.y, BOARD.z, BOARD.w))
			var sign: Label = _add_text(_canvas, 0, &"PointSign", GameData.say("bereit"))
			sign.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			sign.offset_left = top.end.x + MARGIN + OVER  # beide Ränder rechts: Nur so wächst es nach links, wie lang das Wort auch ist
			sign.offset_right = sign.offset_left
			sign.offset_top = 4.0
			_ready_signs[_ages[column]] = sign
	for id: String in _techs:
		var tile := PictureButton.new(picture_of(_techs[id], _techs), String(_techs[id].get("name", id)), Vector2.ZERO, TILES[page()].y - AROUND, true, PRICES[page()])
		if _hero == null:
			tile.badge_on_picture()  # auf der schmalen braucht ein langer Name die ganze Breite
		if _tile != TILE:
			tile.title.theme_type_variation = &"ColumnLabel"
			tile.title.add_theme_font_size_override("font_size", 17 if magic else 19)
			(tile._picture.get_parent() as BoxContainer).add_theme_constant_override("separation", 10)  # ein großes Bild braucht mehr Abstand
		if _tile.y > TILES[page()].y:
			_abouts[id] = _add_about(tile, _techs[id].get("description", "") + _news[id])
			tile.faded = WindowFrame.TEXT  # sonst wäre der Name so leise wie der Satz darunter
		_explain_at(tile, id)
		tile.pressed.connect(_choose.bind(id))
		_canvas.add_child(tile)
		_tiles[id] = tile
		if _hero != null:
			tile.note.add_theme_font_size_override("font_size", 14)
			tile.show_note(_techs[id].get("brief", ""))
			_buys[id] = _add_text(tile, 0, &"PointSign")
			_buys[id].text = "1 Punkt"
			_buys[id].set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, -OVER)
			if _techs[id].has("ability"):  # darunter: mit welcher Taste und wie viel Energie
				tile.cost.visible = true
				tile.cost.get_parent().move_child(tile.cost, -1)
				_keys[id] = _add_text(tile.cost, 0, &"KeyCap")
				tile.cost.add_child(WindowFrame.image(load("res://assets/ui/energy.png"), 18.0))
				_energies[id] = _add_text(tile.cost, 14)
	_next_mark = Panel.new()
	_next_mark.theme_type_variation = &"GoalEdge"
	_next_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_next_mark)
	for id: String in _techs:
		if _research.rivals(id).any(func(rival: String) -> bool: return _tiles.has(rival) and not _signs.has(rival)):
			_signs[id] = or_sign(_canvas)


## Das kleine Schild „oder“, auch am Runentisch.
static func or_sign(parent: Control) -> Label:
	var board := Label.new()
	board.text = GameData.say("oder")
	board.theme_type_variation = &"SignLabel"
	board.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	board.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(board)  # erst hier gilt seine kleine Schrift, vorher wäre es höher
	board.size = SIGN
	return board


## Bild, Name und Preis rücken auf der hohen Kachel nach oben, darunter steht der Satz.
func _add_about(tile: PictureButton, text: String) -> Label:
	var top: Control = tile._picture.get_parent()
	top.anchor_bottom = 0.0
	top.offset_bottom = TILES[page()].y - PictureButton.INSET
	tile._badge.set_anchor_and_offset(SIDE_TOP, 0.0, top.offset_bottom - PictureButton.BADGE + 1.0)
	tile._badge.set_anchor_and_offset(SIDE_BOTTOM, 0.0, top.offset_bottom + 1.0)
	var about: Label = _add_text(tile, 14, &"QuietLabel", text)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.add_theme_constant_override("line_spacing", -1)
	about.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 9)
	about.offset_top = TILES[page()].y
	return about


## Beim ersten Öffnen und nach jedem Aufstieg: „Aufsteigen“ rückt eine Spalte weiter, und dort rutscht alles eine Zeile nach unten.
func _arrange() -> void:
	var cells: Dictionary[String, Vector3i] = layout(_techs, _ages, _next)
	_ways.clear()
	for line: Array in lines(_techs, cells, _ages.size(), _tile):
		_ways.get_or_add(line[0], []).append([line[1], _rounded(line[2])])
	for id: String in _tiles:
		var rect: Rect2 = node_rect(cells[id], _ages.size(), _tile)
		_tiles[id].position = rect.position
		_tiles[id].custom_minimum_size = rect.size  # ohne sie hält die Kachel sich für winzig und verkleinert die Bilder im Preis (CostRow.fit)
		_tiles[id].size = rect.size
		if _signs.has(id):
			_signs[id].position = rect.end + Vector2(-SIGN_FROM_RIGHT, GAP.y / 2.0) - SIGN / 2.0
	for number: int in _advances:
		_advances[number].visible = number == _next
	var later: Array = range(_ages.size()).filter(func(column: int) -> bool: return _research.is_full_only(_ages[column]))
	_full_sign.visible = later.size() == _ages.size() if magic else not later.is_empty()
	if _full_sign.visible and not magic:
		var last_row: Rect2 = node_rect(Vector3i(later[0], 6, 0), _ages.size(), _tile).merge(node_rect(Vector3i(later[-1], 6, 0), _ages.size(), _tile))
		_full_sign.size = Vector2(last_row.size.x, 26.0)
		_full_sign.position = last_row.get_center() - _full_sign.size / 2.0


## Das laufende Zeitalter ist gold, frühere sind hell, künftige leise mit Schloss; kann man aufsteigen, fällt es ab, und dort steht „bereit“.
## Den Haken bekommt ein früheres erst, wenn darin nichts mehr offen ist. Bei der Klasse läuft die höchste erreichte Stufe.
func _refresh_columns() -> void:
	var now: int = _research.age if _hero == null else _ages.filter(func(level: int) -> bool: return level <= _hero.age).max()
	for column: int in _ages.size():
		var age: int = _ages[column]
		PictureButton.ink(_headers[column], WindowFrame.GOLD if age == now else WindowFrame.TEXT if age < now else WindowFrame.QUIET)
		var ready: bool = age == now + 1 and _ready_signs.has(age) and _research.advance_problem(_village, _inventory).is_empty()
		if _ready_signs.has(age):
			_ready_signs[age].visible = ready
		_marks[column].texture = null if ready or _ages.rfind(age) != column else load("res://assets/ui/lock.png") if age > now \
			else load("res://assets/ui/check.png") if age < now and _is_done(age) else null


## Ist in diesem Zeitalter alles erforscht? Die andere Seite einer Wahl zählt nicht mit, sie geht ja nicht mehr.
func _is_done(age: int) -> bool:
	return _techs.keys().all(func(id: String) -> bool:
		return int(_techs[id].get("age", 1)) != age or _research.researched.has(id) or _is_lost(id))


## Drei Zustände (PictureButton.set_state): fertig, gesperrt, und was jetzt geht. Das bleibt auch blau, wenn nur am Preis etwas fehlt, die Zahl
## ist dann orange. Fehlt das Zeitalter, steht das Schloss über der Spalte. In der Klasse geht nur etwas, solange Punkte frei sind.
func _refresh_tile(id: String) -> void:
	var tile: PictureButton = _tiles[id]
	var tech: Dictionary = _techs[id]
	var done: bool = _research.researched.has(id)
	var closed: bool = _is_closed(id)
	var now: bool = _hero == null or _hero.points >= 1.0
	tile.set_state(PictureButton.State.DONE if done else PictureButton.State.LOCKED if closed else PictureButton.State.READY if now else PictureButton.State.OPEN,
		done or int(tech.get("age", 1)) <= _research.age)
	if not now and not done and not closed:
		tile.theme_type_variation = &"OpenTile"
	tile.disabled = not _research.research_problem(id, _village, _inventory).is_empty()
	tile.cost.modulate = PictureButton.PALE if closed else Color.WHITE
	tile.note.modulate = tile.cost.modulate
	if _abouts.has(id):
		_abouts[id].get_child(0).modulate = tile.cost.modulate  # die kleinen Runensteine
	if _hero == null:
		if done:  # bezahlt ist bezahlt
			tile.cost.visible = false
			tile.note.visible = false
		elif _is_lost(id):
			tile.show_note("nicht gewählt")
			tile.note.modulate = Color.WHITE  # der Grund, kein gedämpfter Preis
		elif _asked == id and not tile.disabled:
			tile.show_note("noch einmal klicken", true)
		else:
			tile.show_cost(tech.get("cost", {}), func(item_id: String) -> int: return 1 << 30 if closed else _have(item_id), int(tech.get("points", 0)))
		if _signs.has(id):
			_signs[id].self_modulate = WindowFrame.QUIET if done or closed else WindowFrame.GOLD
	else:
		_buys[id].visible = now and not done and not closed
	if _keys.has(id):  # Verbesserungen ändern die Energie, die Einstellungen die Taste
		var ability: Dictionary = _hero.ability(id)
		_keys[id].text = Controls.text_of("ability_%d" % int(ability["slot"]), "short")
		_energies[id].text = str(roundi(ability["energy"]))


## Hilft auch kein Sammeln? Dann fehlt das Zeitalter oder eine Voraussetzung, oder die andere Seite der Wahl gilt schon.
func _is_closed(id: String) -> bool:
	var has := func(other: String) -> bool: return _research.researched.has(other)
	return not has.call(id) and (int(_techs[id].get("age", 1)) > _research.age or not _requires(_techs[id]).all(has) or _is_lost(id))


## Gilt schon die andere Seite der Wahl? Dann geht es nie mehr.
func _is_lost(id: String) -> bool:
	return _research.rivals(id).any(func(rival: String) -> bool: return _research.researched.has(rival))


## Probefassung: Gibt es diese Forschung nur im vollen Spiel?
func _is_full_only(id: String) -> bool:
	return _research.is_full_only(int(_techs[id].get("age", 1)))


## Golden nur, wenn der Klick etwas tut. Fehlt eine Forschung, hängt ein Schloss daran, und statt des Preises steht da, welche zuerst: Mit Sammeln
## allein geht es dann nicht weiter. Alles, was fehlt, steht beim Zeigen in der Zeile unten.
func _refresh_advance() -> void:
	var board: PictureButton = _advances[_next]
	var needed: Array = _needed_to_advance()
	board.disabled = not _research.advance_problem(_village, _inventory).is_empty()
	if needed.is_empty():
		board.show_cost(_research.next_age().get("advance_cost", {}), _have)
	else:
		board.show_note(GameData.say("Erst %s") % _research.get_techs()[needed[0]]["name"], true)
	board.show_badge("" if needed.is_empty() else "lock")
	board.show_lacking(not needed.is_empty())
	PictureButton.ink(board.title, board.get_theme_color("font_disabled_color" if board.disabled else "font_color"))


## Die Forschungen, die für das nächste Zeitalter noch fehlen.
func _needed_to_advance() -> Array:
	return _research.next_age().get("required_techs", []).filter(func(needed: String) -> bool: return not _research.researched.has(needed))


## Sind alle Forschungen da, die das nächste Zeitalter braucht?
func _is_way_open() -> bool:
	return _next > 0 and _needed_to_advance().is_empty()


## Eine Verzauberung, die noch keine Stufe hat, trägt ein einziges Schloss, wie am Runentisch, und tritt zurück wie eine gesperrte Forschung.
func _refresh_stones() -> void:
	for stone: Array in _stones:
		var known: Array = stone[3].filter(func(level: Array) -> bool: return _research.researched.has(level[0]))
		stone[1].visible = known.is_empty()
		stone[0].self_modulate = PictureButton.PALE if known.is_empty() else Color.WHITE  # das Schloss darauf bleibt hell
		PictureButton.ink(stone[2], WindowFrame.QUIET if known.is_empty() else WindowFrame.TEXT)
		for level: Array in stone[3]:
			level[1].visible = level in known
			for text: Label in level.slice(2):
				PictureButton.ink(text, WindowFrame.DONE if level in known else WindowFrame.QUIET)


func _refresh_hero() -> void:
	var problem: String = _hero.respec_problem(_village, _inventory)
	_respec.disabled = not problem.is_empty()
	_respec.cost.ink = _respec.get_theme_color("font_color" if problem.is_empty() else "font_disabled_color")
	PictureButton.ink(_respec.title, _respec.cost.ink)
	if _hero.respec_cost().values().any(func(amount: int) -> bool: return amount > 0):
		_respec.show_cost(_hero.respec_cost(), _have)
	else:
		_respec.show_note(problem)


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
	_canvas.queue_redraw()


## Was man als Nächstes erforschen kann: erst, was schon bezahlt werden kann, sonst was am wenigsten Punkte kostet. Ist beim Zeitalter alles
## Nötige erforscht, ist es „Aufsteigen“, sobald das Material da ist oder sonst nichts mehr offen. Geht noch gar nichts, dann das Erste, was
## noch fehlt; "" = alles erforscht.
func _next_up() -> String:
	if _is_way_open() and _research.advance_problem(_village, _inventory).is_empty():
		return ADVANCE
	var best: String = ""
	var least: float = INF
	for id: String in _techs:
		if not _research.researched.has(id) and not _is_lost(id):
			var far: float = 1e6 if _is_closed(id) else 0.0 if _research.research_problem(id, _village, _inventory).is_empty() else 1e3
			if far + float(_techs[id].get("points", 0)) < least:
				best = id
				least = far + float(_techs[id].get("points", 0))
	return ADVANCE if _is_way_open() and (best.is_empty() or _is_closed(best)) else best


## Zeile unten: Bild, Name, was es bringt und was noch im Weg steht. Zeigt die Maus auf nichts, steht da das Nächste, was man erforschen kann,
## in der Klasse Stufe und Erfahrung.
func _describe() -> void:
	var at: String = _up if _pointed.is_empty() and _hero == null else _pointed
	var picture: Texture2D = load("res://assets/ui/check.png") if _hero == null else ItemSlot.icon_of({"icon": _hero.info("icon", "")})
	var named: String = GameData.say("Alles erforscht")
	var text: String = ""
	var problem: String = ""
	if at == ADVANCE:
		var next: Dictionary = _research.next_age()
		picture = ItemSlot.icon_of(next)
		named = GameData.say("Aufsteigen: %s") % next.get("name", "?")
		text = GameData.say("Hier endet die Demo. Im vollen Spiel geht es mit diesem Spielstand weiter." if GameSession.slot > 0 else "Hier endet die Demo.") \
			if _research.is_full_only(_next) else " ".join(next.get("news", []).map(func(entry: Dictionary) -> String: return entry["text"]))
		problem = _research.advance_problem(_village, _inventory)
	elif at == RESPEC:
		named = GameData.say("Punkte neu verteilen")
		text = GameData.say("Alle Klassenpunkte sind wieder frei, die Rohstoffe sind weg.")
		problem = _hero.respec_problem(_village, _inventory)
	elif not at.is_empty():
		var tech: Dictionary = _techs[at]
		picture = picture_of(tech, _techs)
		named = tech.get("name", at)
		text = "" if _abouts.has(at) else tech.get("description", "") + _news[at] if _hero == null else _hero.description(at)  # sonst stünde es zweimal da
		var rivals: Array = _research.rivals(at)
		var sides: Array = _techs.keys().filter(func(id: String) -> bool: return id == at or id in rivals)  # von oben nach unten
		if sides.size() > 1 and not sides.any(func(id: String) -> bool: return _research.researched.has(id)):
			text += " " + GameData.say("Nur eins von beiden: %s.") % GameData.say(" oder ").join(sides.map(func(id: String) -> String: return _techs[id]["name"]))
		problem = _research.research_problem(at, _village, _inventory)
	elif _hero != null:
		named = "%s, %s" % [_hero.info("name", "?"), _hero.age_name(_hero.age)]
		text = GameData.say("Du hast Punkte frei: Klick auf ein blaues Kästchen, um es zu lernen." if _hero.points >= 1.0
			else "Jede neue Stufe bringt dir einen Klassenpunkt." if _hero.level_share() < 1.0
			else "Alle Punkte sind verteilt. Willst du etwas anderes lernen, verteil sie neu.")
	var color: Color = WindowFrame.MISSING
	if _research.researched.has(at):
		problem = GameData.say("erforscht" if _hero == null else "gelernt")
		color = WindowFrame.DONE
	elif not _asked.is_empty() and problem.is_empty():
		problem = GameData.say("Noch einmal klicken: „%s“ gilt für immer, „%s“ fällt weg.") % [_techs[_asked]["name"], _techs[_research.rivals(_asked)[0]]["name"]]
	elif at.is_empty():
		problem = "" if _hero == null else _hero.advance_problem(_village, _inventory)
		color = WindowFrame.QUIET
	elif problem.is_empty():
		problem = GameData.say("bereit zum Aufstieg") if at == ADVANCE else "" if at == RESPEC \
			else GameData.say("Kästchen anklicken: %s") % GameData.say("erforschen" if _hero == null else "lernen")
		color = WindowFrame.GOLD
	elif _techs.has(at) and _is_full_only(at):
		color = WindowFrame.QUIET  # Orange hieße: Das fehlt dir noch
	if _pointed.is_empty() and not at in ["", ADVANCE] and not _is_full_only(at):
		named = GameData.say("Als Nächstes: %s") % named
	_explain.tell(picture, named, text, problem, color)


## Felder der Spalten, davor die Linien. Zu der Kachel, auf die man zeigt, sind sie golden, und alles, was sie braucht, hat einen goldenen Rand,
## auch wo keine Linie hinführt. Die übrigen treten so lange zurück.
func _draw_tree() -> void:
	var field: StyleBox = get_theme_stylebox("panel", "ColumnField")
	for column: int in _ages.size():
		if _ages.find(_ages[column]) == column:  # hat ein Zeitalter mehrere Spalten, liegen sie in einem Feld
			var place: Rect2 = column_rect(column, _ages.size(), _tile).merge(column_rect(_ages.rfind(_ages[column]), _ages.size(), _tile))
			_canvas.draw_style_box(field, Rect2(place.position, Vector2(place.size.x, _canvas.size.y)))
	var colors: Dictionary[Color, Dictionary] = {SHUT: {}, WindowFrame.DONE: {}, LINE: {}, WindowFrame.GOLD: {}}  # die letzten liegen oben
	for from: String in _ways:
		for way: Array in _ways[from]:
			var color: Color = WindowFrame.GOLD if not _pointed.is_empty() and _pointed in [from, way[0]] else way_color(from, way[0])
			colors[color].get_or_add(from, []).append(way[1])
	for color: Color in colors:
		for from: String in colors[color]:
			for core: bool in [false, true]:  # erst der dunkle Rand aller Linien einer Forschung: So laufen sie vor den anderen vorbei
				for points: PackedVector2Array in colors[color][from]:
					_canvas.draw_polyline(points, color if core else Color(EDGE, 0.8), LINE_WIDTH if core else LINE_WIDTH + 3.0, true)
	var needed: Array = [] if _pointed in ["", RESPEC] else _research.next_age().get("required_techs", []) if _pointed == ADVANCE else _requires(_techs[_pointed])
	for id: String in needed:
		if _tiles.has(id):
			_canvas.draw_style_box(get_theme_stylebox("panel", "NeededRing"), _tiles[id].get_rect())


## Eine Linie hat die Farbe der Kachel, zu der sie führt: grün = erforscht, hell = das geht jetzt, dunkelbraun = gesperrt. In der Klasse zählt, wo
## sie anfängt: Ab einer gelernten Fähigkeit ist sie grün. Ob die Stufe schon reicht, zeigt dort die Kachel selbst.
func way_color(from: String, to: String) -> Color:
	var id: String = to if _hero == null else from
	return WindowFrame.DONE if _research.researched.has(id) else SHUT if _is_closed(id) else LINE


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


## Unter den Forschungen steht, was sie bringen: je Verzauberung eine Karte mit Bild, wohin sie passt und was jede Stufe bringt. Klein stehen ihre
## Runensteine auch auf der Kachel der Forschung, die ihnen eine Stufe bringt.
func _add_enchantments(enchantments: Dictionary) -> void:
	for id: String in _abouts:
		var small := HBoxContainer.new()
		small.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for enchantment: Dictionary in enchantments.values():
			if enchantment["levels"].any(func(step: Dictionary) -> bool: return step["requires_tech"] == id):
				small.add_child(WindowFrame.image(ItemSlot.icon_of(enchantment), 30.0))
		_abouts[id].add_child(small)
		small.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 10)
	_frame.body.add_child(heading)
	_add_text(heading, 0, &"ColumnLabel", "Verzauberungen")
	_add_text(heading, 0, &"QuietLabel", "Damit verzauberst du deine Ausrüstung am Runentisch.")
	_full_sign.reparent(heading, false)  # unter den Kacheln ist hier keine Zeile frei, rechts neben diesem Satz schon
	_full_sign.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(GAP.x - BEFORE - MARGIN))  # wie zwischen den Feldern darüber
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL  # so steht die Zeile unten auf allen Seiten gleich hoch
	_frame.body.add_child(row)
	for enchantment: Dictionary in enchantments.values():
		var card := PanelContainer.new()
		card.theme_type_variation = &"RuneField"
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(card)
		var lines_box := VBoxContainer.new()
		lines_box.add_theme_constant_override("separation", 6)
		card.add_child(lines_box)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 10)
		lines_box.add_child(top)
		var stone: TextureRect = WindowFrame.image(ItemSlot.icon_of(enchantment), 64.0)
		top.add_child(stone)
		var lock: TextureRect = WindowFrame.image(load("res://assets/ui/lock.png"), 22.0)
		stone.add_child(lock)
		lock.size = lock.custom_minimum_size
		lock.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_KEEP_SIZE)
		var names := VBoxContainer.new()
		names.alignment = BoxContainer.ALIGNMENT_CENTER
		names.add_theme_constant_override("separation", 0)
		top.add_child(names)
		var title: Label = _add_text(names, 19, &"ColumnLabel", enchantment["name"])
		_add_text(names, 14, &"QuietLabel", GameData.say("passt auf: %s") % ", ".join(
			enchantment["applies_to"].map(func(kind: String) -> String: return GameData.say(Equipment.SLOT_NAMES[kind]))))
		var about: Label = _add_text(lines_box, 14, &"QuietLabel", enchantment["description"])
		about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		about.custom_minimum_size.y = 42.0  # zwei Zeilen: So fangen die Stufen auf jeder Karte gleich hoch an
		var levels: Array = []
		for level: int in enchantment["levels"].size():
			var step: Dictionary = enchantment["levels"][level]
			var line := HBoxContainer.new()
			lines_box.add_child(line)
			var number: Label = _add_text(line, 14, &"", Enchanting.NUMERALS[level])
			number.custom_minimum_size.x = 20.0
			var effect: Label = _add_text(line, 14, &"", Enchanting.effect_text(step))
			effect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var mark: TextureRect = WindowFrame.image(load("res://assets/ui/check.png"), 18.0)
			line.add_child(mark)
			_add_text(line, 14, &"QuietLabel", _techs.get(step["requires_tech"], {}).get("name", ""))
			levels.append([step["requires_tech"], mark, number, effect])
		_stones.append([stone, lock, title, levels])


## Eine Kachel, die wie ein Brett aussieht.
func _add_board(parent: Control, icon: Texture2D, text: String, id: String) -> PictureButton:
	var board := PictureButton.new(icon, text, Vector2(200, TILE.y), TILE.y - AROUND if icon != null else 0.0, true, PRICES[page()])
	board.theme_type_variation = &""
	board.title.add_theme_font_size_override("font_size", 15)
	_explain_at(board, id)
	parent.add_child(board)
	return board


## „Aufsteigen“, das Ziel der Spalte: ein helles Brett in goldenem Beschlag oder, solange es nicht geht, ein mattes dunkles, breiter als die
## Forschungen darunter. Der Preis oder was fehlt steht in einem dunklen Feld, dort sieht man auch Orange.
func _add_goal(number: int, place: Rect2) -> PictureButton:
	var board: PictureButton = _add_board(_canvas, ItemSlot.icon_of(_research.age_data(number)), "Aufsteigen", ADVANCE)
	board.theme_type_variation = &"GoalBoard"
	board._picture.custom_minimum_size = Vector2.ONE * (TILE.y - 10.0)
	board.title.theme_type_variation = &"ColumnLabel"
	board.title.add_theme_font_size_override("font_size", 19)
	board.lines.add_theme_constant_override("separation", -1)
	board.lines.sort_children.connect(board.lines.queue_redraw)
	board.lines.draw.connect(func() -> void:
		var below: Control = board.note if board.note.visible else board.cost
		board.lines.draw_style_box(get_theme_stylebox("panel", "Slot"), below.get_rect().grow_individual(3, 1, 5, 1)))
	board.badge_on_picture()
	for part: Control in [board._picture.get_parent(), board._badge]:
		part.offset_top -= LIFT
		part.offset_bottom -= LIFT
	board.custom_minimum_size = place.size
	board.position = place.position
	board.size = place.size
	board.pressed.connect(func() -> void:
		if _research.advance(_village, _inventory):
			Sounds.ui("new_age")
			advanced.emit()
		elif _research.is_full_only(number):
			demo_ended.emit())
	return board
