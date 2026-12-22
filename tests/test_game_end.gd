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
	assert_dict(GameData.load_game(GameData.AI_PATH, "normal", "gone")).is_equal(GameData.load_json(GameData.AI_PATH))


func test_every_factor_reaches_a_number_in_the_real_data() -> void:
	# Wird ein Feld in den Daten umbenannt, würde der Faktor sonst stumm nichts mehr bewirken.
	for rule: Array in GameMode.RULES:
		var data: Dictionary = GameData.load_json(rule[1])
		var changed: Dictionary = data.duplicate(true)
		GameMode._scale(changed, rule[2], 3.0)
		assert_bool(changed != data).override_failure_message(
			"Faktor '%s' findet in %s nichts unter %s" % [rule[0], rule[1], rule[2]]).is_true()
