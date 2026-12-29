extends GdUnitTestSuite
## Spielende: Sieg und Niederlage je nach Ziel des Spielmodus (data/modes.json).

const MAIN: Dictionary = {"goal": "main_building"}
const ALL: Dictionary = {"goal": "all_buildings"}
const AGE: Dictionary = {"goal": "age", "goal_age": 2}
const NONE: Dictionary = {"goal": "none"}
const WORLD: PackedScene = preload("res://scenes/world.tscn")

var _world: Node


## Schreibt mit, was die Engine als Fehler meldet: Im Bericht des Spielers stünde es auch.
class Errors extends Logger:
	var texts: Array[String] = []

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String, _editor_notify: bool, _error_type: int,
			_script_backtraces: Array[ScriptBacktrace]) -> void:
		texts.append(code + rationale)


func before() -> void:
	SaveGame.dir = "user://test_game_end"
	Wins.path = "user://test_siege.cfg"
	GameSession.slot = 1
	GameSession.class_id = "mage"


func before_test() -> void:
	DirAccess.remove_absolute(Wins.path)
	GameSession.difficulty_id = "medium"


func after() -> void:
	for file: String in DirAccess.get_files_at(SaveGame.dir):
		DirAccess.remove_absolute(SaveGame.dir.path_join(file))
	DirAccess.remove_absolute(SaveGame.dir)
	DirAccess.remove_absolute(Wins.path)
	SaveGame.dir = "user://saves"
	Wins.path = "user://siege.cfg"
	GameSession.slot = 0
	GameSession.load_save = false
	GameSession.class_id = ""
	GameSession.difficulty_id = GameSession.DEFAULT_DIFFICULTY
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _start(load_save: bool) -> void:
	GameSession.load_save = load_save
	_world = WORLD.instantiate()
	_world._last_look = 0.0  # das Fenster sofort
	add_child(_world)


func _storehouse(village: Village, x: int) -> Building:
	var data: Dictionary = (_world._buildings_data["storehouse"] as Dictionary).duplicate()
	data.erase("cost")
	var building: Building = BuildMode.place("storehouse", data, Vector3i(x, 20, 10), village, null, null, _world.get_node("Buildings"), true)
	_world._on_building_placed(building)
	building.add_work(9999.0)
	return building


## Was im Siegfenster steht: Name -> Wert aus der Bilanz, dazu "note" und "button".
func _shown() -> Dictionary:
	var window: EndWindow = _world._player._hud.end_window
	assert_bool(window.visible).is_true()
	var result: Dictionary = {"note": window._note.text if window._note.visible else "", "button": window._to_menu.text}
	for column: GridContainer in window._columns:
		for i: int in range(0, column.get_child_count(), 2):
			result[(column.get_child(i) as Label).text] = (column.get_child(i + 1) as Label).text
	return result


## Gezählt wird vor und nach dem Laden, und jede Zahl kommt aus der Welt.
func test_the_end_shows_what_happened() -> void:
	_start(false)
	var own: Village = _world._village
	_storehouse(own, 10)  # bringt zwei Leute mit
	_storehouse(own.enemies[0], 160)
	for i: int in 3:
		_world._spawn_unit(own.enemies[0].main_building, "clubman", "")
	(own.enemies[0].people().back() as Villager).take_damage(9999.0)
	for unit: Villager in own.people():
		unit.take_damage(9999.0)
	for i: int in 5:
		own.count("block")
	own.research.age = 2
	_world._player.hero.gain("enemy", 9999.0)
	_world._play_time = 83.0 * 60.0
	assert_bool(await _world.save_game()).is_true()
	_world.free()

	_start(true)
	assert_str(_world._hello).is_empty()  # vorgestellt hat sich der Gegner in der zweiten Minute, nicht noch einmal nach dem Laden
	own = _world._village
	for unit: Villager in own.enemies[0].people().slice(-2):
		unit.take_damage(9999.0)
	assert_dict(Wins.all()).is_empty()
	own.enemies[0].main_building.take_damage(99999.0)
	var level: int = _world._player.hero.age
	assert_int(level).is_greater(1)
	assert_dict(_shown()).is_equal({"Spielzeit": "1 Std 23 min", "Zeitalter": "Bronzezeit", "Besiegte Gegner": "3", "Abgebaute Blöcke": "5",
		"Klasse": "Magier, Stufe %d" % level, "Gegner": "Eberleute, Mittel", "Verlorene Leute": "2", "note": "", "button": "Speichern und zum Startbildschirm"})
	assert_dict(Wins.all()).is_equal({"mage": ["medium"]})
	assert_bool(await _world.save_game()).is_true()
	_world.free()

	# Fehlt die Datei mit den Siegen, trägt der gewonnene Stand sich wieder ein. Er selbst darf fehlen, ohne dass ein Sieg verschwindet.
	DirAccess.remove_absolute(Wins.path)
	_start(true)
	assert_dict(Wins.all()).is_equal({"mage": ["medium"]})
	_world.free()


## Fällt ein Hauptlager, sieht man erst, wie es einstürzt. Im Esc-Menü läuft diese Zeit nicht ab.
func test_the_camp_falls_before_the_window_opens() -> void:
	for own: bool in [false, true]:
		_start(false)
		_world._last_look = 0.2
		var village: Village = _world._village if own else _world._village.enemies[0]
		_storehouse(village, 10).take_damage(99999.0)
		assert_str(_world._reported).is_equal("lost" if own else "won")
		var window: EndWindow = _world._player._hud.end_window
		for paused: bool in [true, false]:
			assert_bool(window.visible).is_false()
			get_tree().paused = paused
			await get_tree().create_timer(0.4).timeout
		assert_bool(window.visible).is_true()
		_world.free()


## In „Schnell“ gewinnt der Aufstieg selbst. Seine Erfahrung hebt die Figur noch vor der Bilanz auf Stufe 2.
func test_the_age_that_wins_counts_for_the_level() -> void:
	GameSession.mode_id = "fast"
	_start(false)
	GameSession.mode_id = "normal"
	_world._player.hero.gain("enemy", 50.0)
	assert_int(_world._player.hero.age).is_equal(1)
	var research: Research = _world._village.research
	var next: Dictionary = research.next_age()
	for tech: String in next.get("required_techs", []):
		research.researched[tech] = true
	_world._village.stock = (next["advance_cost"] as Dictionary).duplicate()
	assert_bool(research.advance(_world._village, null)).is_true()
	assert_str(_world._reported).is_equal("won")
	assert_str(_shown()["Klasse"]).is_equal("Magier, Stufe 2")
	_world.free()


## Der leichteste Grad zählt, auf dem wirklich gespielt wurde. Der Knopf im Esc-Menü geht nur im Kreis: Wer von „Schwer“ auf „Mittel“ will,
## kommt an „Leicht“ vorbei, und das zählt nicht.
func test_the_easiest_grade_of_the_game_counts() -> void:
	GameSession.difficulty_id = "hard"
	_start(false)
	var menu: PauseMenu = _world._player._hud.pause_menu
	for expected: String in ["easy", "medium"]:
		menu._difficulty.pressed.emit()
		assert_str(GameSession.difficulty_id).is_equal(expected)
	_world._process(0.1)
	assert_str(_world._easiest).is_equal("medium")
	menu._difficulty.pressed.emit()  # zurück auf „Schwer“
	_world._process(0.1)
	assert_bool(await _world.save_game()).is_true()
	_world.free()

	_start(true)
	assert_str(GameSession.difficulty_id).is_equal("hard")
	_world._enemy_main_destroyed = true
	_world._check_end()
	assert_str(_shown()["Gegner"]).is_equal("Eberleute, Mittel")
	assert_str(_shown()["note"]).is_equal("Gewertet wird der leichteste Schwierigkeitsgrad dieser Partie.")
	assert_dict(Wins.all()).is_equal({"mage": ["medium"]})
	menu = _world._player._hud.pause_menu
	menu._difficulty.pressed.emit()  # nach dem Sieg auf „Leicht“: Das ist kein zweiter
	_world._process(0.1)
	assert_str(_world._easiest).is_equal("medium")
	_world.free()


## Aus dem Siegfenster gleich weiter: nach einem Sieg auf dem nächsten Schwierigkeitsgrad, auf „Schwer“ und nach einer Niederlage auf demselben. Vorher
## wird gespeichert. Klappt das nicht, bleibt man im Spiel, und die Wahl ist vergessen. Ein Klick aus dem Kampf drückt noch keinen Knopf.
func test_another_game_after_the_end() -> void:
	OverwriteWindow.lock_seconds = 0.1
	for case: Array in [["medium", "won", "Noch eine Partie auf Schwer", "Schwer"], ["hard", "won", "Noch eine Partie auf Schwer", "Schwer"],
			["medium", "lost", "Noch eine Partie auf Mittel", "Mittel"]]:
		GameSession.difficulty_id = case[0]
		_start(false)
		_world._enemy_main_destroyed = case[1] == "won"
		_world._had_storehouse = true
		_world._check_end()
		var window: EndWindow = _world._player._hud.end_window
		assert_array([_world._reported, window._again.text, window._again_line.text]).is_equal(
			[case[1], case[2], "Normal, Gegner: %s · Dieses Spiel bleibt gespeichert" % case[3]])
		assert_array([window._again.disabled, window._to_menu.disabled]).is_equal([true, true])
		await get_tree().create_timer(0.2).timeout
		assert_array([window._again.disabled, window._to_menu.disabled]).is_equal([false, false])
		DirAccess.make_dir_recursive_absolute(SaveGame.path(1) + ".tmp")  # so scheitert das Schreiben
		window._again.pressed.emit()
		while _world._saving:
			await get_tree().process_frame
		DirAccess.remove_absolute(SaveGame.path(1) + ".tmp")
		assert_bool(_world._leave_unsaved).is_true()
		assert_object(_world._player._window).is_null()  # sonst läge die Warnung dahinter
		assert_str(_world._player._hud._hint.text).starts_with("Speichern fehlgeschlagen!")
		assert_dict(GameSession.next).is_empty()
		window._again.pressed.emit()
		var menu: MainMenu = null
		for i: int in 60:
			await get_tree().process_frame
			menu = get_tree().root.find_child("Menu", false, false)
			if menu != null and menu.is_node_ready():
				break
		assert_object(menu).is_not_null()
		assert_int(int(SaveGame.read_header(1).get("game", 0))).is_equal(_world._game)
		var texts: Array = menu._page.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
		assert_array(texts).contains(["Neues Spiel auf Platz 2, Modus „Normal“, Gegner: %s. Wähle deine Klasse – sie bleibt für die ganze Partie." % case[3]])
		menu.free()
		_world.free()
	OverwriteWindow.lock_seconds = 1.0


## Ein Stand von früher zählt erst seit dem Laden, und das steht da, auch wenn er inzwischen neu gespeichert ist. Ohne Platz wird nicht
## gespeichert, dann verspricht der Knopf es auch nicht.
func test_an_old_save_says_that_the_numbers_are_incomplete() -> void:
	_start(false)
	_storehouse(_world._village, 10)
	assert_bool(await _world.save_game()).is_true()
	_world.free()
	var header: Dictionary = SaveGame.read_header(1)
	var state: Dictionary = SaveGame.read(1)
	for village: Dictionary in state["villages"]:
		village.erase("counts")
	state["end"].erase("easiest")
	header["difficulty"] = "easy"
	assert_bool(SaveGame.write(1, header, state)).is_true()
	for i: int in 2:
		_start(true)
		assert_str(_world._easiest).is_equal("easy")
		if i == 0:
			assert_bool(await _world.save_game()).is_true()
			_world.free()
	GameSession.slot = 0
	_world._village.main_building.take_damage(99999.0)
	GameSession.slot = 1
	assert_str(_world._reported).is_equal("lost")
	assert_str(_shown()["note"]).is_equal("Gegner, Leute und Blöcke zählen erst seit dem Laden in dieser Version.")
	assert_str(_shown()["button"]).is_equal("Zum Startbildschirm")
	assert_dict(Wins.all()).is_empty()  # verloren
	_world.free()


## Eine kaputte Datei zählt als leer, ohne Fehlermeldung, und nimmt danach wieder Siege auf. Ohne Klasse zählt nichts.
func test_wins_survive_a_broken_file() -> void:
	var errors := Errors.new()
	OS.add_logger(errors)
	assert_dict(Wins.all()).is_empty()  # noch keine Datei
	for content: PackedByteArray in [PackedByteArray([0, 0, 0, 0]), PackedByteArray([200, 201, 61, 255, 10, 61, 61, 10, 109]), PackedByteArray()]:
		assert_bool(SaveGame.write_file(Wins.path, content)).is_true()
		assert_dict(Wins.all()).is_empty()
	Wins.add("", "easy")
	assert_dict(Wins.all()).is_empty()
	for win: Array in [["mage", "hard"], ["mage", "easy"], ["warrior", "easy"], ["mage", "easy"]]:
		Wins.add(win[0], win[1])
	assert_dict(Wins.all()).is_equal({"mage": ["hard", "easy"], "warrior": ["easy"]})
	Wins.path = "user://gibt_es_nicht/siege.cfg"  # hierhin lässt sich nichts schreiben
	Wins.add("mage", "easy")
	Wins.path = "user://test_siege.cfg"
	OS.remove_logger(errors)
	assert_array(errors.texts).is_empty()


func test_goal_main_building() -> void:
	assert_str(GameMode.outcome(MAIN, false, 1, false, false)).is_empty()  # noch kein Lager gebaut: man kann nicht verlieren
	assert_str(GameMode.outcome(MAIN, false, 1, true, true)).is_empty()  # es läuft
	assert_str(GameMode.outcome(MAIN, false, 1, true, false)).is_equal("lost")  # alle eigenen Lager zerstört
	assert_str(GameMode.outcome(MAIN, true, 3, true, true)).is_equal("won")  # Hauptlager des Gegners zerstört
	assert_str(GameMode.outcome(MAIN, true, 0, false, false)).is_equal("won")  # auch ohne eigenes Lager
	assert_str(GameMode.outcome({}, true, 3, true, true)).is_equal("won")  # ohne Angabe gilt dieses Ziel
	assert_str(GameMode.outcome(MAIN, false, 1, true, true, 3, 3)).is_empty()  # das Zeitalter zählt hier nicht


func test_goal_all_buildings() -> void:
	assert_str(GameMode.outcome(ALL, true, 2, true, true)).is_empty()  # Hauptlager weg, aber es steht noch etwas
	assert_str(GameMode.outcome(ALL, true, 0, true, true)).is_equal("won")
	assert_str(GameMode.outcome(ALL, false, 0, true, true)).is_empty()  # der Gegner hat noch gar nicht gebaut
	assert_str(GameMode.outcome(ALL, true, 2, true, false)).is_equal("lost")


func test_goal_age() -> void:
	assert_str(GameMode.outcome(AGE, false, 1, true, true, 1, 1)).is_empty()
	assert_str(GameMode.outcome(AGE, false, 1, true, true, 2, 1)).is_equal("won")  # zuerst in der Bronzezeit
	assert_str(GameMode.outcome(AGE, false, 1, true, true, 1, 2)).is_equal("lost")  # der Gegner war schneller
	assert_str(GameMode.outcome(AGE, true, 0, true, true, 1, 1)).is_equal("won")  # Hauptlager zerstören zählt auch
	assert_str(GameMode.outcome(AGE, false, 1, true, true, 2, 2)).is_empty()  # beide da: wer zuerst war, steht schon fest
	assert_str(GameMode.outcome(AGE, true, 0, true, true, 2, 2)).is_equal("won")  # auch dann zählt das Hauptlager noch
	assert_str(GameMode.outcome(AGE, false, 1, true, false, 1, 1)).is_equal("lost")


func test_goal_none_never_ends() -> void:
	assert_str(GameMode.outcome(NONE, true, 0, true, false, 3, 3)).is_empty()
	for portals: Array in [[true, false], [false, true], [true, true]]:
		assert_str(GameMode.outcome(NONE, false, 1, true, true, 1, 1, portals[0], portals[1])).is_empty()


## Ein Portal, das fünf Minuten stand, zählt neben jedem Ziel. Standen beide, zählt das eigene: Wer nach „Verloren“ weiterspielt, kann noch gewinnen.
func test_a_portal_ends_the_game_beside_every_goal() -> void:
	for mode: Dictionary in [MAIN, ALL, AGE]:
		assert_str(GameMode.outcome(mode, false, 5, true, true, 1, 1, true, false)).is_equal("won")
		assert_str(GameMode.outcome(mode, false, 5, true, true, 1, 1, false, true)).is_equal("lost")
		assert_str(GameMode.outcome(mode, false, 5, true, true, 1, 1, true, true)).is_equal("won")
		assert_str(GameMode.outcome(mode, true, 0, true, true, 1, 1, false, true)).is_equal("won")  # wer danach noch siegt, hat gesiegt
		assert_str(GameMode.outcome(mode, false, 5, true, false, 1, 1, true, false)).is_equal("won")  # ein Sieg bleibt, auch ohne Lager


func test_factors_change_only_their_numbers() -> void:
	var buildings: Dictionary = {"hut": {"build_time": 10, "cost": {"wood": 20}, "recipe": {"seconds": 8}}, "study": {"research_per_second": 0.5}}
	var fast: Dictionary = GameMode.scaled(GameData.BUILDINGS_PATH, buildings, {"build_time": 0.5, "research_points": 2.0})
	assert_float(float(fast["hut"]["build_time"])).is_equal(5.0)
	assert_float(float(fast["hut"]["recipe"]["seconds"])).is_equal(8.0)  # kein Faktor genannt: bleibt
	assert_float(float(fast["study"]["research_per_second"])).is_equal(1.0)
	assert_float(float(fast["hut"]["cost"]["wood"])).is_equal(20.0)
	assert_float(float(buildings["hut"]["build_time"])).is_equal(10.0)  # das Original bleibt unberührt
	assert_dict(GameMode.scaled(GameData.AI_PATH, {"attack": {"size": 4.0, "growth": 2.0, "guard": 3.0}}, {"attack_size": 1.5})["attack"]) \
		.is_equal({"size": 6.0, "growth": 3.0, "guard": 3.0})
	# Ein Faktor wirkt nur in seiner Datei.
	assert_dict(GameMode.scaled(GameData.UNITS_PATH, buildings, {"build_time": 0.5})).is_equal(buildings)


## Im Plan des Gegners (eine Liste) trifft jeder Faktor nur seine Schritte.
func test_factors_reach_into_the_plan_of_the_enemy() -> void:
	var plan: Array = [{"build": "hut", "count": 2.0}, {"train": "clubman", "count": 4.0}, {"train": "clubman"}, {"advance": 2, "after": 900.0},
		{"train": "archer", "count": 3.0, "after": 100.0}]
	var before: Array = plan.duplicate(true)
	var data: Dictionary = GameMode.scaled(GameData.AI_PATH, {"plan": plan}, {"enemy_soldiers": 1.5, "enemy_wait": 2.0})
	assert_array(data["plan"]).is_equal([{"build": "hut", "count": 2.0}, {"train": "clubman", "count": 6.0}, {"train": "clubman"},
		{"advance": 2, "after": 1800.0}, {"train": "archer", "count": 4.5, "after": 200.0}])
	assert_array(plan).is_equal(before)


## Spielmodus und Schwierigkeitsgrad wirken zusammen, keiner ersetzt den anderen.
func test_mode_and_difficulty_multiply() -> void:
	var expected: float = GameData.load_json(GameData.AI_PATH)["attack"]["first_after"]
	expected *= GameData.load_json(GameData.MODES_PATH)["fast"]["factors"]["first_attack"]
	expected *= GameData.load_json(GameData.DIFFICULTIES_PATH)["hard"]["factors"]["first_attack"]
	assert_float(GameData.load_game(GameData.AI_PATH, "fast", "hard")["attack"]["first_after"]).is_equal_approx(expected, 0.01)
	assert_dict(GameData.load_game(GameData.AI_PATH, "normal", "gone")).is_equal(GameData.load_game(GameData.AI_PATH, "normal", "medium"))


## Was ein Volk anders macht, liegt über dem, was für alle gilt, und erst darauf wirken die Faktoren. Ein Volk aus einer neueren Fassung
## gibt es hier nicht: Dann wohnen dort die Eberleute.
func test_a_nation_lies_over_what_all_share() -> void:
	var data: Dictionary = GameData.load_json(GameData.AI_PATH)
	var own: Dictionary = data["nations"]["falcon"]
	var harder: float = GameData.load_json(GameData.DIFFICULTIES_PATH)["hard"]["factors"]["first_attack"]
	GameSession.nation = "falcon"
	var falcon: Dictionary = GameData.load_game(GameData.AI_PATH, "normal", "hard")
	assert_float(own["attack"]["first_after"]).is_not_equal(data["attack"]["first_after"])
	assert_float(falcon["attack"]["first_after"]).is_equal_approx(own["attack"]["first_after"] * harder, 0.01)
	assert_float(falcon["attack"]["defend_radius"]).is_equal(data["attack"]["defend_radius"])
	assert_array([falcon["name"], falcon["unit_limit"], falcon["plan"].size()]).is_equal([own["name"], data["unit_limit"], own["plan"].size()])
	assert_str(GameData.load_game(GameData.AI_PATH, "fast")["name"]).is_equal(data["nations"]["boar"]["name"])  # die einzigen, die so früh kommen
	GameSession.nation = "gone"
	var unknown: Dictionary = GameData.load_game(GameData.AI_PATH)
	GameSession.nation = GameSession.DEFAULT_NATION
	assert_dict(unknown).is_equal(GameData.load_game(GameData.AI_PATH))


func test_every_factor_reaches_a_number_in_the_real_data() -> void:
	# Wird ein Feld in den Daten umbenannt, würde der Faktor sonst stumm nichts mehr bewirken.
	for rule: Array in GameMode.RULES:
		var data: Dictionary = GameData.load_game(rule[1], "", "")
		var changed: Dictionary = data.duplicate(true)
		GameMode._scale(changed, rule[2], 3.0)
		assert_bool(changed != data).override_failure_message(
			"Faktor '%s' findet in %s nichts unter %s" % [rule[0], rule[1], rule[2]]).is_true()
