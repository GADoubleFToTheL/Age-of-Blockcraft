class_name GoalsWindow
extends Control
## Seite „Ziele“, der vierte Reiter neben Forschung, Magie und Klasse: je Gruppe ein Regal mit den Zielen aus data/milestones.json. Auf der
## goldenen Tafel oben steht das nächste, mit Satz, Punkten und Stand, auf den Brettern darunter alle anderen: Erreichtes in voller Farbe mit
## Haken, was noch fehlt, wie aus dunklem Holz geschnitzt. Die Zeile unten erklärt, worauf man zeigt; sonst steht dort, was im laufenden
## Zeitalter neu ist ("news" in data/ages.json). Hier ist nichts abzuholen, die Punkte kommen von selbst (Research.notice). Eine eigene Taste
## hat die Seite nicht: Nur Esc schließt sie.

signal page_chosen(id: String)  ## Klick auf einen anderen Reiter (ResearchTree.PAGES)

const CARD := Rect2(10, 32, 322, 108)  ## die goldene Tafel im Feld einer Spalte (assets/ui/goal_card.png)
const PLACE := Rect2(10, 144, 107, 100)  ## der erste Platz auf dem Regal; drei stehen nebeneinander, drei Bretter passen untereinander
const BOARD := Rect2(7, 194, 328, 20)  ## das erste Brett
const SHELF: Texture2D = preload("res://assets/ui/shelf.png")

var _village: Village
var _goals: Dictionary = {}  ## milestones.json ohne das, was es in dieser Welt nicht gibt
var _groups: Dictionary[String, Array] = {}  ## Gruppe -> ihre Ziele
var _needs: Dictionary[String, int]  ## Ziel -> ab diesem Zeitalter ist es zu schaffen
var _pictures: Dictionary[String, AtlasTexture] = {}  ## Ziel -> sein Bild ohne leeren Rand: Sonst schwebte es über dem Brett
var _frame: WindowFrame
var _total: Label  ## „9 von 25 geschafft“
var _bar: ProgressBar
var _canvas: Control  ## zeichnet Felder und Bretter
var _reached: Dictionary[String, Label] = {}  ## Gruppe -> „3 von 9“
var _cards: Dictionary[String, Place] = {}  ## Gruppe -> ihre goldene Tafel
var _places: Dictionary[String, Place] = {}  ## Ziel -> sein Platz auf dem Regal; frei, solange es auf der Tafel steht
var _explain: ExplainRow
var _carved := ShaderMaterial.new()  ## so sieht aus, was noch fehlt
var _pointed: Place  ## Platz unter der Maus. Auf der Tafel wechselt sein Ziel, sobald es geschafft ist


## goals: milestones.json mit den Punkten dieses Spielmodus (GameData.load_game).
func setup(village: Village, goals: Dictionary, has_class: bool) -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_village = village
	_frame = WindowFrame.open_in(self, ResearchTree.PAGES["goals"])
	_frame.custom_minimum_size = ResearchTree.WINDOW
	ResearchTree.tabs(_frame, "goals", has_class, page_chosen.emit)
	_bar = Place.gold_bar()
	_bar.custom_minimum_size = Vector2(160, 12)  # nicht länger: Bei einem Angriff hängt daneben das rote Tuch
	_frame.head.add_child(_bar)
	_total = Label.new()
	_frame.head.add_child(_total)
	_canvas = Control.new()
	_canvas.custom_minimum_size = ResearchTree.AREA
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_shelves)
	_frame.body.add_child(_canvas)
	_explain = ExplainRow.new()
	_explain.keys.say("{release_mouse}: schließen")
	_frame.body.add_child(_explain)
	_needs = ages_needed(goals)
	_carved.shader = load("res://assets/ui/carved.gdshader")
	for id: String in goals:
		if goals[id].get("enemy", false) and village.enemies.is_empty():
			continue  # in der friedlichen Welt ist niemand zu besiegen
		if goals[id]["trigger"]["type"] == "find" and GameSession.world_seed == 0:
			continue  # in der Welt von früher gibt es nichts zu entdecken
		if village.research.is_full_only(_needs[id] + int(goals[id]["trigger"]["type"] == "age")):
			continue  # die Probefassung endet vorher
		_goals[id] = goals[id]
		_groups.get_or_add(goals[id].get("group", ""), []).append(id)
		_pictures[id] = AtlasTexture.new()
		_pictures[id].atlas = ItemSlot.icon_of(goals[id])
		_pictures[id].region = _pictures[id].atlas.get_image().get_used_rect()
	for group: String in _groups:
		_add_shelf(group)
	_frame.first = _cards.values()[0]
	village.changed.connect(_refresh)
	village.research.changed.connect(_refresh)


func open() -> void:
	visible = true
	_pointed = null
	_refresh()


func close() -> void:
	visible = false


## Ab welchem Zeitalter jedes Ziel zu schaffen ist. Das folgt aus den anderen Daten: woher ein Rohstoff kommt und was ein Gebäude braucht.
static func ages_needed(goals: Dictionary) -> Dictionary[String, int]:
	var buildings: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)
	var recipes: Dictionary = GameData.load_json(GameData.RECIPES_PATH)
	var techs: Dictionary = GameData.load_json(GameData.TECHS_PATH)
	var age_of := func(tech: String) -> int: return int(techs.get(tech, {}).get("age", 1))
	var items: Dictionary = {}  # Gegenstand -> frühestes Zeitalter
	var comes := func(item: String, age: int) -> void: items[item] = mini(age, items.get(item, age))
	for block: Dictionary in GameData.load_json(GameData.BLOCKS_PATH).values():
		if block.get("drop") != null:  # Laub und Blumen lassen nichts fallen
			comes.call(block["drop"]["item"], int(block.get("age", 1)))
	for building: Dictionary in buildings.values():
		for made: String in building.get("recipe", {}).get("output", {}).keys() + building.get("convert", {}).get("output", {}).keys():
			comes.call(made, int(building.get("age", 1)))
	for recipe: Dictionary in recipes.values():
		comes.call(recipe["result"]["item"], age_of.call(recipe.get("requires_tech", "")))
	var result: Dictionary[String, int] = {}
	for goal: String in goals:
		var trigger: Dictionary = goals[goal]["trigger"]
		var id: String = trigger.get("id", "")
		result[goal] = 1
		match trigger["type"]:
			"item", "craft":
				result[goal] = items.get(id, 1)
			"building":
				result[goal] = int(buildings.get(id, {}).get("age", 1))
			"portal":
				result[goal] = buildings.values().filter(func(building: Dictionary) -> bool: return building.has("portal"))[0]["age"]
			"age":
				result[goal] = GameData.load_json(GameData.AGES_PATH).keys().find(id)  # aus dem davor steigt man auf
			"enchant":
				result[goal] = GameData.load_json(GameData.ENCHANTMENTS_PATH).values().filter(func(one: Dictionary) -> bool:
					return one["levels"].size() >= int(trigger.get("count", 1))).map(func(one: Dictionary) -> int:
						return age_of.call(one["levels"][int(trigger.get("count", 1)) - 1]["requires_tech"])).min()
	return result


## Überschrift, Tafel und je Ziel ein Platz.
func _add_shelf(group: String) -> void:
	var left := Vector2(ResearchTree.column_rect(_reached.size(), _groups.size()).position.x, 0.0)
	var heading := Label.new()
	heading.text = group
	heading.theme_type_variation = &"ColumnLabel"
	heading.position = left + Vector2(16, 2)
	_canvas.add_child(heading)
	var done := Label.new()
	done.add_theme_font_size_override("font_size", 15)
	done.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	done.position = left + Vector2(CARD.end.x - 4.0, 7)
	_canvas.add_child(done)
	_reached[group] = done
	_cards[group] = _add_place(CARD.size, true)
	_cards[group].position = left + CARD.position
	for id: String in _groups[group]:
		_places[id] = _add_place(PLACE.size, false)


func _add_place(place_size: Vector2, golden: bool) -> Place:
	var place := Place.new(place_size, golden)
	for entered: Signal in [place.mouse_entered, place.focus_entered]:
		entered.connect(_point_at.bind(place))
	place.mouse_exited.connect(_point_at.bind(null))
	place.focus_exited.connect(func() -> void:
		if not place.is_hovered():
			_point_at(null))
	_canvas.add_child(place)
	return place


func _is_reached(id: String) -> bool:
	return _village.research.reached.has(id)


## Was auf die goldene Tafel kommt: das erste offene, das schon zu schaffen ist, sonst das erste offene. Ist alles erreicht, bleibt das letzte.
func _next_of(ids: Array) -> String:
	var missing: Array = ids.filter(func(id: String) -> bool: return not _is_reached(id))
	var now: Array = missing.filter(func(id: String) -> bool: return _needs[id] <= _village.research.age)
	return (now + missing + [ids.back()])[0]


func _refresh() -> void:
	if not visible:
		return
	var all: int = 0
	for group: String in _groups:
		var ids: Array = _groups[group]
		var done: int = ids.filter(_is_reached).size()
		all += done
		_reached[group].text = GameData.say("%d von %d") % [done, ids.size()]
		PictureButton.ink(_reached[group], WindowFrame.DONE if done == ids.size() else WindowFrame.QUIET)
		var next: String = _next_of(ids)
		_show(_cards[group], next)
		var at: int = 0
		for id: String in ids:
			_places[id].visible = id != next
			if id != next:
				_places[id].position = _cards[group].position + PLACE.position - CARD.position + PLACE.size * Vector2(at % 3, at / 3)
				_show(_places[id], id)
				at += 1
	_total.text = GameData.say("%d von %d geschafft") % [all, _goals.size()]
	_bar.max_value = _goals.size()
	_bar.value = all
	_describe()


func _show(place: Place, id: String) -> void:
	place.show_goal(id, _goals[id], _pictures[id], _is_reached(id), _count(_goals[id]["trigger"]))


## Wie weit ein gezähltes Ziel ist; -1 bei allen, die man mit einem Mal schafft.
func _count(trigger: Dictionary) -> int:
	var type: String = trigger["type"]
	if not type in ["people", "block", "enemy"] or not trigger.has("count"):
		return -1
	return mini(_village.head_count() if type == "people" else int(_village.counts.get(type, 0)), int(trigger["count"]))


func _point_at(place: Place) -> void:
	_pointed = place
	_refresh()


## Zeile unten. Zeigt man auf nichts, steht dort dasselbe wie auf dem Banner zum neuen Zeitalter; die Steinzeit hat nichts Neues.
func _describe() -> void:
	var at: String = "" if _pointed == null else _pointed.id
	for id: String in _places:
		var shown: bool = _is_reached(id) or id == at
		_places[id].picture.material = null if shown else _carved
		PictureButton.ink(_places[id].title, WindowFrame.TEXT if shown else WindowFrame.QUIET)
	var age: Dictionary = _village.research.age_data(_village.research.age)
	if not at.is_empty():
		var goal: Dictionary = _goals[at]
		var gain: String = GameData.say("bringt %d Forschungspunkte") % Place.points_of(goal)
		if _count(goal["trigger"]) >= 0:
			gain = "%s · %s" % [Place.count_text(goal, _count(goal["trigger"])), gain]
		_explain.tell(ItemSlot.icon_of(goal), goal["name"], goal["description"], GameData.say("geschafft") if _is_reached(at) else gain,
			WindowFrame.DONE if _is_reached(at) else WindowFrame.GOLD)
	elif age.has("news"):
		_explain.tell(ItemSlot.icon_of(age), GameData.say("%s – das ist neu:") % age["name"],
			" ".join(age["news"].map(func(entry: Dictionary) -> String: return entry["text"])))
	else:
		_explain.tell(load("res://assets/ui/points.png"), "Jedes Ziel bringt Forschungspunkte",
			"Golden umrandet ist, was du als Nächstes schaffen kannst. Zeig auf ein Bild, dann liest du hier, was zu tun ist.")


func _draw_shelves() -> void:
	for column: int in _groups.size():
		var field: Rect2 = ResearchTree.column_rect(column, _groups.size())
		_canvas.draw_style_box(get_theme_stylebox("panel", "ColumnField"), Rect2(field.position, Vector2(field.size.x, _canvas.size.y)))
		for row: int in ceili((_groups.values()[column].size() - 1) / 3.0):  # eins steht auf der Tafel
			var board := Rect2(field.position + BOARD.position + Vector2(0.0, row * PLACE.size.y), BOARD.size * Vector2(-1 if row % 2 == 1 else 1, 1))  # jedes zweite gespiegelt
			_canvas.draw_texture_rect(SHELF, board, false)


## Ein Ziel zum Zeigen: auf dem Regal Bild und Name, auf der goldenen Tafel auch Satz und Punkte. Was gezählt wird, hat dazu einen goldenen
## Balken mit Zahl, auf dem Regal vorn am Brett. Ein Knopf ist es nur, damit die Pfeiltasten hinkommen; zu drücken gibt es nichts.
class Place extends Button:
	var id: String = ""  ## dieses Ziel steht gerade da
	var picture := TextureRect.new()
	var check: TextureRect = WindowFrame.image(load("res://assets/ui/check.png"), 20.0)
	var title := Label.new()
	var bar: ProgressBar = gold_bar()
	var count := Label.new()  ## auf dem Balken: „0 von 10“
	var sentence: Label  ## ab hier nur auf der Tafel
	var points: Label
	var _foot: Vector2  ## hier steht das Bild: Mitte und Unterkante
	var _side: float  ## so groß ist es höchstens


	func _init(place_size: Vector2, golden: bool) -> void:
		theme_type_variation = &"GoalCard" if golden else &"GoalPlace"
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		size = place_size
		_foot = Vector2(53, 90) if golden else Vector2(place_size.x / 2.0, 54)
		_side = 74.0 if golden else 50.0
		if golden:
			var ground: TextureRect = WindowFrame.image(load("res://assets/ui/goal_card.png"), 0.0)
			add_child(ground)
			ground.size = place_size
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(picture)
		add_child(check)
		check.position = _foot + (Vector2(24, -20) if golden else Vector2(10, -17))
		if not golden:
			_add_line(title, &"TileLabel", Rect2(5, 64, place_size.x - 10, 36))  # schmaler als der Platz: Sonst lesen sich zwei Namen nebeneinander wie einer
			title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_add_bar(Rect2((place_size.x - 88.0) / 2.0, 49, 88, 14))
			return
		_add_line(title, &"ColumnLabel", Rect2(108, 5, 206, 29))
		title.add_theme_font_size_override("font_size", 19)
		sentence = Label.new()
		_add_line(sentence, &"HelpLabel", Rect2(108, 34, 206, 40))
		sentence.add_theme_font_size_override("font_size", 15)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.position = Vector2(106, 76)
		row.size = Vector2(70, 26)
		add_child(row)
		row.add_child(WindowFrame.image(load("res://assets/ui/points.png"), 22.0))
		points = Label.new()
		points.add_theme_font_size_override("font_size", 18)
		points.add_theme_color_override("font_color", WindowFrame.GOLD)
		row.add_child(points)
		_add_bar(Rect2(182, 80, 126, 18))


	func _add_bar(place: Rect2) -> void:
		add_child(bar)
		bar.position = place.position
		bar.size = place.size
		count.autowrap_mode = TextServer.AUTOWRAP_OFF
		count.theme_type_variation = &"BarLabel"
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(count)
		count.position = place.position - Vector2(0, 3)  # höher als der Balken: Eine Zeile braucht mehr als seine 14 Punkte
		count.size = place.size + Vector2(0, 6)


	func _add_line(line: Label, type: StringName, place: Rect2) -> void:
		line.theme_type_variation = type
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.add_theme_constant_override("line_spacing", -2)
		line.position = place.position
		line.size = place.size
		add_child(line)


	## how_far: Stand eines gezählten Ziels, sonst -1.
	func show_goal(goal_id: String, goal: Dictionary, cut: Texture2D, reached: bool, how_far: int) -> void:
		id = goal_id
		title.text = goal["name"]
		check.visible = reached
		picture.texture = cut
		picture.size = cut.get_size() * _side / maxf(cut.get_width(), cut.get_height())
		picture.position = _foot - Vector2(picture.size.x / 2.0, picture.size.y)
		bar.visible = how_far >= 0 and not reached
		bar.max_value = float(goal["trigger"].get("count", 1))
		bar.value = how_far
		count.text = count_text(goal, how_far) if bar.visible else GameData.say("geschafft") if reached and sentence != null else ""
		PictureButton.ink(count, WindowFrame.DONE if reached else WindowFrame.TEXT)
		if sentence == null:
			return
		sentence.text = goal["description"]
		points.text = "+%d" % points_of(goal)


	static func count_text(goal: Dictionary, how_far: int) -> String:
		return GameData.say("%d von %d") % [how_far, int(goal["trigger"]["count"])]


	## Aufgerundet wie bei der Gutschrift (Research.notice).
	static func points_of(goal: Dictionary) -> int:
		return ceili(float(goal["points"]))


	static func gold_bar() -> ProgressBar:
		var result := ProgressBar.new()
		result.theme_type_variation = &"CountBar"
		result.show_percentage = false
		result.custom_minimum_size.y = 10.0
		result.mouse_filter = Control.MOUSE_FILTER_IGNORE
		result.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		return result
