extends GdUnitTestSuite
## Seiten „Forschung“, „Magie“ und „Klasse“: Anordnung und Linien aus den Daten, Kacheln, Aufstieg, Reiter. Dazu, welche Gebäude die Leiste zeigt.

const Pseudo := preload("res://tests/pseudo_translation.gd")

var _items: Dictionary
var _village: Village
var _inventory: Inventory


func before_test() -> void:
	_items = GameData.load_json(GameData.ITEMS_PATH)
	_village = Village.new(5)
	_village.research = Research.new(GameData.load_json(GameData.TECHS_PATH), GameData.load_json(GameData.AGES_PATH), _items)
	_inventory = Inventory.new(_items, 9, 18)


func after_test() -> void:
	Pseudo.speak("de")


## Eine Seite mit dem echten Aussehen in der kleinsten Bildgröße, offen.
func _open(magic: bool = false, hero: Hero = null, has_class: bool = true) -> ResearchTree:
	var screen: SubViewport = auto_free(SubViewport.new())
	screen.size = Vector2i(1152, 648)
	add_child(screen)
	var tree := ResearchTree.new()
	tree.magic = magic
	tree.theme = WindowFrame.look()
	tree.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.add_child(tree)
	tree.setup(_village, _inventory, _items, hero)
	tree.show_tabs(has_class)
	tree.open()
	for i: int in 3:
		await get_tree().process_frame
	return tree


## Alle Klassen, je Name -> Klasse.
func _heroes() -> Dictionary:
	var config: Dictionary = GameData.load_json(GameData.CLASSES_PATH)
	var result: Dictionary = {}
	for class_id: String in config["classes"]:
		result[class_id] = Hero.new(config, class_id, _items)
	return result


func _click(at: Vector2, screen: Viewport) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = at
		screen.push_input(event)
	await get_tree().process_frame


## Die Zeile unten in einem Stück: Name, Satz und was noch fehlt.
func _said(tree: ResearchTree) -> String:
	return "%s | %s | %s" % [tree._explain.title.text, tree._explain.text.text, tree._explain.state.text]


func _numbers(row: CostRow) -> Array:
	return row._numbers.values().map(func(number: Label) -> String: return number.text)


func test_layout_puts_followers_under_their_requirement() -> void:
	var techs: Dictionary = {
		"a": {"age": 1},
		"b": {"age": 1, "requires": ["a"]},
		"c": {"age": 1},
		"d": {"age": 1, "requires": ["a", "c"]},
		"e": {"age": 1, "requires": ["b"]},
		"f": {"age": 3, "requires": ["g"]},
		"g": {"age": 3, "requires": ["a"]},
	}
	assert_array(ResearchTree.ages_of(techs)).is_equal([1, 3])
	assert_dict(ResearchTree.layout(techs, [1, 3])).is_equal({
		"a": Vector3i(0, 0, 0), "b": Vector3i(0, 1, 1), "e": Vector3i(0, 2, 2),  # erst die Voraussetzung, dann ihre Folgen
		"c": Vector3i(0, 3, 0), "d": Vector3i(0, 4, 1),  # zwei Voraussetzungen: unter der letzten
		"g": Vector3i(1, 0, 0), "f": Vector3i(1, 1, 1)})
	var below: Dictionary = ResearchTree.layout(techs, [1, 3], 3)  # oben in der zweiten Spalte steht „Aufsteigen“
	assert_array([below["e"], below["g"], below["f"]]).is_equal([Vector3i(0, 2, 2), Vector3i(1, 1, 0), Vector3i(1, 2, 1)])


## Oben steht, was in der nächsten Spalte zuerst weitergeht, auch über eine Folge in derselben Spalte: So kreuzen sich die Linien nicht. Eine
## Wahl reißt das nicht auseinander.
func test_layout_puts_first_what_leads_on() -> void:
	var techs: Dictionary = {
		"idle": {"age": 1}, "late": {"age": 1}, "left": {"age": 1, "choice": "x"}, "right": {"age": 1, "choice": "x"}, "early": {"age": 1},
		"below": {"age": 1, "requires": ["early"]}, "first": {"age": 2, "requires": ["below"]}, "second": {"age": 2, "requires": ["right"]}, "third": {"age": 2, "requires": ["late"]}}
	var cells: Dictionary[String, Vector3i] = ResearchTree.layout(techs, [1, 2])
	var rows: Array = cells.keys().filter(func(id: String) -> bool: return cells[id].x == 0)
	rows.sort_custom(func(a: String, b: String) -> bool: return cells[a].y < cells[b].y)
	assert_array(rows).is_equal(["early", "below", "left", "right", "late", "idle"])


func test_layout_survives_a_circle() -> void:
	var cells: Dictionary = ResearchTree.layout({"a": {"requires": ["b"]}, "b": {"requires": ["a"]}, "c": {}}, [1])
	assert_array(cells.keys()).contains_exactly_in_any_order(["a", "b", "c"])
	assert_array(cells.values().map(func(cell: Vector3i) -> int: return cell.y)).contains_exactly_in_any_order([0, 1, 2])


## Alle Kacheln und „Aufsteigen“ liegen auf der Fläche und nicht übereinander, keine Linie läuft durch eine fremde Kachel. apart: Außerdem
## liegen keine zwei Linien aufeinander, die zu verschiedenen Kacheln führen, sonst sieht man nicht, was wozu gehört. each wie bei ages_of.
func _check_places(name: String, techs: Dictionary, apart: bool = true, tile: Vector2 = ResearchTree.TILE, each: bool = false) -> void:
	var ages: Array[int] = ResearchTree.ages_of(techs, each)
	for next: int in [0] + ages if tile == ResearchTree.TILE else [0]:  # nur die Forschung hat „Aufsteigen“
		var cells: Dictionary[String, Vector3i] = ResearchTree.layout(techs, ages, next)
		assert_array(cells.keys()).contains_exactly_in_any_order(techs.keys())
		var boxes: Dictionary[String, Rect2] = {}
		for id: String in cells:
			boxes[id] = ResearchTree.node_rect(cells[id], ages.size(), tile)
		if next > 0:
			boxes["Aufsteigen"] = ResearchTree.node_rect(Vector3i(ages.find(next), 0, 0), ages.size())
		for id: String in boxes:
			assert_bool(Rect2(Vector2.ZERO, ResearchTree.AREA).encloses(boxes[id])).override_failure_message("%s: %s ragt hinaus: %s" % [name, id, boxes[id]]).is_true()
			for other: String in boxes:
				assert_bool(id != other and boxes[id].intersects(boxes[other])).override_failure_message("%s: %s liegt auf %s" % [name, id, other]).is_false()
		var stretches: Array[Array] = []  # [Voraussetzung, Forschung, Strecke]
		for line: Array in ResearchTree.lines(techs, cells, ages.size(), tile):
			for i: int in line[2].size() - 1:
				var stretch: Rect2 = Rect2(line[2][i], Vector2.ZERO).expand(line[2][i + 1])
				for id: String in boxes:
					assert_bool(not id in line and stretch.grow(1.0).intersects(boxes[id])).override_failure_message(
						"%s: Die Linie von %s nach %s läuft durch %s" % [name, line[0], line[1], id]).is_false()
				for other: Array in stretches if apart else []:
					assert_bool(other[0] != line[0] and other[1] != line[1] and _run_together(other[2], stretch)).override_failure_message(
						"%s: Die Linien %s - %s und %s - %s liegen aufeinander" % [name, line[0], line[1], other[0], other[1]]).is_false()
				stretches.append([line[0], line[1], stretch])


## Zwei Strecken liegen aufeinander, nicht nur über Kreuz.
func _run_together(a: Rect2, b: Rect2) -> bool:
	var flat: bool = a.size.y == 0.0
	return flat == (b.size.y == 0.0) and a.grow(0.5).intersects(b.grow(0.5))


func test_nothing_overlaps_on_any_page() -> void:
	var techs: Dictionary = _village.research.get_techs()
	_check_places("Forschung", ResearchTree.filter_techs(techs, false))
	var magic: Dictionary = ResearchTree.filter_techs(techs, true)
	_check_places("Magie", magic, true, ResearchTree.TILES["magic"] + Vector2(0, ResearchTree.ABOUT), true)
	_check_places("Magie nach Zeitaltern", magic, true, ResearchTree.TILES["magic"])  # so stehen sie, sobald es mehr als vier sind
	for class_id: String in _heroes():
		var tree: Dictionary = _heroes()[class_id].get_techs()
		_check_places(class_id, tree, true, ResearchTree.TILES["class_tree"])
		var cells: Dictionary[String, Vector3i] = ResearchTree.layout(tree, ResearchTree.ages_of(tree))
		for id: String in tree:  # was folgt, steht auf derselben Höhe, die zweite Folge gleich darunter
			var after: Array = tree.keys().filter(func(other: String) -> bool: return id in tree[other].get("requires", []))
			after.sort_custom(func(a: String, b: String) -> bool: return cells[a].y < cells[b].y)
			assert_array(after.map(func(other: String) -> int: return cells[other].y - cells[id].y)).override_failure_message(
				"%s: Was auf %s folgt, steht nicht auf seiner Höhe" % [class_id, id]).is_equal(range(after.size()))


## Platz für später: fünf Zeitalter mit je sechs Forschungen und „Aufsteigen“ darüber, auch bei langen Ketten und mehreren Voraussetzungen.
func test_five_ages_with_six_techs_fit() -> void:
	var techs: Dictionary = {}
	for age: int in range(1, 6):
		for i: int in 6:
			techs["t%d_%d" % [age, i]] = {"age": age, "requires": [
				[], ["t%d_0" % age, "t%d_5" % (age - 1)], ["t%d_1" % age], ["t%d_0" % (age - 1), "t%d_3" % (age - 1)], ["t%d_0" % age, "t%d_3" % age],
				["t%d_1" % (age - 2), "t%d_2" % (age - 1), "t%d_4" % (age - 1)]][i]}
	_check_places("Erfunden", techs, false)
	var cells: Dictionary[String, Vector3i] = ResearchTree.layout(techs, ResearchTree.ages_of(techs))
	var drawn: Array = ResearchTree.lines(techs, cells, 5).map(func(line: Array) -> Array: return [line[0], line[1]])
	assert_array(drawn).contains([["t1_0", "t1_1"], ["t1_3", "t1_4"], ["t1_5", "t2_1"], ["t2_0", "t3_3"], ["t2_3", "t3_3"]])
	assert_array(drawn).not_contains([["t1_0", "t1_4"], ["t1_1", "t3_5"]])  # an t1_3 vorbei und über eine Spalte hinweg ist kein Weg frei
	assert_float(ResearchTree.node_rect(Vector3i.ZERO, 5).size.x).is_equal(177.0)
	for columns: int in [3, 5]:  # zwischen zwei Spalten ist Platz, um einer Linie mit den Augen zu folgen
		var tile: Vector2 = ResearchTree.TILES["class_tree"] if columns == 3 else ResearchTree.TILE
		assert_float(ResearchTree.node_rect(Vector3i(1, 0, 0), columns, tile).position.x - ResearchTree.node_rect(Vector3i.ZERO, columns, tile).end.x).is_equal(38.0)


## Auf jeder Kachel hat der Inhalt Platz, und jede Erklärung passt samt Grund in die Zeile darunter: Sie wird weder höher noch breiter. Alle
## Seiten sind gleich groß. Bei der Magie enden die Spalten kurz unter der letzten Kachel, bei den anderen füllen sie die Seite.
func test_every_tile_and_every_text_fits(language: String, _test_parameters := [["de"], ["en"]]) -> void:
	Pseudo.speak(language)
	before_test()
	var pages: Array[ResearchTree] = [await _open(), await _open(true)]
	for hero: Hero in _heroes().values():
		pages.append(await _open(false, hero))
	for tree: ResearchTree in pages:
		assert_vector(tree._frame.size).is_equal(ResearchTree.WINDOW)
		assert_vector(tree._frame.global_position).is_equal(Vector2(12, 12))
		var last: float = tree._tiles.values().map(func(tile: PictureButton) -> float: return tile.get_rect().end.y).max()
		assert_float(tree._canvas.size.y).is_equal(last + ResearchTree.BELOW if tree.magic else ResearchTree.AREA.y)
		assert_float(tree._canvas.size.y).is_greater_equal(last + ResearchTree.MARGIN)
		_check_line_below(tree)
		var research: Research = tree._research
		for age: int in tree._ready_signs:
			tree._ready_signs[age].show()
			await await_idle_frame()  # was bisher verborgen war, ordnet Godot erst jetzt an
			var sign: Rect2 = tree._ready_signs[age].get_rect()
			var column: Rect2 = ResearchTree.column_rect(tree._ages.find(age), tree._ages.size(), tree._tile)
			assert_bool(sign.size.x > 20.0 and sign.position.x > tree._headers[tree._ages.find(age)].get_rect().end.x and sign.end.x <= column.end.x + ResearchTree.OVER) \
				.override_failure_message("„bereit“ steht nicht rechts neben dem Zeitalter %d: %s, %s" % [age, sign, tree._headers[tree._ages.find(age)].get_rect()]).is_true()
		for age: int in tree._advances:  # ohne eine Forschung und ohne Rohstoffe: der längste Grund
			research.age = age - 1
			tree._refresh()
			await await_idle_frame()  # was bisher verborgen war, ordnet Godot erst jetzt an
			tree._point_at(ResearchTree.ADVANCE)
			if language == "de":
				assert_str(tree._explain.state.text).starts_with("Braucht ").contains(". Es fehlen: ")
			_check_line_below(tree)
			_check_tile(tree._advances[age], ResearchTree.PRICES["research"])
		research.age = 9
		for id: String in tree._tiles:
			research.researched.clear()
			for other: String in research.get_techs():
				research.researched[other] = true
			research.researched.erase(id)  # so fehlen Punkte und Rohstoffe, das gibt den längsten Grund
			tree._refresh()
			_check_tile(tree._tiles[id], ResearchTree.PRICES[tree.page()])
			if tree._abouts.has(id):  # der Satz passt unter Bild, Name und Preis
				var about: Label = tree._abouts[id]
				assert_float((tree._tiles[id]._picture.get_parent() as Control).get_rect().end.y).is_less_equal(about.position.y)
				var stones: Control = about.get_child(0)  # darunter, falls es welche gibt, klein die Runensteine
				assert_float(about.get_minimum_size().y).override_failure_message(about.text).is_less_equal(stones.position.y if stones.get_child_count() > 0 else about.size.y)
				assert_float(stones.get_rect().end.y).is_equal(about.size.y)
			tree._point_at(id)
			_check_line_below(tree)
			tree._point_at("")
			_check_line_below(tree)


## Bild, Name und Preis liegen zwischen den Rändern der Kachel, der Preis nicht verkleinert (in 10 Punkten erkennt niemand Kupfer), und weder
## Schloss noch Schild liegt auf dem Namen.
func _check_tile(tile: PictureButton, price: float) -> void:
	var inside: Vector2 = tile.get_children().filter(func(part: Node) -> bool: return part is BoxContainer)[0].get_combined_minimum_size()
	assert_vector(inside + Vector2.ONE * 2.0 * PictureButton.INSET).override_failure_message("%s: %s von %s" % [tile.title.text, inside, tile.size]).is_less_equal(tile.size)
	for number: Label in tile.cost._numbers.values():
		assert_float((number.get_parent().get_child(0) as Control).size.x).is_equal(price)
	for sign: Control in [tile._badge] + tile.get_children().filter(func(part: Node) -> bool: return part is Label):
		assert_bool(tile.title.get_global_rect().intersects(sign.get_global_rect())).override_failure_message("Auf „%s“ liegt ein Zeichen: %s, %s" % [tile.title.text, tile.title.get_global_rect(), sign.get_global_rect()]).is_false()


func _check_line_below(tree: ResearchTree) -> void:
	assert_float(tree._explain.get_combined_minimum_size().x).override_failure_message(_said(tree)).is_less_equal(tree._explain.size.x)
	assert_float(tree._explain.text.get_line_count() * tree._explain.text.get_line_height() + tree._explain.title.size.y - 3.0).override_failure_message(
		_said(tree)).is_less_equal(ExplainRow.HEIGHT - 8.0)
	assert_str(tree._explain.title.text).is_not_empty()


func test_build_bar_shows_only_unlocked_buildings() -> void:
	var research: Research = _village.research
	var buildings: Dictionary = {
		"hut": {"age": 1},
		"later": {"age": 2},
		"needs_fire": {"age": 1, "requires_tech": "fire"},
	}
	assert_array(Hud.buildable_ids(buildings, research)).contains_exactly(["hut"])
	research.researched["fire"] = true
	assert_array(Hud.buildable_ids(buildings, research)).contains_exactly(["hut", "needs_fire"])
	research.age = 2
	assert_array(Hud.buildable_ids(buildings, research)).contains_exactly(["hut", "later", "needs_fire"])
	assert_array(Hud.buildable_ids(buildings, null)).contains_exactly(["hut", "later", "needs_fire"])  # ohne Forschung alles


## Änderungen (z. B. ein Dorfbewohner liefert ab) dürfen die Kacheln nicht neu bauen, sonst geht ein Klick verloren. Was fehlt, ist orange und
## steht beim Zeigen in Worten da. Ein echter Klick erforscht.
func test_refresh_updates_tiles_in_place() -> void:
	var research: Research = _village.research
	var tree: ResearchTree = await _open()
	assert_str(tree._explain.keys.text).is_equal("R oder Esc: schließen")
	assert_str(_said(tree)).starts_with("Als Nächstes: Steinwerkzeug | Du und deine Leute").ends_with(" | Es fehlen: 10 Forschungspunkte, 10 Holz, 5 Stein")
	assert_that(tree._next_mark.get_rect()).is_equal(tree._tiles["stone_tools"].get_rect())  # derselbe Goldrand wie beim nächsten Ziel
	var tile: PictureButton = tree._tiles["stone_tools"]
	tile.mouse_entered.emit()
	assert_bool(tile.disabled).is_true()  # noch keine Punkte
	assert_str(tile.theme_type_variation).is_equal("ReadyTile")  # blau heißt: Der Weg ist frei. Was am Preis fehlt, sagt die orange Zahl
	assert_str(_said(tree)).is_equal("Steinwerkzeug | Du und deine Leute bauen 25 % schneller ab. "
		+ "Neu: Stein-Spitzhacke und vier weitere Rezepte. | Es fehlen: 10 Forschungspunkte, 10 Holz, 5 Stein")
	research.points = 50.0
	_village.stock = {"wood": 20}
	_inventory.add("stone", 4)
	await get_tree().process_frame
	assert_array(_numbers(tile.cost)).is_equal(["10", "10", "5"])
	assert_array(tile.cost._numbers.values().map(func(number: Label) -> Color: return number.get_theme_color("font_color"))) \
		.is_equal([WindowFrame.TEXT, WindowFrame.TEXT, WindowFrame.MISSING])
	assert_str(tree._explain.state.text).is_equal("Es fehlt: 1 Stein")
	_inventory.add("stone", 1)
	await get_tree().process_frame
	assert_str(tree._explain.state.text).is_equal("Kästchen anklicken: erforschen")
	assert_object(tree._tiles["stone_tools"]).is_same(tile)
	assert_bool(tile.disabled).is_false()
	assert_str(tree._tiles["baskets"]._badge.texture.resource_path).ends_with("lock.png")  # erst Steinwerkzeug
	assert_bool(tree._tiles["baskets"]._badge.visible).is_true()
	assert_str(tree._tiles["baskets"].theme_type_variation).is_equal("TileButton")
	assert_bool(tree._tiles["smelting"]._badge.visible).is_false()  # sein Schloss steht über der ganzen Spalte
	await _click(tile.get_global_rect().get_center(), tree.get_viewport())
	assert_bool(research.researched.has("stone_tools")).is_true()
	assert_object(tree._tiles["stone_tools"]).is_same(tile)
	assert_str(tile.theme_type_variation).is_equal("DoneTile")  # grün, und der Haken sagt es auch ohne Farbe
	assert_str(tile._badge.texture.resource_path).ends_with("check.png")
	assert_bool(tile.disabled).is_true()
	assert_bool(tile.cost.visible).is_false()  # bezahlt ist bezahlt
	assert_str(tree._explain.state.text).is_equal("erforscht")
	assert_that(tree._explain.state.get_theme_color("font_color")).is_equal(WindowFrame.DONE)
	assert_str(tree._tiles["baskets"].theme_type_variation).is_equal("ReadyTile")
	assert_object(tree._tiles["baskets"]._badge.texture).is_null()
	assert_str(tree._points.text).is_equal("40")
	assert_that(tree._next_mark.get_rect()).is_not_equal(tile.get_rect())


## Ohne Maus: Die Pfeiltasten wählen eine Kachel, unten steht, was sie bringt, Enter erforscht.
func test_arrows_and_enter_research() -> void:
	_village.research.points = 50.0
	_village.stock = {"wood": 20, "stone": 5}
	var hero: Hero = _heroes()["mage"]
	hero.gain("milestone", 120.0)
	for tree: ResearchTree in [await _open(), await _open(false, hero)]:
		for key: Key in [KEY_DOWN, KEY_ENTER]:  # der erste Pfeil wählt, was unten als Nächstes steht, in der Klasse das Erste, was man lernen kann
			for down: bool in [true, false]:
				var event := InputEventKey.new()
				event.keycode = key
				event.pressed = down
				tree.get_viewport().push_input(event)
			assert_str(tree._explain.title.text).is_equal("Steinwerkzeug" if tree._hero == null else "Frostkreis")
	assert_bool(_village.research.researched.has("stone_tools")).is_true()
	assert_bool(hero.researched.has("frost_ring")).is_true()


## Mit der Probe-Übersetzung: Jeder Text der drei Seiten kommt aus der Tabelle, worauf man auch zeigt, am Anfang, mittendrin und am Ende.
func test_no_text_slips_past_the_table() -> void:
	Pseudo.start()
	before_test()
	for tree: ResearchTree in [await _open(), await _open(true), await _open(false, _heroes()["mage"])]:
		var research: Research = tree._research
		var ids: Array = research.get_techs().keys().filter(func(id: String) -> bool: return tree._techs.has(id))
		for known: Array in [[], ids.slice(0, ids.size() / 2), ids]:  # aus der Hälfte kommen „nicht gewählt“ und was noch fehlt
			for id: String in known:
				research.researched[id] = true
				research.age = 3
			tree._refresh()
			assert_array(Pseudo.leaks(tree)).is_empty()
			for id: String in tree._tiles.keys() + ([ResearchTree.ADVANCE] if tree._next > 0 else []) + ([ResearchTree.RESPEC] if tree._respec != null else []):
				tree._point_at(id)
				assert_array(Pseudo.leaks(tree._explain)).is_empty()
	Pseudo.stop()


## „Aufsteigen“ steht oben in der nächsten Spalte, breiter als eine Forschung. Fehlt eine Forschung, hängt ein Schloss daran, darauf steht, welche
## zuerst, und die Zeile unten nennt alle. Sind sie da, steht dort der Preis. Golden ist es erst, wenn der Klick etwas tut; dann steht über der
## Spalte „bereit“ statt des Schlosses. Der Klick rückt es eine Spalte weiter.
func test_advancing_is_the_board_over_the_next_column() -> void:
	var research: Research = _village.research
	var tree: ResearchTree = await _open()
	var shown := func() -> Array: return tree._advances.keys().filter(func(age: int) -> bool: return tree._advances[age].visible)
	assert_array(shown.call()).is_equal([2])
	var board: PictureButton = tree._advances[2]
	var place: Rect2 = ResearchTree.node_rect(Vector3i(1, 0, 0), 5)
	assert_bool(board.get_rect().encloses(place) and board.size.x > place.size.x + 10.0).is_true()
	var gold := func() -> bool: return board.get_theme_stylebox("disabled" if board.disabled else "normal").texture.resource_path.ends_with("board_goal.png")
	assert_bool(board.disabled).is_true()
	assert_bool(gold.call()).is_false()
	assert_str(board.note.text).is_equal("Erst Steinwerkzeug")
	assert_bool(board.note.visible and not board.cost.visible).is_true()
	assert_str(board._badge.texture.resource_path).ends_with("lock.png")
	research.researched = {"stone_tools": true}
	tree._refresh()
	assert_str(board.note.text).is_equal("Erst Feuer")
	research.researched = {}
	_village.stock = {"wood": 60, "stone": 60, "flint": 5}
	tree._refresh()
	board.mouse_entered.emit()
	assert_str(_said(tree)).starts_with("Aufsteigen: Bronzezeit | Kupfer und Zinn abbauen.").ends_with(" | Braucht Steinwerkzeug und Feuer. Es fehlen: 40 Holz")
	research.researched = {"stone_tools": true, "fire": true}
	tree._refresh()
	assert_str(tree._explain.state.text).is_equal("Es fehlen: 40 Holz")
	assert_array(tree._ready_signs.values().filter(func(sign: Label) -> bool: return sign.visible)).is_empty()
	assert_object(tree._marks[1].texture).is_not_null()
	assert_object(board._badge.texture).is_null()
	assert_array(_numbers(board.cost)).is_equal(["100", "60", "5"])
	assert_bool(board.cost.visible and not board.note.visible).is_true()
	assert_that(board.cost._numbers["wood"].get_theme_color("font_color")).is_equal(WindowFrame.MISSING)
	assert_bool(gold.call()).is_false()  # noch fehlt Holz
	assert_float(board.title.get_theme_color("font_color").get_luminance()).is_greater(0.5)  # auf dem dunklen Brett hell
	await get_tree().process_frame
	for part: Control in [board._badge, board.cost, board.title]:  # samt dunklem Feld ganz auf dem Brett, nicht auf dem Beschlag
		assert_bool(board.get_global_rect().grow_individual(-8, -5, -8, -10).encloses(part.get_global_rect())).override_failure_message(
			"%s ragt über den Rand von %s" % [part.get_global_rect(), board.get_global_rect()]).is_true()
	_village.stock["wood"] = 100
	tree._refresh()
	assert_bool(gold.call()).is_true()
	assert_str(tree._explain.state.text).is_equal("bereit zum Aufstieg")
	assert_array(tree._ready_signs.values().filter(func(sign: Label) -> bool: return sign.visible)).is_equal([tree._ready_signs[2]])
	assert_object(tree._marks[1].texture).is_null()
	tree._point_at("")
	assert_str(tree._explain.title.text).is_equal("Aufsteigen: Bronzezeit")  # wichtiger als jede Forschung
	assert_float(board.title.get_theme_color("font_color").get_luminance()).is_less(0.2)  # auf dem hellen Brett dunkel
	assert_that(board.cost._numbers["wood"].get_theme_color("font_color")).is_equal(WindowFrame.TEXT)  # der Preis steht in einem dunklen Feld
	var smelting: PictureButton = tree._tiles["smelting"]
	assert_float(smelting.position.y).is_equal(place.position.y + ResearchTree.TILE.y + ResearchTree.GAP.y)
	assert_bool(smelting.get_rect().intersects(board.get_rect())).is_false()
	var advanced: Array = []
	tree.advanced.connect(func() -> void: advanced.append(research.age))
	await _click(board.get_global_rect().get_center(), tree.get_viewport())
	assert_array(advanced).is_equal([2])
	assert_array(shown.call()).is_equal([3])
	assert_object(tree._tiles["smelting"]).is_same(smelting)
	assert_float(smelting.position.y).is_equal(place.position.y)  # rückt an die freie Stelle
	assert_array(tree._headers.map(func(header: Label) -> Color: return header.get_theme_color("font_color"))) \
		.is_equal([WindowFrame.TEXT, WindowFrame.GOLD, WindowFrame.QUIET, WindowFrame.QUIET, WindowFrame.QUIET])
	assert_array(tree._marks.map(func(mark: TextureRect) -> String: return "" if mark.texture == null else mark.texture.resource_path.get_file())) \
		.is_equal(["", "", "lock.png", "lock.png", "lock.png"])  # in der Steinzeit ist noch etwas offen
	for id: String in tree._techs:
		if int(tree._techs[id].get("age", 1)) == 1:
			research.researched[id] = true
	tree._refresh()
	assert_str(tree._marks[0].texture.resource_path).ends_with("check.png")
	research.age = 5
	tree._refresh()
	assert_array(shown.call()).is_empty()


## Hell ist nur der Weg, der gerade offen ist, gegangene sind grün, zu Gesperrtem führt Dunkelbraun. In der Klasse zählt, wo der Weg anfängt.
func test_a_way_shows_whether_it_is_open() -> void:
	var research: Research = _village.research
	var tree: ResearchTree = await _open()
	var colors := func() -> Array: return [tree.way_color("stone_tools", "baskets"), tree.way_color("stone_tools", "bronze_tools"), tree.way_color("fire", "community")]
	assert_array(colors.call()).is_equal([ResearchTree.SHUT, ResearchTree.SHUT, ResearchTree.SHUT])
	research.researched = {"stone_tools": true}
	assert_array(colors.call()).is_equal([ResearchTree.LINE, ResearchTree.SHUT, ResearchTree.SHUT])  # die Bronzezeit kommt erst noch
	research.researched["baskets"] = true
	assert_array(colors.call()).is_equal([WindowFrame.DONE, ResearchTree.SHUT, ResearchTree.SHUT])
	var hero: Hero = _heroes()["mage"]
	var tree_of_class: ResearchTree = await _open(false, hero)
	assert_that(tree_of_class.way_color("fireball", "wildfire")).is_equal(WindowFrame.DONE)  # die Feuerkugel kann er von Anfang an
	assert_that(tree_of_class.way_color("frost_ring", "deep_frost")).is_equal(ResearchTree.LINE)
	assert_that(tree_of_class.way_color("fire_chunk", "great_impact")).is_equal(ResearchTree.SHUT)  # erst ab Stufe 4


## Was eine Forschung freischaltet, steht in den Daten der Gebäude, Einheiten und Rezepte. Ab fünf Rezepten wird nur das erste genannt.
func test_news_come_from_the_data() -> void:
	var items: Dictionary = {}
	var recipes: Dictionary = {}
	for i: int in 9:
		items["thing%d" % i] = {"name": "Ding %d" % i}
		recipes["thing%d" % i] = {"result": {"item": "thing%d" % i}, "requires_tech": "fire" if i < 4 else "iron"}
	recipes["again"] = {"result": {"item": "thing1"}, "requires_tech": "fire"}  # dasselbe auf eine zweite Art
	var buildings: Dictionary = {"hut": {"name": "Hütte"}, "forge": {"name": "Esse", "requires_tech": "fire"}}
	var units: Dictionary = {"smith": {"name": "Schmied", "requires_tech": "fire"}, "guard": {"name": "Wächter", "requires_tech": "wood"}}
	for case: Array in [["fire", " Neu: Esse, Schmied, Ding 0, Ding 1, Ding 2 und Ding 3."], ["wood", " Neu: Wächter."], ["iron", " Neu: Ding 4 und vier weitere Rezepte."], ["clay", ""]]:
		assert_str(ResearchTree.news_of(case[0], buildings, units, recipes, items)).is_equal(case[1])
	var tree: ResearchTree = await _open()
	tree._point_at("bronze_tools")
	assert_str(_said(tree)).contains(" Neu: Schmiede, Speerträger, Bronze-Spitzhacke und vier weitere Rezepte. | Ab Bronzezeit")


func test_tech_tree_and_magic_are_separate() -> void:
	var techs: Dictionary = {"a": {"category": "tools"}, "b": {}, "m": {"category": "magic"}}
	assert_array(ResearchTree.filter_techs(techs, false).keys()).contains_exactly(["a", "b"])
	assert_array(ResearchTree.filter_techs(techs, true).keys()).contains_exactly(["m"])


func test_magic_window_shows_only_magic() -> void:
	var trees: Array[ResearchTree] = [await _open(), await _open(true)]
	assert_bool(trees[0]._tiles.has("stone_tools")).is_true()
	assert_bool(trees[0]._tiles.has("rune_lore")).is_false()
	assert_array(trees[1]._tiles.keys()).contains_exactly_in_any_order(["rune_lore", "rune_lore_2", "rune_mastery", "portal_lore"])
	assert_dict(trees[1]._advances).is_empty()  # Aufsteigen nur im Forschungsbaum
	_village.stock = {"mana": 7}
	_inventory.add("crystal", 2)
	trees[1]._refresh()
	assert_array([trees[1]._points.text, trees[1]._amounts["mana"].text, trees[1]._amounts["crystal"].text]).is_equal(["0", "7", "2"])
	trees[1]._point_at("rune_lore")
	assert_str(_said(trees[1])).is_equal("Runenkunde |  | Ab Eisenzeit")  # was sie bringt, steht schon auf der Karte


## Unter den Magie-Forschungen steht, was sie bringen: jede Verzauberung mit Bild und Stufen. Ein Haken hängt nur an dem, was erforscht ist.
func test_magic_page_shows_what_enchantments_bring() -> void:
	_village.research.researched["rune_lore"] = true
	var tree: ResearchTree = await _open(true)
	var texts: Array = tree._frame.body.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
	var enchantments: Array = GameData.load_json(GameData.ENCHANTMENTS_PATH).values()
	assert_int(tree._stones.size()).is_equal(enchantments.size())
	for i: int in enchantments.size():
		assert_array(texts).contains([enchantments[i]["name"], enchantments[i]["description"]])
		var stone: Array = tree._stones[i]
		assert_int(stone[3].size()).is_equal(enchantments[i]["levels"].size())
		for level: int in stone[3].size():
			var step: Dictionary = enchantments[i]["levels"][level]
			assert_array(texts).contains([Enchanting.effect_text(step), tree._techs[step["requires_tech"]]["name"]])
			assert_bool(stone[3][level][1].visible).is_equal(step["requires_tech"] == "rune_lore")
			assert_that(stone[3][level][3].get_theme_color("font_color")).is_equal(WindowFrame.DONE if step["requires_tech"] == "rune_lore" else WindowFrame.QUIET)
		assert_bool(stone[1].visible).is_false()
		assert_that(stone[0].self_modulate).is_equal(Color.WHITE)
		assert_that(stone[2].get_theme_color("font_color")).is_equal(WindowFrame.TEXT)
	_village.research.researched.clear()
	tree._refresh()
	for stone: Array in tree._stones:  # ohne eine Stufe: ein einziges Schloss, sie tritt zurück
		assert_bool(stone[1].visible).is_true()
		assert_that(stone[0].self_modulate).is_equal(PictureButton.PALE)
		assert_that(stone[2].get_theme_color("font_color")).is_equal(WindowFrame.QUIET)
		assert_bool(stone[3].any(func(level: Array) -> bool: return level[1].visible)).is_false()


## Vier Magie-Forschungen stehen nebeneinander, jede mit einem Satz, was sie bringt; zwei eines Zeitalters teilen sich Feld, Überschrift und
## Schloss. Kommt eine fünfte dazu, stehen sie wie die Forschungen nach Zeitaltern untereinander.
func test_magic_stands_side_by_side() -> void:
	var tree: ResearchTree = await _open(true)
	var ids: Array = ["rune_lore", "rune_lore_2", "rune_mastery", "portal_lore"]
	assert_array(tree._ages).is_equal([3, 4, 5, 5])
	assert_bool(ids.all(func(id: String) -> bool: return tree._tiles[id].position.y == ResearchTree.HEADER)).is_true()
	assert_array(tree._headers.map(func(header: Label) -> String: return header.text)).is_equal(["Eisenzeit", "Mittelalter", "Pulverzeit", ""])
	assert_array(tree._marks.map(func(mark: TextureRect) -> bool: return mark.texture != null)).is_equal([true, true, false, true])
	for i: int in 3:
		assert_float(tree._tiles[ids[i]].get_rect().end.x + ResearchTree.GAP.x).is_equal(tree._tiles[ids[i + 1]].position.x)
		assert_array(tree._ways[ids[i]].map(func(way: Array) -> String: return way[0])).is_equal([ids[i + 1]])
	assert_str(tree._abouts["rune_lore"].text).starts_with("Verzauberungen der Stufe I. Neu: ")
	assert_array(ids.map(func(id: String) -> int: return tree._abouts[id].get_child(0).get_child_count())).is_equal([4, 3, 3, 0])  # Leichtfuß hat nur eine Stufe
	for stone: Array in tree._stones:
		assert_bool(Rect2(Vector2.ZERO, stone[0].size).encloses(stone[1].get_rect())).is_true()
	for id: String in ids:  # der Name ist heller als der Satz darunter, auch gesperrt
		assert_float(tree._tiles[id].title.get_theme_color("font_color").get_luminance()).is_greater(tree._abouts[id].get_theme_color("font_color").get_luminance() + 0.1)
	var techs: Dictionary = tree._techs.duplicate()
	techs["fifth"] = {"name": "Fünfte", "category": "magic", "age": 5, "requires": ["rune_mastery"]}
	_village.research = Research.new(techs, GameData.load_json(GameData.AGES_PATH), _items)
	tree = await _open(true)
	assert_array(tree._ages).is_equal([3, 4, 5])
	assert_dict(tree._abouts).is_empty()


## Klassenbaum (Taste K): lernen und umlernen. Auf jeder Kachel steht kurz, was sie bringt, auf einer Fähigkeit auch ihre Taste und ihre Energie.
func test_class_window_learns_and_resets() -> void:
	for hero: Hero in _heroes().values():
		var tree: ResearchTree = await _open(false, hero)
		assert_int(tree._tiles.size()).is_equal(10)
		assert_str(tree._points.text).is_equal("Freie Klassenpunkte: 0")
		assert_str(_said(tree)).is_equal("%s, Stufe 1 | Jede neue Stufe bringt dir einen Klassenpunkt. | noch 120 Erfahrung bis Stufe 2" % hero.info("name"))
		assert_bool(tree._respec.disabled).is_true()
		for id: String in tree._tiles:  # was fehlt oder dass man es schon kann
			tree._point_at(id)
			assert_str(tree._explain.state.text).is_not_empty()
		tree._point_at("")
		assert_str(tree._respec.note.text).is_equal("Noch keine Punkte verteilt")
		hero.gain("block", 10000.0)
		tree._refresh()
		assert_str(_said(tree)).contains(", Stufe 8 | Du hast Punkte frei: ").ends_with(" | höchste Stufe erreicht")
		assert_str(tree._points.text).is_equal("Freie Klassenpunkte: 7")
		var upgrade: String = hero.get_techs().keys().filter(func(id: String) -> bool: return hero.ability(id).is_empty())[0]
		_check_buys(tree)
		for id: String in tree._tiles:
			assert_str(tree._tiles[id].note.text).is_equal(hero.get_techs()[id]["brief"])
			assert_bool(tree._tiles[id].note.is_visible_in_tree()).is_true()
		tree._tiles[upgrade].pressed.emit()
		tree._refresh()
		assert_bool(hero.researched.has(upgrade)).is_true()
		_check_buys(tree)
		tree._point_at(upgrade)
		assert_str(tree._explain.state.text).is_equal("gelernt")
		assert_bool(tree._respec.note.visible).is_false()
		assert_array(_numbers(tree._respec.cost)).is_equal(["10", "10"])
		assert_bool(tree._respec.disabled).is_true()  # noch nichts zum Bezahlen da
		tree._point_at(ResearchTree.RESPEC)
		assert_str(_said(tree)).starts_with("Punkte neu verteilen | Alle Klassenpunkte").ends_with(" | Es fehlen: 10 Holz, 10 Stein")
		_village.stock = {"wood": 10, "stone": 10}
		tree._refresh()
		assert_bool(tree._respec.disabled).is_false()
		tree._respec.pressed.emit()
		tree._refresh()
		assert_str(tree._points.text).is_equal("Freie Klassenpunkte: 7")
		assert_dict(tree._advances).is_empty()
		for id: String in tree._tiles:
			hero.research(id, _village, _inventory)
		tree._point_at("")
		tree._refresh()
		assert_str(_said(tree)).ends_with(", Stufe 8 | Alle Punkte sind verteilt. Willst du etwas anderes lernen, verteil sie neu. | höchste Stufe erreicht")
		_check_line_below(tree)
		assert_array(tree._energies.keys()).is_equal([hero.ability_on(1), hero.ability_on(2), hero.ability_on(3)])
		for id: String in tree._energies:  # manche Verbesserung senkt die Energie, die auf der Kachel steht
			assert_str(tree._energies[id].text).is_equal(str(roundi(hero.ability(id)["energy"])))
			assert_str(tree._keys[id].text).is_equal(Controls.text_of("ability_%d" % hero.ability(id)["slot"], "short"))
			assert_bool(tree._keys[id].is_visible_in_tree()).is_true()


## Blau mit dem Schild „1 Punkt“ ist genau das, was man jetzt lernen kann. Ohne freie Punkte leuchtet nichts.
func _check_buys(tree: ResearchTree) -> void:
	for points: float in [tree._hero.points, 0.0]:
		var before: float = tree._hero.points
		tree._hero.points = points
		tree._refresh()
		for id: String in tree._tiles:
			var now: bool = tree._hero.research_problem(id, _village, _inventory).is_empty()
			assert_bool(tree._buys[id].visible).override_failure_message("%s, %d frei" % [id, points]).is_equal(now)
			assert_bool(tree._tiles[id].theme_type_variation == &"ReadyTile").override_failure_message("%s, %d frei" % [id, points]).is_equal(now)
			for part: Control in [tree._tiles[id].title, tree._tiles[id].note]:
				assert_bool(now and part.get_global_rect().intersects(tree._buys[id].get_global_rect())).override_failure_message("Das Schild verdeckt „%s“" % part.text).is_false()
		tree._hero.points = before
	tree._refresh()


## Reiter im Tuch: Ein echter Klick auf einen anderen meldet die Seite, der eigene ist gedrückt und tut nichts. Ohne Klasse fehlt „Klasse“.
func test_tabs_choose_the_page() -> void:
	var tree: ResearchTree = await _open(true)
	var chosen: Array = []
	tree.page_chosen.connect(func(id: String) -> void: chosen.append(id))
	var tabs: Array = tree._frame.head.find_children("*", "Button", true, false)
	assert_array(tabs.map(func(tab: Button) -> String: return tab.text)).is_equal(ResearchTree.PAGES.values())
	assert_array(tabs.map(func(tab: Button) -> bool: return tab.button_pressed)).is_equal(ResearchTree.PAGES.keys().map(func(id: String) -> bool: return id == "magic"))
	assert_bool(tree._frame.title.visible).is_false()
	for tab: Button in tabs:
		await _click(tab.get_global_rect().get_center(), tree.get_viewport())
	assert_array(chosen).is_equal(ResearchTree.PAGES.keys().filter(func(id: String) -> bool: return id != "magic"))
	assert_array(tabs.map(func(tab: Button) -> bool: return tab.button_pressed)).is_equal(ResearchTree.PAGES.keys().map(func(id: String) -> bool: return id == "magic"))
	var plain: ResearchTree = await _open(false, null, false)
	assert_array(plain._frame.head.find_children("*", "Button", true, false).map(func(tab: Button) -> String: return tab.text)).not_contains(["Klasse"])


## „Eins von beiden“: Der erste Klick fragt nach, ein Doppelklick zählt nur als einer, der nächste gilt für immer. Zeigt die Maus woandershin,
## ist die Frage vergessen. Das Schild auf der Fuge verdeckt nichts.
func test_a_choice_asks_before_it_is_final() -> void:
	const QUESTION: String = "Noch einmal klicken: „Vorarbeiter“ gilt für immer, „Schreiber“ fällt weg."
	var research: Research = _village.research
	var tree: ResearchTree = await _open()
	var upper: PictureButton = tree._tiles["scribes"]
	var lower: PictureButton = tree._tiles["overseers"]
	assert_array(tree._signs.keys()).is_equal(["scribes", "guards", "recruits"])
	var board: Label = tree._signs["scribes"]
	assert_that(board.self_modulate).is_equal(WindowFrame.QUIET)  # die Bronzezeit kommt erst noch
	research.age = 2
	research.points = 100.0
	_village.stock = {"wood": 100, "clay": 100}
	research.changed.emit()
	await get_tree().process_frame
	assert_vector(board.size).is_equal(ResearchTree.SIGN)
	assert_float(board.get_rect().get_center().y).is_equal((upper.get_rect().end.y + lower.position.y) / 2.0)
	for part: Control in [upper.title, upper.cost, lower.title, lower.cost, lower._badge]:
		assert_bool(part.get_global_rect().intersects(board.get_global_rect())).override_failure_message("Das Schild verdeckt %s" % part).is_false()
	assert_that(board.self_modulate).is_equal(WindowFrame.GOLD)
	var click: Callable = _click.bind(lower.get_global_rect().get_center(), tree.get_viewport())
	tree._point_at("overseers")
	assert_str(tree._explain.text.text).ends_with(" Nur eins von beiden: Schreiber oder Vorarbeiter.")
	for i: int in 4:  # ein Doppelklick, dann einer, der gleich noch zweimal klickt
		if i > 0:  # die Uhr stellen: Auf vollem Rechner läge zwischen zwei Klicks mehr Zeit, als ein Doppelklick dauert
			tree._asked_at = Time.get_ticks_msec() - (0 if i == 1 else BuildMode.DOUBLE_CLICK / 2)
		await click.call()
		assert_dict(research.researched).is_empty()
		assert_str(tree._explain.state.text).is_equal(QUESTION)
		_check_line_below(tree)
		assert_that(tree._explain.state.get_theme_color("font_color")).is_equal(WindowFrame.MISSING)
		assert_str(lower.note.text).is_equal("noch einmal klicken")
		assert_bool(lower.note.visible and not lower.disabled).is_true()
	tree._point_at("")
	tree._point_at("overseers")
	assert_str(tree._explain.state.text).is_equal("Kästchen anklicken: erforschen")
	assert_bool(lower.cost.visible and not lower.note.visible).is_true()  # wieder der Preis
	tree._asked_at -= BuildMode.DOUBLE_CLICK
	await click.call()  # die Maus war woanders: Er fragt noch einmal
	assert_dict(research.researched).is_empty()
	_village.add_stock("stone", 1)  # jemand liefert ab: Die Frage bleibt stehen
	await get_tree().process_frame
	assert_str(tree._explain.state.text).is_equal(QUESTION)
	tree._asked_at -= BuildMode.DOUBLE_CLICK
	await click.call()
	await get_tree().process_frame
	assert_array(research.researched.keys()).is_equal(["overseers"])
	assert_str(lower.theme_type_variation).is_equal("DoneTile")
	assert_str(_said(tree)).ends_with(" | erforscht").not_contains("Nur eins von beiden")
	assert_bool(upper.disabled).is_true()
	assert_str(upper._badge.texture.resource_path).ends_with("lock.png")
	assert_str(upper.note.text).is_equal("nicht gewählt")
	assert_bool(upper.note.visible and not upper.cost.visible).is_true()
	assert_that(board.self_modulate).is_equal(WindowFrame.QUIET)
	tree._point_at("scribes")
	assert_str(_said(tree)).ends_with(" | Du hast „Vorarbeiter“ gewählt").not_contains("Nur eins von beiden")


## Ist in einem Zeitalter alles erforscht, führt die Zeile unten zum Aufstieg, auch wenn dafür noch etwas fehlt, und im letzten steht dort „Alles
## erforscht“. Die andere Seite einer Wahl ist nie das Nächste: Sie geht nicht mehr.
func test_the_row_below_leads_on_when_everything_is_researched() -> void:
	for side: int in 2:
		before_test()
		var research: Research = _village.research
		var tree: ResearchTree = await _open()
		for age: int in [1, 2, 3, 4, 5]:
			research.age = age
			for id: String in tree._techs:
				var sides: Array = tree._techs.keys().filter(func(other: String) -> bool: return other == id or other in research.rivals(id))
				if int(tree._techs[id]["age"]) == age and (sides.size() == 1 or sides[side] == id):
					research.researched[id] = true
			research.changed.emit()
			await get_tree().process_frame
			if age < 5:
				assert_str(_said(tree)).starts_with("Aufsteigen: %s | " % research.age_name(age + 1)).contains(" | Es fehlen: ")
				assert_object(tree._frame.first).is_same(tree._advances[age + 1])
			else:
				assert_str(_said(tree)).is_equal("Alles erforscht |  | ")
