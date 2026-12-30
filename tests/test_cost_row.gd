extends GdUnitTestSuite

const Pseudo := preload("res://tests/pseudo_translation.gd")
## Preis mit Bildern (CostRow) und Kachel (PictureButton).


func test_what_is_missing_is_orange_until_it_is_there() -> void:
	var stock: Dictionary = {"wood": 12}
	var have := func(id: String) -> int: return stock[id]
	var tile: PictureButton = auto_free(PictureButton.new(null, "Hütte", Vector2(110, 92), 48.0))
	tile.show_cost({"wood": 20}, have)
	var number: Label = tile.cost._numbers["wood"]
	assert_str(number.text).is_equal("20")
	assert_that(number.get_theme_color("font_color")).is_equal(WindowFrame.MISSING)
	stock["wood"] = 20
	tile.show_cost({"wood": 20}, have)
	assert_that(number.get_theme_color("font_color")).is_equal(WindowFrame.TEXT)
	assert_object(tile.cost._numbers["wood"]).is_same(number)  # nicht neu gebaut, sonst verschluckt die Kachel den Klick


func test_points_come_first_and_the_box_shows_both_numbers() -> void:
	var row: CostRow = auto_free(CostRow.new(20.0, 17, true))
	var have := func(id: String) -> int: return 15 if id == CostRow.POINTS else 2
	row.show_cost({"bronze": 5, "wood": 2}, have, 10)
	assert_array(row._numbers.keys()).is_equal([CostRow.POINTS, "bronze", "wood"])
	assert_array(row._numbers.values().map(func(number: Label) -> String: return number.text)).is_equal(["10", "2/5", "2"])
	row.show_cost({"stone": 3}, have)
	assert_int(row.get_child_count()).is_equal(1)  # ein anderer Preis: die alten Bilder sind weg


func test_a_tile_says_why_it_is_locked_and_what_is_done() -> void:
	var tile: PictureButton = auto_free(PictureButton.new(null, "Bogenschütze", Vector2(132, 128), 64.0))
	tile.set_state(PictureButton.State.LOCKED)
	tile.show_note("Ab Eisenzeit", true)
	assert_bool(tile.disabled and tile.note.visible and not tile.cost.visible and tile._badge.texture != null).is_true()
	tile.set_state(PictureButton.State.DONE)
	assert_bool(tile.disabled and tile._badge.texture != null).is_true()
	tile.set_state(PictureButton.State.OPEN)
	tile.show_cost({"wood": 1}, func(_id: String) -> int: return 0)
	assert_bool(tile.disabled or tile.note.visible or tile._badge.texture != null).is_false()
	tile.set_state(PictureButton.State.READY)
	assert_bool(tile.disabled or tile._badge.texture != null).is_false()
	tile.theme = WindowFrame.look()
	add_child(tile)
	tile.disabled = true  # nur Rohstoffe fehlen: Der Rand bleibt blau, das Bild kräftig
	assert_object(tile.get_theme_stylebox("disabled").texture).is_same(tile.get_theme_stylebox("normal").texture)
	assert_that(tile._picture.modulate).is_equal(Color.WHITE)


func after_test() -> void:
	Pseudo.speak("de")


## Kein Name und kein Preis ragt aus seiner Kachel, auf dem Bau-Brett und beim Ausbilden (132 breit).
func test_every_name_and_price_fits_its_tile(language: String, _test_parameters := [["de"], ["en"]]) -> void:
	Pseudo.speak(language)
	for file: Array in [[GameData.BUILDINGS_PATH, BuildBoard.TILE.x, BuildBoard.PRICE], [GameData.UNITS_PATH, 132.0, 13.0]]:
		var entries: Dictionary = GameData.load_json(file[0])
		for id: String in entries:
			var tile: PictureButton = auto_free(PictureButton.new(null, entries[id]["name"], Vector2(file[1], 100), 48.0, false, file[2]))
			tile.theme = WindowFrame.look()
			add_child(tile)
			tile.show_cost(entries[id].get("cost", {}), func(_id: String) -> int: return 0)
			assert_float(maxf(tile.title.get_combined_minimum_size().x, tile.cost.get_combined_minimum_size().x)).override_failure_message(
				"%s: zu breit" % id).is_less_equal(file[1] - 8.0)
