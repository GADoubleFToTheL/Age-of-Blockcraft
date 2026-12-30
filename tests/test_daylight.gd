extends GdUnitTestSuite
## Die Uhr der Welt: die Tabelle in data/daylight.json, das Überblenden, die Sonne und der Spielstand.

const WORLD: PackedScene = preload("res://scenes/world.tscn")
const COLORS: Array[String] = ["light", "ambient", "sky", "horizon", "cloud", "cloud_shade", "sun_core", "glow", "map_ground"]


class Cave extends SkyMap:
	var open: float = 1.0
	var deep: float = 0.0

	func depth(_place: Vector3) -> float:
		return deep

	func openness(_place: Vector3) -> float:
		return open

	func gloom(_head: Vector3) -> float:
		return 1.0 - open


var _data: Dictionary = GameData.load_json(GameData.DAYLIGHT_PATH)
var _times: Array = _data["times"]


func before() -> void:
	SaveGame.dir = "user://test_daylight"
	GameSession.slot = 1
	GameSession.mode_id = "endless_peaceful"


func after() -> void:
	for file: String in DirAccess.get_files_at(SaveGame.dir):
		DirAccess.remove_absolute(SaveGame.dir.path_join(file))
	DirAccess.remove_absolute(SaveGame.dir)
	SaveGame.dir = "user://saves"
	GameSession.slot = 0
	GameSession.load_save = false
	GameSession.mode_id = "normal"
	GameSession.class_id = ""
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Eine Uhr mit eigenem Licht und eigener Umgebung, ohne Welt.
func _clock() -> Daylight:
	var clock: Daylight = auto_free(Daylight.new())
	add_child(clock)
	var environment := Environment.new()
	environment.sky = Sky.new()
	environment.sky.sky_material = ShaderMaterial.new()
	clock.setup(_data, auto_free(DirectionalLight3D.new()), environment, 0.0)
	return clock


func test_the_table_is_sorted_and_complete() -> void:
	assert_float(_times[0]["at"]).is_equal(0.0)
	var before_it: float = -1.0
	for row: Dictionary in _times:
		assert_array(row.keys()).contains_exactly_in_any_order((_times[0] as Dictionary).keys())
		assert_float(row["at"]).is_greater(before_it).is_less(1.0)
		before_it = row["at"]
		for key: String in COLORS:
			assert_bool(Color.html_is_valid(row[key])).override_failure_message("%s: %s" % [row["name"], key]).is_true()


func test_values_between_two_rows_are_blended() -> void:
	var morning: Dictionary = _times[0]
	var later: Dictionary = _times[1]
	var middle: Dictionary = Daylight.at(_times, (morning["at"] + later["at"]) / 2.0)
	assert_float(middle["energy"]).is_equal_approx((morning["energy"] + later["energy"]) / 2.0, 0.0001)
	assert_vector(middle["sun"]).is_equal_approx((Daylight.angles(morning["sun"]) + Daylight.angles(later["sun"])) / 2.0, Vector2.ONE * 0.001)
	for key: String in COLORS:
		assert_bool((middle[key] as Color).is_equal_approx(Color.html(morning[key]).lerp(Color.html(later[key]), 0.5))).is_true()
	# Genau auf einer Zeile gilt sie, und nach der letzten kommt wieder der Morgen
	assert_float(Daylight.at(_times, later["at"])["energy"]).is_equal_approx(later["energy"], 0.0001)
	var last: Dictionary = _times.back()
	assert_float(Daylight.at(_times, 0.99)["energy"]).is_equal_approx(
		remap(0.99, last["at"], 1.0, last["energy"], morning["energy"]), 0.0001)


func test_the_sun_rises_in_the_east_and_stands_in_the_south() -> void:
	var clock: Daylight = _clock()
	var from: Vector3 = clock._sun.basis.z  # das Licht scheint nach -z, kommt also von +z
	assert_float(from.x).is_greater(0.9)
	assert_float(from.y).is_equal_approx(sin(deg_to_rad(_times[0]["sun"][1])), 0.001)
	clock.hold(0.35)
	from = clock._sun.basis.z
	assert_float(from.z).is_greater(0.4)
	assert_float(absf(from.x)).is_less(0.01)


## Sonne und Mond sind dasselbe Licht. Wo es von einem zum anderen springt, muss es aus sein.
func test_the_light_is_out_when_it_changes_places() -> void:
	var clock: Daylight = _clock()
	var changes: int = 0
	var was_day: bool = true
	for i: int in 2001:
		clock.hold(fposmod(i / 2000.0, 1.0))
		var is_day: bool = float(Daylight.at(_times, clock.time)["night"]) < 0.5
		if is_day != was_day:
			changes += 1
			assert_float(clock._sun.light_energy).override_failure_message("Sprung bei %.4f" % clock.time).is_less(0.02)
		was_day = is_day
	assert_int(changes).is_equal(2)


## Nachts ist dasselbe Licht der Mond. Der Rauch leuchtet von selbst: Er wird mit dunkel, im Startbildschirm ist er wieder weiß.
func test_at_night_the_moon_shines() -> void:
	var clock: Daylight = _clock()
	clock.hold(0.86)
	assert_float(clock.night).is_equal(1.0)
	assert_vector(clock._sun.basis.z).is_equal_approx(Daylight.direction(Daylight.angles(_data["moon"])), Vector3.ONE * 0.01)
	assert_float(clock._sun.light_energy).is_greater(0.0)
	assert_bool(clock._sun.visible).is_true()
	assert_float(clock._sun.shadow_opacity).is_equal(_data["moon_shade"])
	var smoke: StandardMaterial3D = ((auto_free(Building.SMOKE.instantiate()) as GPUParticles3D).draw_pass_1 as QuadMesh).material
	assert_bool(smoke.albedo_color.is_equal_approx(Color.html(_data["night_smoke"]))).is_true()
	clock.hold(0.35)
	assert_float(clock.night).is_equal(0.0)
	assert_float(clock._sun.shadow_opacity).is_equal(1.0)
	assert_bool(smoke.albedo_color == Color.WHITE).is_true()
	clock.hold(0.86)
	clock.free()
	assert_bool(smoke.albedo_color == Color.WHITE).is_true()


## Die Karte ist nachts künstlich heller. Auf dem Weg dorthin darf sie nicht dunkler werden als in der Nacht, sonst ginge es nach der Dämmerung wieder
## aufwärts. Gerechnet aus dem, was wirklich leuchtet. Eine Wiese ohne Schatten sieht den Mond ganz: Sie darf etwas darunter liegen.
## Das gilt bei jeder Stellung des Reglers „Helligkeit“, und am Tag ändert er nichts.
func test_the_map_falls_evenly_to_its_night() -> void:
	var clock: Daylight = _clock()
	var map: Camera3D = auto_free(Camera3D.new())
	map.environment = Environment.new()
	add_child(map)
	map.make_current()
	var light := func(color: Color, ground: Color) -> float: return (color.srgb_to_linear() * ground).get_luminance()
	var brightness := func(at_time: float, meadow: bool = false) -> float:
		clock.hold(at_time)
		if clock.night == 0.0:
			assert_float(map.environment.tonemap_exposure).override_failure_message("der Regler ändert den Tag bei %.4f" % at_time).is_equal(1.0)
		var ground: Color = (Daylight.at(_times, at_time)["map_ground"] as Color).srgb_to_linear()
		var moonlit := Color(sqrt(ground.r), sqrt(ground.g), sqrt(ground.b))
		var height: float = clock._sun.basis.z.y
		return map.environment.tonemap_exposure * (light.call(map.environment.ambient_light_color, ground) * map.environment.ambient_light_energy
			+ (1.0 if meadow else Daylight.lit(rad_to_deg(asin(height)), clock._sun.shadow_opacity)) * light.call(clock._sun.light_color, moonlit) * clock._sun.light_energy * maxf(0.0, height))
	for slider: float in [0.7, 1.0, 2.0]:
		clock.set_brightness(slider)
		var meadow: float = brightness.call(0.86, true)
		for way: Array in [[0.35, 0.86], [0.9999, 0.86]]:  # am Abend vorwärts, am Morgen rückwärts
			var before_it: float = brightness.call(way[0])
			assert_float(before_it).is_greater(1.5 * brightness.call(0.86))
			for i: int in 201:
				var now: float = brightness.call(lerpf(way[0], way[1], i / 200.0))
				assert_float(now).override_failure_message("wieder heller bei %.4f, Regler %.1f" % [clock.time, slider]).is_less(before_it * 1.01)
				assert_float(brightness.call(clock.time, true)).override_failure_message("Wiese zu dunkel bei %.4f, Regler %.1f" % [clock.time, slider]).is_greater(meadow * 0.8)
				before_it = now


## Nur in der Karte liegt der Dunst nachts im Blau des Bodens. Aus der Figur hat er die Farbe des Himmels, am Tag überall.
func test_only_the_map_has_blue_haze_at_night() -> void:
	var clock: Daylight = _clock()
	var map: Camera3D = auto_free(Camera3D.new())
	map.environment = Environment.new()
	add_child(map)
	map.make_current()
	for at_time: float in [0.35, 0.86]:
		clock.hold(at_time)
		var horizon: Color = Daylight.at(_times, at_time)["horizon"]
		assert_bool(clock._environment.fog_light_color.is_equal_approx(horizon)).is_true()
		assert_bool(map.environment.fog_light_color.is_equal_approx(horizon)).is_equal(clock.night == 0.0)
		assert_float(map.environment.fog_light_color.get_luminance()).is_less_equal(horizon.get_luminance() + 0.001)


func test_a_day_takes_as_long_as_the_data_says() -> void:
	var clock: Daylight = _clock()
	clock._process(450.0)
	assert_float(clock.time).is_equal_approx(0.5, 0.0001)
	clock._process(451.0)
	assert_float(clock.time).is_equal_approx(1.0 / 900.0, 0.0001)
	clock.hold(0.35)
	clock._process(100.0)
	assert_float(clock.time).is_equal(0.35)  # angehalten


func test_clouds_do_not_jump_at_the_end_of_the_day() -> void:
	var clock: Daylight = _clock()
	clock.hold(1.0)
	assert_vector(clock._drift.posmod(1.0)).is_equal(Vector2.ZERO)
	assert_float(clock._drift.length()).is_greater(0.0)


func test_the_time_of_day_is_saved() -> void:
	GameSession.load_save = false
	var world: Node = WORLD.instantiate()
	add_child(world)
	assert_float(world._daylight.time).is_equal(0.0)  # ein neues Spiel beginnt am Morgen
	world._daylight.hold(0.6)
	assert_bool(await world.save_game()).is_true()
	world.free()
	GameSession.load_save = true
	world = WORLD.instantiate()
	add_child(world)
	assert_float(world._daylight.time).is_equal(0.6)
	world.free()
	# Ein Stand von früher kennt keine Uhr: Er beginnt am Morgen
	assert_int(DirAccess.copy_absolute("res://tests/saves/mit_pruefzahl.sav", SaveGame.path(1))).is_equal(OK)
	assert_bool(SaveGame.read(1).has("daytime")).is_false()
	world = WORLD.instantiate()
	add_child(world)
	assert_float(world._daylight.time).is_equal(0.0)
	world.free()


## In den Dörfern gehen die Lichter an, bevor die Sonne weg ist, und im Hellen aus. Ist das Haus weg, ist auch sein Licht weg.
func test_the_village_lights_up_at_night() -> void:
	GameSession.load_save = false
	var world: Node = auto_free(WORLD.instantiate())
	add_child(world)
	world._terrain.set_process(false)  # hier braucht niemand Boden
	var house: Building = BuildMode.BUILDING_SCENE.instantiate()
	world.add_child(house)
	house.setup("hut", world._buildings_data["hut"], Vector3i.ZERO, false, world._village)
	world._village.buildings.append(house)
	for case: Array in [[0.35, false], [0.67, true], [0.86, true], [0.1, false]]:
		world._daylight.hold(case[0])
		world._process(0.0)
		assert_bool(house._light.visible).override_failure_message("Uhrzeit %.2f" % case[0]).is_equal(case[1])
	house.take_damage(100000.0)
	await get_tree().process_frame
	assert_array(get_tree().get_nodes_in_group("lights")).is_empty()


## Solange die Sonne weg ist, bleiben freie Leute nahe am Lager: auch beim Gegner, und nach dem Laden mitten in der Nacht sofort.
func test_at_night_the_people_of_both_villages_stay_near() -> void:
	GameSession.mode_id = "normal"
	GameSession.load_save = false
	var world: Node = WORLD.instantiate()
	add_child(world)
	var reach := func(of: Node) -> Array:
		of._process(0.0)
		return of._villages.map(func(village: Village) -> float: return village.night_reach)
	for case: Array in [[0.7, 1.0], [0.74, 0.5], [0.96, 0.5], [0.97, 1.0], [0.86, 0.5]]:
		world._daylight.hold(case[0])
		assert_array(reach.call(world)).override_failure_message("Uhrzeit %.2f" % case[0]).is_equal([case[1], case[1]])
	assert_bool(await world.save_game()).is_true()
	world.free()
	GameSession.load_save = true
	world = WORLD.instantiate()
	add_child(world)
	assert_array(reach.call(world)).is_equal([0.5, 0.5])
	world.free()
	GameSession.mode_id = "endless_peaceful"


## Die Figur trägt nur im Dunkeln Licht. Ohne Schatten schiene die Sonne durch den Fels, also ist sie dort aus.
func test_the_figure_carries_a_light_underground() -> void:
	GameSession.load_save = false
	var world: Node = WORLD.instantiate()
	add_child(world)
	var clock: Daylight = world._daylight
	var cave: Cave = auto_free(Cave.new())
	clock._sky_map = cave
	clock.hold(0.35)
	clock._process(1.0)
	assert_bool(clock._lamp.visible).is_false()
	cave.open = 0.0
	clock._process(Daylight.FADE / 2.0)
	var deep: float = _data["figure_light"]["energy"] * _data["figure_light"]["deep"]
	assert_float(clock._lamp.light_energy).is_equal_approx(deep / 2.0, 0.001)
	clock._process(Daylight.FADE)
	assert_float(clock._lamp.light_energy).is_equal_approx(deep, 0.001)
	assert_int(clock._lamp.light_cull_mask & Daylight.HAND_LAYER).is_equal(0)  # die Hand der Ich-Sicht hat ihre eigene, schwächere
	assert_int(clock._hand_lamp.light_cull_mask).is_equal(Daylight.HAND_LAYER)
	assert_float(clock._hand_lamp.light_energy).is_equal_approx(deep * Daylight.HAND_LIGHT, 0.001)
	assert_vector(clock._hand_lamp.global_position).is_equal(clock._lamp.global_position)
	world._player._set_map_view(true)
	clock._process(0.0)
	assert_vector(clock._lamp.position).is_equal(Daylight.MAP_LAMP)  # in der Karte hoch darüber, sonst glühen Helm und Schultern weiß
	world._player._set_map_view(false)
	clock._sun.shadow_enabled = true
	clock._process(0.0)
	assert_float(clock._sun.light_energy).is_equal_approx(1.0, 0.001)
	cave.deep = 30.0
	for entry: Array in [[0.35, 0.0, true], [0.7, 0.0, false], [0.7, 1.0, true]]:  # tief im Berg nimmt ihr mittags der Fels das Licht, abends reicht er dafür nicht
		cave.open = entry[1]
		clock.hold(entry[0])
		assert_bool(clock._sun.visible).override_failure_message("%s" % [entry]).is_equal(entry[2])
	cave.open = 0.0
	cave.deep = 0.0
	clock.hold(0.35)
	clock._sun.shadow_enabled = false
	clock._process(0.0)
	assert_bool(clock._sun.visible).is_false()
	var settings: Dictionary = GameData.load_game(GameData.SETTINGS_PATH).duplicate(true)
	for shadows: String in ["fine", "off"]:  # im Esc-Menü umgestellt: gilt sofort, ohne dass das Spiel weiterläuft
		settings["graphics"]["shadows"] = shadows
		world._apply_options(settings)
		assert_bool(clock._sun.visible).override_failure_message(shadows).is_equal(shadows == "fine")
	cave.open = 1.0
	clock._process(Daylight.FADE)
	assert_bool(clock._lamp.visible).is_false()
	assert_bool(clock._sun.visible).is_true()
	world.free()
