extends GdUnitTestSuite
## Das Große Portal (scripts/buildings/portal.gd): Wessen Portal nach dem Einschalten fünf Minuten steht, der hat gewonnen.

const WORLD: PackedScene = preload("res://scenes/world.tscn")
const DATA: Dictionary = {"name": "Großes Portal", "size": [7, 6, 3], "build_time": 10.0, "health": 100.0, "model": [{"part": "great_portal"}],
	"opens": "portal", "portal": {"seconds": 300.0, "light": {"at": [0, 2.5, 0.8], "color": "#73dbff", "energy": 3.0, "range": 10.0}}}

var _world: Node
var _own: Village
var _foe: Village  ## null in der friedlichen Welt


func before() -> void:
	SaveGame.dir = "user://test_portal"
	Wins.path = "user://test_portal_siege.cfg"
	GameSession.slot = 1
	GameSession.class_id = "mage"


func after_test() -> void:
	get_tree().paused = false
	GameSession.mode_id = "normal"
	GameSession.load_save = false


func after() -> void:
	for file: String in DirAccess.get_files_at(SaveGame.dir):
		DirAccess.remove_absolute(SaveGame.dir.path_join(file))
	DirAccess.remove_absolute(SaveGame.dir)
	DirAccess.remove_absolute(Wins.path)
	SaveGame.dir = "user://saves"
	Wins.path = "user://siege.cfg"
	GameSession.slot = 0
	GameSession.class_id = ""
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _start(mode: String = "normal", load_save: bool = false) -> void:
	GameSession.mode_id = mode
	GameSession.load_save = load_save
	_world = auto_free(WORLD.instantiate())
	_world._last_look = 0.0  # das Fenster am Ende sofort
	add_child(_world)
	_world._player.set_physics_process(false)
	_own = _world._village
	_foe = null if _own.enemies.is_empty() else _own.enemies[0]


## Ein fertiges Portal, geschenkt.
func _place(village: Village) -> Portal:
	var building: Building = _site(village)
	building.add_work(9999.0)
	return building.portal


func _site(village: Village) -> Building:
	var data: Dictionary = (_world._buildings_data["great_portal"] as Dictionary).duplicate()
	data.erase("cost")
	var x: int = 20 if village == _own else 160
	var at := Vector3i(x, _world._world_access.generator.get_height(x, 10) + 1, 10)
	var building: Building = BuildMode.place("great_portal", data, at, village, null, null, _world.get_node("Buildings"), true)
	_world._on_building_placed(building)
	return building


func _hud() -> Hud:
	var hud: Hud = _world._player._hud
	hud._process(0.0)
	return hud


## Ein Portal ohne Welt.
func _bare(as_site: bool = false) -> Portal:
	var building: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	add_child(building)
	building.setup("great_portal", DATA, Vector3i.ZERO, as_site, Village.new(5))
	return building.portal


## Leuchtet es?
func _light(portal: Portal) -> bool:
	portal._process(0.0)
	assert_bool(portal._beam.visible).is_equal(portal._lamp.visible)
	return portal._beam.visible


func test_it_is_switched_on_once_and_only_when_finished() -> void:
	var portal: Portal = _bare(true)
	var heard: Array[String] = []
	portal.started.connect(func() -> void: heard.append("started"))
	portal.held.connect(func() -> void: heard.append("held"))
	portal.start()
	assert_float(portal.left).is_equal(Portal.OFF)
	portal.building.add_work(10.0)  # Models.show_site blendet dabei alles ein, auch das Leuchten
	assert_bool(_light(portal)).is_false()
	portal._process(1000.0)
	assert_array(heard).is_empty()
	portal.start()
	portal._process(50.0)
	assert_bool(_light(portal)).is_true()
	portal._process(50.0)
	portal.start()  # ein zweiter Klick stellt die Uhr nicht zurück
	assert_float(portal.left).is_equal(200.0)
	assert_str(portal.building.demolish_problem()).is_equal("Erst wenn die fünf Minuten um sind")
	portal._process(199.9)
	assert_array(heard).is_equal(["started"])
	portal._process(0.2)
	portal._process(1000.0)
	portal.start()
	assert_array(heard).is_equal(["started", "held"])
	assert_float(portal.left).is_equal(0.0)
	assert_bool(_light(portal)).is_true()
	assert_str(portal.building.demolish_problem()).is_empty()


## Fällt es im selben Bild, in dem die Zeit um ist, zählt das: Es steht ja nicht mehr.
func test_destroyed_in_the_last_moment_is_not_held() -> void:
	var portal: Portal = _bare()
	var heard: Array[int] = [0]
	portal.held.connect(func() -> void: heard[0] += 1)
	portal.start()
	portal._process(299.99)
	portal.building.take_damage(100.0)
	portal._process(1.0)
	assert_int(heard[0]).is_equal(0)


## Zwischen den Hörnern geht man hindurch, wie es auch gedreht ist. Treffen kann man es dort trotzdem, und wer davorsteht, sieht frei hinaus.
func test_one_walks_through_it_but_hits_its_light() -> void:
	for turn: int in 4:
		var portal: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
		add_child(portal)
		portal.setup("great_portal", GameData.load_json(GameData.BUILDINGS_PATH)["great_portal"], Vector3i(4, 10, -6), false, null, turn)
		var across := Vector3.RIGHT.rotated(Vector3.UP, turn * PI / 2.0)
		var through := Vector3.BACK.rotated(Vector3.UP, turn * PI / 2.0)
		var middle: Vector3 = portal.get_aabb().get_center()
		var blocked: Dictionary = Building.blocked_columns([portal])
		for step: int in range(-3, 4):
			for deep: int in range(-1, 2):
				var at: Vector3 = middle + across * step + through * deep
				assert_bool(blocked.has(Vector2i(floori(at.x), floori(at.z)))).override_failure_message("%d-mal gedreht: %d, %d" % [turn, step, deep]).is_equal(absi(step) > 1)
			assert_float(Combat.ray_distance(portal, middle + across * step + through * 5.0, -through)).is_equal_approx(5.0 - Portal.RING_DEPTH / 2.0, 0.001)
		assert_float(Combat.ray_distance(portal, middle + through, through)).is_equal(INF)


func test_the_clock_text() -> void:
	assert_array([300.0, 299.2, 252.0, 60.0, 59.5, 9.0, 0.3].map(Portal.clock)).is_equal(["5:00", "5:00", "4:12", "1:00", "1:00", "0:09", "0:01"])
	assert_float(GameData.load_json(GameData.BUILDINGS_PATH)["great_portal"]["portal"]["seconds"]).is_equal(300.0)  # „fünf Minuten“ steht in vielen Sätzen


## Vom Knopf im Fenster bis zum Sieg.
func test_the_player_switches_it_on_and_wins() -> void:
	_start()
	var portal: Portal = _place(_own)
	_place(_foe)  # steht nur da: Aus ist aus
	_world._player._use_building(portal.building)
	var window: TrainWindow = _world._player._hud.train_window
	window._process(0.0)
	assert_array([window._switch.text, window._switch.disabled]).is_equal(["Einschalten", false])
	assert_str(window._switch_text.text).is_equal("Danach muss es fünf Minuten stehen bleiben.")  # der Gegner hat noch kein Lager
	assert_bool(_hud()._portal_cloth.visible).is_false()
	window._switch.pressed.emit()
	assert_bool(window.visible).is_false()  # die Sicht auf die Säule ist frei
	assert_str(_hud()._hint.text).is_equal("Das Portal läuft. Halte es fünf Minuten!")
	portal._process(48.0)
	assert_array([_hud()._portal_cloth.text, _hud()._portal_cloth.number.text]).is_equal(["Portal", "4:12"])
	_world._player._use_building(portal.building)
	window._process(0.0)
	assert_array([window._switch.text, window._switch.disabled, window._demolish.disabled]).is_equal(["Noch 4:12", true, true])
	assert_str(window._switch_text.text).is_equal("So lange muss es noch stehen bleiben.")
	portal._process(251.0)
	assert_str(_world._reported).is_empty()
	var points: float = _own.research.points
	portal._process(1.5)
	assert_str(_world._reported).is_equal("won")
	assert_float(_own.research.points - points).is_equal(50.0)
	assert_bool(_own.research.reached.has("great_portal")).is_true()
	var end: EndWindow = _world._player._hud.end_window
	assert_array([end.visible, end._title.text, end._text.text]).is_equal([true, "Gewonnen!", "Dein Großes Portal stand fünf Minuten."])
	assert_bool(_hud()._portal_cloth.visible).is_false()
	assert_dict(Wins.all()).is_equal({"mage": ["medium"]})


## Auch wenn sein Fenster gerade offen ist, geht die Meldung nicht verloren.
func test_a_destroyed_portal_wins_nothing_and_can_be_built_again() -> void:
	_start()
	var portal: Portal = _place(_own)
	portal.start()
	portal._process(290.0)
	_world._player._use_building(portal.building)
	portal.building.take_damage(99999.0)
	_world._player._interaction.world = null  # hier gibt es kein Gelände, auf das sie warten könnte
	_world._player._ground_loaded = true
	_world._player._physics_process(0.1)
	assert_object(_world._player._window).is_null()
	_hud()._process(6.1)  # so lange steht noch „Das Portal läuft“ von eben da
	_hud()._process(8.1)  # und dann das Ziel vom Spielbeginn, das hier noch keiner lesen konnte
	assert_str(_hud()._hint.text).is_equal("Dein Portal ist zerstört. Du kannst ein neues bauen.")
	assert_str(BuildMode.limit_problem("great_portal", _world._buildings_data["great_portal"], _own)).is_empty()
	portal._process(20.0)
	await get_tree().process_frame
	assert_bool(_hud()._portal_cloth.visible).is_false()
	assert_str(_world._reported).is_empty()
	var second: Portal = _place(_own)
	second.start()
	assert_float(second.left).is_equal(300.0)  # die Uhr beginnt von vorn


func test_the_portal_of_the_enemy_is_lost_after_five_minutes() -> void:
	_start()
	var portal: Portal = _place(_foe)
	var sounds: Sounds = Sounds._get_node()
	sounds._last.clear()
	portal.start()
	assert_str(_hud()._hint.text).is_equal("%s: Das Große Portal läuft. Zerstöre es innerhalb von fünf Minuten!" % _foe.name)
	assert_dict(sounds._last).contains_keys([["portal_start", sounds.get_instance_id()], ["raid", sounds.get_instance_id()]])  # Horn und Alarmglocke
	portal._process(48.0)
	assert_array([_hud()._foe_cloth.text, _hud()._foe_cloth.number.text]).is_equal(["Portal (%s)" % _foe.name, "4:12"])
	assert_array(_hud()._compass.marks.filter(func(mark: Dictionary) -> bool: return mark["name"] == "Portal" and mark["cloth"] == _foe.cloth)).has_size(1)
	assert_bool(_hud()._portal_cloth.visible).is_false()
	portal._process(252.0)
	assert_str(_world._reported).is_equal("lost")
	assert_str(_world._player._hud.end_window._text.text).is_equal("%s: Das Große Portal stand fünf Minuten." % _foe.name)
	# Wer weiterspielt, kann noch gewinnen.
	_world._enemy_main_destroyed = true
	_world._check_end()
	assert_str(_world._reported).is_equal("won")
	assert_str(_world._player._hud.end_window._text.text).is_equal("Das Hauptlager des Gegners ist zerstört.")


## Ein fertiges Lager für den Gegner: Ohne plant er nichts.
func _camp() -> void:
	var data: Dictionary = {"name": "Lager", "size": [3, 3, 3], "dropoff": true}
	_world._on_building_placed(BuildMode.place("storehouse", data, Vector3i(150, 20, 0), _foe, null, null, _world.get_node("Buildings"), false))


## Er sagt beim Bauen Bescheid, schaltet von selbst ein und gewinnt, wenn man ihn lässt. Sein Alarm gilt auch nach dem Laden.
func test_the_enemy_uses_it_like_the_player() -> void:
	_start()
	_camp()
	var portal: Portal = _place(_foe)
	assert_str(_hud()._hint.text).is_equal("%s: Ein Großes Portal ist im Bau. Zerstöre es, ehe es läuft!" % _foe.name)
	_world._ai.think()
	assert_object(Portal.running(_foe)).is_same(portal)
	portal._process(300.0)
	assert_str(_world._reported).is_equal("lost")
	_world.free()

	_start()
	_camp()
	_place(_own).start()
	_world._add_unit(_foe, "clubman", "", Vector3(150, 24, 8))
	assert_bool(await _world.save_game()).is_true()
	_world.free()
	_start("normal", true)
	assert_bool(_foe.units[0].is_attacking()).is_false()
	_world._ai.think()
	assert_object(_foe.units[0].foe()).is_same(Portal.running(_own).building)


## Wer gerade selbst baut oder eben besiegt wurde, bekommt sonst keine Meldungen. Diese drei kommen gleich danach.
func test_the_portal_of_the_enemy_is_told_later_if_need_be() -> void:
	_start()
	var text: String = "%s: Ein Großes Portal ist im Bau. Zerstöre es, ehe es läuft!" % _foe.name
	_world._player.untargetable = true
	var site: Building = _site(_foe)
	assert_str(_hud()._hint.text).is_not_equal(text)
	_world._player.untargetable = false
	await await_millis(1200)
	assert_str(_hud()._hint.text).is_equal(text)
	text = "%s: Das Große Portal läuft. Zerstöre es innerhalb von fünf Minuten!" % _foe.name
	_world._player.untargetable = true
	site.add_work(9999.0)
	site.portal.start()
	assert_str(_hud()._hint.text).is_not_equal(text)
	_world._player.untargetable = false
	await await_millis(1200)
	assert_str(_hud()._hint.text).is_equal(text)
	_world._player.untargetable = true
	site.take_damage(99999.0)
	assert_str(_hud()._hint.text).is_equal(text)
	_world._player.untargetable = false
	await await_millis(1200)
	assert_str(_hud()._hint.text).is_equal("%s: Das Große Portal ist zerstört!" % _foe.name)


## Weit draußen käme der Sturm darauf erst an, wenn es schon geschafft ist.
func test_it_stands_near_the_first_camp() -> void:
	_start()
	var mode: BuildMode = _world._player._build_mode
	mode.building_id = "great_portal"
	var data: Dictionary = {"near_camp": 60}
	assert_int(int(_world._buildings_data["great_portal"]["near_camp"])).is_equal(60)
	assert_str(mode._find_problem(data, Vector3i(7, 6, 3))).is_equal("Bau zuerst ein Lager")
	_world._on_building_placed(BuildMode.place("storehouse", {"size": [3, 3, 3], "dropoff": true}, Vector3i(0, 20, 0), _own, null, null, _world.get_node("Buildings"), false))
	for far: bool in [true, false]:
		mode._origin = Vector3i(0, 20, 65 if far else 50)
		assert_bool(mode._find_problem(data, Vector3i(7, 6, 3)) == "Zu weit weg: höchstens 60 Blöcke von deinem ersten Lager").is_equal(far)


func test_the_portal_of_the_enemy_can_be_destroyed() -> void:
	_start()
	var portal: Portal = _place(_foe)
	portal.start()
	portal.building.take_damage(99999.0)
	assert_str(_hud()._hint.text).is_equal("%s: Das Große Portal ist zerstört!" % _foe.name)
	portal._process(400.0)
	assert_str(_world._reported).is_empty()


## Laufen beide, entscheidet das erste. Nach einem Sieg erlischt das des Gegners. Nach „Verloren“ gewinnt das eigene noch.
func test_the_first_of_both_counts() -> void:
	for own_first: bool in [true, false]:
		_start()
		var own: Portal = _place(_own)
		var foe: Portal = _place(_foe)
		for village: Village in [_own, _foe]:
			village.research.reached["great_portal"] = true  # der Sieg hängt nicht am Ziel im Ziele-Fenster
		(own if own_first else foe).start()
		(own if own_first else foe)._process(10.0)
		(foe if own_first else own).start()
		for portal: Portal in [foe, own]:
			portal._process(290.0)
		assert_str(_world._reported).is_equal("won" if own_first else "lost")
		assert_bool(_hud()._foe_cloth.visible).is_false()
		for portal: Portal in [foe, own]:
			portal._process(10.0)
		assert_str(_world._reported).is_equal("won")
		assert_str(_world._player._hud.end_window._text.text).is_equal("Dein Großes Portal stand fünf Minuten.")


## Werden beide kurz nacheinander fertig, kommt trotzdem nur ein Fenster, und es nennt den richtigen Grund.
func test_both_at_once_end_in_one_window() -> void:
	for own_first: bool in [true, false]:
		_start()
		_world._last_look = 0.1
		var portals: Array[Portal] = [_place(_own), _place(_foe)]
		var shown: Array[String] = []
		var window: EndWindow = _world._player._hud.end_window
		window.visibility_changed.connect(func() -> void: shown.append(window._text.text if window.visible else "zu"))
		if not own_first:
			portals.reverse()
		for portal: Portal in portals:
			portal.start()
		for portal: Portal in portals:
			portal._process(300.0)
		await await_millis(600)
		assert_array(shown).is_equal(["Dein Großes Portal stand fünf Minuten."])
		get_tree().paused = false


## Gespeichert, während es am Ende aufflammt: Das Fenster kommt nach dem Laden.
func test_the_end_is_told_after_loading_in_the_last_moment() -> void:
	_start()
	_world._last_look = 60.0
	var portal: Portal = _place(_own)
	portal.start()
	portal._process(300.0)
	assert_str(_world._reported).is_equal("won")
	assert_bool(await _world.save_game()).is_true()
	assert_bool(_world._player._hud.end_window.visible).is_false()
	_world.free()
	_start("normal", true)
	_own.changed.emit()
	assert_str(_world._player._hud.end_window._text.text).is_equal("Dein Großes Portal stand fünf Minuten.")
	assert_bool(_world._player._hud.end_window.visible).is_true()
	assert_bool(await _world.save_game()).is_true()
	_world.free()
	_start("normal", true)
	_own.changed.emit()
	assert_bool(_world._player._hud.end_window.visible).is_false()


## Gespeichert mitten in den fünf Minuten: Die Uhr läuft dort weiter, wo sie war, für beide Völker. Aus bleibt aus, geschafft bleibt geschafft.
func test_the_clock_goes_on_after_loading() -> void:
	_start()
	_place(_own).start()
	Portal.running(_own)._process(100.5)
	_place(_foe).start()
	Portal.running(_foe)._process(200.0)
	assert_bool(await _world.save_game()).is_true()
	var written: Dictionary = SaveGame.read(1)
	_world.free()

	_start("normal", true)
	assert_float(Portal.running(_own).left).is_equal_approx(199.5, 1.0)
	assert_float(Portal.running(_foe).left).is_equal_approx(100.0, 1.0)
	assert_bool(_light(Portal.running(_own))).is_true()
	assert_str(_hud()._portal_cloth.number.text).starts_with("3:")
	assert_bool(_hud()._foe_cloth.visible).is_true()
	Portal.running(_foe)._process(101.0)
	assert_str(_world._reported).is_equal("lost")
	_world.free()

	for left: float in [Portal.OFF, 0.0]:
		for village: Dictionary in written["villages"]:
			village["buildings"][0]["portal"] = left
		assert_bool(SaveGame.write(1, SaveGame.read_header(1), written)).is_true()
		_start("normal", true)
		assert_object(Portal.running(_own)).is_null()
		assert_bool(_light((_own.buildings[0] as Building).portal)).is_equal(left == 0.0)
		_world.free()


func test_the_clock_stands_still_in_the_menu() -> void:
	_start()
	var portal: Portal = _place(_own)
	portal.start()
	get_tree().paused = true
	var before: float = portal.left
	await get_tree().create_timer(0.3).timeout
	assert_float(portal.left).is_equal(before)
	get_tree().paused = false
	await get_tree().create_timer(0.3).timeout
	assert_float(portal.left).is_less(before)


## Ohne Spielende ist es ein Ziel wie die anderen: Punkte, und es leuchtet weiter.
func test_a_world_without_an_end_goes_on() -> void:
	for mode: String in ["endless_peaceful", "endless"]:
		_start(mode)
		var portal: Portal = _place(_own)
		portal.start()
		portal._process(300.0)
		assert_bool(_own.research.reached.has("great_portal")).is_true()
		assert_str(_world._reported).is_empty()
		assert_bool(_world._player._hud.end_window.visible).is_false()
		assert_bool(_light(portal)).is_true()
	var foe: Portal = _place(_foe)
	foe.start()
	foe._process(300.0)
	assert_str(_world._reported).is_empty()
	assert_str(_hud()._hint.text).is_equal("%s: Das Große Portal stand fünf Minuten." % _foe.name)


## Erst geht der Ring auf, dann schießt die Säule hinauf, und kurz ist alles heller. Genauso am Ende.
func test_the_light_comes_in_steps() -> void:
	var portal: Portal = _bare()
	portal.start()
	portal._process(Portal.OPENING * 0.6)
	assert_array([portal._lamp.visible, portal._beam.visible]).is_equal([true, false])
	portal._process(Portal.OPENING * 0.6)
	assert_bool(portal._beam.visible).is_true()
	var burst: float = portal._lamp.light_energy
	portal._process(50.0)
	portal._process(0.1)
	var calm: float = portal._lamp.light_energy
	assert_float(burst).is_greater(calm * 1.5)
	portal._process(portal.left - 0.1)
	portal._process(0.2)
	assert_float(portal._lamp.light_energy).is_greater(burst)
	portal._process(50.0)
	portal._process(0.1)
	assert_float(portal._lamp.light_energy).is_equal_approx(calm, 0.001)  # leuchtet ruhig weiter


## Mehr als drei Blitze je Sekunde sind gefährlich. Hier ist es einer, und nur in den letzten 30 Sekunden.
func test_it_beats_once_per_second() -> void:
	var beats: Array[float] = []
	for i: int in range(1, 6000):
		var now: float = i / 120.0
		if Portal.pulse(now) > Portal.pulse(now - 1.0 / 120.0) and Portal.pulse(now) >= Portal.pulse(now + 1.0 / 120.0):
			beats.append(now)
	assert_int(beats.size()).is_between(28, 32)
	for i: int in range(1, beats.size()):
		assert_float(beats[i] - beats[i - 1]).is_greater(0.8)


## Fällt es, reißt die Säule von unten her ab, statt einfach weg zu sein. Von einem, das aus war, bleibt nichts.
func test_the_column_breaks_off() -> void:
	for on: bool in [true, false]:
		var portal: Portal = _bare()
		if on:
			portal.start()
			portal._process(5.0)
		var beam: MeshInstance3D = portal._beam
		portal.building.take_damage(999.0)
		await get_tree().process_frame
		await get_tree().process_frame
		assert_bool(is_instance_valid(beam)).is_equal(on)
		await get_tree().create_timer(Portal.BREAKING + 0.2).timeout
		assert_bool(is_instance_valid(beam)).is_false()


## Nur wer in der Nähe ist, hört es summen, und bis zum Ende schwillt es an.
func test_it_hums() -> void:
	_start()
	var portal: Portal = _place(_own)
	var near := Vector3(23.5, maxf(portal.building.global_position.y, _world._world_access.generator.get_height(23, 20) + 3.0), 20.5)
	_world._player._place_head(near)
	assert_str(_world._surroundings()).is_not_equal("portal_hum")
	portal.start()
	assert_str(_world._surroundings()).is_equal("portal_hum")
	assert_float(portal.swell()).is_equal(0.0)
	portal._process(299.0)
	assert_float(portal.swell()).is_equal_approx(Portal.SWELL, 0.1)
	var hum: AudioStreamPlayer = Sounds._get_node()._loops["portal_hum"]
	Sounds.surround("portal_hum")
	var before: float = hum.get_meta("volume")
	Sounds.surround("portal_hum", portal.swell())
	assert_float(hum.get_meta("volume") - before).is_equal_approx(Portal.SWELL, 0.1)
	Sounds.surround("")
	portal._process(2.0)
	assert_float(portal.swell()).is_equal(0.0)
	assert_str(_world._surroundings()).is_equal("portal_hum")  # geschafft: Es leuchtet und summt weiter
	_world._player._place_head(near + Vector3.UP * 60.0)
	assert_str(_world._surroundings()).is_not_equal("portal_hum")


## In den letzten 30 Sekunden wird die Zahl auf dem Tuch größer.
func test_the_clock_grows_at_the_end() -> void:
	_start()
	_place(_own).start()
	_place(_foe).start()
	var sizes := func() -> Array: return [_hud()._portal_cloth, _hud()._foe_cloth].map(func(cloth: WarningCloth) -> int: return cloth.number.get_theme_font_size(&"font_size"))
	assert_array(sizes.call()).is_equal([Hud.CLOCK_SIZE, Hud.CLOCK_SIZE])
	for village: Village in [_own, _foe]:
		Portal.running(village)._process(299.9)
	assert_array(sizes.call()).is_equal(Hud.CLOCK_GROWS)
