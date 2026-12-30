extends GdUnitTestSuite
## Seite „Ziele“: Sie zeigt genau die Ziele, die es in dieser Welt gibt, was sie bringen und wie weit man ist.

const Pseudo := preload("res://tests/pseudo_translation.gd")
const PEOPLE: int = 7

var _village: Village
var _goals: Dictionary


func before_test() -> void:
	GameSession.world_seed = 7
	_goals = GameData.load_json(GameData.MILESTONES_PATH)
	_village = Village.new(50)
	_village.research = Research.new(GameData.load_json(GameData.TECHS_PATH), GameData.load_json(GameData.AGES_PATH),
		GameData.load_json(GameData.ITEMS_PATH), _goals)
	_village.enemies = [Village.new(10)]
	for i: int in PEOPLE:
		_village.units.append(auto_free(Node3D.new()))


func after_test() -> void:
	Pseudo.speak("de")


func after() -> void:
	GameSession.world_seed = 0


func _open(goals: Dictionary = _goals, has_class: bool = true) -> GoalsWindow:
	var page: GoalsWindow = auto_free(GoalsWindow.new())
	page.theme = WindowFrame.look()
	add_child(page)
	page.setup(_village, goals, has_class)
	page.open()
	return page


## Ein Ziel, wo es gerade steht: auf der goldenen Tafel oder auf dem Regal.
func _place(page: GoalsWindow, id: String) -> GoalsWindow.Place:
	return page._places[id] if page._places[id].visible else page._cards[_goals[id]["group"]]


func _said(page: GoalsWindow) -> String:
	return " | ".join([page._explain.title.text, page._explain.text.text, page._explain.state.text])


## Erreichtes steht in voller Farbe mit Haken auf dem Regal, der Rest wie aus Holz geschnitzt, und oben rückt das nächste Ziel nach.
func test_a_reached_goal_gets_its_check_while_the_page_is_open() -> void:
	var page: GoalsWindow = _open()
	assert_str(page._total.text).is_equal("0 von %d geschafft" % _goals.size())
	assert_str(page._cards["Rohstoffe"].id).is_equal("first_flint")
	assert_bool(page._places["first_flint"].visible).is_false()  # nie doppelt
	page._cards["Rohstoffe"].mouse_entered.emit()
	assert_str(page._explain.title.text).is_equal("Erster Feuerstein")
	_village.add_stock("flint", 1)
	assert_str(page._explain.title.text).is_equal(_goals["first_find"]["name"])  # auf der Tafel unter der Maus steht schon das nächste
	assert_str(page._total.text).is_equal("1 von %d geschafft" % _goals.size())
	assert_float(page._bar.value / page._bar.max_value).is_equal_approx(1.0 / _goals.size(), 0.001)
	assert_array(page._reached.values().map(func(label: Label) -> String: return label.text)).is_equal(["0 von 9", "1 von 10", "0 von 10"])
	assert_array(_goals.keys().filter(func(id: String) -> bool: return _place(page, id).check.visible)).is_equal(["first_flint"])
	assert_str(page._cards["Rohstoffe"].id).is_equal("first_find")
	assert_bool(page._places["first_flint"].visible).is_true()
	assert_object(page._places["first_flint"].picture.material).is_null()
	assert_object(page._places["first_tin"].picture.material).is_same(page._carved)


## Oben steht, was im laufenden Zeitalter zu schaffen ist. Wann das ist, folgt aus den anderen Daten: Jeder Rohstoff braucht eine Quelle.
func test_the_card_shows_what_can_be_done_next() -> void:
	var needs: Dictionary = GoalsWindow.ages_needed(_goals)
	assert_array(needs.keys()).is_equal(_goals.keys())
	for age: int in [1, 2, 3, 4, 5]:
		var expected: Array = [["first_storehouse", "first_flint", "first_study", "bronze_age", "first_find", "first_barracks", "first_soldier", "people_10", "people_40",
			"blocks_1000", "first_raid", "leader_down", "enemies_50"], ["first_copper", "first_tin", "first_bronze", "first_tower", "iron_age"],
			["first_iron", "first_crystal", "first_mana", "first_enchant", "medieval_age", "iron_armor"], ["powder_age"],
			["first_sulfur", "first_gunpowder", "enchant_3", "great_portal"]][age - 1]
		assert_array(needs.keys().filter(func(id: String) -> bool: return needs[id] == age)).is_equal(expected)
	var page: GoalsWindow = _open()
	var shown := func() -> Array: return page._cards.values().map(func(card: GoalsWindow.Place) -> String: return card.id)
	var reach := func(ids: Array) -> void:
		for id: String in ids:
			_village.research.reached[id] = true
		_village.research.changed.emit()
	assert_array(shown.call()).is_equal(["first_storehouse", "first_flint", "first_barracks"])
	reach.call(["first_flint", "first_find", "first_barracks", "first_soldier"])
	assert_array(shown.call()).is_equal(["first_storehouse", "blocks_1000", "first_raid"])  # Kupfer und Mana gibt es noch nicht
	_village.research.age = 3
	reach.call(["first_storehouse", "first_study", "bronze_age", "first_tower", "people_10", "people_40", "iron_age", "first_mana"])
	assert_array(shown.call()).is_equal(["medieval_age", "first_copper", "first_enchant"])
	reach.call(_goals.keys())  # alles geschafft: Auf jeder Tafel bleibt das letzte Ziel, mit Haken
	assert_array(shown.call()).is_equal(["people_40", "blocks_1000", "great_portal"])
	for card: GoalsWindow.Place in page._cards.values():
		assert_bool(card.check.visible and not card.bar.visible).is_true()
		assert_str(card.count.text).is_equal("geschafft")
	assert_str(page._total.text).is_equal("%d von %d geschafft" % [_goals.size(), _goals.size()])


## Zeigt die Maus auf ein Ziel oder führen die Pfeiltasten hin, steht unten, was zu tun ist und was es bringt, und das Bild zeigt seine Farben.
func test_pointing_and_arrows_explain_a_goal() -> void:
	_village.counts = {"block": 312}
	var page: GoalsWindow = _open()
	page._places["first_tin"].mouse_entered.emit()
	assert_str(_said(page)).is_equal("Erstes Zinn | Baue Zinnerz ab. Es liegt etwas tiefer. | bringt 10 Forschungspunkte")
	assert_object(page._places["first_tin"].picture.material).is_null()
	page._places["first_tin"].mouse_exited.emit()
	assert_object(page._places["first_tin"].picture.material).is_same(page._carved)
	page._places["blocks_1000"].mouse_entered.emit()
	assert_str(page._explain.state.text).is_equal("312 von 1000 · bringt 20 Forschungspunkte")
	page._places["blocks_1000"].mouse_exited.emit()
	_village.research.reached["first_tin"] = true
	page._places["first_tin"].mouse_entered.emit()
	assert_str(page._explain.state.text).is_equal("geschafft")
	page._places["first_tin"].mouse_exited.emit()
	await await_idle_frame()
	for step: Array in [[KEY_DOWN, "Erstes Lager"], [KEY_RIGHT, "Erster Feuerstein"], [KEY_DOWN, "Erstes Kupfer"], [KEY_DOWN, "Erstes Eisen"], [KEY_UP, "Erstes Kupfer"]]:
		var event := InputEventKey.new()
		event.keycode = step[0]
		event.pressed = true
		page.get_viewport().push_input(event)
		assert_str(page._explain.title.text).is_equal(step[1])


## Die Auswahl der Pfeiltasten läuft außen um die goldene Tafel: Deren Bild liegt über dem Knopf und verdeckte sie sonst.
func test_the_frame_of_the_arrow_keys_shows_around_the_card() -> void:
	for card: GoalsWindow.Place in _open()._cards.values():
		var frame: StyleBoxFlat = card.get_theme_stylebox("focus")
		assert_float(frame.expand_margin_top).is_greater_equal(float(frame.border_width_top))


## Ohne Gegner fehlen Angriff, Anführer und besiegte Gegner. Sonst wären dort nie alle Ziele zu schaffen.
func test_a_peaceful_world_has_no_goals_against_an_enemy() -> void:
	var hostile: Array = _goals.keys().filter(func(id: String) -> bool: return _goals[id].get("enemy", false))
	assert_array(hostile).is_not_empty()
	assert_array(_open()._goals.keys()).is_equal(_goals.keys())
	_village.enemies.clear()
	var page: GoalsWindow = _open()
	assert_array(page._goals.keys()).not_contains(hostile).has_size(_goals.size() - hostile.size())
	assert_str(page._total.text).is_equal("0 von %d geschafft" % (_goals.size() - hostile.size()))


## In der Welt von früher gibt es nichts zu entdecken.
func test_the_world_of_old_has_no_goal_for_a_find() -> void:
	GameSession.world_seed = 0
	assert_array(_open()._goals.keys()).not_contains(["first_find"]).has_size(_goals.size() - 1)


## Was dasteht, ist, was man bekommt: im Modus „Lang“ halbe Punkte, aufgerundet.
func test_the_points_are_those_of_the_mode() -> void:
	var long: Dictionary = GameMode.scaled(GameData.MILESTONES_PATH, _goals, {"research_points": 0.5})
	_village.research = Research.new({}, GameData.load_json(GameData.AGES_PATH), {}, long)
	var page: GoalsWindow = _open(long)
	assert_str(page._cards["Rohstoffe"].points.text).is_equal("+3")
	page._cards["Rohstoffe"].mouse_entered.emit()
	assert_str(page._explain.state.text).is_equal("bringt 3 Forschungspunkte")
	_village.research.notice("item", "flint")
	assert_float(_village.research.points).is_equal(3.0)


## Der Balken auf der Tafel zeigt denselben Stand wie die Zahl. Was man mit einem Mal schafft, hat keinen.
func test_counted_goals_show_how_far_they_are() -> void:
	_village.counts = {"block": 312}
	var page: GoalsWindow = _open()
	for id: String in ["first_flint", "first_raid", "enchant_3"]:  # „Stufe III“ hat auch eine Zahl, aber keinen Stand
		page._show(page._cards["Dorf"], id)
		assert_bool(page._cards["Dorf"].bar.visible).is_false()
		assert_str(page._cards["Dorf"].count.text).is_empty()
	for counted: Array in [["people_10", "%d von 10" % PEOPLE, PEOPLE / 10.0], ["blocks_1000", "312 von 1000", 0.312], ["enemies_50", "0 von 50", 0.0]]:
		page._show(page._cards["Dorf"], counted[0])
		assert_bool(page._cards["Dorf"].bar.visible).is_true()
		assert_str(page._cards["Dorf"].count.text).is_equal(counted[1])
		assert_float(page._cards["Dorf"].bar.value / page._cards["Dorf"].bar.max_value).is_equal_approx(counted[2], 0.001)
	assert_bool(page._places["blocks_1000"].bar.visible).is_true()  # genauso auf dem Regal
	assert_float(page._places["blocks_1000"].bar.value).is_equal(312.0)
	assert_str(page._places["blocks_1000"].count.text).is_equal("312 von 1000")
	_village.counts["block"] = 1200
	_village.count("block")
	_village.changed.emit()
	assert_bool(page._places["blocks_1000"].check.visible and not page._places["blocks_1000"].bar.visible).is_true()
	assert_str(page._places["blocks_1000"].count.text).is_empty()  # Haken und Farbe sagen genug


## Zeigt man auf nichts, steht unten, was im laufenden Zeitalter neu ist. In der Steinzeit erklärt die Zeile die Seite.
func test_the_news_follow_the_age() -> void:
	var page: GoalsWindow = _open()
	assert_str(page._explain.title.text).is_equal("Jedes Ziel bringt Forschungspunkte")
	for number: int in [2, 3, 4, 5]:
		_village.research.age = number
		_village.research.changed.emit()
		var age: Dictionary = _village.research.age_data(number)
		assert_str(page._explain.title.text).is_equal("%s – das ist neu:" % age["name"])
		for entry: Dictionary in age["news"]:
			assert_str(page._explain.text.text).contains(entry["text"])


## Je Gruppe ein Regal. Jeder Name hat unter seinem Bild Platz, jeder Satz auf der goldenen Tafel und in der Zeile unten, auch mit den Punkten
## von „Schnell“. Alle Bilder stehen auf ihrem Brett, und kein Platz liegt auf einem anderen.
func test_no_text_slips_past_the_table() -> void:
	Pseudo.start()
	before_test()
	var page: GoalsWindow = _open()
	for age: int in [1, 5]:  # in der Steinzeit gibt es nichts Neues, da steht etwas anderes in der Zeile unten
		_village.research.age = age
		page._point_at(null)
		assert_array(Pseudo.leaks(page)).is_empty()
		for id: String in _goals:
			page._point_at(page._places[id])
			assert_array(Pseudo.leaks(page._explain)).is_empty()
		for id: String in _goals:
			_village.research.reached[id] = true
	Pseudo.stop()


func test_every_goal_fits_its_shelf(language: String, _test_parameters := [["de"], ["en"]]) -> void:
	Pseudo.speak(language)
	before_test()
	_village.counts = {"block": 999, "enemy": 49}
	for i: int in 32:
		_village.units.append(auto_free(Node3D.new()))
	var page: GoalsWindow = _open(GameMode.scaled(GameData.MILESTONES_PATH, _goals, {"research_points": 2.0}))
	await await_idle_frame()
	await await_idle_frame()
	assert_vector(page._frame.size).is_equal(ResearchTree.WINDOW)  # alle vier Seiten sind gleich groß
	assert_array(page._cards.keys()).is_equal([GameData.say("Dorf"), GameData.say("Rohstoffe"), GameData.say("Kampf und Magie")])
	for column: int in 3:
		var field: Rect2 = ResearchTree.column_rect(column, 3)
		field.size.y = page._canvas.size.y
		var card: GoalsWindow.Place = page._cards.values()[column]
		var group: Array = page._groups.values()[column]
		var parts: Array = [card] + group.map(func(id: String) -> Control: return page._places[id]).filter(func(place: Control) -> bool: return place.visible)
		assert_int(parts.size()).is_equal(group.size())
		for part: Control in parts:
			assert_bool(field.encloses(part.get_rect())).override_failure_message("%s ragt aus dem Regal" % part.id).is_true()
			assert_array(parts.filter(func(other: Control) -> bool: return other != part and other.get_rect().intersects(part.get_rect()))).is_empty()
	var card: GoalsWindow.Place = page._cards.values()[0]
	for id: String in _goals:
		var place: GoalsWindow.Place = page._places[id]
		page._show(place, id)  # auch was gerade auf der Tafel steht, kommt später aufs Regal
		assert_vector(place.picture.position + place.picture.size * Vector2(0.5, 1.0)).is_equal_approx(Vector2(place.size.x / 2.0, 54), Vector2.ONE * 0.1)
		_check_text(place.title, 2)
		assert_float(place.title.size.x).is_less_equal(GoalsWindow.PLACE.size.x - 10.0)  # so weit stehen zwei Namen nebeneinander mindestens auseinander
		page._show(card, id)
		await await_idle_frame()
		_check_text(card.title, 1)
		_check_text(card.sentence, 2)
		var row: Control = card.points.get_parent()
		assert_float(row.get_combined_minimum_size().x).override_failure_message("%s: Die Punkte stoßen an den Balken" % id).is_less_equal(card.bar.position.x - row.position.x - 6.0)
		for one: GoalsWindow.Place in [place, card]:  # wäre der Text breiter, wüchse sein Feld über den Balken hinaus
			assert_float(one.count.size.x).override_failure_message("„%s“ passt nicht auf den Balken" % one.count.text).is_equal(one.bar.size.x)
		page._point_at(place)
		assert_float(page._explain.get_combined_minimum_size().x).is_less_equal(page._explain.size.x)
		assert_int(page._explain.text.get_line_count()).is_equal(1)
	page._point_at(null)
	for number: int in [1, 2, 3, 4, 5]:
		_village.research.age = number
		page._refresh()
		await await_idle_frame()
		assert_int(page._explain.text.get_line_count()).is_less_equal(2)
		assert_vector(page._frame.size).is_equal(ResearchTree.WINDOW)


## Bei einem Angriff hängt das rote Tuch über der Mitte jeder Seite. Den Balken im Kopf verdeckt es nicht, auch nicht mit den breitesten Zahlen.
func test_the_raid_cloth_does_not_cover_the_bar(language: String, _test_parameters := [["de"], ["en"]]) -> void:
	Pseudo.speak(language)
	before_test()
	for id: String in _goals:
		_village.research.reached[id] = true
	var page: GoalsWindow = _open()
	var cloth: WarningCloth = auto_free(WarningCloth.new(load("res://assets/ui/raid.png")))
	cloth.theme = WindowFrame.look()
	add_child(cloth)
	for text: String in [GameData.say("Angriff! %d %s") % [28, GameData.say("Soldaten")], GameData.say("Hauptlager in Gefahr!")]:
		cloth.say(text, "188 " + GameData.say("Blöcke"))
		await await_idle_frame()
		assert_float(page._bar.get_global_rect().position.x - page._frame.get_global_rect().get_center().x).override_failure_message(text) \
			.is_greater(cloth.get_combined_minimum_size().x / 2.0 + 8.0)


## Höchstens so viele Zeilen, und kein Wort ist breiter als sein Platz.
func _check_text(line: Label, most: int) -> void:
	assert_int(line.get_line_count()).override_failure_message("„%s“ braucht %d Zeilen" % [line.text, line.get_line_count()]).is_less_equal(most)
	var font: Font = line.get_theme_font("font")
	for word: String in line.text.split(" "):
		assert_float(font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, line.get_theme_font_size("font_size")).x).override_failure_message(
			"„%s“ ist zu breit" % word).is_less_equal(line.size.x)


func test_the_tabs_lead_to_the_other_pages() -> void:
	for has_class: bool in [true, false]:
		var page: GoalsWindow = _open(_goals, has_class)
		var chosen: Array = []
		page.page_chosen.connect(chosen.append)
		assert_bool(page._frame.tabs["goals"].button_pressed).is_true()
		for id: String in page._frame.tabs:
			page._frame.tabs[id].pressed.emit()  # der eigene tut nichts
		assert_array(chosen).is_equal(["research", "magic", "class_tree"] if has_class else ["research", "magic"])
