extends Node3D
## Baut beim Start Block-Bibliothek und Gelände aus den Daten und wendet die Grafik-Einstellungen an, auch wenn sie sich im Spiel ändern.

@onready var _terrain: VoxelTerrain = $VoxelTerrain
@onready var _sun: DirectionalLight3D = $Sun
@onready var _environment: Environment = $WorldEnvironment.environment
@onready var _viewer: VoxelViewer = $Player/VoxelViewer
@onready var _player: Player = $Player

const MENU_SCENE: String = "res://scenes/menu.tscn"
const HELLO_AFTER: float = 90.0  ## Sekunden nach Beginn: Dann sind die ersten Handgriffe getan, und das Volk nebenan stellt sich vor
const VILLAGER_SCENE: PackedScene = preload("res://scenes/units/villager.tscn")

var _village: Village  ## das Dorf des Spielers
var _villages: Array[Village] = []  ## die Völker mit einem Dorf: Spieler und Gegner. Die Räuber gehören nur zu enemies (siehe Finds)
var _village_view_distance: int
var _world_access: WorldAccess
var _units_data: Dictionary
var _units_root: Node3D
var _ai: AiVillage  ## null im Modus ohne Gegner
var _had_storehouse: bool = false  ## der Spieler hatte schon ein fertiges Lager (vorher kann er nicht verlieren)
var _anchors: Array[Vector3] = []  ## die Orte, um die das Gelände geladen bleibt
var _enemy_main_destroyed: bool = false
var _reported: String = ""
var _shown: String = ""  ## dasselbe, aber erst, wenn das Fenster dazu offen war
var _last_look: float = 1.5  ## so lange sieht man das Hauptlager noch einstürzen, bevor das Fenster mit dem Ergebnis davor liegt
var _easiest: String  ## leichtester Schwierigkeitsgrad, auf dem diese Partie bis zum Sieg lief: Der zählt (Wins)
var _grades: Array = GameData.load_json(GameData.DIFFICULTIES_PATH).keys()  ## vom leichtesten zum schwersten
var _buildings_data: Dictionary
var _block_names: Array  ## Blöcke in der Reihenfolge ihrer Nummern im Gelände (für den Spielstand)
var _record: Dictionary  ## woraus diese Welt entsteht (LandGenerator.configure), steht als "world" in den Kopfdaten; {} = die Welt von früher
var _forest: Forest
var _worn: WornGround
var _pits: Pits
var _finds: Finds  ## null in der Welt von früher
var _lights: Lights
var _daylight: Daylight
var _night: float = 1.0  ## wie dunkel es im letzten Bild draußen war. Bleibt stehen, solange „Es wird dunkel“ noch zu sagen ist
var _told_dusk: bool = false  ## „Es wird dunkel“ stand schon da
var _hello: String = ""  ## so stellt sich das Volk nebenan vor ("hello" in ai.json); "" = hat es schon, auch in einem geladenen Spiel
var _branch: int = 0  ## neu nach jedem Laden mit Verlust: Dieser Zweig ersetzt den vollen Stand nie
var _game: int = randi()  ## Kennung dieses Spiels: daran merkt SaveGame, dass auf dem Platz vorher ein anderes lag
var _play_time: float = 0.0  ## Sekunden, die in dieser Welt schon gespielt wurden
var _autosave_seconds: float = 0.0  ## Abstand des automatischen Speicherns (0 = aus)
var _autosave_left: float = 0.0
var _saving: bool = false
var _last_save_ok: bool = false
var _leave_unsaved: bool = false  ## das Speichern beim Verlassen ist schon einmal gescheitert: die nächste Wahl geht ohne
var _answer: String = "overwrite"  ## letzte Antwort auf die Frage, ob ein anderer Stand überschrieben werden darf (OverwriteWindow)
var _declined: String = ""  ## Kennung des Stands, der bleiben soll: seinetwegen fragt das automatische Speichern nicht noch einmal
var _guide: Guide  ## Einführung „Nächster Schritt“
var _ambience: Dictionary  ## "ambience" aus den Einstellungen: ab wann es unter Tage ist und ab wann nahe am Dorf
var _around: String = ""  ## die Umgebung, die man gerade hört (_surroundings)
var _mode: Dictionary  ## gewählter Spielmodus (data/modes.json): Ziel und ob es einen Gegner gibt


func _ready() -> void:
	_mode = GameData.mode()
	# Laden: der Startbildschirm hat geprüft, dass der Stand lesbar ist. Ist er es doch nicht, beginnt ein neues Spiel. Das wird
	# nicht gespeichert, sonst verdrängte es auf dem Platz den vorigen Stand.
	var saved: Dictionary = SaveGame.read(GameSession.slot) if GameSession.load_save and GameSession.slot > 0 else {}
	if GameSession.load_save and saved.is_empty():
		GameSession.slot = 0
	var header: Dictionary = {} if saved.is_empty() else SaveGame.read_header(GameSession.slot)
	if not saved.is_empty():  # vor dem Einlesen der Daten: davon hängt ab, wie stark der Gegner ist
		GameSession.difficulty_id = String(header.get("difficulty", GameSession.DEFAULT_DIFFICULTY))
		_game = int(header.get("game", 0))
	_easiest = GameSession.difficulty_id
	var blocks: Dictionary = GameData.load_game(GameData.BLOCKS_PATH)
	var library: VoxelBlockyLibrary = BlockLibrary.build(blocks)
	var mesher := VoxelMesherBlocky.new()
	mesher.library = library

	_record = header.get("world", {})
	if saved.is_empty() and GameSession.world_seed > 0:
		_record = {"version": SaveGame.WORLD_VERSION, "seed": GameSession.world_seed, "distance": GameData.load_game(GameData.AI_PATH)["distance"],
			"land": GameData.load_game(GameData.WORLD_PATH)["land"]}
	GameSession.world_seed = int(_record.get("seed", 0))  # für das Menü (Esc)
	var generator: WorldGenerator = WorldGenerator.new() if _record.is_empty() else LandGenerator.new()
	generator.use_blocks(blocks, library)
	if generator is LandGenerator:
		(generator as LandGenerator).configure(_record, library)
	GameSession.nation = _record.get("nation", GameSession.DEFAULT_NATION)
	var ai_config: Dictionary = GameData.load_game(GameData.AI_PATH)
	ai_config["direction_degrees"] = _record.get("enemy", ai_config["direction_degrees"])
	ai_config["distance"] = _record.get("distance", ai_config["distance"])
	var trees: Dictionary = GameData.load_game(GameData.WORLD_PATH).get("trees", {})
	generator.tree_chance = float(trees.get("chance", generator.tree_chance))

	# Der Zwischenspeicher merkt sich Gegrabenes und Gebautes, auch wenn die Gegend entladen wird.
	# Beim Laden liegen die geänderten Abschnitte aus dem Spielstand schon darin.
	_terrain.stream = WorldAccess.stream_with(saved.get("terrain", {}))
	_terrain.mesher = mesher
	_terrain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED  # auch Stollenwände, von hinten: Sonst schiene die tiefe Sonne hinein
	_terrain.generator = generator

	var settings: Dictionary = GameData.load_game(GameData.SETTINGS_PATH)
	_terrain.max_view_distance = 512  # deckelt alle Betrachter; wie weit geladen wird, steht bei jedem selbst (Figur, Dörfer, Karte)
	_daylight = Daylight.new()
	_daylight.name = "Daylight"
	add_child(_daylight)
	_daylight.setup(GameData.load_game(GameData.DAYLIGHT_PATH), _sun, _environment, float(saved.get("daytime", 0.0)))
	_apply_options(settings)
	Options.start(get_tree()).changed.connect(_apply_options)

	_village_view_distance = int(settings.get("village_view_distance", 96))
	var items: Dictionary = GameData.load_game(GameData.ITEMS_PATH)
	var player_data: Dictionary = GameData.load_game(GameData.PLAYER_PATH)
	_village = _new_village(settings, items)
	_village.cloth = Color.html(String(player_data.get("cloth", "#ffffff")))
	var enemy: Village = null
	if bool(_mode.get("enemy", true)):
		enemy = _new_village(settings, items)
		enemy.name = String(ai_config.get("name", "Gegner"))
		enemy.is_foe = true
		enemy.nation = ai_config
		enemy.icon = ItemSlot.icon_of(ai_config)
		enemy.cloth = Color.html(String(ai_config.get("cloth", "#ffffff")))
		enemy.unit_limit = mini(enemy.unit_limit, int(ai_config.get("unit_limit", enemy.unit_limit)))
		_village.enemies = [enemy]
		enemy.enemies = [_village]
		if float(saved.get("play_time", 0.0)) < HELLO_AFTER:
			_hello = ai_config["hello"]
	_village.leader = _player  # gegnerische Soldaten greifen auch die Figur an
	_world_access = WorldAccess.new(_terrain, library, blocks, generator)
	var effects := Effects.new()
	effects.name = "Effects"
	add_child(effects)
	effects.setup(_world_access)
	_world_access.saved_sections = saved.get("terrain", {})  # bleiben im Stand, auch wenn dort nichts Neues passiert
	var sky_map := SkyMap.new()
	sky_map.name = "SkyMap"
	add_child(sky_map)
	sky_map.setup(_world_access)
	var land_picture := LandPicture.new()
	land_picture.name = "LandPicture"
	add_child(land_picture)
	land_picture.setup(generator)
	_lights = Lights.new()
	_lights.name = "Lights"
	add_child(_lights)
	_lights.setup(_world_access, saved.get("lights", {}), sky_map)
	_world_access.by_hand = saved.get("by_hand", {})
	_daylight.follow(_player, sky_map)
	_world_access.removed.connect(func(pos: Vector3i, block_name: String) -> void:
		Sounds.at(Sounds.of_block("break", blocks.get(block_name, {})), Vector3(pos) + Vector3.ONE * 0.5)
		Effects.burst(pos, blocks.get(block_name, {})))
	_world_access.placed.connect(func(pos: Vector3i) -> void:
		Sounds.at(Sounds.of_block("place", blocks.get(_world_access.block_at(pos), {})), Vector3(pos) + Vector3.ONE * 0.5))
	Sounds.start_music()
	_ambience = settings["sound"]["ambience"]
	var listen := Timer.new()
	listen.wait_time = 0.5
	listen.autostart = true
	listen.timeout.connect(func() -> void:
		_around = _surroundings()
		var humming: Portal = _humming()
		Sounds.surround(_around, 0.0 if humming == null else humming.swell()))
	add_child(listen)
	_block_names = WorldAccess.block_names(blocks)
	_buildings_data = GameData.load_game(GameData.BUILDINGS_PATH)
	_units_data = GameData.load_game(GameData.UNITS_PATH)
	var buildings_root := Node3D.new()
	buildings_root.name = "Buildings"
	add_child(buildings_root)
	_units_root = Node3D.new()
	_units_root.name = "Units"
	add_child(_units_root)
	_player.hero = Hero.new(GameData.load_game(GameData.CLASSES_PATH), GameSession.class_id, items)
	_player.position.y = generator.get_height(floori(_player.position.x), floori(_player.position.z)) + 1.0
	if generator is LandGenerator:
		_player.rotation.y = (generator as LandGenerator).open_view(_player.position)  # beim Laden gilt danach die Richtung aus dem Spielstand
	_player.setup(_terrain, library, blocks, items, player_data,
		_village, _buildings_data, buildings_root,
		_world_access, settings.get("map_camera", {}),
		GameData.load_game(GameData.ENCHANTMENTS_PATH))
	_player.get_node("BuildMode").building_placed.connect(_on_building_placed)
	_worn = WornGround.new()
	_worn.name = "WornGround"
	add_child(_worn)
	_worn.setup(_world_access, func() -> Array[Node]: return _units_root.get_children() + [_player as Node], _village.all_buildings, saved.get("paths", PackedInt32Array()))
	_pits = Pits.new(_world_access, _villages, _player)
	_forest = Forest.new()
	_forest.name = "Forest"
	add_child(_forest)
	_forest.setup(_world_access, _village, trees)
	if enemy != null:
		_ai = AiVillage.new()
		_ai.name = "AiVillage"
		add_child(_ai)
		_ai.configure(enemy, ai_config, _buildings_data, _units_data, items)
		_ai.setup(_world_access, buildings_root, _player.global_position)
		_ai.building_placed.connect(_on_building_placed)
		_ai.leader_due.connect(_on_leader_due)
		_ai.raid_over.connect(func() -> void:
			if _village.main_building != null:  # nur wer sein Lager noch hat, hat den Angriff abgewehrt
				_village.count("raid"))
		_add_anchor(_ai.center)
	if generator is LandGenerator:
		_finds = Finds.new()
		_finds.name = "Finds"
		add_child(_finds)
		_finds.setup(GameData.load_game(GameData.WORLD_PATH), items, _world_access, _village, _player, _tell, _add_guard)
		_player.finds = _finds
		var hud: Hud = _player.get_node("HUD")
		hud.finds = _finds
		_finds.pointed.connect(hud.show_interact_hint)
	_village.research.milestone.connect(func(_title: String, points: int) -> void: _player.hero.gain("milestone", points))
	var errors: int = Program.script_errors
	if not saved.is_empty():
		_restore(saved)  # vor den Verbindungen unten: das Wiederaufbauen soll kein Spielende melden
	var incomplete: bool = Program.script_errors > errors
	if incomplete:
		GameSession.slot = 0  # es fehlt womöglich ein Teil: nie speichern, das verdrängte den guten Stand
	var missing: String = ""
	var note: String = GameMode.goal_text(_mode, _reported == "won")
	if saved.is_empty() or String(header.get("class", "")) != _player.hero.class_id:  # neu, oder nachgewählt
		var start_items: Dictionary = _player.hero.info("start_items", {})
		for item_id: String in start_items:
			var rest: int = _player.inventory.add(item_id, int(start_items[item_id]))
			if rest > 0:
				_village.add_stock(item_id, rest)
				note = "Inventar voll: Deine Start-Ausrüstung liegt im Dorf-Vorrat"
		if not Equipment.ranged_of(_player.inventory.get_selected(), items).is_empty():
			_player.inventory.select_empty()  # mit dem Bogen in der Hand schießt die Maustaste immer: So fiele kein Baum
	elif not incomplete:
		missing = _missing(saved, items)
	_branch = int(header.get("branch", 0)) if missing.is_empty() else randi()
	_autosave_seconds = float(settings.get("autosave_minutes", 5.0)) * 60.0
	_autosave_left = _autosave_seconds
	_player.menu_chosen.connect(_on_menu_chosen)
	_guide = Guide.new(GameData.load_game(GameData.GUIDE_PATH), _village, _player.inventory, items, _buildings_data, _units_data)
	_guide.done = _guide.done or saved.get("guide_done", false) or _reported == "won"
	(_player.get_node("HUD") as Hud).show_guide(_guide)
	get_tree().auto_accept_quit = false  # siehe _notification
	for village: Village in _villages:
		village.changed.connect(_check_end)  # ein zerstörtes Gebäude meldet das Dorf als Änderung
		village.research.changed.connect(_check_end)  # Ziel "Zeitalter erreichen"
	Program.note("Welt bereit: Platz %d, %s, Modus %s, Gegner %s, Klasse %s" % [GameSession.slot, "neues Spiel" if saved.is_empty() \
		else "gespeichert nach %s mit Version %s" % [SaveGame.play_time_text(_play_time), header.get("game_version", "unbekannt")],
		GameSession.mode_id, GameSession.difficulty_id, GameSession.class_id])
	if GameSession.load_save and saved.is_empty():
		note = "Der Spielstand war nicht lesbar. Dieses neue Spiel wird nicht gespeichert: Esc führt zum Startbildschirm."
	elif incomplete:
		note = "Beim Laden ging etwas schief. Damit dein Spielstand heil bleibt, wird diese Partie nicht gespeichert: Esc führt zum Startbildschirm."
	elif not missing.is_empty():
		note = GameData.say("Dieser Spielstand stammt aus einer neueren Spielversion. Hier fehlt deshalb etwas: %s.\nStarte am besten die neueste Version und lade dort auf Platz %d das vorige Spiel.") \
			% [missing, GameSession.slot] if SaveGame.keep_whole(GameSession.slot) \
			else GameData.say("Dieser Spielstand stammt aus einer neueren Spielversion. Hier fehlt deshalb etwas: %s.\nStarte am besten die neueste Version.") % missing
	var warns: bool = GameSession.slot <= 0 or not missing.is_empty()
	var goals: int = _village.research.reached.size()
	for village: Village in _villages:  # alte Stände: Für „Zehn Leute“ zählt, wer schon da ist
		village.research.notice("people", "", village.head_count())
	if warns or _village.research.reached.size() == goals:  # ein eben erreichtes Ziel bleibt stehen, eine Warnung geht vor
		_player.show_message(note, 20.0 if warns else 8.0)
	LoadingScreen.wait_for(_player, _terrain, _viewer.view_distance)
	if LoadingScreen.is_open():
		Effects.rehearse(_units_data)


func _exit_tree() -> void:
	get_tree().auto_accept_quit = true
	get_tree().paused = false  # falls die Welt mit offenem Esc-Menü verlassen wird
	for village: Village in _villages:
		village.enemies.clear()  # sonst halten sich die Völker gegenseitig fest und werden nie freigegeben
		village.leader = null


## Grafik der Welt nach den Einstellungen: beim Start und sobald der Spieler etwas umstellt.
func _apply_options(settings: Dictionary) -> void:
	var graphics: Dictionary = settings["graphics"]
	_viewer.view_distance = int(graphics["view_distance"])
	var fog: Vector2 = fog_range(_viewer.view_distance)
	_environment.fog_depth_begin = fog.x
	_environment.fog_depth_end = fog.y
	_environment.fog_enabled = graphics["fog"]
	_environment.ssao_enabled = graphics["ssao"]
	_environment.glow_enabled = graphics["glow"]
	Lights.set_distance(get_tree(), graphics["light_distance"])
	BlockLibrary.set_twigs(graphics["twigs"])
	var shadows: Dictionary = settings["shadow_levels"][graphics["shadows"]]
	_sun.shadow_enabled = not shadows.is_empty()
	if _sun.shadow_enabled:
		_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if shadows["splits"] == 4.0 \
			else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		_sun.directional_shadow_max_distance = shadows["distance"]
		RenderingServer.directional_shadow_atlas_set_size(int(shadows["size"]), true)
	_daylight.set_brightness(settings["display"]["night_brightness"])  # zuletzt: rechnet gleich nach, auch ob die Sonne Schatten wirft


## Dunst: beginnt bei 55 % der Sichtweite und ist kurz vor ihrem Ende dicht – so sieht man den Rand der Welt nicht.
static func fog_range(view_distance: int) -> Vector2:
	return Vector2(view_distance * 0.55, view_distance * 0.95)


func _new_village(settings: Dictionary, items: Dictionary) -> Village:
	var village := Village.new(int(settings.get("unit_limit", 200)))
	village.research = Research.new(GameData.load_game(GameData.TECHS_PATH), GameData.load_game(GameData.AGES_PATH), items,
		GameData.load_game(GameData.MILESTONES_PATH))
	village.planner = WorkPlanner.new(GameData.load_game(GameData.WORK_PATH))
	_villages.append(village)
	return village


## Hält das Gelände um dieses Lager geladen, außer ein Anker in der Nähe tut es schon: So wird auch in einem fernen Lager gearbeitet, wenn die
## Figur nicht da ist. Fällt es, bleibt sein Anker: Dort arbeiten vielleicht noch Leute.
func _hold_ground(camp: Building) -> void:
	var at: Vector3 = camp.get_aabb().get_center()
	if not _anchors.any(func(anchor: Vector3) -> bool: return anchor.distance_to(at) < _village_view_distance * 0.5):
		_add_anchor(at)


## Hält das Gelände um diese Stelle geladen (nur Kollision, keine Darstellung), damit ein Dorf weiterarbeitet,
## auch wenn die Figur weit weg ist.
func _add_anchor(at: Vector3) -> void:
	var anchor := VoxelViewer.new()
	anchor.view_distance = _village_view_distance
	anchor.requires_visuals = false
	_terrain.add_child(anchor)
	anchor.global_position = at
	_anchors.append(at)


func _process(delta: float) -> void:
	_play_time += delta
	if not _hello.is_empty() and _play_time >= HELLO_AFTER:
		(_player.get_node("HUD") as Hud).hello = _hello
		_hello = ""
	# Hier und nicht beim Umstellen: Von „Schwer“ auf „Mittel“ führt der Knopf im Esc-Menü über „Leicht“, dort steht das Spiel still.
	if _reported != "won" and _grades.find(GameSession.difficulty_id) < _grades.find(_easiest):
		_easiest = GameSession.difficulty_id
	if _autosave_seconds > 0.0:
		_autosave_left -= delta
		if _autosave_left <= 0.0:
			_autosave_left = _autosave_seconds
			save_game("auto")
	if _night <= 0.1 and _daylight.night > 0.1 and _daylight.night < 1.0 and not _told_dusk and _lights.torches.is_empty():
		_told_dusk = _tell("Es wird dunkel. Fackeln (Holz über Stock) machen Licht. Freie Leute bleiben nachts lieber nahe am Lager."
			if _village.research.researched.has("fire")
			else "Es wird dunkel. Fackeln brauchen die Forschung „Feuer“. Freie Leute bleiben nachts lieber nahe am Lager.")
	else:
		_night = _daylight.night
	var oven_speed: float = _player.stat("recipe_speed", 1.0)
	_lights.shine(_daylight.lamps)
	_pits.tick(_play_time)
	if _finds != null:
		_finds.tick(delta, _play_time)
		_finds.shine(_daylight.lamps)
	var drawing: bool = false  # an seiner Karte der Wege rechnet höchstens ein Tor je Bild
	for village: Village in _villages:
		village.night_reach = 1.0 if _daylight.night < 0.5 else float(village.planner.config["night_reach"])  # die Sonne ist weg
		village.research.add_points(village.research_per_second() * delta)
		if village.main_building != null:  # die Gegend ums Hauptlager erkunden, ein paar Spalten pro Bild
			village.planner.scan(_world_access, Vector3i(village.main_building.get_aabb().get_center().floor()))
		for building: Node3D in village.buildings:
			(building as Building).calm += delta
			if (building as Building).tick_recipe(delta * (oven_speed if village == _village else 1.0), village,
					_player.inventory if village == _village else null):
				Sounds.at(String((building as Building).data.get("sound", "")), building.global_position)
			(building as Building).shine(_daylight.lamps)
			(building as Building).tick_tower(delta, _world_access)
			drawing = (building as Building).tick_gate(delta, drawing) or drawing
			_move_in(building as Building)  # seit dem letzten Bild kann ein Platz frei geworden sein
			var trained: String = (building as Building).tick_training(delta, _units_data)
			if not trained.is_empty():
				_spawn_unit(building as Building, trained, "")
				if float(_units_data[trained].get("damage", 0.0)) > 0.0:  # „Erster Soldat“: ein Sammler zählt nicht
					village.research.notice("unit", trained)
				if village == _village:
					Sounds.ui("unit_ready")  # Meldung ohne Ort: auch in der Karte und aus der Ferne zu hören


## Welche leise Schleife hier passt: unter Tage, nahe an einem Dorf, draußen oder draußen bei Nacht. Es zählt, wo man hört, in der Karte also die Bildmitte.
## Jede Grenze hat zwei Schwellen (hinein, hinaus), sonst wechselt es am Rand ständig.
## shortcut: Unter Tage ist alles unter der ursprünglichen Oberfläche, auch eine offene Grube; nach oben sehen, wenn das jemanden stört.
func _surroundings() -> String:
	var ears: Node3D = get_viewport().get_audio_listener_3d()
	if ears == null:
		return _around
	var place: Vector3 = ears.global_position
	var depth: float = _world_access.generator.get_height(floori(place.x), floori(place.z)) + 1.0 - place.y
	if depth > float(_ambience["depth"][int(_around == "underground")]) and not ears.is_in_group(Sounds.MAP_EARS):  # in der Karte sieht man von oben
		return "underground"
	if _humming() != null:
		return "portal_hum"
	for village: Village in _villages:
		for building: Node3D in village.buildings:
			if (building as Building).is_finished() \
					and Combat.distance_to_box(place, (building as Building).get_aabb()) < float(_ambience["village"][int(_around == "village")]):
				return "village"
	return "night" if _daylight.night >= 0.5 else "outside"


## Neues Gebäude: sobald es fertig gebaut ist, erscheinen daneben die Dorfbewohner aus "spawns".
func _on_building_placed(building: Building) -> void:
	_watch_building(building)
	if building.portal != null and building.village != _village:
		_warn_of(building)
	if building.is_finished():
		_on_building_finished(building)
	else:
		building.finished.connect(_on_building_finished.bind(building), CONNECT_ONE_SHOT)


func _on_building_finished(building: Building) -> void:
	var village: Village = building.village
	if village == _village:
		Sounds.ui("building_done")
		_player.hero.gain("building", building.build_time())
	village.research.notice("building", building.building_id)
	if village.main_building == null and building.is_dropoff():
		_set_main(village, building)
	if village == _village and building.is_dropoff():  # das Gegner-Dorf hat seinen Anker schon seit dem Start
		_hold_ground(building)
	building.waiting = (building.data.get("spawns", []) as Array).size()
	_move_in(building)
	if village == _village and building.waiting > 0:
		_tell(GameData.say("%s für die neuen Leute ({map_view}, unter „Wohnen und Lager“)" if village.can_grow() and not _player.is_map_view()
			else "%s für die neuen Leute") % village.room_problem())
	village.changed.emit()  # eine Hütte schafft Platz


## Erfahrung für die Klasse, wenn etwas vom Gegner fällt – egal, ob durch die Figur oder ihre Soldaten.
func _watch_enemy(village: Village, fallen: Signal, kind: String, health: float) -> void:
	if village != _village:
		fallen.connect(_player.hero.gain.bind(kind, health))


## Fällt ein Haus, kommt der Preis aller zurück, die dort noch auf ihre Ausbildung warteten: Bezahlt waren sie schon. Das gilt für beide Völker.
## Ist es deins, steht es da, denn vielleicht bist du weit weg. Beim Portal steht mehr da (_on_portal_destroyed), und beim letzten Lager kommt meist
## gleich das Fenster „Verloren“, nur nicht in der endlosen Welt und nicht, wenn es das schon einmal gab.
func _watch_building(building: Building) -> void:
	_watch_enemy(building.village, building.destroyed, "enemy_building", building.worth())
	building.destroyed.connect(func() -> void:
		for unit_id: String in building.train_queue:
			building.village.give_back(_units_data[unit_id].get("cost", {}))
		var last: bool = building.is_dropoff() and _village.main_building == null
		if building.village == _village and building.portal == null and not (last and _reported != _shown):
			_tell_soon("Dein letztes Lager ist zerstört." if last else GameData.say("%s zerstört!") % building.data["name"]))
	if building.portal != null:
		building.portal.started.connect(_on_portal_started.bind(building.village))
		building.portal.held.connect(_on_portal_held.bind(building.village))
		building.destroyed.connect(_on_portal_destroyed.bind(building))


func _set_main(village: Village, building: Building) -> void:
	village.main_building = building
	if village == _village:
		_had_storehouse = true
	else:  # Hauptlager des Gegners: fällt es, ist das Spiel gewonnen (je nach Ziel des Modus)
		building.destroyed.connect(func() -> void:
			_enemy_main_destroyed = true
			_check_end())


## Sieg oder Niederlage nach dem Ziel des Spielmodus (GameMode.outcome) einmal melden.
## Danach kann man weiterspielen; das besiegte Volk plant nicht mehr.
func _check_end() -> void:
	var enemy: Village = null if _village.enemies.is_empty() else _village.enemies[0]
	var result: String = GameMode.outcome(_mode, _enemy_main_destroyed, 0 if enemy == null else enemy.buildings.size(),
		_had_storehouse, _village.main_building != null, _village.research.age, 1 if enemy == null else enemy.research.age,
		_village.counts.has("portal"), enemy != null and enemy.counts.has("portal"))
	if result.is_empty() or result == _reported:
		return  # wer nach "Verloren" weiterspielt, kann noch gewinnen
	_reported = result
	if result == "won":
		if _ai != null:
			_ai.give_up()
		_guide.done = true
		Wins.add(_player.hero.class_id, _easiest)
	var why: String = _end_text(result)  # jetzt, denn während des Wartens kann das andere Portal auch noch fertig werden
	if _last_look > 0.0 and _portal_of(result) != null:
		await get_tree().create_timer(_last_look * 2.0, false).timeout  # so lange leuchtet es auf
	elif _last_look > 0.0 and (_enemy_main_destroyed or _had_storehouse and _village.main_building == null):
		await get_tree().create_timer(_last_look, false).timeout
	if _reported != result:
		return  # inzwischen ist es anders ausgegangen, das meldet der Aufruf dafür
	_shown = result
	_player.show_end(result, why, _summary(), _summary_note(), _again_text(result))


## Ein Satz, warum das Spiel so ausging.
func _end_text(result: String) -> String:
	if _portal_of(result) != null:
		return _portal_text(_portal_of(result))
	var age_name: String = _village.research.age_name(int(_mode.get("goal_age", 2)))
	if result == "won":
		if not _enemy_main_destroyed:
			return GameData.say("Du hast die %s zuerst erreicht.") % age_name
		return "Alle Gebäude des Gegners sind zerstört." if String(_mode.get("goal", "")) == "all_buildings" \
			else "Das Hauptlager des Gegners ist zerstört."
	return "Dein letztes Lager ist zerstört." if _had_storehouse and _village.main_building == null \
		else GameData.say("Der Gegner hat die %s zuerst erreicht.") % age_name


## Bilanz der Partie: linke und rechte Spalte, je Zeile [Name, Wert].
func _summary() -> Array:
	var counts: Dictionary = _village.counts
	return [[
		["Spielzeit", SaveGame.play_time_text(_play_time)],
		["Zeitalter", _village.research.age_name(_village.research.age)],
		["Besiegte Gegner", str(int(counts.get("enemy", 0)))],
		["Abgebaute Blöcke", str(int(counts.get("block", 0)))],
	], [
		["Klasse", GameData.say("%s, Stufe %d") % [_player.hero.info("name", GameData.say("keine")), _player.hero.age]],
		["Gegner", "%s, %s" % [_village.enemies[0].name, GameData.load_json(GameData.DIFFICULTIES_PATH).get(_easiest, {}).get("name", "?")]],
		["Verlorene Leute", str(int(counts.get("lost", 0)))],
	]]


func _summary_note() -> String:
	var notes: PackedStringArray = []
	if _village.counts.has("incomplete"):
		notes.append(GameData.say("Gegner, Leute und Blöcke zählen erst seit dem Laden in dieser Version."))
	if _easiest != GameSession.difficulty_id:
		notes.append(GameData.say("Gewertet wird der leichteste Schwierigkeitsgrad dieser Partie."))
	return "\n".join(notes)


## Schwierigkeitsgrad der nächsten Partie: nach einem Sieg der nächste nach dem gewerteten, sonst derselbe.
func _next_grade(result: String) -> String:
	return _grades[clampi(_grades.find(_easiest) + int(result == "won"), 0, _grades.size() - 1)]


## Der Knopf für die nächste Partie und die Zeile darunter.
func _again_text(result: String) -> Array:
	var grade: String = GameData.load_json(GameData.DIFFICULTIES_PATH).get(_next_grade(result), {}).get("name", "?")
	return [GameData.say("Noch eine Partie auf %s") % grade, GameData.say("%s, Gegner: %s · Dieses Spiel bleibt gespeichert" if GameSession.slot > 0
		else "%s, Gegner: %s") % [_mode.get("name", ""), grade]]


## Dorfbewohner aus "spawns" neben das Gebäude stellen, solange im Dorf Platz ist. Wer keinen hat, wartet darauf.
## Die Hütte bildet auch Sammler aus, das Lager bringt trotzdem welche mit: Sonst wäre der Anfang ein anderes Spiel.
func _move_in(building: Building) -> void:
	while building.waiting > 0 and building.village.has_room_for_unit():
		var spawn: Dictionary = building.data["spawns"][-building.waiting]
		building.waiting -= 1
		_spawn_unit(building, String(spawn.get("unit", "")), String(spawn.get("job", "")))


## Stellt eine Einheit (id aus units.json) neben das Gebäude; sie gehört dessen Dorf.
func _spawn_unit(building: Building, unit_id: String, job: String) -> void:
	var free: Array[Vector3] = building.free_spots(_world_access)
	if building.village != _village:  # beim Gegner auf der Seite, die von der Figur abgewandt ist: nie direkt vor oder in ihr
		var from: Vector3 = _player.global_position
		free.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(from) > b.distance_squared_to(from))
	# kein freier Platz rundherum: aufs Dach, von dort läuft er herunter
	var roof := Vector3(building.get_aabb().get_center().x, building.origin.y + building.size.y, building.get_aabb().get_center().z)
	_add_unit(building.village, unit_id, job, roof if free.is_empty() else free[0])
	building.village.changed.emit()
	building.village.research.notice("people", "", building.village.head_count())


func _add_unit(village: Village, unit_id: String, job: String, at: Vector3) -> Villager:
	var villager: Villager = VILLAGER_SCENE.instantiate()
	_units_root.add_child(villager)
	villager.global_position = at
	villager.unit_id = unit_id
	var data: Dictionary = _units_data.get(unit_id, {})
	villager.setup(data, job, _world_access, village)
	if village == _village:
		villager.add_collision_exception_with(_player)  # eigene Leute gehen durch die Figur hindurch, Gegner nicht
	if bool(data.get("leader", false)):
		village.leader = villager
		villager.died.connect(_on_leader_fallen)
	else:
		village.units.append(villager)
	_watch_enemy(village, villager.died, "enemy", float(data.get("worth", villager.max_health)))
	villager.died.connect(func() -> void:
		village.count("lost")
		for other: Village in village.enemies:
			other.count("enemy"))
	return villager


## Eine Wache an einem Lager (siehe Finds): auf den freien Platz daneben, der wish am nächsten ist, aber nie in die Figur hinein.
## null = rundherum ist alles verstellt.
func _add_guard(village: Village, unit_id: String, camp: Building, wish: Vector3) -> Villager:
	var free: Array[Vector3] = camp.free_spots(_world_access, 0, _village).filter(func(at: Vector3) -> bool: return at.distance_to(_player.global_position) > 2.0)
	free.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(wish) < b.distance_squared_to(wish))
	return null if free.is_empty() else _add_unit(village, unit_id, "", free[0])


## Der Anführer des Gegners steht (wieder) an seinem Lager. Wer in der Nähe ist, hört die Trommel.
func _on_leader_due(unit_id: String) -> void:
	_spawn_unit(_ai.village.main_building, unit_id, "")
	Sounds.at("leader_back", _ai.center)


## Der Anführer des Gegners ist besiegt. Wer nicht weiß, dass er wiederkommt, hält das für einen Fehler.
func _on_leader_fallen() -> void:
	_village.count("leader")  # vor der Meldung: Dass er wiederkommt, muss stehen bleiben
	var seconds: int = _ai.leader_returns_in()
	_tell("Anführer des Gegners besiegt!" if seconds == 0
		else GameData.say("Anführer des Gegners besiegt! In %d Sekunden ist er wieder da, solange ein Lager von ihm steht.") % seconds)


## Meldung, die auch auf dem Kompass oder der Dorf-Tafel steht. Der Bau-Hinweis und „Du wurdest besiegt“ gehen deshalb vor: dann false.
## sound: der Ton dazu (sounds.json); ist ein Fenster offen, warten beide, bis es zu ist.
func _tell(text: String, sound: String = "") -> bool:
	if _player.is_building() or _player.untargetable:
		return false
	_player.show_message(text, 6.0, sound)
	return true


## Wer gerade selbst baut oder eben besiegt wurde, erfährt es gleich danach.
func _tell_soon(text: String) -> void:
	while not _tell(text):
		await get_tree().create_timer(1.0, false).timeout


## Schreibt den Spielstand auf den gewählten Platz (ohne Platz: nichts). Als Hintergrund-Aufgabe (await): Geschrieben wird erst im
## nächsten Bild, und vielleicht fragt sie vorher den Spieler. true = gespeichert.
## cause: "auto" = automatisches Speichern, "leave" = beim Verlassen, "" = der Spieler will es so.
func save_game(cause: String = "") -> bool:
	if GameSession.slot <= 0:
		return false
	if _saving:  # es läuft schon ein Speichern (z. B. das automatische): dessen Ende abwarten genügt
		while _saving:
			await get_tree().process_frame
		return _last_save_ok
	_saving = true
	var ok: bool = await _write_save(cause) == true  # nach einem Skriptfehler darin kommt null: Das Spiel bleibt trotzdem bedienbar
	_saving = false
	_last_save_ok = ok
	(_player.get_node("HUD") as Hud).show_unsaved(not ok)
	if ok:
		_leave_unsaved = false  # der nächste Fehlschlag beim Verlassen warnt wieder
	if not ok or not _player.is_building():  # im Bau-Modus steht dort der Bau-Hinweis: den lässt das automatische Speichern stehen
		_player.show_message("Gespeichert" if ok else "Speichern fehlgeschlagen!" if _answer == "overwrite"
			else "Nicht gespeichert: Auf deinem Platz liegt ein anderer Spielstand", 3.0 if ok else 6.0)
	return ok


func _write_save(cause: String) -> bool:
	var now: Dictionary = Time.get_datetime_dict_from_system()
	var header: Dictionary = {"mode": GameSession.mode_id, "difficulty": GameSession.difficulty_id, "class": _player.hero.class_id, "level": _player.hero.age,
		"age": _village.research.age, "game": _game, "branch": _branch, "play_time": _play_time, "block_names": _block_names, "game_version": Program.version(),
		"saved_at": "%02d.%02d.%d %02d:%02d" % [now["day"], now["month"], now["year"], now["hour"], now["minute"]]}
	if not _record.is_empty():
		header["world"] = _record
	if _reported == "won":
		header["won"] = true  # fürs Ladebild
	var state: Dictionary = {"terrain": _world_access.terrain_state(), "play_time": _play_time, "daytime": _daylight.time, "player": _player.save_state(),
		"villages": _villages.map(_village_state), "forest": _forest.save_state(), "finds": {} if _finds == null else _finds.state, "lights": _lights.torches, "paths": _worn.save_state(),
		"by_hand": _world_access.by_hand,
		"ai": {} if _ai == null else _ai.save_state(),
		"end": {"had_storehouse": _had_storehouse, "enemy_main_destroyed": _enemy_main_destroyed, "reported": _shown, "easiest": _easiest},
		"guide_done": _guide.done}
	var content: PackedByteArray = SaveGame.pack(header, state)
	await get_tree().process_frame  # Einsammeln und Schreiben auf zwei Bilder verteilt: Bei großen Ständen ruckelt es sonst
	return await _may_overwrite(header, cause) and SaveGame.store(GameSession.slot, content)


## Liegt auf dem Platz ein Stand, den dieses Spiel nicht kennt, entscheidet der Spieler. Das automatische Speichern fragt wegen
## desselben Stands nur einmal, danach meldet es nur noch, dass es nicht speichert.
func _may_overwrite(header: Dictionary, cause: String) -> bool:
	var other: String = SaveGame.other_save(GameSession.slot)
	if cause == "auto" and not other.is_empty() and other == _declined:
		_answer = "back"  # nicht "skip": ein Verlassen, das gerade auf dieses Speichern wartet, darf nicht ohne Frage gehen
		return false
	var asked: String = ""
	_answer = "overwrite"
	while _answer == "overwrite" and not other.is_empty() and other != asked:
		var again: bool = not asked.is_empty()
		asked = other
		_answer = await OverwriteWindow.ask(_player.get_node("HUD"), header, cause == "leave", again)
		other = SaveGame.other_save(GameSession.slot)  # während der Frage kann das zweite Fenster noch einmal gespeichert haben
	_declined = "" if _answer == "overwrite" else asked
	return _answer == "overwrite"


## Ein Dorf für den Spielstand. Das Hauptlager als Platz in der Gebäude-Liste (-1 = keins).
func _village_state(village: Village) -> Dictionary:
	return {"stock": village.stock.duplicate(), "counts": village.counts.duplicate(), "research": village.research.save_state(),
		"main": village.buildings.find(village.main_building), "pits": village.pits,
		"buildings": village.buildings.map(func(building: Building) -> Dictionary: return building.save_state()),
		"units": village.people().map(func(unit: Villager) -> Dictionary: return unit.save_state())}


## Baut die Welt aus dem Spielstand wieder auf. Das Gelände steckt schon im Zwischenspeicher (siehe _ready).
## Die Reihenfolge zählt: erst die Dörfer mit Gebäuden und Einheiten, dann die Figur (die Lage des Gegner-Dorfes
## wurde vorher aus ihrem Startpunkt berechnet), zuletzt die Uhr des Gegners (sie braucht seine Einheiten).
func _restore(saved: Dictionary) -> void:
	_play_time = float(saved.get("play_time", 0.0))
	var end: Dictionary = saved.get("end", {})
	_had_storehouse = bool(end.get("had_storehouse", false))
	_enemy_main_destroyed = bool(end.get("enemy_main_destroyed", false))
	_reported = String(end.get("reported", ""))
	_shown = _reported
	_easiest = String(end.get("easiest", _easiest))
	var villages: Array = saved.get("villages", [])
	for i: int in mini(villages.size(), _villages.size()):
		_restore_village(_villages[i], villages[i])
	_player.load_state(saved.get("player", {}))
	_forest.load_state(saved.get("forest", {}))
	if _finds != null:
		_finds.state = saved.get("finds", {})
	if _ai != null:
		_ai.load_state(saved.get("ai", {}))
		if _reported == "won":
			_ai.give_up()  # wie nach dem Sieg
	if _reported == "won":
		Wins.add(_player.hero.class_id, _easiest)  # aus der Zeit, als sich das Spiel Siege noch nicht merkte, oder die Datei ist weg


## Was es hier nicht gibt und beim Laden deshalb wegfiel, z. B. „2 Gebäude, 1 Mensch“; "" = nichts. Aus data/ wurde noch nie etwas
## entfernt: Was diese Fassung nicht kennt, ist also aus einer neueren.
func _missing(saved: Dictionary, items: Dictionary) -> String:
	var player: Dictionary = saved.get("player", {})
	var inventory: Dictionary = player.get("inventory", {})
	var buildings: Array = []
	var people: Array = []
	var pieces: Array = []
	for village: Dictionary in saved.get("villages", []):
		for building: Dictionary in village.get("buildings", []):
			buildings.append(building.get("id", ""))
			people.append_array(building.get("queue", []))  # auch wer gerade ausgebildet wird
		people.append_array((village.get("units", []) as Array).map(func(unit: Dictionary) -> String: return unit.get("id", "")))
	for slot: Dictionary in inventory.get("slots", []) + inventory.get("grid", []) + [inventory.get("armor", {}), inventory.get("hand", {})]:
		for i: int in int(slot.get("count", 0)):
			pieces.append(slot.get("item", ""))
	var parts: PackedStringArray = []
	for kind: Array in [[buildings, _buildings_data, "1 Gebäude", "%d Gebäude"], [people, _units_data, "1 Mensch", "%d Leute"],
			[pieces, items, "1 Gegenstand", "%d Gegenstände"], [player.get("hero", {}).get("learned", []), _player.hero._techs, "1 Fähigkeit", "%d Fähigkeiten"]]:
		var count: int = (kind[0] as Array).filter(func(id: String) -> bool: return not kind[1].has(id)).size()
		if count > 0:
			parts.append(GameData.say(kind[2]) if count == 1 else GameData.say(kind[3]) % count)
	return ", ".join(parts)


## Gebäude und Einheiten entstehen ohne Bezahlen, ohne Meilensteine und ohne die Start-Dorfbewohner eines Lagers.
func _restore_village(village: Village, state: Dictionary) -> void:
	village.stock = (state.get("stock", {}) as Dictionary).duplicate()
	village.counts = (state.get("counts", {"incomplete": 1}) as Dictionary).duplicate()  # früher wurde nicht gezählt
	village.pits.assign((state.get("pits", []) as Array).filter(func(pit: Array) -> bool: return pit.size() > Pits.DUG))  # am 30.12.2026 stand noch nicht dabei, was zurückkommt
	village.research.load_state(state.get("research", {}))
	var buildings: Array = state.get("buildings", [])
	for i: int in buildings.size():
		var id: String = String(buildings[i].get("id", ""))
		if not _buildings_data.has(id):
			continue  # dieses Gebäude gibt es in buildings.json nicht mehr
		var building: Building = BuildMode.BUILDING_SCENE.instantiate()
		$Buildings.add_child(building)
		building.setup(id, _buildings_data[id], buildings[i]["origin"], true, village, int(buildings[i].get("turn", 0)))
		building.load_state(buildings[i])
		_watch_building(building)
		# Einheiten, die es in units.json nicht mehr gibt, fliegen aus der Warteschlange
		building.train_queue.assign(building.train_queue.filter(func(unit_id: String) -> bool: return _units_data.has(unit_id)))
		village.buildings.append(building)
		if not building.is_finished():
			building.finished.connect(_on_building_finished.bind(building), CONNECT_ONE_SHOT)
		if i == int(state.get("main", -1)):
			_set_main(village, building)
		if village == _village and building.is_dropoff():
			_hold_ground(building)
	for unit: Dictionary in state.get("units", []):
		var id: String = String(unit.get("id", ""))
		if _units_data.has(id):
			_add_unit(village, id, String(unit.get("job", "")), unit["position"]).load_state(unit, village.leader)
	village.changed.emit()


## Aus dem Esc-Menü und dem Siegfenster: speichern, Schwierigkeitsgrad umgestellt, zum Startbildschirm, noch eine Partie oder beenden (vor
## den letzten drei wird gespeichert).
func _on_menu_chosen(action: String) -> void:
	if action == "save":
		save_game()
	elif action == "difficulty":
		_ai.change_difficulty(GameData.load_game(GameData.AI_PATH))
	elif action == "again":
		_leave(true, {"mode": GameSession.mode_id, "difficulty": _next_grade(_reported)})
	else:
		_leave(action == "menu")


## Scheitert das Speichern, bleibt das Spiel offen (sonst wäre der Fortschritt ohne Warnung weg). Erst die zweite
## Wahl verlässt es dann ohne Speichern. next: siehe GameSession.next.
func _leave(to_menu: bool, next: Dictionary = {}) -> void:
	if GameSession.slot > 0 and not await save_game("leave"):
		if _answer == "back":
			return
		if _answer == "overwrite" and not _leave_unsaved:
			_leave_unsaved = true
			if _player._window != null:
				_player._set_window(null)  # die Warnung läge sonst unsichtbar dahinter
			_player.show_message("Speichern fehlgeschlagen! Noch einmal wählen, um ohne Speichern zu gehen.", 10.0)
			return
	if to_menu:
		GameSession.next = next
		# Erst die Welt wegräumen. Beim bloßen Wechsel baut die Voxel-Engine noch Gelände ohne Welt und füllt den Bericht mit Fehlern.
		get_tree().unload_current_scene.call_deferred()
		get_tree().change_scene_to_file.call_deferred(MENU_SCENE)
	else:
		Program.quit(get_tree())


## Fenster schließen (X oder Alt+F4): wie „Speichern und beenden“. Hinter dem Ladebild ohne Speichern: Es ist noch nichts passiert, und
## ein versehentlich begonnenes Spiel soll auf dem Platz nichts verdrängen.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if LoadingScreen.is_open():
			Program.quit(get_tree())
		else:
			_leave(false)


## Der Gegner baut ein Portal. Wer gerade selbst baut oder eben besiegt wurde, erfährt es gleich danach.
func _warn_of(site: Building) -> void:
	while is_instance_valid(site) and not site.is_finished() \
			and not _tell(GameData.say("%s: Ein Großes Portal ist im Bau. Zerstöre es, ehe es läuft!") % site.village.name):
		await get_tree().create_timer(1.0, false).timeout


## Ein Portal ist eingeschaltet. Wie lange es noch stehen muss, steht oben auf dem Tuch (Hud).
func _on_portal_started(village: Village) -> void:
	Sounds.ui("portal_start")
	while Portal.running(village) != null and not _tell("Das Portal läuft. Halte es fünf Minuten!" if village == _village
			else GameData.say("%s: Das Große Portal läuft. Zerstöre es innerhalb von fünf Minuten!") % village.name):
		await get_tree().create_timer(1.0, false).timeout  # wie bei _warn_of


## Es stand lange genug: Sieg oder Niederlage. Wo das Spiel kein Ende hat, bleibt es beim erreichten Ziel, und es leuchtet weiter.
func _on_portal_held(village: Village) -> void:
	Sounds.ui("portal_start")
	village.count("portal")
	_check_end()
	while village != _village and _reported.is_empty() and not _tell(_portal_text(village)):
		await get_tree().create_timer(1.0, false).timeout  # wie bei _warn_of


## Gemeldet wird es auch, wenn es noch im Bau war.
func _on_portal_destroyed(building: Building) -> void:
	_tell_soon("Dein Portal ist zerstört. Du kannst ein neues bauen." if building.village == _village
		else GameData.say("%s: Das Große Portal ist zerstört!") % building.village.name)


## Wessen Portal das Spiel so ausgehen ließ; null = es lag nicht daran.
func _portal_of(result: String) -> Village:
	for village: Village in _villages:
		if village.counts.has("portal") and (village == _village) == (result == "won"):
			return village
	return null


## Das leuchtende Portal, das man hier summen hört; null = keins in der Nähe.
func _humming() -> Portal:
	var ears: Node3D = get_viewport().get_audio_listener_3d()
	for portal: Portal in get_tree().get_nodes_in_group(Portal.GROUP):
		if ears != null and portal.left != Portal.OFF and Combat.distance_to_box(ears.global_position, portal.building.get_aabb()) \
				< float(_ambience["portal"][int(_around == "portal_hum")]):
			return portal
	return null


## Der Name des Volkes steht vor einem Doppelpunkt: So passt er in der Einzahl wie in der Mehrzahl („Eberleute“).
func _portal_text(village: Village) -> String:
	return "Dein Großes Portal stand fünf Minuten." if village == _village else GameData.say("%s: Das Große Portal stand fünf Minuten.") % village.name
