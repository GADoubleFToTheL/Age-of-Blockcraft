extends GdUnitTestSuite
## Prüft die JSON-Dateien auf Tippfehler und fehlende Verweise.

const Pseudo := preload("res://tests/pseudo_translation.gd")
const WORLD_BLOCKS: Array[String] = ["grass", "dirt", "stone", "log", "leaves", "clay", "flint"]  ## Blöcke, die world.gd braucht
const BUILDING_BLOCKS: Array[String] = ["planks", "bricks", "rubble", "half_timber", "plaster", "thatch", "shingles", "cobbles", "glass", "lantern"]  ## was man nur zum Bauen herstellt

var _blocks: Dictionary
var _items: Dictionary


func before() -> void:
	_blocks = GameData.load_json(GameData.BLOCKS_PATH)
	_items = GameData.load_json(GameData.ITEMS_PATH)


func test_every_drop_is_an_item() -> void:
	for block_id: String in _blocks:
		var drop: Dictionary = BlockInteraction.get_drop(_blocks[block_id])
		if not drop.is_empty():
			assert_bool(_items.has(drop["item"])).override_failure_message(
				"Block '%s' droppt '%s', das fehlt in items.json" % [block_id, drop["item"]]).is_true()


func test_every_places_block_is_a_block() -> void:
	for item_id: String in _items:
		var block: String = _items[item_id].get("places_block", "")
		if not block.is_empty():
			assert_bool(_blocks.has(block)).override_failure_message(
				"Gegenstand '%s' setzt Block '%s', der fehlt in blocks.json" % [item_id, block]).is_true()


func test_block_textures_exist() -> void:
	for tile_name: String in BlockLibrary.tile_names(_blocks):
		if tile_name != "":
			assert_bool(ResourceLoader.exists(BlockLibrary.TILE_DIR + tile_name + ".png")).override_failure_message(
				"Bild '%s.png' fehlt in assets/blocks/" % tile_name).is_true()


func test_every_item_has_a_picture() -> void:
	for item_id: String in _items:
		assert_object(ItemSlot.icon_of(_items[item_id])).override_failure_message(
			"Gegenstand '%s': \"icon\" fehlt in items.json oder das Bild in assets/" % item_id).is_not_null()


func test_every_building_unit_class_enchantment_and_mode_has_a_picture() -> void:
	for path: String in [GameData.BUILDINGS_PATH, GameData.UNITS_PATH, GameData.CLASSES_PATH, GameData.ENCHANTMENTS_PATH,
			GameData.MODES_PATH, GameData.DIFFICULTIES_PATH]:
		var entries: Dictionary = GameData.load_json(path)
		entries = entries.get("classes", entries)
		for id: String in entries:
			var picture: Texture2D = ItemSlot.icon_of(entries[id])
			assert_object(picture).override_failure_message("%s, '%s': \"icon\" fehlt oder das Bild in assets/" % [path, id]).is_not_null()
			if picture != null:
				assert_int(mini(picture.get_width(), picture.get_height())).override_failure_message(id + ": kleiner als 256").is_greater_equal(256)
				assert_bool(picture.get_image().has_mipmaps()).override_failure_message(
					id + ": mipmaps/generate=true fehlt in der .import-Datei").is_true()


func after_test() -> void:
	Pseudo.speak("de")


## Jedes Zeitalter ab dem zweiten sagt auf seinem Banner in drei Zeilen, was jetzt geht. Jede passt aufs Tuch.
func test_every_new_age_brings_three_news(language: String, _test_parameters := [["de"], ["en"]]) -> void:
	Pseudo.speak(language)
	var ages: Array = GameData.load_json(GameData.AGES_PATH).values()
	for age: Dictionary in ages.slice(1):
		assert_int(age["news"].size()).is_equal(3)
		for entry: Dictionary in age["news"]:
			assert_object(ItemSlot.icon_of(entry)).override_failure_message("Bild fehlt: " + entry["icon"]).is_not_null()
			var line: HBoxContainer = auto_free(AgeBanner.news_line(entry))
			line.theme = WindowFrame.look()
			add_child(line)
			assert_float(line.get_combined_minimum_size().x).override_failure_message("„%s“ ist zu breit" % entry["text"]) \
				.is_less_equal(AgeBanner.TEXT.size.x)


func test_every_tech_class_node_and_age_has_a_picture() -> void:
	var trees: Dictionary = {"Forschung": GameData.load_json(GameData.TECHS_PATH)}
	var classes: Dictionary = GameData.load_json(GameData.CLASSES_PATH)["classes"]
	for class_id: String in classes:
		trees[class_id] = classes[class_id]["tree"]
	for tree: String in trees:
		for id: String in trees[tree]:
			assert_object(ResearchTree.picture_of(trees[tree][id], trees[tree])).override_failure_message(
				"%s, '%s': \"icon\" fehlt oder das Bild in assets/ (eine Fähigkeit und was sie verbessert, bekommen es von selbst)" % [tree, id]).is_not_null()
	var ages: Dictionary = GameData.load_json(GameData.AGES_PATH)
	for age_id: String in ages:
		assert_object(ItemSlot.icon_of(ages[age_id])).override_failure_message("Zeitalter '%s': \"icon\" fehlt" % age_id).is_not_null()


## Zwei Kästchen mit demselben Bild hält man für dasselbe: im Klassenbaum wie in der Rezeptliste (Glas gibt es aus Sand und aus Feuerstein).
func test_no_picture_twice_in_a_class_tree_or_the_recipes() -> void:
	var lists: Dictionary = {"Rezepte": GameData.load_json(GameData.RECIPES_PATH).values().map(func(recipe: Dictionary) -> Texture2D:
		return ItemSlot.icon_of(recipe if recipe.has("icon") else _items[recipe["result"]["item"]]))}
	var classes: Dictionary = GameData.load_json(GameData.CLASSES_PATH)["classes"]
	for class_id: String in classes:
		var tree: Dictionary = classes[class_id]["tree"]
		lists[class_id] = tree.values().map(func(node: Dictionary) -> Texture2D: return ResearchTree.picture_of(node, tree))
	for list: String in lists:
		for picture: Texture2D in lists[list]:
			assert_object(picture).override_failure_message(list + ": ein Bild fehlt in assets/").is_not_null()
			if picture != null:
				assert_int(lists[list].count(picture)).override_failure_message("%s: %s kommt mehrmals vor" % [list, picture.resource_path]).is_equal(1)


func test_pictures_are_large_and_stay_calm_when_small() -> void:
	for file: String in ResourceLoader.list_directory("res://assets/ui/"):  # dreifach fein gemalt, auf kleinen Bildschirmen dreimal kleiner gezeigt
		var part := load("res://assets/ui/" + file) as Texture2D
		assert_bool(part == null or part.get_image().has_mipmaps()).override_failure_message(file + ": mipmaps/generate=true fehlt in der .import-Datei").is_true()
	for dir_path: String in [ItemSlot.ICON_DIR + "items/", AbilitySlot.ICON_DIR]:
		for file: String in ResourceLoader.list_directory(dir_path):
			var picture := load(dir_path + file) as Texture2D
			assert_int(mini(picture.get_width(), picture.get_height())).override_failure_message(file + ": kleiner als 128").is_greater_equal(128)
			assert_bool(picture.get_image().has_mipmaps()).override_failure_message(
				file + ": mipmaps/generate=true fehlt in der .import-Datei").is_true()


func test_world_blocks_exist() -> void:
	for block_id: String in WORLD_BLOCKS:
		assert_bool(_blocks.has(block_id)).override_failure_message("Block '%s' fehlt in blocks.json" % block_id).is_true()


func test_tree_blocks_are_plants() -> void:
	# Dorfbewohner suchen Boden unter Bäumen; Stamm und Laub dürfen nicht als Boden zählen.
	var kinds: Array = GameData.load_json(GameData.WORLD_PATH)["land"]["tree_kinds"].values()
	for block_id: String in ["log", "leaves"] + kinds.map(func(kind: Dictionary) -> String: return kind["leaves"]):
		assert_bool(bool(_blocks[block_id].get("plant", false))).override_failure_message("%s ohne plant" % block_id).is_true()
		for unit: Dictionary in GameData.load_json(GameData.UNITS_PATH).values():
			if unit.get("jobs", {}).has("wood"):
				assert_array(unit["jobs"]["wood"]["blocks"]).override_failure_message("%s räumt kein %s weg" % [unit["name"], block_id]).contains([block_id])
	assert_bool(bool(_blocks["grass"].get("plant", false))).is_false()


func test_colors_are_valid() -> void:
	for data: Dictionary in _blocks.values() + _items.values():
		assert_bool(Color.html_is_valid(String(data.get("color", "")))).override_failure_message(
			"Ungültige Farbe bei '%s'" % data.get("name", "?")).is_true()


func test_map_camera_values() -> void:
	var cam: Dictionary = GameData.load_json(GameData.SETTINGS_PATH).get("map_camera", {})
	for key: String in ["pitch", "pan_speed", "rotate_speed", "zoom_min", "zoom_max", "zoom_step", "zoom_start"]:
		assert_bool(cam.has(key)).override_failure_message("map_camera.%s fehlt in settings.json" % key).is_true()
	assert_float(float(cam["pitch"])).is_between(10.0, 89.0)
	assert_float(float(cam["zoom_min"])).is_less(float(cam["zoom_max"]))
	assert_float(float(cam["zoom_start"])).is_between(float(cam["zoom_min"]), float(cam["zoom_max"]))
	assert_float(float(cam["pan_speed"])).is_greater(0.0)


func test_input_actions_exist() -> void:
	# Jede Eingabe läuft über eine Input-Action (CLAUDE.md); fehlt eine, reagiert die Taste stumm nicht.
	for action: String in ["map_view", "map_rotate_left", "map_rotate_right", "map_zoom_in", "map_zoom_out",
			"map_select", "map_command", "follow", "research", "interact", "magic", "attack_target", "release_units", "store_group", "rotate_building", "class_tree", "ability_1", "ability_2", "ability_3"]:
		assert_bool(InputMap.has_action(action)).override_failure_message("Input-Action '%s' fehlt" % action).is_true()


## Beim Spielen prüft Godot das nicht, erst beim Einlesen lehnt es den Shader ab.
func test_global_shader_values_have_the_type_from_the_project() -> void:
	var line := RegEx.create_from_string("(?m)^\\s*global\\s+uniform\\s+(\\w+)\\s+(\\w+)")
	var found: int = 0
	for file: String in _shaders():
		for value: RegExMatch in line.search_all(FileAccess.get_file_as_string(file)):
			var type: String = ProjectSettings.get_setting("shader_globals/" + value.get_string(2), {}).get("type", "fehlt")
			assert_str("vec4" if type == "color" else type).override_failure_message("%s: '%s' ist dort %s, in project.godot %s („color“ gilt als vec4)" \
				% [file, value.get_string(2), value.get_string(1), type]).is_equal(value.get_string(1))
			found += 1
	assert_int(found).is_greater(10)


## Heißt ein Wert des Shaders wie eine Variable in einer eingebundenen Datei, verwechselt Godot die beiden. Das meldet weder das Einlesen noch ein
## Lauf ohne Bild: Erst die Grafikkarte lehnt ihn ab, und was er zeichnen soll, fehlt einfach. Bilder (sampler2D) dürfen gleich heißen.
func test_shader_values_share_no_name_with_an_included_variable() -> void:
	var own := RegEx.create_from_string("(?m)^\\s*(?:instance\\s+)?uniform\\s+(?!sampler)\\w+\\s+(\\w+)")
	var variable := RegEx.create_from_string("\\b(?:float|int|bool|vec[234]|mat[34])\\s+(\\w+)\\s*[=;,)]")
	var include := RegEx.create_from_string("(?m)^#include \"(.+)\"")
	var found: int = 0
	for file: String in _shaders():
		var text: String = FileAccess.get_file_as_string(file)
		var taken: Array = []
		for part: RegExMatch in include.search_all(text):
			taken.append_array(variable.search_all(FileAccess.get_file_as_string(part.get_string(1))).map(func(name: RegExMatch) -> String: return name.get_string(1)))
			found += 1
		for value: RegExMatch in own.search_all(text):
			assert_bool(value.get_string(1) in taken).override_failure_message("%s: '%s' heißt auch in einer eingebundenen Datei eine Variable" % [file, value.get_string(1)]).is_false()
	assert_int(found).is_greater(10)


func _shaders() -> Array[String]:
	var folders: Array[String] = ["res://assets"]
	var files: Array[String] = []
	while not folders.is_empty():
		var folder: String = folders.pop_back()
		for inner: String in DirAccess.get_directories_at(folder):
			folders.append(folder.path_join(inner))
		for file: String in DirAccess.get_files_at(folder):
			if file.get_extension() in ["gdshader", "gdshaderinc"]:
				files.append(folder.path_join(file))
	return files


func test_job_blocks_are_known_and_unique() -> void:
	var seen: Dictionary = {}
	for unit: Dictionary in GameData.load_json(GameData.UNITS_PATH).values():
		var owner: Dictionary = {}
		for job_id: String in unit.get("jobs", {}):
			for block: String in unit["jobs"][job_id].get("blocks", []):
				assert_bool(_blocks.has(block)).override_failure_message("Aufgabe '%s': Block '%s' fehlt" % [job_id, block]).is_true()
				assert_bool(owner.has(block)).override_failure_message("Block '%s' gehört zu zwei Aufgaben" % block).is_false()
				owner[block] = job_id
		seen.merge(owner)
	assert_bool(seen.is_empty()).is_false()


func test_build_times() -> void:
	for data: Dictionary in GameData.load_json(GameData.BUILDINGS_PATH).values():
		if data.has("build_time"):
			assert_float(float(data["build_time"])).override_failure_message("build_time bei %s" % data.get("name", "?")).is_greater_equal(0.0)


func test_buildings_have_size_and_color() -> void:
	# Jedes Gebäude erscheint als Kachel auf dem Bau-Brett und muss sich bauen lassen.
	for building_id: String in GameData.load_json(GameData.BUILDINGS_PATH):
		var data: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)[building_id]
		var size: Array = data.get("size", [])
		assert_int(size.size()).override_failure_message("%s: size braucht 3 Zahlen" % building_id).is_equal(3)
		for n: Variant in size:
			assert_int(int(n)).override_failure_message("%s: size muss > 0 sein" % building_id).is_greater(0)
		assert_int(int(data.get("limit", 1))).override_failure_message("%s: limit muss > 0 sein" % building_id).is_greater(0)
		assert_bool(Color.html_is_valid(String(data.get("color", "")))).override_failure_message("%s: Farbe" % building_id).is_true()


func test_player_values() -> void:
	var player: Dictionary = GameData.load_json(GameData.PLAYER_PATH)
	assert_int(int(player.get("hotbar_slots", 0))).is_between(1, 9)  # Tasten 1–9
	assert_int(int(player.get("inventory_slots", -1))).is_greater_equal(0)
	assert_float(float(player.get("mining_speed", 0.0))).is_greater(0.0)
	for key: String in ["health", "damage", "attack_cooldown", "attack_reach", "health_regen_delay", "respawn_protection"]:
		assert_float(float(player.get(key, 0.0))).is_greater(0.0)
	assert_float(float(player.get("health_regen", -1.0))).is_greater_equal(0.0)
	assert_float(float(player.get("attack_min_strength", -1.0))).is_between(0.0, 1.0)
	assert_float(float(player.get("no_harvest_speed", 0.0))).is_between(0.01, 1.0)
	assert_float(float(player["attack_reach"])).is_less_equal(float(player["reach"]))  # der Zielstrahl reicht nur so weit
	for building: Dictionary in GameData.load_json(GameData.BUILDINGS_PATH).values():
		assert_float(float(building.get("health", 0.0))).is_greater(0.0)
	for unit: Dictionary in GameData.load_json(GameData.UNITS_PATH).values():
		assert_float(float(unit.get("health", 0.0))).is_greater(0.0)


## Kein Soldat steht mit leeren Händen da: Wer Schaden macht, hält eine Waffe.
func test_every_fighter_holds_a_weapon() -> void:
	var units: Dictionary = GameData.load_json(GameData.UNITS_PATH)
	for unit_id: String in units:
		if float(units[unit_id].get("damage", 0.0)) > 0.0:
			assert_bool(ResourceLoader.exists(Models.WEAPON_DIR + String(units[unit_id].get("weapon", "")) + ".glb")).override_failure_message(
				"'%s' macht Schaden, hält aber nichts in der Hand (\"weapon\")" % unit_id).is_true()


## Kein Sieg nach zwei Minuten: Mit bloßen Händen dauert ein Lager über eine Viertelstunde, mit acht Schwertkämpfern 30 Sekunden bis 3 Minuten.
func test_storehouse_outlasts_a_rush() -> void:
	var life: float = GameData.load_json(GameData.BUILDINGS_PATH)["storehouse"]["health"]
	var player: Dictionary = GameData.load_json(GameData.PLAYER_PATH)
	var soldier: Dictionary = GameData.load_json(GameData.UNITS_PATH)["swordsman"]
	assert_float(life * player["attack_cooldown"] / player["damage"]).is_greater(900.0)
	assert_float(life * soldier["attack_cooldown"] / (8.0 * soldier["damage"])).is_between(30.0, 180.0)


## Ohne "worth" zählt für die Erfahrung das volle Leben: Eine zerstörte Burg brächte zweieinhalbmal so viel wie das Große Portal.
func test_no_building_is_worth_more_than_the_great_portal() -> void:
	var buildings: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)
	for id: String in buildings:
		assert_float(float(buildings[id].get("worth", buildings[id]["health"]))).override_failure_message(id) \
			.is_less_equal(float(buildings["great_portal"]["worth"]))


## Beim Zeigen auf den Bauknopf steht, was das Gebäude bringt: in jedem Modus, ohne vergessene Platzhalter und ohne „0“.
func test_every_building_says_what_it_brings() -> void:
	for mode_id: String in GameData.load_json(GameData.MODES_PATH):
		var buildings: Dictionary = GameData.load_game(GameData.BUILDINGS_PATH, mode_id)
		for building_id: String in buildings:
			var text: String = Hud.about_text(buildings[building_id], _items)
			assert_bool(text.is_empty() or text.contains("{") or text.contains(" 0 ")).override_failure_message(
				"'%s' (%s): \"description\" fehlt oder ist unvollständig: '%s'" % [building_id, mode_id, text]).is_false()


func test_buildings_reference_known_things() -> void:
	var buildings: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)
	var units: Dictionary = GameData.load_json(GameData.UNITS_PATH)
	assert_bool(buildings.has(BuildMode.DEFAULT_ID)).is_true()
	for building_id: String in buildings:
		var data: Dictionary = buildings[building_id]
		for item_id: String in data.get("cost", {}):
			assert_bool(_items.has(item_id)).override_failure_message("Gebäude '%s' kostet unbekanntes '%s'" % [building_id, item_id]).is_true()
		var recipe: Dictionary = data.get("recipe", {})
		for item_id: String in recipe.get("input", {}).keys() + recipe.get("output", {}).keys():
			assert_bool(_items.has(item_id)).override_failure_message("Rezept von '%s' nennt unbekanntes '%s'" % [building_id, item_id]).is_true()
		var foundation: String = data.get("foundation", "")
		if not foundation.is_empty():
			assert_bool(_blocks.has(foundation)).override_failure_message("Fundament '%s' fehlt in blocks.json" % foundation).is_true()
		for spawn: Dictionary in data.get("spawns", []):
			var unit: Dictionary = units.get(spawn.get("unit", ""), {})
			assert_bool(unit.is_empty()).override_failure_message("Einheit '%s' fehlt in units.json" % spawn.get("unit", "")).is_false()
			assert_bool(unit.get("jobs", {}).has(spawn.get("job", ""))) \
				.override_failure_message("Aufgabe '%s' fehlt bei Einheit '%s'" % [spawn.get("job", ""), spawn.get("unit", "")]).is_true()


## Einheiten zum Ausbilden, Sammler wie Soldaten: Gebäude mit "opens": "training", bekannte Kosten und Forschung. Soldaten haben
## vollständige Kampfwerte.
func test_trained_units() -> void:
	var buildings: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)
	var techs: Dictionary = GameData.load_json(GameData.TECHS_PATH)
	var units: Dictionary = GameData.load_json(GameData.UNITS_PATH)
	for building_id: String in buildings:
		if String(buildings[building_id].get("opens", "")) == "training":
			assert_array(TrainWindow.units_at(building_id, units)).override_failure_message("In '%s' wird niemand ausgebildet" % building_id).is_not_empty()
		if buildings[building_id].has("ranged"):  # Turm
			for key: String in ["damage", "attack_range", "attack_cooldown", "projectile_speed", "hit_radius"]:
				assert_float(float(buildings[building_id].merged(buildings[building_id]["ranged"]).get(key, 0.0))).override_failure_message("'%s': '%s' fehlt" % [building_id, key]).is_greater(0.0)
			assert_float(float(buildings[building_id].get("min_range", 0.0))).override_failure_message("'%s' ist jeder zu nah" % building_id).is_less(float(buildings[building_id]["attack_range"]))
	var soldiers: int = 0
	for unit_id: String in units:
		var unit: Dictionary = units[unit_id]
		if bool(unit.get("leader", false)):  # den Anführer bildet niemand aus
			continue
		assert_str(String(buildings.get(unit.get("trained_in", ""), {}).get("opens", ""))).override_failure_message("'%s': Gebäude zum Ausbilden fehlt" % unit_id).is_equal("training")
		assert_dict(unit.get("cost", {})).override_failure_message("'%s' kostet nichts" % unit_id).is_not_empty()
		for item_id: String in unit.get("cost", {}):
			assert_bool(_items.has(item_id)).override_failure_message("'%s' kostet unbekanntes '%s'" % [unit_id, item_id]).is_true()
		if unit.has("requires_tech"):
			assert_bool(techs.has(unit["requires_tech"])).override_failure_message("'%s' braucht unbekannte Forschung" % unit_id).is_true()
		assert_float(float(unit.get("train_time", 0.0))).override_failure_message("'%s': 'train_time' fehlt" % unit_id).is_greater(0.0)
		if float(unit.get("damage", 0.0)) <= 0.0:
			continue
		soldiers += 1
		for key: String in ["attack_range", "attack_cooldown", "sight", "speed", "mining_speed"]:
			assert_float(float(unit.get(key, 0.0))).override_failure_message("'%s': '%s' fehlt" % [unit_id, key]).is_greater(0.0)
		assert_bool(unit.has("jobs")).is_false()  # Soldaten arbeiten nicht
		if unit.has("ranged"):  # Fernkämpfer: Geschoss-Tempo und Trefferbreite
			assert_float(float(unit["ranged"].get("projectile_speed", 0.0))).is_greater(0.0)
			assert_float(float(unit["ranged"].get("hit_radius", 0.0))).is_greater(0.0)
			assert_float(float(unit["sight"])).override_failure_message("'%s' sieht nicht so weit, wie er schießt" % unit_id).is_greater_equal(float(unit["attack_range"]))
			assert_float(float(unit.get("min_range", 0.0))).override_failure_message("'%s' ist jeder zu nah" % unit_id).is_less(float(unit["attack_range"]))
	assert_int(soldiers).is_greater_equal(3)
	assert_float(float(GameData.load_json(GameData.PLAYER_PATH).get("order_reach", 0.0))).is_greater(0.0)


func test_research_data_references() -> void:
	var techs: Dictionary = GameData.load_json(GameData.TECHS_PATH)
	var ages: Dictionary = GameData.load_json(GameData.AGES_PATH)
	var buildings: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)
	for tech_id: String in techs:
		var tech: Dictionary = techs[tech_id]
		assert_str(String(tech.get("name", ""))).override_failure_message("Forschung '%s' ohne Name" % tech_id).is_not_empty()
		assert_float(float(tech.get("points", -1))).override_failure_message("Forschung '%s': points fehlt" % tech_id).is_greater_equal(0.0)
		for required: String in tech.get("requires", []):
			assert_bool(techs.has(required)).override_failure_message("'%s' braucht unbekannte Forschung '%s'" % [tech_id, required]).is_true()
			assert_int(int(techs.get(required, {}).get("age", 1))).override_failure_message(
				"'%s' braucht '%s' aus einem späteren Zeitalter" % [tech_id, required]).is_less_equal(int(tech.get("age", 1)))
		for item_id: String in tech.get("cost", {}):
			assert_bool(_items.has(item_id)).override_failure_message("Forschung '%s' kostet unbekanntes '%s'" % [tech_id, item_id]).is_true()
		for effect: Dictionary in tech.get("effects", []):
			assert_bool(Research.STATS.has(effect.get("stat", ""))).override_failure_message("Unbekannter Wert '%s' in '%s'" % [effect.get("stat", ""), tech_id]).is_true()
			assert_bool(effect.get("op", "") in ["add", "mul"]).override_failure_message("op muss add oder mul sein ('%s')" % tech_id).is_true()
	var numbers: Array[int] = []
	for age_id: String in ages:
		var age: Dictionary = ages[age_id]
		numbers.append(int(age.get("number", 0)))
		for required: String in age.get("required_techs", []):
			assert_bool(techs.has(required)).override_failure_message("Zeitalter '%s' braucht unbekannte Forschung '%s'" % [age_id, required]).is_true()
		for item_id: String in age.get("advance_cost", {}):
			assert_bool(_items.has(item_id)).override_failure_message("Aufstieg '%s' kostet unbekanntes '%s'" % [age_id, item_id]).is_true()
	numbers.sort()
	for i: int in numbers.size():
		assert_int(numbers[i]).override_failure_message("Zeitalter-Nummern müssen 1, 2, 3 … ohne Lücke sein").is_equal(i + 1)
	for tech_id: String in techs:  # kein Kreis: eine Forschung darf nicht (über Umwege) sich selbst brauchen
		var todo: Array = techs[tech_id].get("requires", []).duplicate()
		var seen: Dictionary = {}
		while not todo.is_empty():
			var required: String = todo.pop_back()
			assert_str(required).override_failure_message("Forschung '%s' braucht über Umwege sich selbst" % tech_id).is_not_equal(tech_id)
			if required != tech_id and not seen.has(required):
				seen[required] = true
				todo.append_array(techs.get(required, {}).get("requires", []))
	for block_id: String in _blocks:
		var tool: String = String(_blocks[block_id].get("required_tool", "none"))
		assert_bool(tool == "none" or techs.has(tool)).override_failure_message("Block '%s': required_tool '%s' ist keine Forschung" % [block_id, tool]).is_true()
	for building_id: String in buildings:
		var tech_id: String = String(buildings[building_id].get("requires_tech", ""))
		assert_bool(tech_id.is_empty() or techs.has(tech_id)).override_failure_message("Gebäude '%s' braucht unbekannte Forschung '%s'" % [building_id, tech_id]).is_true()


## Klassen der Figur: Modell, Gegenstände, bekannte Werte; Verbesserungen dürfen nur Zahlen ändern, die ihre Fähigkeit hat.
## Zahlen, ohne die eine Fähigkeit dieser Art nichts bewirkt (siehe Abilities).
const ABILITY_NUMBERS: Dictionary = {
	"circle": ["radius"],
	"shot": ["damage", "range", "projectile_speed"],
	"blast": ["damage", "radius", "crater"],
	"leap": ["distance"],
	"rain": ["damage", "radius", "seconds", "range"],
}


func test_classes_reference_known_things() -> void:
	var sounds: Dictionary = GameData.load_json(GameData.SOUNDS_PATH)
	var config: Dictionary = GameData.load_json(GameData.CLASSES_PATH)
	for i: int in range(1, config["levels"].size()):
		assert_float(config["levels"][i]).override_failure_message("Stufen müssen steigen").is_greater(config["levels"][i - 1])
	for item_id: String in config["respec_cost"]:
		assert_bool(_items.has(item_id)).override_failure_message("Umlernen kostet unbekanntes '%s'" % item_id).is_true()
	assert_bool(config["classes"].is_empty()).is_false()
	for class_id: String in config["classes"]:
		var entry: Dictionary = config["classes"][class_id]
		var tree: Dictionary = entry["tree"]
		assert_bool(ResourceLoader.exists(Figure.MODEL_DIR + String(entry["model"]) + ".glb")).override_failure_message("'%s': Modell fehlt" % class_id).is_true()
		for item_id: String in entry.get("start_items", {}):
			assert_bool(_items.has(item_id)).override_failure_message("'%s' startet mit unbekanntem '%s'" % [class_id, item_id]).is_true()
		var stage: Dictionary = entry["stage"]
		for weapon: String in [entry.get("weapon", ""), stage.get("nocks", "")]:
			assert_bool(weapon.is_empty() or ResourceLoader.exists(Models.WEAPON_DIR + weapon + ".glb")).override_failure_message("'%s': '%s' fehlt" % [class_id, weapon]).is_true()
		assert_bool(Color.html_is_valid(String(stage["light"]))).is_true()
		assert_bool(not stage.has("shows") or tree[stage["shows"]].has("ability") and ResourceLoader.exists("res://assets/ui/stage_%s.png" % stage["shows"])).is_true()
		assert_bool(entry.has("weapon") or stage.has("shows")).override_failure_message("'%s' steht mit leeren Händen da" % class_id).is_true()
		var figure: Figure = auto_free(Figure.create(entry["model"], 1.8, Color.WHITE))
		for part: String in stage["pose"]:
			assert_object(figure.find_child(part, true, false)).override_failure_message("'%s': Teil '%s' gibt es nicht" % [class_id, part]).is_not_null()
		var hero := Hero.new(config, class_id, _items)
		var slots: Array = []
		var effects: Array = entry["effects"].duplicate()
		for id: String in tree:
			effects.append_array(tree[id].get("effects", []))
			for required: String in tree[id].get("requires", []):
				assert_bool(tree.has(required) and tree[required]["level"] < tree[id]["level"]).override_failure_message(
					"'%s' braucht '%s' aus einer früheren Stufe (sonst wird der Baum zu breit)" % [id, required]).is_true()
			assert_str(hero.description(id)).override_failure_message("'%s': in der Beschreibung fehlt eine Zahl" % id).not_contains("{").is_not_empty()
			var ability: Dictionary = tree[id].get("ability", {})
			assert_bool(ability.is_empty() != tree[id].get("effects", []).is_empty()).override_failure_message("'%s': Fähigkeit oder Verbesserung" % id).is_true()
			for number: RegExMatch in RegEx.create_from_string("\\d+(,\\d+)?").search_all(tree[id]["brief"]):  # sonst sagt die Kachel nach einer Änderung etwas anderes als der Satz
				assert_str(tree[id]["description"]).contains(number.get_string())
			assert_int(String(tree[id]["brief"]).length()).override_failure_message("'%s': \"brief\" fehlt" % id).is_greater(5)
			if not ability.is_empty():
				slots.append(int(ability["slot"]))
				assert_bool(Color.html_is_valid(String(ability["color"]))).is_true()
				for key: String in ["sound", "hit_sound"]:
					assert_bool(not ability.has(key) or sounds.has(ability[key])).override_failure_message("'%s': unbekannter Ton" % id).is_true()
				for key: String in ABILITY_NUMBERS.get(ability["kind"], ["kind"]):
					assert_bool(ability.get(key) is float).override_failure_message("'%s': Zahl '%s' fehlt oder Art unbekannt" % [id, key]).is_true()
				assert_float(ability["energy"]).is_between(1.0, config["energy"])
				assert_float(ability["cooldown"]).is_greater(0.0)
				effects.append_array(ability.get("own", []) + ability.get("foes", []))
		slots.sort()
		assert_array(slots).override_failure_message("'%s': je Taste genau eine Fähigkeit" % class_id).is_equal([1, 2, 3])
		for effect: Dictionary in effects + config["per_level"]:
			var parts: PackedStringArray = String(effect["stat"]).split(".")
			var known: bool = tree.get(parts[0], {}).get("ability", {}).get(parts[1]) is float if parts.size() == 2 \
				else effect["stat"] in Research.STATS + Hero.HERO_STATS
			assert_bool(known).override_failure_message("'%s': unbekannter Wert '%s'" % [class_id, effect["stat"]]).is_true()
			assert_bool(effect["op"] in ["add", "mul"]).is_true()


func test_milestones_reference_known_things() -> void:
	var known: Dictionary = {
		"item": _items,
		"building": GameData.load_json(GameData.BUILDINGS_PATH),
		"age": GameData.load_json(GameData.AGES_PATH),
		"enchant": GameData.load_json(GameData.ENCHANTMENTS_PATH),
		"unit": GameData.load_json(GameData.UNITS_PATH),
		"craft": _items,
		"people": {}, "block": {}, "enemy": {}, "raid": {}, "leader": {}, "portal": {},
		"find": GameData.load_json(GameData.WORLD_PATH)["finds"],
	}
	var milestones: Dictionary = GameData.load_json(GameData.MILESTONES_PATH)
	assert_bool(milestones.is_empty()).is_false()
	for milestone_id: String in milestones:
		var trigger: Dictionary = milestones[milestone_id].get("trigger", {})
		var type: String = trigger.get("type", "")
		assert_bool(known.has(type)).override_failure_message("Meilenstein '%s': unbekannte Art '%s'" % [milestone_id, type]).is_true()
		assert_bool(not trigger.has("id") or known.get(type, {}).has(trigger.get("id", ""))).override_failure_message(  # ohne id: jedes
			"Meilenstein '%s': '%s' gibt es nicht" % [milestone_id, trigger.get("id", "")]).is_true()
		assert_int(int(milestones[milestone_id].get("points", 0))).is_greater(0)
		assert_bool(String(milestones[milestone_id].get("description", "")).ends_with(".")).override_failure_message("Meilenstein '%s' ohne Beschreibung" % milestone_id).is_true()
		assert_array(["Dorf", "Rohstoffe", "Kampf und Magie"]).override_failure_message("Meilenstein '%s': unbekannte Gruppe" % milestone_id).contains([milestones[milestone_id].get("group", "")])
		assert_int(milestones.values().filter(func(other: Dictionary) -> bool: return other["group"] == milestones[milestone_id]["group"]).size()).override_failure_message(
			"Mehr als zehn Ziele passen in kein Regal (GoalsWindow)").is_less_equal(10)
		assert_object(ItemSlot.icon_of(milestones[milestone_id])).override_failure_message("Meilenstein '%s': \"icon\" fehlt oder das Bild in assets/" % milestone_id).is_not_null()
		assert_int(milestones.values().filter(func(other: Dictionary) -> bool: return other["icon"] == milestones[milestone_id]["icon"]).size()).override_failure_message(
			"Meilenstein '%s': Dasselbe Bild hat schon ein anderer" % milestone_id).is_equal(1)
	# Punkte kommen aus Zeit und Taten, nicht aus Abraum: Von Stein kommen über hundert Stück je Minute, da bliebe nie etwas knapp.
	assert_array(_items.keys().filter(func(item_id: String) -> bool: return float(_items[item_id].get("research_value", 0.0)) != 0.0)) \
		.is_equal(["bronze", "iron", "crystal"])


## Jedes Zeitalter bringt genug zu erforschen (ohne die Seite „Magie“), zu bauen und auszubilden. Den Anführer bildet niemand aus.
func test_every_age_is_full() -> void:
	var least: Dictionary = {GameData.TECHS_PATH: 5, GameData.BUILDINGS_PATH: 3, GameData.UNITS_PATH: 2}
	for path: String in least:
		for age_id: String in GameData.load_json(GameData.AGES_PATH):
			var age: int = int(GameData.load_json(GameData.AGES_PATH)[age_id]["number"])
			var new: Array = GameData.load_json(path).values().filter(func(entry: Dictionary) -> bool:
				return int(entry.get("age", 1)) == age and entry.get("category", "") != "magic" and not entry.has("leader"))
			assert_int(new.size()).override_failure_message("%s: zu wenig Neues in Zeitalter „%s“" % [path, age_id]).is_greater_equal(least[path])


## Der Markt verkauft Stein schneller, als die Sammler ihn bringen. Was er liegen lässt, muss für alles reichen, was Stein kostet: Sonst käme mit einem
## Markt nie jemand in die nächste Zeit.
func test_the_market_leaves_enough_stone_for_every_price() -> void:
	var buildings: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)
	var keep: int = int(buildings["market"]["recipe"]["keep"]["stone"])
	for path: String in [GameData.BUILDINGS_PATH, GameData.TECHS_PATH, GameData.AGES_PATH]:
		var entries: Dictionary = GameData.load_json(path)
		for id: String in entries:
			var price: Dictionary = entries[id].get("advance_cost", entries[id].get("cost", {}))
			assert_int(int(price.get("stone", 0))).override_failure_message("'%s' kostet mehr Stein, als der Markt liegen lässt" % id).is_less_equal(keep)


## „Eins von beiden“: immer genau zwei aus demselben Zeitalter, die im Baum direkt untereinander stehen. Nur dort passt das Schild „oder“ hin.
func test_choices_are_pairs_next_to_each_other() -> void:
	var techs: Dictionary = GameData.load_json(GameData.TECHS_PATH)
	var cells: Dictionary[String, Vector3i] = ResearchTree.layout(techs, ResearchTree.ages_of(techs))
	var research := Research.new(techs, {}, {})
	var sides: Array = techs.keys().filter(func(id: String) -> bool: return techs[id].has("choice"))
	assert_array(sides).is_not_empty()
	for id: String in sides:
		var rivals: Array = research.rivals(id)
		assert_int(rivals.size()).override_failure_message("'%s': eine Wahl hat genau zwei Seiten" % id).is_equal(1)
		assert_vector((cells[id] - cells[rivals[0]]).abs()).override_failure_message("'%s' und '%s' stehen nicht untereinander" % [id, rivals[0]]) \
			.is_equal(Vector3i(0, 1, 0))
	for age: Dictionary in GameData.load_json(GameData.AGES_PATH).values():
		for needed: String in age.get("required_techs", []):
			assert_bool(needed in sides).override_failure_message("Wer nicht '%s' wählt, steigt nie auf" % needed).is_false()


## Erz, das ein Dorfbewohner abbauen soll, muss so flach liegen, dass seine Treppe hinkommt.
func test_ores_in_jobs_are_reachable() -> void:
	var reach: int = Villager.QUARRY_MAX_STEPS - WorldGenerator.DIRT_DEPTH - 1  # Stufen minus Gras und Erde
	for unit: Dictionary in GameData.load_json(GameData.UNITS_PATH).values():
		for job: Dictionary in unit.get("jobs", {}).values():
			for block_id: String in job.get("blocks", []):
				var ore: Dictionary = _blocks.get(block_id, {}).get("ore", {})
				if ore.is_empty() or block_id == "crystal_ore":  # danach graben nur freie Leute mit ihrer tieferen Treppe, die prüft test_work_data
					continue
				assert_int(int(ore.get("min_depth", 1))).override_failure_message("Erz '%s' liegt zu tief für die Treppe" % block_id).is_less_equal(reach)
				assert_int(int(ore.get("max_depth", 1))).is_greater_equal(int(ore.get("min_depth", 1)))


## Magie gibt es laut Konzept erst ab der Eisenzeit.
func test_magic_starts_in_iron_age() -> void:
	var techs: Dictionary = GameData.load_json(GameData.TECHS_PATH)
	for tech_id: String in techs:
		if String(techs[tech_id].get("category", "")) == "magic":
			assert_int(int(techs[tech_id].get("age", 1))).override_failure_message("Magie '%s' vor der Eisenzeit" % tech_id).is_greater_equal(3)


func test_equipment_and_building_windows() -> void:
	var buildings: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)
	for item_id: String in _items:
		var equipment: Dictionary = _items[item_id].get("equipment", {})
		if not equipment.is_empty():
			assert_bool(equipment.get("slot", "") in ["tool", "weapon", "armor"]).override_failure_message("'%s': unbekannte Art" % item_id).is_true()
			assert_int(int(_items[item_id].get("stack_size", 0))).override_failure_message("'%s' muss einzeln sein" % item_id).is_equal(1)
			assert_int(int(equipment.get("enchant_slots", -1))).is_greater_equal(0)
			for effect: Dictionary in equipment.get("effects", []):
				assert_bool(Research.STATS.has(effect.get("stat", ""))).override_failure_message("Unbekannter Wert in '%s'" % item_id).is_true()
				assert_bool(effect.get("op", "") in ["add", "mul"]).override_failure_message("op muss add oder mul sein ('%s')" % item_id).is_true()
	for building_id: String in buildings:
		var opens: String = buildings[building_id].get("opens", "")
		assert_bool(opens in ["", "crafting", "convert", "enchanting", "training", "stock", "portal"]).override_failure_message("Unbekanntes Fenster '%s' bei '%s'" % [opens, building_id]).is_true()
		var conversion: Dictionary = buildings[building_id].get("convert", {})
		assert_bool(opens != "convert" or not conversion.get("input", {}).is_empty()) \
			.override_failure_message("'%s' wandelt nichts um" % building_id).is_true()
		for item_id: String in conversion.get("input", {}).keys() + conversion.get("output", {}).keys():
			assert_bool(_items.has(item_id)).override_failure_message("'%s' wandelt unbekanntes '%s' um" % [building_id, item_id]).is_true()


func test_enchantments_reference_known_things() -> void:
	var enchantments: Dictionary = GameData.load_json(GameData.ENCHANTMENTS_PATH)
	var techs: Dictionary = GameData.load_json(GameData.TECHS_PATH)
	assert_bool(enchantments.is_empty()).is_false()
	for id: String in enchantments:
		var enchantment: Dictionary = enchantments[id]
		assert_bool(enchantment.get("applies_to", []).is_empty()).override_failure_message("'%s' passt zu nichts" % id).is_false()
		for kind: String in enchantment.get("applies_to", []):
			assert_bool(kind in ["tool", "weapon", "armor"]).override_failure_message("'%s': unbekannte Art '%s'" % [id, kind]).is_true()
		var levels: Array = enchantment.get("levels", [])
		assert_bool(levels.is_empty()).override_failure_message("'%s' hat keine Stufen" % id).is_false()
		for i: int in levels.size():
			var step: Dictionary = levels[i]
			assert_int(int(step.get("level", 0))).override_failure_message("'%s': Stufen nicht lückenlos" % id).is_equal(i + 1)
			assert_bool(techs.has(step.get("requires_tech", ""))).override_failure_message("'%s' braucht unbekannte Forschung" % id).is_true()
			assert_bool(step.get("cost", {}).is_empty()).override_failure_message("'%s' Stufe %d kostet nichts" % [id, i + 1]).is_false()
			for item_id: String in step.get("cost", {}):
				assert_bool(_items.has(item_id)).override_failure_message("'%s' kostet unbekanntes '%s'" % [id, item_id]).is_true()
			for effect: Dictionary in step.get("effects", []):
				assert_bool(Research.STATS.has(effect.get("stat", ""))).override_failure_message("Unbekannter Wert in '%s'" % id).is_true()
				assert_bool(effect.get("op", "") in ["add", "mul"]).override_failure_message("op muss add oder mul sein ('%s')" % id).is_true()


## Jeder Platz für eine Verzauberung lässt sich auch füllen: Eine höhere Stufe derselben braucht keinen zweiten.
func test_every_enchantment_place_can_be_filled() -> void:
	var enchantments: Dictionary = GameData.load_json(GameData.ENCHANTMENTS_PATH)
	for item_id: String in _items:
		var equipment: Dictionary = _items[item_id].get("equipment", {})
		var fitting: int = enchantments.values().filter(func(data: Dictionary) -> bool: return equipment.get("slot", "") in data["applies_to"]).size()
		assert_int(int(equipment.get("enchant_slots", 0))).override_failure_message("'%s' hat mehr Plätze, als es Verzauberungen dafür gibt" % item_id) \
			.is_less_equal(fitting)


## Jedes Volk hat Namen, Farbe, Begrüßung und einen Plan, der aufgeht. Geprüft wird, was im Spiel ankommt: sein Eintrag über dem Gemeinsamen.
func test_ai_data() -> void:
	var cloths: Dictionary[Color, String] = {Color.html(GameData.load_json(GameData.PLAYER_PATH)["cloth"]): "der Spieler",
		Color.html(GameData.load_json(GameData.WORLD_PATH)["guard"]["cloth"]): "die Räuber"}
	for id: String in GameData.load_json(GameData.AI_PATH)["nations"]:
		GameSession.nation = id
		var ai: Dictionary = GameData.load_game(GameData.AI_PATH)
		_check_ai(ai)
		assert_str(ai["hello"]).override_failure_message("'%s': die Begrüßung nennt den Namen nicht" % id).contains(ai["name"])
		var mine: Color = Color.html(ai["cloth"])
		assert_bool(mine.h < 0.17 and mine.s > 0.6 and mine.v > 0.7).override_failure_message("'%s': Feinde tragen eine leuchtend warme Farbe, Blau sind wir" % id).is_true()
		for other: Color in cloths:  # auf einen Blick muss man sehen, wer da kommt. Fremde Völker dürfen sich näher sein: In einem Spiel gibt es immer nur eins
			assert_float(absf(mine.r - other.r) + absf(mine.g - other.g) + absf(mine.b - other.b)) \
				.override_failure_message("'%s' sieht aus wie %s" % [id, cloths[other]]).is_greater(0.2 if cloths[other].begins_with("'") else 0.5)
		cloths[mine] = "'%s'" % id
	GameSession.nation = GameSession.DEFAULT_NATION


## Jedes Volk erkennt man am Umriss und nicht nur an der Farbe: Seine Leute, sein Anführer und die vier wichtigsten Häuser tragen ein Teil, das
## kein anderes Volk trägt, und es hat ein Fahnenzeichen.
func test_every_nation_has_a_shape_of_its_own() -> void:
	var known: Dictionary = GameData.load_json(GameData.UNITS_PATH)
	var nations: Dictionary = GameData.load_json(GameData.AI_PATH)["nations"]
	var owner_of: Dictionary[String, String] = {}
	for id: String in nations:
		var people: Dictionary = nations[id]["people"]
		var houses: Dictionary = nations[id]["houses"]
		assert_array(people.keys()).contains(["default", "leader"])
		assert_str(people["leader"]).override_failure_message("'%s': der Anführer trägt nichts Größeres" % id).is_not_equal(people["default"])
		assert_array(houses.keys()).contains(["storehouse", "hut", "barracks", "castle"])
		assert_array(people.keys().filter(func(unit: String) -> bool: return unit != "default" and not known.has(unit))).is_empty()
		var files: Array = [ItemSlot.ICON_DIR + nations[id]["icon"] + ".png"]
		files.append_array(people.values().map(func(part: String) -> String: return Figure.PART_DIR + part + ".glb"))
		files.append_array(houses.values().map(func(house: Dictionary) -> String: return Building.PART_DIR + house["part"] + ".glb"))
		for file: String in files:
			assert_bool(ResourceLoader.exists(file)).override_failure_message("'%s': %s fehlt" % [id, file]).is_true()
			assert_str(owner_of.get_or_add(file, id)).override_failure_message("%s gehört zwei Völkern" % file).is_equal(id)


func _check_ai(ai: Dictionary) -> void:
	var buildings: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)
	var settings: Dictionary = GameData.load_json(GameData.SETTINGS_PATH)
	var start: Dictionary = buildings.get(String(ai.get("start_building", "")), {})
	assert_bool(bool(start.get("dropoff", false))).is_true()  # ohne Lager könnten die Dorfbewohner nichts abliefern
	assert_array(start.get("spawns", [])).is_not_empty()  # ohne Dorfbewohner arbeitet niemand
	assert_bool(Color.html_is_valid(ai["cloth"])).is_true()
	assert_str(ai["name"]).is_not_empty()
	assert_float(float(ai.get("distance", 0.0))).is_greater(float(settings["village_view_distance"]))  # nicht im eigenen Dorf
	assert_int(int(settings["village_view_distance"])).is_between(32, int(settings["graphics"]["view_distance"]))
	# Der Plan darf nur nennen, was es gibt, und muss in dieser Reihenfolge machbar sein (Zeitalter, Forschung, Gebäude).
	var techs: Dictionary = GameData.load_json(GameData.TECHS_PATH)
	var units: Dictionary = GameData.load_json(GameData.UNITS_PATH)
	var age: int = 1
	var researched: Dictionary = {}
	var built: Dictionary = {String(ai["start_building"]): true}
	var plan: String = "Plan der %s: " % ai["name"]
	assert_array(ai.get("plan", [])).is_not_empty()
	for step: Dictionary in ai["plan"]:
		var what: Dictionary = {}
		if step.has("build"):
			what = buildings.get(step["build"], {})
			built[step["build"]] = true
			assert_int(int(step.get("count", 1))).override_failure_message(plan + "%s ist mehr, als ein Dorf haben darf" % str(step)) \
				.is_less_equal(int(what.get("limit", 999)))  # sonst läge der Preis dafür für immer beiseite
		elif step.has("train"):
			what = units.get(step["train"], {})
			assert_bool(built.has(String(what.get("trained_in", "")))).override_failure_message(plan + "Gebäude für '%s' fehlt davor" % step["train"]).is_true()
			assert_float(float(what.get("damage", 0.0))).is_greater(0.0)
		elif step.has("research"):
			what = techs.get(step["research"], {})
			for required: String in what.get("requires", []):
				assert_bool(researched.has(required)).override_failure_message(plan + "'%s' braucht vorher '%s'" % [step["research"], required]).is_true()
			for rival: String in Research.new(techs, {}, {}).rivals(step["research"]):  # seine Punkte lägen für immer beiseite
				assert_bool(researched.has(rival)).override_failure_message(plan + "'%s' geht nach '%s' nie mehr" % [step["research"], rival]).is_false()
			researched[step["research"]] = true
		elif step.has("advance"):
			assert_int(int(step["advance"])).is_equal(age + 1)
			for id: String in GameData.load_json(GameData.AGES_PATH):
				var next: Dictionary = GameData.load_json(GameData.AGES_PATH)[id]
				if int(next["number"]) == age + 1:
					for required: String in next.get("required_techs", []):
						assert_bool(researched.has(required)).override_failure_message(plan + "Aufstieg braucht vorher '%s'" % required).is_true()
			age += 1
			continue
		assert_dict(what).override_failure_message(plan + "unbekannter Schritt %s" % str(step)).is_not_empty()
		assert_int(int(what.get("age", 1))).override_failure_message(plan + "%s kommt vor seinem Zeitalter" % str(step)).is_less_equal(age)
		var tech: String = String(what.get("requires_tech", ""))
		assert_bool(tech.is_empty() or researched.has(tech)).override_failure_message(plan + "%s braucht vorher '%s'" % [str(step), tech]).is_true()
	var attack: Dictionary = ai.get("attack", {})
	for key: String in ["first_after", "size", "pause", "defend_radius"]:
		assert_float(float(attack.get(key, 0.0))).override_failure_message("%s, attack: '%s' fehlt" % [ai["name"], key]).is_greater(0.0)
	assert_int(int(attack.get("newest_from_age", 1))).override_failure_message(plan + "das Zeitalter aus 'newest_from_age' erreicht er nie").is_less_equal(age)
	assert_float(float(ai.get("think_seconds", 0.0))).is_greater(0.0)
	var leader: Dictionary = units.get(String(ai["leader"]["unit"]), {})
	assert_bool(bool(leader.get("leader", false))).is_true()  # sonst käme alle 30 Sekunden noch einer dazu
	assert_bool(leader["jobs"].has("wood")).is_true()  # ohne Sammler holt er selbst Holz
	for key: String in ["health", "worth", "damage", "attack_range", "attack_cooldown", "sight", "speed", "mining_speed", "carry_capacity"]:
		assert_float(float(leader.get(key, 0.0))).override_failure_message("Anführer: '%s' fehlt" % key).is_greater(0.0)
	assert_float(float(ai["leader"].get("return_seconds", 0.0))).is_greater(0.0)
	for item_id: String in ai.get("help_per_minute", {}):
		assert_bool(_items.has(item_id)).is_true()


## Welt: Baum-Dichte und Nachwachsen.
func test_world_data() -> void:
	var trees: Dictionary = GameData.load_json(GameData.WORLD_PATH).get("trees", {})
	assert_float(float(trees.get("chance", 0.0))).is_between(0.01, 1.0)
	for key: String in ["regrow_seconds", "grow_seconds", "village_clearance"]:
		assert_float(float(trees.get(key, 0.0))).override_failure_message("world.json: '%s' fehlt" % key).is_greater(0.0)


## Funde: Beute, Wachen und Landschaften muss es geben, sonst steht man vor einer leeren Kiste.
func test_finds_data() -> void:
	var world: Dictionary = GameData.load_json(GameData.WORLD_PATH)
	var units: Dictionary = GameData.load_json(GameData.UNITS_PATH)
	var lands: Array = world["land"]["lands"].map(func(land: Dictionary) -> String: return land["id"])
	var minute: float = 0.0
	assert_dict(world["finds"]).is_not_empty()
	for id: String in world["finds"]:
		var find: Dictionary = world["finds"][id]
		var name: String = "world.json, Fund '%s': " % id
		assert_str(find["name"]).is_not_empty()
		assert_str(find["text"]).is_not_empty()
		assert_float(find["minute"]).override_failure_message(name + "steht nicht der Zeit nach").is_greater(minute)
		minute = find["minute"]
		assert_float(find["distance"][0]).override_failure_message(name + "zu nah am Dorf").is_greater_equal(Finds.APART)
		assert_float(find["distance"][1]).is_greater(find["distance"][0])
		assert_array(find["lands"]).is_not_empty()
		for land: String in find["lands"]:
			assert_bool(land in lands).override_failure_message(name + "Landschaft '%s' gibt es nicht" % land).is_true()
		assert_dict(find["loot"]).is_not_empty()
		for item_id: String in find["loot"]:
			assert_bool(_items.has(item_id) and int(find["loot"][item_id]) > 0).override_failure_message(name + "Beute '%s'" % item_id).is_true()
		assert_bool(find.has("calm_text")).override_failure_message(name + "ohne Gegner fehlt der Text").is_equal(find.has("guards"))
		for unit_id: String in find.get("guards", {}):
			assert_bool(int(find["guards"][unit_id]) > 0 and float(units.get(unit_id, {}).get("damage", 0.0)) > 0.0) \
				.override_failure_message(name + "Wache '%s' kämpft nicht" % unit_id).is_true()
		var site: Dictionary = find.get("site", world["find_site"])
		assert_array(site.keys()).override_failure_message(name + "am Lager fehlt etwas").contains(["size", "model", "solid", "fire", "chest", "light"])
		assert_float(site["size"][0]).override_failure_message(name + "der Platz ist nicht quadratisch").is_equal(site["size"][2])
		var model: Node3D = auto_free(Building.build_model(site["model"]))
		assert_object(model).override_failure_message(name + "ein Teil des Modells fehlt").is_not_null()
		assert_object(model.find_child("lid", true, false)).override_failure_message(name + "die Kiste hat keinen Deckel").is_not_null()
	assert_float(world["guard"]["watch"]).is_between(1.0, Finds.APART)
	assert_bool(Color.html_is_valid(world["guard"]["cloth"])).is_true()
	var smoke: Array = world["find_smoke"]
	assert_array([smoke[0][0], smoke[-1][0]]).is_equal([0.0, 1.0])
	for i: int in smoke.size():
		assert_float(smoke[i][0]).is_greater(-1.0 if i == 0 else smoke[i - 1][0])
		for color: String in [smoke[i][1], smoke[i][2]]:
			assert_bool(Color.html_is_valid(color)).is_true()
			if i == 0 or i == smoke.size() - 1:
				assert_float(Color.html(color).a).override_failure_message("world.json: Rauch taucht plötzlich auf oder verschwindet plötzlich").is_equal(0.0)


## Regeln der freien Dorfbewohner: Alles Genannte muss es geben und von einem Dorfbewohner abbaubar sein.
func test_work_data() -> void:
	var work: Dictionary = GameData.load_json(GameData.WORK_PATH)
	var gatherable: Dictionary = {}
	for unit: Dictionary in GameData.load_json(GameData.UNITS_PATH).values():
		gatherable.merge(WorkPlanner.gatherable(unit.get("jobs", {}), _blocks, null))
	assert_dict(work.get("wanted_stock", {})).is_not_empty()
	for item_id: String in (work["wanted_stock"] as Dictionary).keys() + work.get("follow_veins_of", []) + work.get("dig_stairs_for", []):
		assert_bool(gatherable.has(item_id)).override_failure_message("work.json: '%s' kann kein Dorfbewohner holen" % item_id).is_true()
	for item_id: String in work.get("also_pick_up", []):
		assert_bool(_items.has(item_id)).override_failure_message("work.json: Gegenstand '%s' gibt es nicht" % item_id).is_true()
	for item_id: String in work.get("per_trip", {}):  # 0 hieße: alle suchen nur noch danach
		assert_bool(gatherable.has(item_id) and int(work["per_trip"][item_id]) > 0).override_failure_message("work.json: per_trip '%s'" % item_id).is_true()
	for item_id: String in work["wanted_stock"]:
		assert_int(int(work["wanted_stock"][item_id])).is_greater(0)
		var reachable: bool = gatherable[item_id] == "wood" or item_id in work.get("follow_veins_of", []) or item_id in work.get("dig_stairs_for", [])
		assert_bool(reachable).override_failure_message("work.json: für '%s' steht nicht da, wie man es findet" % item_id).is_true()
	var recipes: Array = GameData.load_json(GameData.BUILDINGS_PATH).values().map(func(entry: Dictionary) -> Dictionary: return entry.get("recipe", {"input": {}}))
	for item_id: String in work["made_into"]:  # sonst zählte etwas mit, das niemand daraus macht
		assert_bool(recipes.any(func(recipe: Dictionary) -> bool: return recipe["input"].has(item_id) and recipe["output"].has(work["made_into"][item_id]))) \
			.override_failure_message("work.json: made_into '%s'" % item_id).is_true()
	for item_id: String in work.get("tunnel_steps", {}):
		assert_array(work.get("dig_stairs_for", [])).override_failure_message("tunnel_steps: '%s' gräbt niemand mit einer Treppe" % item_id).contains([item_id])
	for item_id: String in work.get("dig_stairs_for", []):  # die Treppe muss bis zum Rohstoff reichen dürfen
		for block_id: String in WorkPlanner.blocks_dropping(item_id, _blocks):
			var deepest: int = int(_blocks[block_id].get("ore", {}).get("min_depth", 0))
			assert_int(WorldGenerator.DIRT_DEPTH + deepest + 1).override_failure_message("'%s' liegt tiefer als max_stair_steps" % block_id) \
				.is_less_equal(int(work.get("max_stair_steps", 0)))
	for key: String in ["search_radius", "search_depth", "builders_per_site", "flee_radius", "calm_seconds"]:
		assert_float(float(work.get(key, 0.0))).override_failure_message("work.json: '%s' fehlt" % key).is_greater(0.0)
	assert_float(work["night_reach"]).is_between(0.1, 1.0)
	var recovery: Dictionary = work["recovery"]
	assert_float(recovery["after"]).is_greater(0.0)
	assert_float(recovery["after"] + 10.0 / 25.0 / recovery["share_per_second"]) \
		.override_failure_message("Mit 15 von 25 Leben soll niemand länger als zwei Minuten verletzt sein").is_less_equal(120.0)


## Schwierigkeitsgrade: Sie ändern nur den Gegner. „Mittel“ ist ai.json, wie es dasteht (gilt auch für Spielstände von früher).
func test_difficulties_data() -> void:
	var difficulties: Dictionary = GameData.load_json(GameData.DIFFICULTIES_PATH)
	var modes: Dictionary = GameData.load_json(GameData.MODES_PATH)
	var buildings: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)
	assert_dict(difficulties[GameSession.DEFAULT_DIFFICULTY]["factors"]).is_empty()
	for id: String in difficulties:
		assert_str(String(difficulties[id].get("name", ""))).is_not_empty()
		for factor: String in difficulties[id]["factors"]:
			var files: Array = GameMode.RULES.filter(func(rule: Array) -> bool: return rule[0] == factor).map(func(rule: Array) -> String: return rule[1])
			assert_array(files).override_failure_message("'%s': Faktor '%s' gibt es nicht" % [id, factor]).is_not_empty()
			assert_bool(files.all(func(path: String) -> bool: return path == GameData.AI_PATH)).override_failure_message("'%s': '%s' ändert mehr als den Gegner" % [id, factor]).is_true()
			assert_float(float(difficulties[id]["factors"][factor])).is_greater(0.0)
		for mode_id: String in modes:
			var text: String = GameMode.difficulty_text(mode_id, id)
			assert_bool(text.is_empty() or text.contains("{")).override_failure_message("'%s': Text unvollständig: %s" % [id, text]).is_false()
		for nation: String in GameData.load_json(GameData.AI_PATH)["nations"]:
			GameSession.nation = nation
			var ai: Dictionary = GameData.load_game(GameData.AI_PATH, "normal", id)
			assert_int(roundi(ai["attack"]["growth"])).override_failure_message("'%s', %s: die Angriffe wachsen nicht" % [id, nation]).is_greater(0)
			# Bäume in nicht geladenem Gelände finden die Holzfäller nicht.
			assert_float(float(ai["tree_radius"]) + float(ai["build_radius"])).override_failure_message("'%s', %s: tree_radius reicht über das geladene Gelände" % [id, nation]) \
				.is_between(1.0, float(GameData.load_json(GameData.SETTINGS_PATH)["village_view_distance"]))
			# Alle Leute aus dem Plan müssen gleichzeitig Platz haben, sonst nehmen billige Schritte den teuren die letzten Plätze weg.
			var people: Dictionary = {}
			for step: Dictionary in ai["plan"]:
				var what: String = String(step.get("train", step.get("build", "")))
				var per_step: int = 1 if step.has("train") else (buildings.get(what, {}).get("spawns", []) as Array).size()
				assert_int(roundi(step.get("count", 1))).override_failure_message("'%s', %s: %s fällt weg" % [id, nation, str(step)]).is_greater(0)
				people[what] = maxi(int(people.get(what, 0)), roundi(step.get("count", 1)) * per_step)
			assert_int(people.values().reduce(func(a: int, b: int) -> int: return a + b, 0)).override_failure_message("'%s', %s: mehr Leute im Plan als unit_limit" % [id, nation]) \
				.is_less_equal(int(ai["unit_limit"]))
			# Von den Soldaten bleibt die Wache daheim. Bis zum Mittelalter müssen noch welche übrig sein, die angreifen: Auf „Leicht“ kam sonst einer allein.
			var soldiers: Dictionary = {}
			for step: Dictionary in ai["plan"]:
				if int(step.get("advance", 0)) == 4:
					break
				if step.has("train"):
					soldiers[step["train"]] = roundi(step.get("count", 1))
			assert_int(soldiers.values().reduce(func(a: int, b: int) -> int: return a + b, 0) - int(ai["attack"]["guard"])) \
				.override_failure_message("'%s', %s: die Wache ist zu groß für einen Angriff" % [id, nation]).is_greater_equal(2)
	GameSession.nation = GameSession.DEFAULT_NATION


## Spielmodi: Ziel und Faktoren müssen bekannt sein, sonst spielt man stumm den falschen Modus.
func test_modes_data() -> void:
	var modes: Dictionary = GameData.load_json(GameData.MODES_PATH)
	var ages: Dictionary = GameData.load_json(GameData.AGES_PATH)
	var factor_names: Array = GameMode.RULES.map(func(rule: Array) -> String: return rule[0])
	assert_bool(modes.has(GameSession.mode_id)).override_failure_message("modes.json: der Standard-Modus fehlt").is_true()
	for mode_id: String in modes:
		var mode: Dictionary = modes[mode_id]
		for key: String in ["name", "description", "goal_text"]:
			assert_str(String(mode.get(key, ""))).override_failure_message("Modus '%s': '%s' fehlt" % [mode_id, key]).is_not_empty()
		assert_bool(String(mode.get("goal", "")) in GameMode.GOALS).override_failure_message("Modus '%s': unbekanntes Ziel" % mode_id).is_true()
		if mode["goal"] != "none":  # schon beim Wählen muss man wissen, worum es geht
			assert_str(mode["description"]).contains("Gewonnen hast du, wenn ")
		if mode.has("nation"):
			assert_bool(GameData.load_json(GameData.AI_PATH)["nations"].has(mode["nation"])).override_failure_message("Modus '%s': unbekanntes Volk" % mode_id).is_true()
		if mode["goal"] == "age":
			assert_bool(ages.values().any(func(age: Dictionary) -> bool: return int(age["number"]) == int(mode.get("goal_age", 0)))) \
				.override_failure_message("Modus '%s': goal_age gibt es nicht in ages.json" % mode_id).is_true()
		if not bool(mode.get("enemy", true)):
			assert_str(String(mode["goal"])).override_failure_message("Modus '%s': ohne Gegner gibt es kein Ziel" % mode_id).is_equal("none")
		for factor: String in mode.get("factors", {}):
			assert_bool(factor in factor_names).override_failure_message("Modus '%s': Faktor '%s' kennt das Spiel nicht" % [mode_id, factor]).is_true()
			assert_float(float(mode["factors"][factor])).is_greater(0.0)


func test_recipes_reference_known_things() -> void:
	var recipes: Dictionary = GameData.load_json(GameData.RECIPES_PATH)
	var buildings: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)
	var techs: Dictionary = GameData.load_json(GameData.TECHS_PATH)
	assert_bool(recipes.is_empty()).is_false()
	var seen: Dictionary = {}  # Muster -> Rezept: zwei Rezepte mit demselben Muster wären nicht zu unterscheiden
	for recipe_id: String in recipes:
		var recipe: Dictionary = recipes[recipe_id]
		var rows: Array = Crafting.rows_of(recipe)
		assert_bool(not rows.is_empty() and Crafting.fits(recipe, Crafting.SIZE)).override_failure_message(
			"Rezept '%s': Muster leer oder größer als 3×3" % recipe_id).is_true()
		for row: Array in rows:
			for item_id: String in row:
				assert_bool(item_id.is_empty() or _items.has(item_id)).override_failure_message(
					"Rezept '%s' braucht '%s', das fehlt in items.json" % [recipe_id, item_id]).is_true()
		for line: String in recipe.get("pattern", []):
			for letter: String in line:
				assert_bool(letter == " " or (recipe.get("key", {}) as Dictionary).has(letter)).override_failure_message(
					"Rezept '%s': Zeichen '%s' steht nicht in \"key\"" % [recipe_id, letter]).is_true()
		assert_str(recipe.get("group", "")).override_failure_message(
			"Rezept '%s' hat keine Gruppe: Im Fenster stünde es allein in einer Reihe" % recipe_id).is_not_empty()
		var result: Dictionary = recipe.get("result", {})
		assert_bool(_items.has(result.get("item", ""))).override_failure_message(
			"Rezept '%s' ergibt '%s', das fehlt in items.json" % [recipe_id, result.get("item", "")]).is_true()
		assert_int(int(result.get("count", 0))).is_between(1, int(_items.get(result.get("item", ""), {}).get("stack_size", 1)))
		var at: String = recipe.get("at", "")
		assert_bool(at.is_empty() or String(buildings.get(at, {}).get("opens", "")) == "crafting").override_failure_message(
			"Rezept '%s': an '%s' kann man nichts herstellen" % [recipe_id, at]).is_true()
		var tech: String = recipe.get("requires_tech", "")
		assert_bool(tech.is_empty() or techs.has(tech)).override_failure_message(
			"Rezept '%s' braucht die Forschung '%s', die fehlt in techs.json" % [recipe_id, tech]).is_true()
		var mirrored: Array = rows.map(func(row: Array) -> Array:
			var copy: Array = row.duplicate()
			copy.reverse()
			return copy)
		for shape: Array in [rows, mirrored]:
			assert_bool(seen.get(shape, recipe_id) == recipe_id).override_failure_message(
				"Rezepte '%s' und '%s' haben dasselbe Muster" % [recipe_id, seen.get(shape, "")]).is_true()
			seen[shape] = recipe_id


## Jeder Block, der ein Werkzeug verlangt, muss mit einem herstellbaren Werkzeug dieser Art und Stufe abbaubar sein.
func test_block_tools_can_be_crafted() -> void:
	var recipes: Dictionary = GameData.load_json(GameData.RECIPES_PATH)
	var craftable: Dictionary = {}
	for recipe_id: String in recipes:
		craftable[recipes[recipe_id]["result"]["item"]] = true
	for block_id: String in _blocks:
		var kind: String = _blocks[block_id].get("tool", "")
		var level: int = int(_blocks[block_id].get("tool_level", 0))
		if kind.is_empty():
			assert_int(level).is_equal(0)
			continue
		var found: bool = false
		for item_id: String in craftable:
			var equipment: Dictionary = _items[item_id].get("equipment", {})
			found = found or (equipment.get("tool", "") == kind and int(equipment.get("level", 0)) >= maxi(level, 1))
		assert_bool(found).override_failure_message(
			"Block '%s' braucht Werkzeug '%s' ab Stufe %d, das lässt sich nicht herstellen" % [block_id, kind, level]).is_true()


## Baublöcke macht man im Inventar, so viele, wie Rohstoffe hineingehen, und beim Abbauen kommt jeder ganz zurück, egal womit: Umbauen kostet nichts.
func test_building_blocks_are_made_anywhere_and_come_back() -> void:
	var recipes: Dictionary = GameData.load_json(GameData.RECIPES_PATH)
	for id: String in BUILDING_BLOCKS:
		var block: Dictionary = _blocks[id]
		assert_dict(BlockInteraction.get_drop(block)).override_failure_message(id + " kommt nicht zurück").is_equal({"item": id, "amount": 1})
		assert_str(String(block["required_tool"])).is_equal("none")
		assert_int(int(block.get("tool_level", 0))).override_failure_message(id + " braucht Werkzeug").is_equal(0)
		assert_bool(block.get("made", false) == block.get("solid", true)).override_failure_message(id + ": Sammler grüben ihn weg").is_true()
		assert_str(String(_items[id].get("places_block", ""))).is_equal(id)
		assert_bool(BlockLibrary.is_textured(block) or block.has("material") or block.has("model")).override_failure_message(id + " ist einfarbig").is_true()
		var ways: Array = recipes.keys().filter(func(way: String) -> bool: return recipes[way]["result"]["item"] == id)
		assert_array(ways).override_failure_message(id + " lässt sich nicht herstellen").is_not_empty()
		for way: String in ways:
			var cells: Array = ["", "", "", ""]
			var rows: Array = Crafting.rows_of(recipes[way])
			for y: int in mini(rows.size(), Crafting.SMALL):
				for x: int in mini((rows[y] as Array).size(), Crafting.SMALL):
					cells[y * Crafting.SMALL + x] = rows[y][x]
			assert_str(Crafting.find(cells, Crafting.SMALL, recipes)).override_failure_message(way + " geht nicht im Inventar").is_equal(way)
			assert_str(Crafting.problem(recipes[way], "", null, {})).is_empty()
			if recipes[way]["group"] == "Bauen":  # die Laterne ist ein Gerät: zwei aus drei Teilen
				assert_int(int(recipes[way]["result"]["count"])).override_failure_message(way + ": weniger Blöcke als Rohstoffe").is_greater_equal(cells.size() - cells.count(""))


## Liegt jeder ausgelieferten Fassung bei: Sie muss nennen, was im Programm steckt.
func test_licence_file_names_every_part() -> void:
	assert_str(FileAccess.get_file_as_string(MainMenu.LICENSES["de"])).contains("=== Mitwirkende ===")
	var credits: String = FileAccess.get_file_as_string("res://CREDITS.md").get_slice("## Töne und Musik (CC0)", 1).get_slice("\n## ", 0)
	var pages: Array[RegExMatch] = RegEx.create_from_string("opengameart\\.org/content/([a-z0-9-]+)|\\| ([a-z0-9-]+) \\|\\n").search_all(credits)
	assert_int(pages.size()).is_greater(20)
	for file: String in MainMenu.LICENSES.values():  # je Sprache eine
		var text: String = FileAccess.get_file_as_string(file)
		for part: String in ["=== Godot Engine ===", "godot_voxel", "LZ4", "FastNoise2", "FastNoise Lite", "meshoptimizer", "SQLite", "Kenney", "RandomMind", "Grenze", "Signika"]:
			assert_str(text).contains(part)
		for page: RegExMatch in pages:
			assert_str(text).contains(page.get_string(1) + page.get_string(2))
