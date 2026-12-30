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


func test_a_reached_goal_gets_its_check_while_the_page_is_open() -> void:
	var page: GoalsWindow = _open()
	assert_str(page._total.text).is_equal("0 von %d erreicht" % _goals.size())
	assert_bool(page._checks["first_flint"].visible).is_false()
	_village.add_stock("flint", 1)
	assert_str(page._total.text).is_equal("1 von %d erreicht" % _goals.size())
	assert_array(_goals.keys().filter(func(id: String) -> bool: return page._checks[id].visible)).is_equal(["first_flint"])
	assert_that(page._points["first_flint"].get_theme_color("font_color")).is_equal(WindowFrame.DONE)
	assert_that(page._points["first_tin"].get_theme_color("font_color")).is_not_equal(WindowFrame.DONE)


## Ohne Gegner fehlen Angriff, Anführer und besiegte Gegner. Sonst wären dort nie alle Ziele zu schaffen.
func test_a_peaceful_world_has_no_goals_against_an_enemy() -> void:
	var hostile: Array = _goals.keys().filter(func(id: String) -> bool: return _goals[id].get("enemy", false))
	assert_array(hostile).is_not_empty()
	assert_array(_open()._goals.keys()).is_equal(_goals.keys())
	_village.enemies.clear()
	var page: GoalsWindow = _open()
	assert_array(page._goals.keys()).not_contains(hostile).has_size(_goals.size() - hostile.size())
	assert_str(page._total.text).is_equal("0 von %d erreicht" % (_goals.size() - hostile.size()))


## In der Welt von früher gibt es nichts zu entdecken.
func test_the_world_of_old_has_no_goal_for_a_find() -> void:
	GameSession.world_seed = 0
	assert_array(_open()._goals.keys()).not_contains(["first_find"]).has_size(_goals.size() - 1)


## Was dasteht, ist, was man bekommt: im Modus „Lang“ halbe Punkte, aufgerundet.
func test_the_points_are_those_of_the_mode() -> void:
	var long: Dictionary = GameMode.scaled(GameData.MILESTONES_PATH, _goals, {"research_points": 0.5})
	_village.research = Research.new({}, GameData.load_json(GameData.AGES_PATH), {}, long)
	var page: GoalsWindow = _open(long)
	_village.research.notice("item", "flint")
	assert_str(page._points["first_flint"].text).is_equal("+3")
	assert_float(_village.research.points).is_equal(3.0)


func test_counted_goals_show_how_far_they_are() -> void:
	_village.counts = {"block": 312}
	var page: GoalsWindow = _open()
	assert_str(page._counts["people_10"].text).is_equal("%d/10" % PEOPLE)
	assert_str(page._counts["blocks_1000"].text).is_equal("312/1000")
	assert_str(page._counts["enemies_50"].text).is_equal("0/50")
	for id: String in ["first_flint", "first_raid", "enchant_3"]:  # „Stufe III“ hat auch eine Zahl, aber keinen Stand
		assert_str(page._counts[id].text).is_empty()
	_village.counts["block"] = 1200
	_village.count("block")
	_village.changed.emit()
	assert_str(page._counts["blocks_1000"].text).is_empty()  # erreicht: Der Haken sagt alles
	assert_bool(page._checks["blocks_1000"].visible).is_true()


func test_the_news_follow_the_age() -> void:
	var page: GoalsWindow = _open()
	assert_bool(page._news.visible).is_false()  # Steinzeit
	for number: int in [2, 3, 4, 5]:
		_village.research.age = number
		_village.research.changed.emit()
		var texts: Array = page._news.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
		var age: Dictionary = _village.research.age_data(number)
		assert_array(texts).is_equal(["%s – das ist neu:" % age["name"]] + age["news"].map(func(entry: Dictionary) -> String: return entry["text"]))
		assert_bool(page._news.visible).is_true()


## Je Gruppe eine Spalte. Kein Name stößt an seinen Stand, keine Beschreibung ragt hinaus, auch mit den Punkten von „Schnell“.
func test_every_goal_fits_its_column(language: String, age: int, _test_parameters := [["de", 1], ["de", 2], ["en", 1], ["en", 2]]) -> void:
	Pseudo.speak(language)
	before_test()
	_village.research.age = age
	_village.counts = {"block": 999, "enemy": 49}
	for i: int in 32:
		_village.units.append(auto_free(Node3D.new()))
	var page: GoalsWindow = _open(GameMode.scaled(GameData.MILESTONES_PATH, _goals, {"research_points": 2.0}))
	await await_idle_frame()
	await await_idle_frame()
	var left: Dictionary = {}
	for id: String in _goals:
		var row: Control = page._checks[id].get_parent().get_parent()
		assert_vector(row.size).override_failure_message("„%s“ braucht %s" % [_goals[id]["name"], row.size]).is_equal(Vector2(GoalsWindow.COLUMN, GoalsWindow.ROW if age > 1 else GoalsWindow.LOOSE_ROW))
		left[_goals[id]["group"]] = row.global_position.x
	assert_array(left.keys()).is_equal([GameData.say("Dorf"), GameData.say("Rohstoffe"), GameData.say("Kampf und Magie")])
	assert_float(left.values()[1] - left.values()[0]).is_equal(GoalsWindow.COLUMN + GoalsWindow.GAP)
	assert_float(left.values()[2] - left.values()[1]).is_equal(GoalsWindow.COLUMN + GoalsWindow.GAP)
	assert_vector(page._frame.size).is_equal(ResearchTree.WINDOW)
	assert_float(page._frame.foot.size.y).is_equal(ResearchTree.EXPLAIN)  # „Zurück“ steht auf allen vier Seiten an derselben Stelle


func test_the_tabs_lead_to_the_other_pages() -> void:
	for has_class: bool in [true, false]:
		var page: GoalsWindow = _open(_goals, has_class)
		var chosen: Array = []
		page.page_chosen.connect(chosen.append)
		assert_bool(page._frame.tabs["goals"].button_pressed).is_true()
		for id: String in page._frame.tabs:
			page._frame.tabs[id].pressed.emit()  # der eigene tut nichts
		assert_array(chosen).is_equal(["research", "magic", "class_tree"] if has_class else ["research", "magic"])
