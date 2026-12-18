extends GdUnitTestSuite
## Spielende: Sieg und Niederlage je nach Ziel des Spielmodus (data/modes.json).

const MAIN: Dictionary = {"goal": "main_building"}
const ALL: Dictionary = {"goal": "all_buildings"}
const AGE: Dictionary = {"goal": "age", "goal_age": 2}
const NONE: Dictionary = {"goal": "none"}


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


func test_factors_change_only_their_numbers() -> void:
	var buildings: Dictionary = {"hut": {"build_time": 10, "cost": {"wood": 20}, "recipe": {"seconds": 8}}, "study": {"research_per_second": 0.5}}
	var fast: Dictionary = GameMode.scaled(GameData.BUILDINGS_PATH, buildings, {"build_time": 0.5, "research_points": 2.0})
	assert_float(float(fast["hut"]["build_time"])).is_equal(5.0)
	assert_float(float(fast["hut"]["recipe"]["seconds"])).is_equal(8.0)  # kein Faktor genannt: bleibt
	assert_float(float(fast["study"]["research_per_second"])).is_equal(1.0)
	assert_float(float(fast["hut"]["cost"]["wood"])).is_equal(20.0)
	assert_float(float(buildings["hut"]["build_time"])).is_equal(10.0)  # das Original bleibt unberührt
	# Ein Faktor wirkt nur in seiner Datei.
	assert_dict(GameMode.scaled(GameData.UNITS_PATH, buildings, {"build_time": 0.5})).is_equal(buildings)


func test_every_factor_reaches_a_number_in_the_real_data() -> void:
	# Wird ein Feld in den Daten umbenannt, würde der Faktor sonst stumm nichts mehr bewirken.
	for rule: Array in GameMode.RULES:
		var data: Dictionary = GameData.load_json(rule[1])
		assert_bool(GameMode.scaled(rule[1], data, {rule[0]: 3.0}) != data).override_failure_message(
			"Faktor '%s' findet in %s nichts unter %s" % [rule[0], rule[1], rule[2]]).is_true()
