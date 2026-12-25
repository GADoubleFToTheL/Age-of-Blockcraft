extends GdUnitTestSuite
## Forschungsbaum: Anordnung aus den Daten, Kästchen-Text, Gebäudeleiste nach Zeitalter und Forschung.


func test_layout_puts_requirements_left_and_ages_in_order() -> void:
	var techs: Dictionary = {
		"a": {"age": 1},
		"b": {"age": 1, "requires": ["a"]},
		"c": {"age": 1, "requires": ["b", "a"]},
		"d": {"age": 1},
		"e": {"age": 2, "requires": ["a"]},
		"f": {"age": 2, "requires": ["e", "c"]},
	}
	var cells: Dictionary = ResearchTree.layout(techs)
	assert_int(cells.size()).is_equal(techs.size())
	for id: String in techs:
		for required: String in techs[id].get("requires", []):
			assert_int(cells[required].x).override_failure_message("%s muss links von %s stehen" % [required, id]).is_less(cells[id].x)
	assert_int(cells["e"].x).is_greater(cells["c"].x)  # Bronzezeit-Spalten erst nach allen Steinzeit-Spalten
	assert_int(cells["a"].x).is_equal(0)
	assert_int(cells["d"].x).is_equal(0)
	var seen: Dictionary = {}
	for id: String in cells:
		assert_bool(seen.has(cells[id])).override_failure_message("zwei Kästchen auf %s" % cells[id]).is_false()
		seen[cells[id]] = true


func test_layout_survives_a_circle() -> void:
	var cells: Dictionary = ResearchTree.layout({"a": {"requires": ["b"]}, "b": {"requires": ["a"]}})
	assert_int(cells.size()).is_equal(2)


func test_layout_of_real_data_has_no_overlaps() -> void:
	var techs: Dictionary = GameData.load_json(GameData.TECHS_PATH)
	var cells: Dictionary = ResearchTree.layout(techs)
	assert_int(cells.size()).is_equal(techs.size())
	assert_int(cells["baskets"].x).is_greater(cells["stone_tools"].x)


func test_node_text() -> void:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var text: String = ResearchTree.node_text({"name": "Feuer", "points": 10, "cost": {"wood": 10}}, items)
	assert_str(text).is_equal("Feuer\n10 FP · 10 Holz")
	assert_str(ResearchTree.node_text({"name": "Nichts", "points": 3}, items)).is_equal("Nichts\n3 FP")


func test_build_bar_shows_only_unlocked_buildings() -> void:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var research := Research.new(GameData.load_json(GameData.TECHS_PATH), GameData.load_json(GameData.AGES_PATH), items)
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


## Eine Linie über mehrere Spalten darf nicht durch die Kästchen dazwischen laufen.
func test_long_lines_go_around_boxes() -> void:
	var step := ResearchTree.NODE_SIZE + ResearchTree.GAP
	assert_int(ResearchTree.line_points(Vector2.ZERO, Vector2(step.x, step.y)).size()).is_equal(2)  # Nachbarspalte: gerade
	var points: PackedVector2Array = ResearchTree.line_points(Vector2.ZERO, Vector2(step.x * 3, 0))
	var middle_box := Rect2(Vector2(step.x, 0), ResearchTree.NODE_SIZE)
	for i: int in points.size() - 1:
		for t: float in [0.1, 0.5, 0.9]:
			var p: Vector2 = points[i].lerp(points[i + 1], t)
			assert_bool(middle_box.has_point(p) or Rect2(Vector2(step.x * 2, 0), ResearchTree.NODE_SIZE).has_point(p)) \
				.override_failure_message("Linie läuft bei %s durch ein Kästchen" % p).is_false()
	assert_that(points[points.size() - 1]).is_equal(Vector2(step.x * 3, ResearchTree.NODE_SIZE.y / 2.0))


## Änderungen (z. B. ein Dorfbewohner liefert ab) dürfen die Kästchen nicht neu bauen, sonst geht ein Klick verloren.
func test_refresh_updates_buttons_in_place() -> void:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var research := Research.new(GameData.load_json(GameData.TECHS_PATH), GameData.load_json(GameData.AGES_PATH), items)
	var village := Village.new(5)
	village.research = research
	var inventory := Inventory.new(items, 9, 18)
	var tree: ResearchTree = auto_free(ResearchTree.new())
	add_child(tree)
	tree.setup(village, inventory, items)
	tree.open()
	var button: Button = tree._buttons["stone_tools"]
	assert_bool(button.disabled).is_true()  # noch keine Punkte
	research.points = 50.0
	village.stock = {"wood": 20, "stone": 10}
	tree._refresh()
	assert_object(tree._buttons["stone_tools"]).is_same(button)
	assert_bool(button.disabled).is_false()
	assert_bool(research.research("stone_tools", village, inventory)).is_true()
	tree._refresh()
	assert_object(tree._buttons["stone_tools"]).is_same(button)
	assert_str(button.theme_type_variation).is_equal("DoneTile")  # grün, und der Haken sagt es auch ohne Farbe
	assert_bool((button.get_child(0) as Control).visible).is_true()
	assert_bool(button.disabled).is_true()


func test_tech_tree_and_magic_are_separate() -> void:
	var techs: Dictionary = {"a": {"category": "tools"}, "b": {}, "m": {"category": "magic"}}
	assert_array(ResearchTree.filter_techs(techs, false).keys()).contains_exactly(["a", "b"])
	assert_array(ResearchTree.filter_techs(techs, true).keys()).contains_exactly(["m"])


func test_magic_window_shows_only_magic() -> void:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var village := Village.new(5)
	village.research = Research.new(GameData.load_json(GameData.TECHS_PATH), GameData.load_json(GameData.AGES_PATH), items)
	var inventory := Inventory.new(items, 9, 18)
	var trees: Array[ResearchTree] = []
	for magic: bool in [false, true]:
		var tree: ResearchTree = auto_free(ResearchTree.new())
		tree.magic = magic
		add_child(tree)
		tree.setup(village, inventory, items)
		tree.open()
		trees.append(tree)
	assert_bool(trees[0]._buttons.has("stone_tools")).is_true()
	assert_bool(trees[0]._buttons.has("rune_lore")).is_false()
	assert_array(trees[1]._buttons.keys()).contains_exactly_in_any_order(["rune_lore", "rune_lore_2", "rune_mastery"])
	assert_bool(trees[1]._advance_button.visible).is_false()  # Aufsteigen nur im Forschungsbaum
	village.stock = {"mana": 7}
	inventory.add("crystal", 2)
	trees[1]._refresh()
	assert_str(trees[1]._points_label.text).ends_with("Mana 7 · Kristall 2")
	assert_str(trees[1]._infos["rune_lore"]).contains("(Ab Eisenzeit)")


## Jeder Preis muss in sein Kästchen passen: sonst wird der Knopf breiter, und der Baum ist rechts abgeschnitten.
func test_every_box_is_wide_enough() -> void:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var techs: Dictionary = GameData.load_json(GameData.TECHS_PATH)
	var button: Button = auto_free(Button.new())
	button.theme = WindowFrame.look()
	button.theme_type_variation = &"DoneTile"
	add_child(button)
	for id: String in techs:
		button.text = ResearchTree.node_text(techs[id], items)
		assert_float(button.get_minimum_size().x).override_failure_message("'%s' ist zu breit" % id).is_less_equal(ResearchTree.NODE_SIZE.x)


## Klassenbaum (Taste K): lernen, umlernen, und das Fenster passt auch bei der kleinsten Bildgröße ohne Rollbalken.
func test_class_window_learns_and_resets() -> void:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var config: Dictionary = GameData.load_json(GameData.CLASSES_PATH)
	var village := Village.new(5)
	village.research = Research.new({}, {}, items)
	var inventory := Inventory.new(items, 9, 18)
	for class_id: String in config["classes"]:
		var hero := Hero.new(config, class_id, items)
		var tree: ResearchTree = auto_free(ResearchTree.new())
		add_child(tree)
		tree.setup(village, inventory, items, hero)
		tree.open()
		assert_int(tree._buttons.size()).is_equal(10)
		assert_vector(tree._canvas.custom_minimum_size).is_less_equal(Vector2(1152 * 0.9, 648 * 0.6 - 12.0))
		for id: String in tree._buttons:
			assert_float((tree._buttons[id] as Button).get_minimum_size().x).override_failure_message("'%s' ist zu breit" % id).is_less_equal(ResearchTree.NODE_SIZE.x)
		assert_str(tree._points_label.text).is_equal("Freie Klassenpunkte: 0")
		assert_bool(tree._respec_button.disabled).is_true()
		hero.gain("block", 10000.0)
		tree._refresh()
		assert_str(tree._points_label.text).is_equal("Freie Klassenpunkte: 7")
		var upgrade: String = hero.get_techs().keys().filter(func(id: String) -> bool: return hero.ability(id).is_empty())[0]
		(tree._buttons[upgrade] as Button).pressed.emit()
		tree._refresh()
		assert_bool(hero.researched.has(upgrade)).is_true()
		assert_str(tree._infos[upgrade]).ends_with("(gelernt)")
		assert_str(tree._respec_button.text).is_equal("Punkte neu verteilen (10 Holz, 10 Stein)")
		assert_bool(tree._respec_button.disabled).is_true()  # noch nichts zum Bezahlen da
		village.stock = {"wood": 10, "stone": 10}
		tree._refresh()
		assert_bool(tree._respec_button.disabled).is_false()
		tree._respec_button.pressed.emit()
		tree._refresh()
		assert_str(tree._points_label.text).is_equal("Freie Klassenpunkte: 7")
		assert_bool(tree._advance_button.visible).is_false()
		for id: String in tree._buttons:
			hero.research(id, village, inventory)
		tree._refresh()
		for id: String in tree._buttons:  # manche Verbesserung senkt die Energie, die auf dem Kästchen steht
			assert_str((tree._buttons[id] as Button).text).is_equal(ResearchTree.hero_text(hero, id))
