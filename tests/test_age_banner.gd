extends GdUnitTestSuite
## Feier zum neuen Zeitalter: Banner, was es Platz braucht, und dass „Stufe N erreicht!“ darauf wartet.

const Pseudo := preload("res://tests/pseudo_translation.gd")
const SMALLEST := Vector2i(1152, 648)

var _screen: SubViewport
var _hud: Hud
var _ages: Dictionary = GameData.load_json(GameData.AGES_PATH)


func before_test() -> void:
	_screen = auto_free(SubViewport.new())
	_screen.size = SMALLEST
	add_child(_screen)
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	_hud = (load("res://scenes/ui/hud.tscn") as PackedScene).instantiate()
	_screen.add_child(_hud)
	_hud.setup(Inventory.new(items, 1, 1), items, GameData.load_json(GameData.BUILDINGS_PATH))
	var village := Village.new(10)
	for item_id: String in ["wood", "stone", "dirt", "clay", "flint", "copper_ore", "tin_ore", "bronze", "iron_ore", "iron", "crystal", "mana",
			"sulfur", "gunpowder"]:  # alles, was im Lager zusammenkommt: zwei volle Reihen
		assert_bool(items.has(item_id)).is_true()
		village.stock[item_id] = 230
	_hud.show_village(village)
	for cloth: WarningCloth in _hud._cloths.get_children():  # mehr hängt nie unter dem Kompass
		cloth.say("Portal", "4:12")
		cloth.visible = cloth != _hud._level_cloth


func after_test() -> void:
	Pseudo.speak("de")


## Aufgerollt liegt es zwischen Kompass und Fadenkreuz und lässt den Kasten „Nächster Schritt“ frei. Alles darauf liegt auf dem Tuch. Was von der
## Anzeige dahinter läge, ist so lange weg; Kompass und Warnung bleiben zu sehen, bei der üblichen Größe auch die Dorf-Tafel.
func test_the_banner_leaves_crosshair_and_card_free(language: String, _test_parameters := [["de"], ["en"]]) -> void:
	Pseudo.speak(language)
	before_test()
	_ages = GameData.load_json(GameData.AGES_PATH)
	for size: Vector2i in [SMALLEST, Vector2i(1280, 720)]:
		_screen.size = size
		for age_id: String in _ages.keys().slice(1):
			_hud.show_age(_ages[age_id])
			var banner: AgeBanner = _hud._banner
			assert_float(banner.size.y).is_equal(0.0)
			banner._tween.custom_step(AgeBanner.UNROLL)
			for i: int in 2:
				await get_tree().process_frame
			var area: Rect2 = banner.get_global_rect()
			assert_vector(area.size).is_equal_approx(AgeBanner.AREA, Vector2.ONE)
			assert_bool(area.intersects((_hud.get_node("Crosshair/Plus") as Control).get_global_rect())).is_false()
			assert_float(area.end.x).is_less(size.x - GuideCard.MARGIN - GuideCard.AREA.x)
			for part: Control in _hud._parts() + [_hud._raid_cloth]:
				assert_bool(part.visibility_layer > 0 and area.intersects(part.get_global_rect())).override_failure_message(
					"%s läuft hinter das Banner (%s)" % [part, size]).is_false()
			assert_array([_hud._compass.visibility_layer, _hud._raid_cloth.visibility_layer, _hud._village_panel.visibility_layer]) \
				.is_equal([1, 1, 0 if size == SMALLEST else 1])
			var free := Rect2(area.position + AgeBanner.TEXT.position, AgeBanner.TEXT.size)
			for part: Control in banner.find_children("*", "Label", true, false) + banner.find_children("*", "HBoxContainer", true, false):
				assert_bool(free.encloses(part.get_global_rect())).override_failure_message(
					"%s in %s: %s ragt aus %s" % [age_id, size, part.get_global_rect(), free]).is_true()
			for part: Control in [banner] + banner.find_children("*", "Control", true, false):
				if part is not Label:
					assert_int(part.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)
			banner.free()


## Mit dem Spiel steht auch das Banner, und die übrige Anzeige räumt es nicht weg wie ein Fenster.
func test_the_banner_stands_still_with_the_game() -> void:
	_hud.show_age(_ages["bronze_age"])
	assert_bool(_hud._banner.can_process()).is_true()
	get_tree().paused = true
	var runs: bool = _hud._banner.can_process()
	get_tree().paused = false
	assert_bool(runs).is_false()
	assert_bool(_hud._is_window_open()).is_false()


## Ein Aufstieg bringt oft eine Stufe mit, noch bevor das Banner da ist. Ihr Tuch samt Ton kommt erst, wenn es weg ist.
func test_the_level_cloth_waits_for_the_banner() -> void:
	var line: WarningCloth = _hud._level_cloth
	_hud._show_level_up.call_deferred(2)  # wie hero.level_up verbunden ist
	_hud.show_age(_ages["bronze_age"])
	await get_tree().process_frame
	assert_bool(line.visible).is_false()
	var banner: AgeBanner = _hud._banner
	_hud._show_level_up(3)
	banner._tween.custom_step(AgeBanner.UNROLL + AgeBanner.SECONDS)
	assert_bool(line.visible).is_false()
	banner._tween.custom_step(1.0)
	assert_bool(line.visible).is_true()
	assert_str(line.text).starts_with("Stufe 3 erreicht!")
	assert_object(_hud._banner).is_null()
	await get_tree().process_frame
	assert_bool(is_instance_valid(banner)).is_false()
	_hud._show_level_up(4)  # ohne Banner wie immer
	assert_str(line.text).starts_with("Stufe 4 erreicht!")


## Hinter einem Fenster steht ein Banner still. Wer dort gleich das nächste Zeitalter erreicht, sieht beide nacheinander, danach kommt die Stufe.
func test_two_ages_in_a_row_are_both_celebrated() -> void:
	_hud.show_age(_ages["bronze_age"])
	_hud._show_level_up(4)
	var banner: AgeBanner = _hud._banner
	_hud.show_age(_ages["iron_age"])
	for age: String in ["bronze_age", "iron_age"]:
		assert_object(_hud._banner).is_same(banner)
		assert_array(banner.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)).contains([_ages[age]["name"]])
		assert_bool(_hud._level_cloth.visible).is_false()
		banner._tween.custom_step(AgeBanner.UNROLL + AgeBanner.SECONDS)
		banner._tween.custom_step(1.0)
		banner = _hud._banner
	assert_object(banner).is_null()
	assert_str(_hud._level_cloth.text if _hud._level_cloth.visible else "").starts_with("Stufe 4 erreicht!")
	await get_tree().process_frame
	assert_array(_hud.find_children("*", "AgeBanner", true, false)).is_empty()
