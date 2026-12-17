extends Node3D
## Baut beim Start Block-Bibliothek und Gelände aus den Daten und wendet die Grafik-Einstellungen an.

@onready var _terrain: VoxelTerrain = $VoxelTerrain
@onready var _sun: DirectionalLight3D = $Sun
@onready var _environment: Environment = $WorldEnvironment.environment
@onready var _viewer: VoxelViewer = $Player/VoxelViewer
@onready var _player: Player = $Player

const VILLAGER_SCENE: PackedScene = preload("res://scenes/units/villager.tscn")

var _village: Village  ## das Dorf des Spielers
var _villages: Array[Village] = []  ## alle Völker
var _village_view_distance: int
var _world_access: WorldAccess
var _units_data: Dictionary
var _units_root: Node3D
var _ai: AiVillage  ## null im Modus ohne Gegner
var _had_storehouse: bool = false  ## der Spieler hatte schon ein fertiges Lager (vorher kann er nicht verlieren)
var _enemy_main_destroyed: bool = false
var _reported: String = ""
var _mode: Dictionary  ## gewählter Spielmodus (data/modes.json): Ziel und ob es einen Gegner gibt  ## zuletzt gemeldetes Spielende ("won"/"lost"); jedes wird nur einmal gemeldet


func _ready() -> void:
	_mode = GameData.mode()
	var blocks: Dictionary = GameData.load_game(GameData.BLOCKS_PATH)
	var library: VoxelBlockyLibrary = BlockLibrary.build(blocks)
	var mesher := VoxelMesherBlocky.new()
	mesher.library = library

	var generator := WorldGenerator.new()
	generator.grass_id = _block_id(library, "grass")
	generator.dirt_id = _block_id(library, "dirt")
	generator.stone_id = _block_id(library, "stone")
	generator.log_id = _block_id(library, "log")
	generator.leaves_id = _block_id(library, "leaves")
	generator.clay_id = _block_id(library, "clay")
	generator.flint_id = _block_id(library, "flint")
	generator.ores = WorldGenerator.ores_from_blocks(blocks, func(block_name: String) -> int: return _block_id(library, block_name))
	var trees: Dictionary = GameData.load_game(GameData.WORLD_PATH).get("trees", {})
	generator.tree_chance = float(trees.get("chance", generator.tree_chance))

	_terrain.stream = VoxelStreamMemory.new()  # merkt sich Gegrabenes und Gebautes, auch wenn die Gegend entladen wird
	_terrain.mesher = mesher
	_terrain.generator = generator

	var settings: Dictionary = GameData.load_game(GameData.SETTINGS_PATH)
	var view_distance: int = int(settings.get("view_distance", 128))
	_terrain.max_view_distance = view_distance
	_viewer.view_distance = view_distance
	var effects: Dictionary = settings.get("effects", {})
	_sun.shadow_enabled = bool(effects.get("shadows", true))
	_environment.ssao_enabled = bool(effects.get("ssao", false))
	_environment.glow_enabled = bool(effects.get("glow", false))
	_environment.fog_enabled = bool(effects.get("fog", true))
	var fog: Vector2 = fog_range(view_distance)
	_environment.fog_depth_begin = fog.x
	_environment.fog_depth_end = fog.y

	_village_view_distance = int(settings.get("village_view_distance", 96))
	var items: Dictionary = GameData.load_game(GameData.ITEMS_PATH)
	var ai_config: Dictionary = GameData.load_game(GameData.AI_PATH)
	_village = _new_village(settings, items)
	var enemy: Village = null
	if bool(_mode.get("enemy", true)):
		enemy = _new_village(settings, items)
		enemy.name = String(ai_config.get("name", "Gegner"))
		enemy.tint = Color.html(String(ai_config.get("color", "#ff7a6a")))
		enemy.unit_limit = mini(enemy.unit_limit, int(ai_config.get("unit_limit", enemy.unit_limit)))
		_village.enemies = [enemy]
		enemy.enemies = [_village]
	_village.leader = _player  # gegnerische Soldaten greifen auch die Figur an
	_world_access = WorldAccess.new(_terrain, library, blocks, generator)
	_units_data = GameData.load_game(GameData.UNITS_PATH)
	var buildings_root := Node3D.new()
	buildings_root.name = "Buildings"
	add_child(buildings_root)
	_units_root = Node3D.new()
	_units_root.name = "Units"
	add_child(_units_root)
	_player.setup(_terrain, library, blocks, items, GameData.load_game(GameData.PLAYER_PATH),
		_village, GameData.load_game(GameData.BUILDINGS_PATH), buildings_root,
		_world_access, settings.get("map_camera", {}), float(view_distance - 32),
		GameData.load_game(GameData.ENCHANTMENTS_PATH))
	_player.get_node("BuildMode").building_placed.connect(_on_building_placed)
	var forest := Forest.new()
	forest.name = "Forest"
	add_child(forest)
	forest.setup(_world_access, _village, trees)
	if enemy != null:
		_ai = AiVillage.new()
		_ai.name = "AiVillage"
		add_child(_ai)
		_ai.configure(enemy, ai_config, GameData.load_game(GameData.BUILDINGS_PATH), _units_data, items)
		_ai.setup(_world_access, buildings_root, _player.global_position)
		_ai.building_placed.connect(_on_building_placed)
		_add_anchor(_ai.center)
	for village: Village in _villages:
		village.changed.connect(_check_end)  # ein zerstörtes Gebäude meldet das Dorf als Änderung
		village.research.changed.connect(_check_end)  # Ziel "Zeitalter erreichen"
	_player.show_message(String(_mode.get("goal_text", "")), 8.0)


func _exit_tree() -> void:
	for village: Village in _villages:
		village.enemies.clear()  # sonst halten sich die Völker gegenseitig fest und werden nie freigegeben
		village.leader = null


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


## Hält das Gelände um diese Stelle geladen (nur Kollision, keine Darstellung), damit ein Dorf weiterarbeitet,
## auch wenn die Figur weit weg ist.
func _add_anchor(at: Vector3) -> void:
	var anchor := VoxelViewer.new()
	anchor.view_distance = _village_view_distance
	anchor.requires_visuals = false
	_terrain.add_child(anchor)
	anchor.global_position = at


func _process(delta: float) -> void:
	for village: Village in _villages:
		village.research.add_points(village.research_per_second() * delta)
		if village.main_building != null:  # die Gegend ums Hauptlager erkunden, ein paar Spalten pro Bild
			village.planner.scan(_world_access, Vector3i(village.main_building.get_aabb().get_center().floor()))
		for building: Node3D in village.buildings:
			(building as Building).tick_recipe(delta, village, _player.inventory if village == _village else null)
			var trained: String = (building as Building).tick_training(delta, _units_data)
			if not trained.is_empty():
				_spawn_unit(building as Building, trained, "")
				village.research.notice("unit", trained)


## Neues Gebäude: sobald es fertig gebaut ist, erscheinen daneben die Dorfbewohner aus "spawns".
func _on_building_placed(building: Building) -> void:
	if building.is_finished():
		_on_building_finished(building)
	else:
		building.finished.connect(_on_building_finished.bind(building), CONNECT_ONE_SHOT)


func _on_building_finished(building: Building) -> void:
	var village: Village = building.village
	village.research.notice("building", building.building_id)
	if village.main_building == null and building.is_dropoff():
		village.main_building = building
		if village == _village:
			_had_storehouse = true
			_add_anchor(building.get_aabb().get_center())  # das Gegner-Dorf hat seinen Anker schon seit dem Start
		else:  # Hauptlager des Gegners: fällt es, ist das Spiel gewonnen (auch wenn er noch andere Lager hat)
			building.destroyed.connect(func() -> void:
				_enemy_main_destroyed = true
				_check_end())
	_spawn_units(building)


## Sieg oder Niederlage nach dem Ziel des Spielmodus (GameMode.outcome) einmal melden.
## Danach kann man weiterspielen; das besiegte Volk plant nicht mehr.
func _check_end() -> void:
	var enemy: Village = null if _village.enemies.is_empty() else _village.enemies[0]
	var result: String = GameMode.outcome(_mode, _enemy_main_destroyed, 0 if enemy == null else enemy.buildings.size(),
		_had_storehouse, _village.main_building != null, _village.research.age, 1 if enemy == null else enemy.research.age)
	if result.is_empty() or result == _reported:
		return  # wer nach "Verloren" weiterspielt, kann noch gewinnen
	_reported = result
	if result == "won" and _ai != null:
		_ai.set_process(false)
	_player.show_end(result, _end_text(result))


## Ein Satz, warum das Spiel so ausging.
func _end_text(result: String) -> String:
	var age_name: String = _village.research.age_name(int(_mode.get("goal_age", 2)))
	if result == "won":
		if not _enemy_main_destroyed:
			return "Du hast die %s zuerst erreicht." % age_name
		return "Alle Gebäude des Gegners sind zerstört." if String(_mode.get("goal", "")) == "all_buildings" \
			else "Das Hauptlager des Gegners ist zerstört."
	return "Dein letztes Lager ist zerstört." if _had_storehouse and _village.main_building == null \
		else "Der Gegner hat die %s zuerst erreicht." % age_name


## Dorfbewohner aus "spawns" neben das Gebäude stellen (solange im Dorf Platz ist).
## shortcut: jedes Lager bringt Dorfbewohner mit; ersetzen, sobald die Hütte Einheiten ausbildet.
func _spawn_units(building: Building) -> void:
	for spawn: Dictionary in building.data.get("spawns", []):
		if not building.village.has_room_for_unit():
			return
		_spawn_unit(building, String(spawn.get("unit", "")), String(spawn.get("job", "")))


## Stellt eine Einheit (id aus units.json) neben das Gebäude; sie gehört dessen Dorf.
func _spawn_unit(building: Building, unit_id: String, job: String) -> void:
	var villager: Villager = VILLAGER_SCENE.instantiate()
	_units_root.add_child(villager)
	var free: Array[Vector3] = _spawn_positions(building)
	# kein freier Platz rundherum: aufs Dach, von dort läuft er herunter
	var roof := Vector3(building.get_aabb().get_center().x, building.origin.y + building.size.y, building.get_aabb().get_center().z)
	villager.global_position = roof if free.is_empty() else free[0]
	villager.unit_id = unit_id
	villager.setup(_units_data.get(unit_id, {}), job, _world_access, building.village)
	building.village.units.append(villager)


## Freie Stehplätze rund ums Gebäude: Boden darunter, 2 Blöcke Luft, in keinem anderen Gebäude, keine Einheit dort.
func _spawn_positions(building: Building) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for cell: Vector2i in Building.ring_cells(building.origin, building.size):
		var y: int = _world_access.ground_y(cell.x, cell.y, building.origin.y + 8, 24)
		if y < -999 or _world_access.is_solid(Vector3i(cell.x, y, cell.y)) or _world_access.is_solid(Vector3i(cell.x, y + 1, cell.y)):
			continue
		var space := AABB(Vector3(cell.x, y, cell.y), Vector3(1, 2, 1))
		if _village.all_buildings().any(func(other: Building) -> bool: return other.get_aabb().intersects(space)):
			continue
		if _village.all_units().any(func(unit: Villager) -> bool: return unit.get_body_aabb().intersects(space)):
			continue
		result.append(Vector3(cell.x + 0.5, y, cell.y + 0.5))
	return result


## ID eines Blocks aus blocks.json; meldet einen Fehler, wenn der Block dort fehlt.
func _block_id(library: VoxelBlockyLibrary, block_name: String) -> int:
	var id: int = library.get_model_index_from_resource_name(block_name)
	if id < 0:
		push_error("Block '%s' fehlt in data/blocks.json" % block_name)
		return BlockLibrary.AIR_ID
	return id
