extends GdUnitTestSuite
## Bauplatz: Grundfläche, Einebnen, Kosten-Text.


func test_footprint_is_centered_on_aimed_block() -> void:
	# Lager 3×2×3 auf Block (10, 4, -3): Ecke einen Block versetzt, eine Lage höher.
	assert_that(BuildMode.footprint_origin(Vector3i(10, 4, -3), Vector3i(3, 2, 3))).is_equal(Vector3i(9, 5, -4))
	assert_that(BuildMode.footprint_origin(Vector3i(0, 0, 0), Vector3i(1, 1, 1))).is_equal(Vector3i(0, 1, 0))


func test_cells_to_clear_cover_building_plus_one_layer() -> void:
	var cells: Array[Vector3i] = BuildMode.cells_to_clear(Vector3i(9, 5, -4), Vector3i(3, 2, 3))
	assert_int(cells.size()).is_equal(3 * 3 * 3)
	assert_bool(cells.has(Vector3i(9, 5, -4))).is_true()  # Ecke unten
	assert_bool(cells.has(Vector3i(11, 7, -2))).is_true()  # Luftlage über dem Dach
	assert_bool(cells.has(Vector3i(9, 4, -4))).is_false()  # Boden bleibt


func test_cells_to_fill_lie_under_building() -> void:
	var cells: Array[Vector3i] = BuildMode.cells_to_fill(Vector3i(9, 5, -4), Vector3i(3, 2, 3), 3)
	assert_int(cells.size()).is_equal(3 * 3 * 3)
	for cell: Vector3i in cells:
		assert_int(cell.y).is_between(2, 4)


func test_building_aabb_matches_data() -> void:
	var data: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)["storehouse"]
	var building: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	building.setup("storehouse", data, Vector3i(9, 5, -4))
	assert_that(building.get_aabb()).is_equal(AABB(Vector3(9, 5, -4), Vector3(3, 2, 3)))
	assert_bool(building.is_dropoff()).is_true()
	# Figur direkt daneben überlappt nicht, Figur mitten drin schon.
	var beside := AABB(Vector3(12.0, 5.0, -3.5), Vector3(0.7, 1.8, 0.7))
	var inside := AABB(Vector3(10.0, 5.0, -3.5), Vector3(0.7, 1.8, 0.7))
	assert_bool(building.get_aabb().intersects(beside)).is_false()
	assert_bool(building.get_aabb().intersects(inside)).is_true()


func test_cost_text() -> void:
	assert_str(BuildMode.cost_text({"wood": 20, "stone": 5}, {"wood": {"name": "Holz"}, "stone": {"name": "Stein"}})) \
		.is_equal("20 Holz, 5 Stein")


func test_edit_area_includes_fill_and_clear_layer() -> void:
	var area: AABB = BuildMode.edit_area(Vector3i(9, 5, -4), Vector3i(3, 2, 3))
	for cell: Vector3i in BuildMode.cells_to_fill(Vector3i(9, 5, -4), Vector3i(3, 2, 3), BuildMode.FILL_DEPTH) \
			+ BuildMode.cells_to_clear(Vector3i(9, 5, -4), Vector3i(3, 2, 3)):
		assert_bool(area.has_point(Vector3(cell) + Vector3.ONE * 0.5)).override_failure_message("%s fehlt" % cell).is_true()
	# Figur neben dem Bauplatz, aber in einer Spalte, die aufgefüllt würde: steht im Weg.
	assert_bool(area.intersects(AABB(Vector3(10.0, 3.0, -3.5), Vector3(0.7, 1.8, 0.7)))).is_true()
	assert_bool(area.intersects(AABB(Vector3(12.0, 3.0, -3.5), Vector3(0.7, 1.8, 0.7)))).is_false()


func test_stacked_buildings_overlap() -> void:
	# Lager direkt auf einem anderen Lager: die Kästen berühren sich nur, das Auffüllen träfe aber das untere.
	var lower: AABB = BuildMode.edit_area(Vector3i(0, 0, 0), Vector3i(3, 2, 3))
	assert_bool(lower.intersects(BuildMode.edit_area(Vector3i(0, 2, 0), Vector3i(3, 2, 3)))).is_true()
	assert_bool(lower.intersects(BuildMode.edit_area(Vector3i(3, 0, 0), Vector3i(3, 2, 3)))).is_false()  # daneben geht


func test_ring_cells_surround_footprint() -> void:
	var cells: Array[Vector2i] = Building.ring_cells(Vector3i(0, 0, 0), Vector3i(3, 2, 3))
	assert_int(cells.size()).is_equal(12)
	assert_that(cells[0]).is_equal(Vector2i(3, 0))
	assert_that(cells[1]).is_equal(Vector2i(3, 1))  # zweiter Platz auf derselben Seite
	for cell: Vector2i in cells:
		var inside: bool = cell.x >= 0 and cell.x < 3 and cell.y >= 0 and cell.y < 3
		assert_bool(inside).is_false()


func _storehouse(corner: Vector3i, as_site: bool) -> Building:
	var building: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	building.setup("storehouse", GameData.load_json(GameData.BUILDINGS_PATH)["storehouse"], corner, as_site)
	return building


func test_progress_after() -> void:
	assert_float(Building.progress_after(0.0, 5.0, 10.0)).is_equal_approx(0.5, 0.0001)
	assert_float(Building.progress_after(0.9, 5.0, 10.0)).is_equal(1.0)  # nie über fertig hinaus
	assert_float(Building.progress_after(0.0, 1.0, 0.0)).is_equal(1.0)  # ohne Bauzeit sofort fertig


func test_site_is_built_step_by_step() -> void:
	var site: Building = _storehouse(Vector3i.ZERO, true)
	var count: Array[int] = [0]
	site.finished.connect(func() -> void: count[0] += 1)
	assert_bool(site.is_finished()).is_false()
	assert_bool(site.is_dropoff()).is_false()  # Baustelle nimmt nichts an
	var half: float = site.build_time() / 2.0
	site.add_work(half)
	assert_float(site.progress).is_equal_approx(0.5, 0.0001)
	site.add_work(half)
	site.add_work(half)
	assert_bool(site.is_finished()).is_true()
	assert_bool(site.is_dropoff()).is_true()
	assert_int(count[0]).is_equal(1)  # "fertig" nur einmal gemeldet
	assert_bool(_storehouse(Vector3i.ZERO, false).is_finished()).is_true()  # ohne Baustelle sofort fertig


## Ein Spielstand darf nicht mehr Wartende nennen, als "spawns" Leute hat (z. B. weil die Daten inzwischen weniger nennen).
func test_loading_never_waits_for_more_people_than_the_data_has() -> void:
	var storehouse: Building = _storehouse(Vector3i.ZERO, false)
	for case: Array in [[99, 2], [1, 1], [-5, 0]]:
		storehouse.load_state({"progress": 1.0, "waiting": case[0]})
		assert_int(storehouse.waiting).is_equal(case[1])


func test_pick_nearest_building_on_ray() -> void:
	var near: Building = _storehouse(Vector3i(5, 0, 0), false)
	var far: Building = _storehouse(Vector3i(15, 0, 0), false)
	var list: Array[Node3D] = [far, near]
	assert_object(Building.pick(list, Vector3(0, 1, 1), Vector3.RIGHT, 100.0)).is_same(near)
	assert_object(Building.pick(list, Vector3(0, 1, 1), Vector3.LEFT, 100.0)).is_null()  # daneben
	assert_object(Building.pick(list, Vector3(0, 1, 1), Vector3.RIGHT, 3.0)).is_null()  # zu weit weg


func test_about_text_takes_the_numbers_from_the_data() -> void:
	var items: Dictionary = {"ore": {"name": "Erz"}, "wood": {"name": "Holz"}, "iron": {"name": "Eisen"}}
	var recipe: Dictionary = {"input": {"ore": 2.0, "wood": 1.0}, "output": {"iron": 1.0}, "seconds": 12.0}
	assert_str(Hud.about_text({"description": "{output} aus {input} in {seconds} s", "recipe": recipe}, items)).is_equal("1 Eisen aus 2 Erz, 1 Holz in 12 s")
	assert_str(Hud.about_text({"description": "{output} aus {input}", "convert": recipe}, items)).is_equal("1 Eisen aus 2 Erz, 1 Holz")
	assert_str(Hud.about_text({"description": "{places} Plätze, {people} Leute, {points} FP, {range} Blöcke", "population": 5.0, "spawns": [{}, {}],
		"research_per_second": 0.2, "attack_range": 14.0}, items)).is_equal("5 Plätze, 2 Leute, 12 FP, 14 Blöcke")
	var village: Village = _village()
	village.research = Research.new(GameData.load_json(GameData.TECHS_PATH), GameData.load_json(GameData.AGES_PATH), {})
	village.research.researched["scribes"] = true  # „Schreiber“: ein Drittel mehr
	assert_str(Hud.about_text({"description": "{points} FP", "research_per_second": 0.2}, items, village)).is_equal("16 FP")


func test_no_building_on_wild_plants_only() -> void:
	var blocks: Dictionary = GameData.load_json(GameData.BLOCKS_PATH)
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	assert_bool(BuildMode.is_wild_plant("leaves", blocks, items)).is_true()  # Baumkrone von oben
	assert_bool(BuildMode.is_wild_plant("log", blocks, items)).is_false()  # Holzboden, selbst gesetzt
	assert_bool(BuildMode.is_wild_plant("grass", blocks, items)).is_false()
	assert_bool(BuildMode.is_wild_plant("stone", blocks, items)).is_false()


func _smelter(as_site: bool) -> Building:
	var smelter: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	smelter.setup("smelter", GameData.load_json(GameData.BUILDINGS_PATH)["smelter"], Vector3i.ZERO, as_site)
	return smelter


func test_smelter_makes_bronze_every_ten_seconds() -> void:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var village := Village.new(5)
	var inventory := Inventory.new(items, 9, 18)
	village.stock = {"copper_ore": 1, "tin_ore": 2, "wood": 5}
	inventory.add("copper_ore", 1)  # der Rest kommt aus dem Inventar der Figur
	var smelter: Building = _smelter(false)
	for i: int in 99:
		assert_bool(smelter.tick_recipe(0.1, village, inventory)).is_false()  # 9,9 s
	assert_bool(smelter.tick_recipe(0.11, village, inventory)).is_true()  # 0,11 statt 0,1: 100 × 0,1 ist beim Rechnen knapp unter 10
	assert_int(village.get_stock("bronze")).is_equal(2)
	assert_int(village.get_stock("copper_ore")).is_equal(0)  # erst aus dem Vorrat
	assert_int(village.get_stock("wood")).is_equal(4)
	assert_int(inventory.count("copper_ore")).is_equal(1)
	assert_bool(smelter.tick_recipe(10.0, village, inventory)).is_true()  # zweiter Durchgang mit dem Erz der Figur
	assert_int(inventory.count("copper_ore")).is_equal(0)
	assert_int(village.get_stock("bronze")).is_equal(4)
	assert_bool(smelter.tick_recipe(10.0, village, inventory)).is_false()  # Erz alle: wartet
	assert_int(village.get_stock("bronze")).is_equal(4)


func test_smelter_site_and_other_buildings_make_nothing() -> void:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var village := Village.new(5)
	var inventory := Inventory.new(items, 9, 18)
	village.stock = {"copper_ore": 5, "tin_ore": 5, "wood": 5}
	assert_bool(_smelter(true).tick_recipe(20.0, village, inventory)).is_false()  # Baustelle
	var store: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	store.setup("storehouse", GameData.load_json(GameData.BUILDINGS_PATH)["storehouse"], Vector3i.ZERO)
	assert_bool(store.tick_recipe(20.0, village, inventory)).is_false()  # kein Rezept
	assert_int(village.get_stock("bronze")).is_equal(0)


## Der Markt verkauft nur, was übrig ist: Der Rest im Lager ("keep") bleibt liegen, und an den Rucksack der Figur geht er nicht.
func test_the_market_sells_only_what_the_village_can_spare() -> void:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var village := Village.new(5)
	var inventory := Inventory.new(items, 9, 18)
	inventory.add("stone", 60)
	var data: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)["market"]
	var keep: int = int(data["recipe"]["keep"]["stone"])
	village.stock = {"stone": keep + 41}
	var market: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	market.setup("market", data, Vector3i.ZERO)
	assert_array(range(5).map(func(_i: int) -> bool: return market.tick_recipe(10.0, village, inventory))).is_equal([true, true, false, false, false])
	assert_dict(village.stock).is_equal({"stone": keep + 1, "wood": 5, "iron": 1})  # erst Holz, dann ist Eisen knapper
	assert_int(inventory.count("stone")).is_equal(60)
	village.add_stock("stone", 18)
	assert_bool(market.tick_recipe(10.0, village, inventory)).is_false()  # danach wäre es einer zu wenig
	village.add_stock("stone", 1)
	assert_bool(market.tick_recipe(10.0, village, inventory)).is_true()
	assert_int(village.get_stock("stone")).is_equal(keep)
	for stock: Array in [[60, 11, "iron"], [60, 13, "wood"], [0, 1, "wood"], [500, 0, "iron"]]:  # 60 Holz sind zwölf Tausche, 11 Eisen elf
		village.stock = {"stone": keep + 20, "wood": stock[0], "iron": stock[1]}
		market.tick_recipe(10.0, village, inventory)
		assert_dict(village.stock).is_equal({"stone": keep, "wood": stock[0] + (5 if stock[2] == "wood" else 0), "iron": stock[1] + (1 if stock[2] == "iron" else 0)})


## Jedes Haus leuchtet nachts, sobald es fertig ist, nur die Werkbank nicht, und das Große Portal erst, wenn es läuft (test_portal).
## Sein Licht hängt an ihm und nicht irgendwo.
func test_finished_houses_shine_at_night() -> void:
	var data: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)
	for id: String in data:
		assert_bool(data[id].has("light")).override_failure_message(id).is_equal(not id in ["workbench", "great_portal"])
		var house: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
		house.setup(id, data[id], Vector3i(4, 6, 8), true)
		if not data[id].has("light"):
			house.shine(1.0)  # tut nichts
			continue
		add_child(house)
		assert_bool(house.get_aim_aabb().grow(0.5).has_point(house._light.global_position)).override_failure_message("%s: Licht bei %s" % [id, house._light.position]).is_true()
		house.shine(1.0)
		assert_bool(house._light.visible).is_false()  # Baustelle
		house.add_work(house.build_time())
		house.shine(0.5)
		assert_bool(house._light.visible).is_true()
		assert_float(house._light.light_energy).is_equal_approx(data[id]["light"]["energy"] / 2.0, 0.001)
		house.shine(0.0)
		assert_bool(house._light.visible).is_false()
		var turned: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
		add_child(turned)
		turned.setup(id, data[id], Vector3i(4, 6, 8), true, null, 1)
		assert_vector(turned._light.global_position - turned.global_position).is_equal_approx(house._light.position.rotated(Vector3.UP, PI / 2.0), Vector3.ONE * 0.001)


## Rauch und Rad zeigen, dass gearbeitet wird: bei der Schmelze nur mit Erz und Holz, bei der Hütte immer, auf einer Baustelle nie.
func test_smoke_and_wheel_only_when_a_finished_building_works() -> void:
	var village := Village.new(5)
	var inventory := Inventory.new(GameData.load_json(GameData.ITEMS_PATH), 9, 18)
	village.stock = {"copper_ore": 1, "tin_ore": 1, "wood": 1}
	for as_site: bool in [true, false]:
		var smelter: Building = _smelter(as_site)
		assert_bool(smelter._smoke.emitting).is_false()
		smelter.tick_recipe(0.1, village, inventory)
		assert_bool(smelter._smoke.emitting).is_equal(not as_site)
		if not as_site:
			smelter.tick_recipe(10.0, village, inventory)
			smelter.tick_recipe(0.1, village, inventory)  # Erz alle
			assert_bool(smelter._smoke.emitting).is_false()
	var hut: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	hut.setup("hut", GameData.load_json(GameData.BUILDINGS_PATH)["hut"], Vector3i.ZERO, true)
	assert_bool(hut._smoke.emitting).is_false()
	hut.add_work(hut.build_time())
	assert_bool(hut._smoke.emitting).is_true()
	var mill: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	mill.setup("powder_mill", GameData.load_json(GameData.BUILDINGS_PATH)["powder_mill"], Vector3i.ZERO)
	mill.tick_recipe(0.5, village, inventory)  # nichts zu mahlen
	assert_float(mill._wheel.rotation.z).is_equal(0.0)
	village.stock = {"sulfur": 1, "wood": 1}
	mill.tick_recipe(0.5, village, inventory)
	assert_float(mill._wheel.rotation.z).is_not_equal(0.0)


func _shrine(as_site: bool) -> Building:
	var shrine: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	shrine.setup("crystal_shrine", GameData.load_json(GameData.BUILDINGS_PATH)["crystal_shrine"], Vector3i.ZERO, as_site)
	return shrine


func test_shrine_converts_one_or_all_crystal() -> void:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var village := Village.new(5)
	village.research = Research.new({}, {}, items, GameData.load_json(GameData.MILESTONES_PATH))
	var inventory := Inventory.new(items, 9, 18)
	village.stock = {"crystal": 1}
	inventory.add("crystal", 2)  # Kristall bleibt im Inventar, bis man umwandelt
	var shrine := _shrine(false)
	assert_int(shrine.convert_items(1, village, inventory)).is_equal(1)
	assert_int(village.get_stock("crystal")).is_equal(0)  # erst aus dem Dorf-Vorrat
	assert_int(inventory.count("crystal")).is_equal(2)
	assert_int(village.get_stock("mana")).is_equal(10)
	assert_bool(village.research.reached.has("first_mana")).is_true()
	assert_int(shrine.convert_items(-1, village, inventory)).is_equal(2)  # „Alle umwandeln“
	assert_int(inventory.count("crystal")).is_equal(0)
	assert_int(village.get_stock("mana")).is_equal(30)
	# Viele auf einmal: Das Dorf meldet sich nur beim Bezahlen und beim Einlagern, nicht für jeden Kristall. Sonst steht das Spiel so lange.
	village.stock = {"crystal": 1000, "wood": 20}
	inventory.add("crystal", 5)
	var news: Array[int] = [0]
	village.changed.connect(func() -> void: news[0] += 1)
	assert_int(shrine.convert_items(-1, village, inventory)).is_equal(1005)
	assert_array([village.get_stock("crystal"), inventory.count("crystal"), village.get_stock("mana")]).is_equal([0, 0, 10050])
	assert_int(news[0]).is_equal(2)
	# Was zuerst ausgeht, bestimmt, wie oft es reicht; ein Rest bleibt liegen. Ohne Figur (Gegner) zählt nur der Vorrat.
	shrine.data = {"convert": {"input": {"crystal": 2, "wood": 3}, "output": {"mana": 1}}}
	village.stock = {"crystal": 7, "wood": 20}
	assert_int(shrine.convert_items(5, village, null)).is_equal(3)
	assert_dict(village.stock).is_equal({"crystal": 1, "wood": 11, "mana": 3})


## Das Fenster dazu: je Rohstoff eine Schale, darunter, was im Dorf und im Inventar zusammen davon da ist. Jeder Knopf liegt genau unter einer.
func test_the_shrine_window_counts_along() -> void:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var village := Village.new(5)
	var inventory := Inventory.new(items, 9, 18)
	village.stock = {"crystal": 1}
	inventory.add("crystal", 2)
	var window: ConvertWindow = auto_free(ConvertWindow.new())
	window.theme = WindowFrame.look()
	add_child(window)
	window.setup(village, inventory, items)
	for i: int in 2:  # ein zweiter Besuch hängt nichts doppelt hin
		window.show_building(_shrine(false))
	window.open()
	var lines := func() -> Array:
		return (window._into.find_children("*", "Label", true, false) + window._out.find_children("*", "Label", true, false)) \
			.map(func(line: Label) -> String: return line.text)
	assert_array(lines.call()).is_equal(["1 Kristall", "Du hast 3", "10 Mana", "Du hast 0"])
	assert_array(window._sum.find_children("*", "Label", true, false).map(func(line: Label) -> String: return line.text)).is_equal(["Alle: 3", "30 Mana"])
	village.stock["crystal"] = 9997  # auch dann passt es auf den Knopf, der so breit ist wie seine Schale
	window._refresh()
	assert_float(window._sum.get_combined_minimum_size().x).is_less_equal(ConvertWindow.SIDE - 16.0)
	village.stock["crystal"] = 1
	window._refresh()
	window._all.pressed.emit()
	await await_idle_frame()
	assert_array(lines.call()).is_equal(["1 Kristall", "Du hast 0", "10 Mana", "Du hast 30"])
	assert_bool(window._once.disabled and window._all.disabled).is_true()
	assert_array([window._all.text, window._sum.visible]).is_equal(["Alle umwandeln", false])
	assert_that(window._owned["crystal"].get_parent().get_child(0).modulate).is_equal(PictureButton.PALE)
	for pair: Array in [[window._once, window._into], [window._all, window._out]]:
		var button: Rect2 = pair[0].get_global_rect()
		var side: Rect2 = pair[1].get_global_rect()
		assert_array([button.position.x, button.size.x]).is_equal([side.position.x, side.size.x])
		assert_float(button.position.y).is_greater(side.end.y)
		assert_that(side.size).is_equal(Vector2(ConvertWindow.SIDE, ConvertWindow.SLAB.y))  # Bild und Text haben auf dem Stein Platz


func test_shrine_without_crystal_or_unfinished_does_nothing() -> void:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var village := Village.new(5)
	var inventory := Inventory.new(items, 9, 18)
	assert_int(_shrine(false).convert_items(-1, village, inventory)).is_equal(0)
	assert_int(village.get_stock("mana")).is_equal(0)
	inventory.add("crystal", 1)
	assert_int(_shrine(true).convert_items(1, village, inventory)).is_equal(0)  # noch Baustelle
	assert_int(inventory.count("crystal")).is_equal(1)


func test_place_pays_registers_and_marks_owner() -> void:
	var village := Village.new(5)
	village.cloth = Color(1.0, 0.5, 0.5)
	var root: Node3D = auto_free(Node3D.new())
	var data: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)["storehouse"]
	assert_object(BuildMode.place("storehouse", data, Vector3i.ZERO, village, null, null, root)).is_null()  # kein Holz
	assert_array(village.buildings).is_empty()
	village.add_stock("wood", 25)
	var building: Building = BuildMode.place("storehouse", data, Vector3i(4, 0, 4), village, null, null, root)
	assert_int(village.get_stock("wood")).is_equal(5)
	assert_array(village.buildings).contains_exactly([building])
	assert_object(building.village).is_same(village)
	assert_bool(building.is_finished()).is_false()  # Baustelle
	assert_that(building.origin).is_equal(Vector3i(4, 0, 4))
	assert_float(building._material.albedo_color.g).is_less(Color.html(String(data["color"])).g)  # in der Dorf-Farbe getönt


## Ein Dorf mit den Zahlen aus work.json und eigener Forschung.
func _village() -> Village:
	var village := Village.new(10)
	village.planner = WorkPlanner.new(GameData.load_json(GameData.WORK_PATH))
	village.research = Research.new(GameData.load_json(GameData.TECHS_PATH), GameData.load_json(GameData.AGES_PATH),
		GameData.load_json(GameData.ITEMS_PATH), GameData.load_json(GameData.MILESTONES_PATH))
	return village


func _own(village: Village, id: String, as_site: bool = false) -> Building:
	var building: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	add_child(building)
	building.setup(id, GameData.load_json(GameData.BUILDINGS_PATH)[id], Vector3i(20 * village.buildings.size(), 0, 0), as_site, village)
	village.buildings.append(building)
	return building


## Abreißen gibt die Hälfte zurück, auch bei einem beschädigten Haus, Abbrechen alles. Eine Punkte-Maschine ist es nicht: Zurückgegebenes zählt
## nicht als gesammelt.
func test_demolishing_returns_half_and_cancelling_everything() -> void:
	var village: Village = _village()
	for case: Array in [["barracks", false, {"wood": 20, "stone": 10}], ["barracks", true, {"wood": 40, "stone": 20}],
			["smithy", false, {"stone": 15, "wood": 10, "bronze": 2}]]:  # 5 Bronze: abgerundet
		village.stock = {"wood": 1}
		var building: Building = _own(village, case[0], case[1])
		building.take_damage(50.0)
		assert_dict(building.refund()).is_equal(case[2])
		assert_dict(building.demolish()).is_equal(case[2])
		for item_id: String in case[2]:
			assert_int(village.get_stock(item_id)).is_equal(case[2][item_id] + (1 if item_id == "wood" else 0))
		assert_array(village.buildings).is_empty()
		assert_bool(Combat.is_alive(building)).is_false()
		building.add_work(99.0)  # wer im selben Bild noch klopft, baut nichts mehr fertig
		assert_bool(building.is_finished()).is_equal(not case[1])
	assert_float(village.research.points).is_equal(0.0)
	assert_dict(village.research.reached).is_empty()


## Eine Denkerhütte je Dorf, die Baustelle zählt schon. Wer aus einem alten Spielstand zwei hat, behält beide, und beide arbeiten.
func test_one_study_per_village() -> void:
	var village: Village = _village()
	var data: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)
	assert_str(BuildMode.limit_problem("study", data["study"], village)).is_empty()
	var site: Building = _own(village, "study", true)
	assert_str(BuildMode.limit_problem("study", data["study"], village)).is_equal("Im Bau")
	var mode: BuildMode = auto_free(BuildMode.new())  # wer sie noch im Bau-Modus hat, liest es dort
	mode._village = village
	mode.building_id = "study"
	assert_str(mode._find_problem(data["study"], Vector3i.ONE)).is_equal("Im Bau")
	assert_str(BuildMode.limit_problem("hut", data["hut"], village)).is_empty()
	var old: Building = _own(village, "study")
	site.add_work(site.build_time())
	assert_float(village.research_per_second()).is_equal_approx(0.4, 0.0001)
	site.demolish()
	assert_str(BuildMode.limit_problem("study", data["study"], village)).is_equal("Steht schon")
	old.demolish()
	assert_str(BuildMode.limit_problem("study", data["study"], village)).is_empty()
	_own(village, "hut")
	_own(village, "hut")
	assert_str(BuildMode.limit_problem("hut", data["hut"], village)).is_empty()  # ohne "limit" beliebig viele


func test_the_last_storehouse_and_a_house_with_recruits_stay() -> void:
	var village: Village = _village()
	var first: Building = _own(village, "storehouse")
	village.main_building = first
	var second: Building = _own(village, "storehouse", true)
	assert_str(first.demolish_problem()).is_equal("Dein letztes Lager kannst du nicht abreißen")  # das zweite ist noch nicht fertig
	assert_str(second.demolish_problem()).is_empty()
	second.add_work(99.0)
	assert_str(first.demolish_problem()).is_empty()
	first.demolish()
	assert_object(village.main_building).is_same(second)
	assert_str(second.demolish_problem()).is_equal("Dein letztes Lager kannst du nicht abreißen")
	var barracks: Building = _own(village, "barracks")
	assert_str(barracks.demolish_problem()).is_empty()
	barracks.train_queue.append("clubman")
	assert_str(barracks.demolish_problem()).is_equal("Erst wenn die Ausbildung fertig ist")


## Reparieren kostet den halben Baupreis mal dem Anteil, der fehlt, einmal im Voraus. Neuer Schaden kostet neu, ein Kratzer nichts.
func test_repairing_is_paid_in_advance_and_only_once() -> void:
	var village: Village = _village()
	var house: Building = _own(village, "storehouse")
	assert_bool(house.needs_work()).is_false()
	house.take_damage(1600.0)
	village.stock = {"wood": 6}
	assert_dict(house.repair_cost()).is_equal({"wood": 5})
	assert_str(house.repair_problem()).is_equal("Repariert wird, sobald 10 Sekunden lang niemand angreift.")
	house.add_work(1.0)
	assert_float(house.health).is_equal(1600.0)
	house.calm = 10.0
	house.add_work(1.0)
	assert_float(house.health).is_equal(1610.0)
	assert_dict(village.stock).is_equal({"wood": 1})
	assert_dict(house.repair_cost()).is_empty()

	var loaded: Building = _own(_village(), "storehouse")  # leerer Vorrat: Bezahltes geht trotzdem weiter
	loaded.load_state(house.save_state())
	assert_bool(loaded.needs_work()).is_false()  # nach dem Laden beginnt die Ruhe von vorn
	loaded.calm = 10.0
	var old: Dictionary = house.save_state()
	old.erase("paid")  # Stand von früher
	var unpaid: Building = _own(_village(), "storehouse")
	unpaid.load_state(old)
	unpaid.calm = 10.0
	assert_str(unpaid.repair_problem({"wood": {"name": "Holz"}})).is_equal("Reparieren geht nicht. Es fehlen: 5 Holz")
	for building: Building in [loaded, unpaid]:
		for second: int in 159:
			building.add_work(1.0)
	assert_bool(loaded.is_damaged()).is_false()
	assert_float(unpaid.health).is_equal(1610.0)

	house.take_damage(640.0)  # neuer Schaden mitten in der Arbeit
	assert_dict(house.repair_cost()).is_equal({"wood": 2})
	house.calm = 10.0
	for second: int in 300:
		house.add_work(1.0)
	assert_float(house.health).is_equal(3200.0 - 640.0)  # das Bezahlte ist fertig, fürs Neue fehlt ein Holz
	assert_dict(village.stock).is_equal({"wood": 1})
	village.stock["wood"] = 2
	for second: int in 64:
		house.add_work(1.0)
	assert_bool(house.is_damaged()).is_false()
	assert_int(village.get_stock("wood")).is_equal(0)
	house.take_damage(40.0)
	house.calm = 10.0
	assert_dict(house.repair_cost()).is_empty()
	assert_bool(house.needs_work()).is_true()
	house.add_work(4.0)
	assert_float(house.health).is_equal(3200.0)
	assert_bool(house.needs_work()).is_false()


## „Wächter“: Jedes Haus des Dorfes hält sofort anderthalbmal so viel aus, auch wenn es schon steht. Seine Lebenszahl springt dabei nicht,
## und das andere Volk hat nichts davon.
func test_guards_make_every_house_tougher() -> void:
	var village: Village = _village()
	var old: Building = _own(village, "storehouse")
	old.take_damage(300.0)
	village.research.researched["guards"] = true
	assert_float(old.health).is_equal(2900.0)
	assert_float(old.max_health).is_equal(3200.0)
	for house: Building in [old, _own(village, "hut"), _own(village, "watchtower", true)]:
		var before: float = house.health
		house.take_damage(30.0)
		assert_float(before - house.health).is_equal_approx(20.0, 0.001)
	var foreign: Building = _own(_village(), "hut")
	foreign.take_damage(30.0)
	assert_float(foreign.health).is_equal(170.0)


func test_site_problem_sees_buildings_and_units_of_all_villages() -> void:
	var village := Village.new(5)
	var enemy := Village.new(5)
	village.enemies = [enemy]
	var size := Vector3i(3, 2, 3)
	assert_str(BuildMode.site_problem(Vector3i.ZERO, size, village, null)).is_empty()
	enemy.buildings.append(_storehouse(Vector3i(2, 0, 2), false))  # fremdes Gebäude überlappt
	assert_str(BuildMode.site_problem(Vector3i.ZERO, size, village, null)).is_equal("Hier steht schon etwas")
	assert_str(BuildMode.site_problem(Vector3i(10, 0, 10), size, village, null)).is_empty()
	var unit: Villager = auto_free(load("res://scenes/units/villager.tscn").instantiate())
	add_child(unit)
	unit.global_position = Vector3(11.5, 0.0, 11.5)
	enemy.units.append(unit)
	assert_str(BuildMode.site_problem(Vector3i(10, 0, 10), size, village, null)).is_equal("Jemand steht im Weg")
	enemy.leader = unit  # die Figur des anderen Volkes zählt genauso
	enemy.units.clear()
	assert_str(BuildMode.site_problem(Vector3i(10, 0, 10), size, village, null)).is_equal("Jemand steht im Weg")
	enemy.leader = null
	village.enemies.clear()


func test_model_parts_are_placed_as_the_data_says() -> void:
	var model: Node3D = auto_free(Building.build_model([
		{"part": "hut", "scale": 0.5},
		{"part": "workbench", "at": [1, 0.5, -2], "scale": [1, 2, 3], "turn": 90},
	]))
	assert_int(model.get_child_count()).is_equal(2)
	var hut := model.get_child(0) as Node3D
	assert_that(hut.position).is_equal(Vector3.ZERO)
	assert_that(hut.scale).is_equal(Vector3.ONE * 0.5)
	var bench := model.get_child(1) as Node3D
	assert_that(bench.position).is_equal(Vector3(1, 0.5, -2))
	# Drehen und Strecken zusammen: die drei Achsen sind 1, 2 und 3 lang, um 90 Grad gedreht.
	assert_float(bench.rotation_degrees.y).is_equal_approx(90.0, 0.01)
	assert_that(bench.transform.basis.get_scale()).is_equal_approx(Vector3(1, 2, 3), Vector3.ONE * 0.001)


func test_no_model_or_missing_part_keeps_the_box() -> void:
	assert_object(Building.build_model([])).is_null()
	assert_object(Building.build_model([{"part": "hut"}, {"part": "gibt-es-nicht"}])).is_null()
	assert_object(Building.build_model(["hut"])).is_null()  # Tippfehler: Text statt {...}
	var typo: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	typo.setup("x", {"size": [2, 2, 2], "model": "hut"}, Vector3i.ZERO)  # Text statt Liste
	assert_bool((typo.get_node("Mesh") as MeshInstance3D).visible).is_true()
	assert_float(typo.max_health).is_equal(100.0)  # setup lief bis zum Ende
	var plain: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	plain.setup("x", {"size": [2, 2, 2], "color": "#ff0000"}, Vector3i.ZERO)
	assert_bool((plain.get_node("Mesh") as MeshInstance3D).visible).is_true()


func test_aiming_at_the_visible_top_of_a_model_hits_the_building() -> void:
	# Der Runentisch: für das Spiel 1 Block hoch, zu sehen ist er höher.
	var table: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	table.setup("t", {"size": [2, 1, 2], "model": [{"part": "rune_table"}]}, Vector3i(0, 10, 0))
	var top: float = table.get_aim_aabb().end.y
	assert_float(top).is_greater(11.3)
	assert_that(table.get_aabb().end.y).is_equal(11.0)  # Kollision und Bauplatz bleiben beim Kasten
	var from := Vector3(1.0, top - 0.1, -5.0)  # waagrecht knapp unter der sichtbaren Oberkante
	var targets: Array[Node3D] = [table]
	assert_object(Building.pick(targets, from, Vector3(0, 0, 1), 10.0)).is_same(table)
	assert_object(Combat.pick(targets, from, Vector3(0, 0, 1), 10.0)).is_same(table)
	assert_object(Building.pick(targets, Vector3(1.0, top + 0.2, -5.0), Vector3(0, 0, 1), 10.0)).is_null()
	var plain: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	plain.setup("p", {"size": [2, 1, 2]}, Vector3i(0, 10, 0))
	assert_that(plain.get_aim_aabb()).is_equal(plain.get_aabb())


func test_building_with_model_hides_the_box_and_stands_on_the_ground() -> void:
	var hut: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	hut.setup("hut", {"size": [3, 2, 3], "model": [{"part": "hut"}]}, Vector3i(4, 10, 4))
	assert_bool((hut.get_node("Mesh") as MeshInstance3D).visible).is_false()
	assert_float(hut.position.y + hut._model.position.y).is_equal_approx(10.0, 0.001)


## Die Baustelle wird von unten nach oben sichtbar statt gestaucht. Fertig ist das Haus ganz da und hat kein Gerüst.
func test_site_is_cut_off_at_the_progress_and_whole_when_finished() -> void:
	var village := Village.new(5)
	village.cloth = Color.RED
	var site: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	site.setup("hut", {"size": [3, 2, 3], "build_time": 10.0, "model": [{"part": "hut"}]}, Vector3i(4, 10, 4), true, village)
	var house := site._model.find_child("haus", true, false) as MeshInstance3D
	var scaffold := site._model.find_child(Models.SCAFFOLD, true, false) as MeshInstance3D
	assert_float(house.get_instance_shader_parameter("built").y).is_equal_approx(Building.SITE_START, 0.001)  # gleich etwas zu sehen
	site.load_state({"progress": 0.4})
	site.add_work(1.0)
	assert_that(site._model.scale).is_equal(Vector3.ONE)
	assert_float(house.get_instance_shader_parameter("built").y).is_equal_approx(site._top / 2.0, 0.001)
	assert_bool(scaffold.visible).is_true()
	for finished: bool in [false, true]:
		if finished:
			site.add_work(5.0)
		for surface: int in house.mesh.get_surface_count():
			var own := house.mesh.surface_get_material(surface) as BaseMaterial3D
			var now := house.get_active_material(surface) as ShaderMaterial
			assert_object(now.shader).is_same(Models.HOUSE_SHADER if finished else Models.SITE_SHADER)
			assert_object(now.get_shader_parameter("painting")).is_same(own.albedo_texture)
			var dye: Color = Models.EMBERS if own.emission_enabled and not finished else Color.WHITE  # die Laterne brennt erst am fertigen Haus
			assert_that(now.get_shader_parameter("dye")).is_equal(Color.RED if own.resource_name == Models.CLOTH else dye)
	assert_bool(scaffold.visible).is_false()


## Nachts brennt hinter den Fensterscheiben Licht, sonst wären sie das Dunkelste am Haus.
func test_only_windows_light_up_at_night() -> void:
	for id: String in ["stone_house", "scriptorium"]:
		var house: Node3D = auto_free(load("res://assets/buildings/%s.glb" % id).instantiate())
		Models.show_site(house, Vector3.ONE * 99.0, true)
		var bright: Array[String] = []
		for mesh: MeshInstance3D in house.find_children("*", "MeshInstance3D", true, false):
			for surface: int in mesh.mesh.get_surface_count():
				if (mesh.get_active_material(surface) as ShaderMaterial).get_shader_parameter("window") > 0.0:
					bright.append(mesh.mesh.surface_get_material(surface).resource_name)
		assert_array(bright).is_equal([Models.WINDOW] as Array[String])


## Was ein Volk auf sein Haus steckt, schwebt nicht über der Baustelle, und es ändert nichts daran, wo man das Haus trifft. Ein Volk ohne Teile baut wie alle.
func test_the_part_of_a_nation_comes_last() -> void:
	var data: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)
	var nations: Dictionary = GameData.load_json(GameData.AI_PATH)["nations"]
	var village := Village.new(5)
	village.cloth = Color.RED
	for id: String in nations["charcoal"]["houses"]:
		var plain: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
		village.nation = {}
		plain.setup(id, data[id], Vector3i.ZERO, false, village)
		assert_object(plain._badge).is_null()
		for nation: String in nations:
			var site: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
			village.nation = nations[nation]
			site.setup(id, data[id], Vector3i.ZERO, true, village)
			assert_bool(site._badge.visible).override_failure_message("%s, %s: schwebt über der Baustelle" % [nation, id]).is_false()
			site.add_work(1e4)
			assert_bool(site._badge.visible).is_true()
			assert_array(site._badge.find_children("*", "MeshInstance3D", true, false)).has_size(1)
			assert_that(site.get_aim_aabb()).is_equal(plain.get_aim_aabb())
			assert_float(site._health_bar.position.y).is_greater_equal(plain._health_bar.position.y)
			assert_bool(site._smoke != null).is_equal(data[id].has("smoke") or nations[nation]["houses"][id].has("smoke"))


func test_village_colour_touches_only_the_cloth() -> void:
	var stuff: Dictionary[Color, BaseMaterial3D] = {}
	var buildings: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)
	for color: Color in [Color.BLUE, Color.RED, Color.BLUE]:
		for id: String in buildings:
			var model: Node3D = auto_free(Building.build_model(buildings[id]["model"]))
			assert_bool(Models.dye(model, color)).is_true()
			for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
				for surface: int in mesh.mesh.get_surface_count():
					var shown: Material = mesh.get_active_material(surface)
					var material := shown.get_meta("own", shown) as BaseMaterial3D
					assert_that(material.albedo_color).is_equal(color if material.resource_name == Models.CLOTH else Color.WHITE)
					assert_bool(material.vertex_color_use_as_albedo).is_true()  # sonst fehlen die gemalten Schatten
					if material.resource_name == Models.CLOTH:
						assert_object(material).is_same(stuff.get_or_add(color, material))  # ein Volk, ein Stoff
	assert_bool(Models.dye(auto_free(Models.weapon("iron_axe")), Color.RED)).is_false()


## Wie man ein Haus auch dreht: Kollision, Klick-Kasten, gesperrte Spalten und Stehplätze ringsum passen zusammen.
func test_turned_buildings_fit_together_in_every_direction() -> void:
	var buildings: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)
	assert_int(buildings.size()).is_greater(10)
	for id: String in buildings:
		for turn: int in 4:
			var house: Building = _turned(id, turn)
			var box: AABB = house.get_aabb()
			var collision: CollisionShape3D = house.get_node("Collision")
			var block: Vector3 = (collision.shape as BoxShape3D).size
			var solid: AABB = collision.global_transform * AABB(-block / 2.0, block)
			assert_vector(solid.position).is_equal_approx(box.position, Vector3.ONE * 0.001)
			assert_vector(solid.end).is_equal_approx(box.end, Vector3.ONE * 0.001)
			var aim: AABB = house.get_aim_aabb()
			assert_that([aim.position, aim.end.x, aim.end.z]).is_equal([box.position, box.end.x, box.end.z])
			var columns: Dictionary = Building.blocked_columns([house])
			var ring: Array[Vector2i] = Building.ring_cells(house.origin, house.size)
			for x: int in range(house.origin.x - 2, house.origin.x + 7):
				for z: int in range(house.origin.z - 2, house.origin.z + 7):
					var middle := Vector3(x + 0.5, box.get_center().y, z + 0.5)
					var inside: bool = solid.has_point(middle)
					var beside: bool = not inside and [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK].any(
						func(way: Vector3) -> bool: return solid.has_point(middle + way))
					var open: bool = Vector2i(x, z) in house._gaps  # durch das Große Portal geht man mitten hindurch (test_portal)
					assert_array([columns.has(Vector2i(x, z)), Vector2i(x, z) in ring]).override_failure_message(
						"%s, %d-mal gedreht, Spalte %d/%d" % [id, turn, x, z]).is_equal([inside and not open, beside])


func _turned(id: String, turn: int) -> Building:
	var house: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	add_child(house)
	house.setup(id, GameData.load_json(GameData.BUILDINGS_PATH)[id], Vector3i(4, 10, -6), false, null, turn)
	return house


## Die Baustelle der Kaserne ist auch quer an allen Seiten da: Der Schnitt rechnet mit den Maßen des Modells, nicht mit dem Platz in der Welt.
func test_a_turned_site_is_cut_like_the_model() -> void:
	for turn: int in 4:
		var site: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
		site.setup("barracks", GameData.load_json(GameData.BUILDINGS_PATH)["barracks"], Vector3i.ZERO, true, null, turn)
		var built: Vector3 = (site._model.find_child("haus", true, false) as MeshInstance3D).get_instance_shader_parameter("built")
		assert_vector(Vector3(built.x, 0, built.z)).is_equal(Vector3(2.0, 0, 1.5))


## Jedes Haus sieht anders aus und steht auf seiner Grundfläche, wie man es auch dreht: In Laufhöhe ragt nichts über sie hinaus, darüber
## höchstens ein Dachrand.
func test_every_building_has_its_own_model_that_fits_its_footprint() -> void:
	const WALK: float = 1.9  ## so hoch kommt eine Figur mit dem Kopf
	const EAVES: float = 0.35
	var buildings: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)
	var seen: Array = []
	for id: String in buildings:
		assert_array(seen).override_failure_message("%s sieht aus wie ein anderes Haus" % id).not_contains([buildings[id]["model"]])
		seen.append(buildings[id]["model"])
		for turn: int in 4:
			var house: Building = _turned(id, turn)
			var box: AABB = house.get_aabb()
			var middle: Vector3 = box.get_center()
			var out: Vector2 = Vector2.ZERO  # größter Überstand unten und oben
			for mesh: MeshInstance3D in house._model.find_children("*", "MeshInstance3D", true, false):
				if mesh.name == Models.SCAFFOLD:
					continue
				for point: Vector3 in mesh.global_transform * mesh.mesh.get_faces():
					var over: float = maxf(absf(point.x - middle.x) - box.size.x / 2.0, absf(point.z - middle.z) - box.size.z / 2.0)
					if point.y - box.position.y < WALK:
						out.x = maxf(out.x, over)
					else:
						out.y = maxf(out.y, over)
			assert_float(out.x).override_failure_message("%s steht unten %.2f Blöcke über" % [id, out.x]).is_less(0.03)
			assert_float(out.y).override_failure_message("%s steht oben %.2f Blöcke über" % [id, out.y]).is_less(EAVES + 0.03)


func test_every_building_part_in_the_data_exists() -> void:
	var buildings: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)
	for id: String in buildings:
		for part: Dictionary in buildings[id].get("model", []):
			assert_bool(ResourceLoader.exists(Building.PART_DIR + String(part.get("part", "")) + ".glb")).override_failure_message(
				"Teil '%s' von '%s' fehlt in assets/buildings/" % [part.get("part", ""), id]).is_true()
		if buildings[id].has("model"):
			assert_object(auto_free(Building.build_model(buildings[id]["model"]))).is_not_null()
