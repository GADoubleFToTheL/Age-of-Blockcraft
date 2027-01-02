extends GdUnitTestSuite
## Echte Spielstände aus früheren Versionen (tests/saves/) lassen sich laden, und Dörfer und Figur sind wieder da.
## Ändert sich am Spielstand etwas, einen frischen dazulegen. Alte nie löschen: so einen hat vielleicht noch ein Spieler.
## probefassung.sav kommt aus der kostenlosen Probefassung, kurz vor der Eisenzeit: Mit ihm geht es hier im vollen Spiel weiter.

const WORLD: PackedScene = preload("res://scenes/world.tscn")
const SAVES: String = "res://tests/saves"
## Bei diesem Schritt geht die Einführung weiter, sonst beim ersten. Wo 4 steht, hat das Dorf schon ein Lager, wo 2 steht, die Figur Holz.
const FIRST_STEP: Dictionary = {"leute_warten.sav": 4, "mit_klasse_44min.sav": 4, "mit_pruefzahl.sav": 4, "mit_fackeln.sav": 2, "einfuehrung_fertig.sav": 11,
	"haus_gedreht_gruppe.sav": 4, "gewonnen_mit_bilanz.sav": 4, "pulverzeit.sav": 4, "welt_ohne_pflanzen.sav": 4, "welt_mit_pflanzen.sav": 4, "falkenleute.sav": 4, "probefassung.sav": 10}


func before() -> void:
	SaveGame.dir = "user://test_old_saves"
	Wins.path = "user://test_siege.cfg"
	DirAccess.make_dir_recursive_absolute(SaveGame.dir)
	GameSession.slot = 1
	GameSession.load_save = true
	GameSession.world_seed = 7  # gilt nur für ein neues Spiel


func after() -> void:
	for file: String in DirAccess.get_files_at(SaveGame.dir):
		DirAccess.remove_absolute(SaveGame.dir.path_join(file))
	DirAccess.remove_absolute(SaveGame.dir)
	DirAccess.remove_absolute(Wins.path)
	Wins.path = "user://siege.cfg"
	SaveGame.dir = "user://saves"
	GameSession.slot = 0
	GameSession.load_save = false
	GameSession.world_seed = 0
	GameSession.nation = GameSession.DEFAULT_NATION
	GameSession.mode_id = "normal"
	GameSession.class_id = ""
	GameSession.difficulty_id = GameSession.DEFAULT_DIFFICULTY
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func test_old_saves_still_load() -> void:
	var files: PackedStringArray = DirAccess.get_files_at(SAVES)
	assert_int(files.size()).is_greater_equal(5)
	for file: String in files:
		assert_int(DirAccess.copy_absolute(SAVES.path_join(file), SaveGame.path(1))).is_equal(OK)
		var problem: String = SaveGame.slot_problem(1, WorldAccess.block_names(GameData.load_json(GameData.BLOCKS_PATH)),
			GameData.load_json(GameData.MODES_PATH))
		assert_str(problem).override_failure_message("%s: %s" % [file, problem]).is_empty()
		var header: Dictionary = SaveGame.read_header(1)
		GameSession.mode_id = String(header["mode"])
		GameSession.class_id = String(header.get("class", "mage"))  # ohne Klasse fragt der Startbildschirm nach einer
		var saved: Dictionary = SaveGame.read(1)
		var world: Node = WORLD.instantiate()
		add_child(world)
		assert_bool(world._world_access.generator is LandGenerator).override_failure_message(file + ": steht in der falschen Welt").is_equal(header.has("world"))
		for i: int in (saved["villages"] as Array).size():
			var before_load: Dictionary = saved["villages"][i]
			var village: Village = world._villages[i]
			assert_int(village.buildings.size()).override_failure_message(file + ": Gebäude fehlen").is_equal((before_load["buildings"] as Array).size())
			assert_int(village.people().size()).override_failure_message(file + ": Leute fehlen").is_equal((before_load["units"] as Array).size())
			for u: int in village.people().size():
				var person := village.people()[u] as Villager
				assert_float(person.health).is_equal(minf(float(before_load["units"][u]["health"]), person.max_health))  # Pistolenschützen hatten früher 80 Leben
				assert_int(person.group).is_equal(int(before_load["units"][u].get("group", 0)))  # früher gab es keine Gruppen
			for b: int in village.buildings.size():
				var old: Dictionary = before_load["buildings"][b]
				assert_int((village.buildings[b] as Building).waiting).is_equal(int(old.get("waiting", 0)))
				assert_int((village.buildings[b] as Building).turn).is_equal(int(old.get("turn", 0)))  # früher ließ sich nichts drehen
				assert_float((village.buildings[b] as Building)._paid / village.buildings[b].max_health) \
					.is_equal_approx(float(old.get("paid", 0.0)) / float(old.get("max_health", 1.0)), 0.001)  # schon bezahlte Reparatur
				if old["id"] == "storehouse" and not old.has("max_health"):  # früher hatte ein Lager 300 Leben
					assert_float(village.buildings[b].health / village.buildings[b].max_health) \
						.override_failure_message(file + ": Lager beschädigt").is_equal_approx(float(old["health"]) / 300.0, 0.001)
			assert_dict(village.stock).is_equal(before_load["stock"])
			assert_dict(village.counts).is_equal(before_load.get("counts", {"incomplete": 1}))  # früher wurde nicht gezählt
			var research: Dictionary = before_load["research"]
			assert_str(village.research.age_id(village.research.age)).override_failure_message(file + ": falsches Zeitalter") \
				.is_equal(research.get("age_id", Research.OLD_AGES[int(research["age"]) - 1]))  # früher stand dort nur die Nummer
			assert_dict(village.research.researched).override_failure_message(file + ": Forschungen fehlen").is_equal(research["researched"])
		var nation: String = header.get("world", {}).get("nation", "boar")  # früher gab es nur eins
		assert_str(GameSession.nation).override_failure_message(file + ": falsches Volk").is_equal(nation)
		for enemy: Village in world._village.enemies.slice(0, 1):
			assert_str(enemy.name).is_equal(GameData.load_json(GameData.AI_PATH)["nations"][nation]["name"])
		assert_dict(world._lights.torches).is_equal(saved.get("lights", {}))
		assert_vector(world._player.global_position).is_equal_approx(saved["player"]["position"], Vector3.ONE * 0.1)
		assert_float(world._play_time).is_equal(float(saved["play_time"]))
		assert_str(world._easiest).is_equal(saved["end"].get("easiest", GameSession.difficulty_id))
		# Meldet die Welt hier etwas als fehlend, wurde es aus data/ entfernt. Dann stimmt ihr Hinweis nicht mehr (World._missing).
		assert_str(world._player._hud._hint.text).override_failure_message("%s: %s" % [file, world._player._hud._hint.text]).not_contains("neueren Spielversion")
		assert_float(world._ai._leader_left).is_equal(float(saved["ai"].get("leader_left", 0.0)))  # Wartezeit des Anführers
		assert_int(world._guide.open + 1).override_failure_message("%s beginnt die Einführung bei Schritt %d" % [file, world._guide.open + 1]) \
			.is_equal(FIRST_STEP.get(file, 1))
		assert_bool(world._guide.done).is_equal(file in ["einfuehrung_fertig.sav", "gewonnen_mit_bilanz.sav", "pulverzeit.sav", "probefassung.sav"])  # die Hütte fehlt dort, vorbei bleibt vorbei
		if file == "pulverzeit.sav":  # zwei Denkerhütten von früher: Beide bleiben und arbeiten, eine dritte geht nicht mehr
			var mine: Village = world._villages[0]
			assert_str(mine.research.age_name(mine.research.age)).is_equal("Pulverzeit")
			assert_bool(mine.research.reached.has("medieval_age")).is_true()  # das kam später dazwischen und gilt als geschafft
			assert_float(mine.research_per_second()).is_equal_approx(0.4, 0.0001)
			assert_str(BuildMode.limit_problem("study", GameData.load_json(GameData.BUILDINGS_PATH)["study"], mine)).is_equal("Steht schon")
		world.free()
