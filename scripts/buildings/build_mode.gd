class_name BuildMode
extends Node
## Bau-Modus (Taste B für das Lager, oder eine Kachel des Bau-Bretts in der Kartenansicht):
## ein halb durchsichtiger Kasten mit dem Haus darin zeigt den Bauplatz, grün = geht, rot = geht nicht.
## Linksklick setzt die Baustelle; Y dreht das Haus um 90 Grad; B, Esc oder (in der Karte) Rechtsklick bricht ab.
## Der Boden unter dem Gebäude wird aufgefüllt, darüber freigeräumt.

signal building_placed(building: Building)
signal hint(text: String, seconds: float)

const DEFAULT_ID: String = "storehouse"  ## Taste B baut das Lager
const BUILDING_SCENE: PackedScene = preload("res://scenes/buildings/building.tscn")
const FILL_DEPTH: int = 3  ## so tief wird unter dem Gebäude aufgefüllt
const BUILD_REACH: float = 20.0
const WALL_HEIGHT: int = 8  ## höhere Mauern lohnen sich nicht, dort bliebe ein Tor obenauf
const DOUBLE_CLICK: int = 500  ## Millisekunden
const POINTS: Dictionary = {"counted": ["Forschungspunkt", "Forschungspunkte"]}  ## so heißt CostRow.POINTS in einem Preis
const COLOR_OK: Color = Color(0.2, 0.9, 0.3, 0.35)
const COLOR_BAD: Color = Color(0.9, 0.2, 0.2, 0.35)

var active: bool = false
var building_id: String = DEFAULT_ID

var _world: WorldAccess
var _village: Village
var _buildings: Dictionary
var _items: Dictionary
var _inventory: Inventory
var _root: Node3D
var _ghost: MeshInstance3D
var _house: Node3D  ## das Haus im Kasten; null = es hat kein Modell
var _turn: int = 0  ## Vierteldrehungen; die Richtung bleibt für das nächste Haus
var _material: StandardMaterial3D
var _origin: Vector3i
var _problem: String = ""  ## warum hier nicht gebaut werden kann; leer = es geht
var _shown_hint: String = ""
var _placed_at: int = -DOUBLE_CLICK  ## Uhrzeit des letzten Setzens in Millisekunden

@onready var _player: Player = get_parent()
@onready var _interaction: BlockInteraction = get_parent().get_node("BlockInteraction")
@onready var _map_view: MapView = get_parent().get_node("MapView")


func setup(village: Village, buildings: Dictionary, items: Dictionary, inventory: Inventory, root: Node3D, world: WorldAccess) -> void:
	_world = world
	_village = village
	_buildings = buildings
	_items = items
	_inventory = inventory
	_root = root
	_material = StandardMaterial3D.new()
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.render_priority = 1  # immer über dem Haus: Lägen beide gleich weit weg, wäre grün oder rot mal vorn, mal dahinter
	var box := BoxMesh.new()
	box.size = Vector3(Building.size_of(_buildings.get(building_id, {})))
	box.material = _material
	_ghost = MeshInstance3D.new()
	_ghost.mesh = box
	_ghost.visible = false
	root.add_child(_ghost)


func set_active(enabled: bool, id: String = DEFAULT_ID) -> void:
	if _world == null:
		return
	if enabled and _buildings.has(id):  # vor der Prüfung unten, damit ein anderer Knopf das Gebäude wechselt
		building_id = id
		_show_house()
		_shown_hint = ""
	if enabled == active:
		return
	active = enabled
	_ghost.visible = enabled
	if not enabled and _village.planner != null:
		_village.planner.needs = {}
	_problem = "Zeig auf den Boden"  # erst nach der ersten Prüfung in _process darf gebaut werden
	_shown_hint = ""
	if not enabled:
		hint.emit("", 0.0)


## Stellt das Haus halb durchsichtig in den Kasten: Bei quadratischen sähe man sonst nicht, wohin es schaut.
func _show_house() -> void:
	var data: Dictionary = _buildings[building_id]
	var size := Vector3(Building.size_of(data))
	(_ghost.mesh as BoxMesh).size = size + Vector3.ONE * 0.04  # sonst verschwände der Kasten eines Tors in der Mauer, in die es kommt
	if _house != null:
		_house.queue_free()
	_house = Building.build_model(data.get("model", []))
	if _house == null:
		return
	Models.dye(_house, _village.cloth)
	Models.show_site(_house, size, true)
	for mesh: MeshInstance3D in _house.find_children("*", "MeshInstance3D", true, false):
		mesh.transparency = 0.5
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_house.position.y = -size.y / 2.0
	_ghost.add_child(_house)


## Grundfläche: Gebäude steht mittig auf dem anvisierten Block (untere Ecke, kleinstes x/z).
static func footprint_origin(ground: Vector3i, size: Vector3i) -> Vector3i:
	return Vector3i(ground.x - floori(size.x / 2.0), ground.y + 1, ground.z - floori(size.z / 2.0))


## Ein Tor kommt in die Mauer, auf die man zeigt, nicht obenauf: Es steht so tief wie der Boden davor oder dahinter (der höhere von beiden).
static func wall_foot(pointed: Vector3i, turn: int, world: WorldAccess) -> Vector3i:
	var across: Vector3i = Vector3i.BACK if turn % 2 == 0 else Vector3i.RIGHT
	for depth: int in WALL_HEIGHT:
		var cell: Vector3i = pointed + Vector3i.DOWN * depth
		if world.is_ground(cell + across) or world.is_ground(cell - across):
			return cell
	return pointed


## So herum gehört das Tor in die Mauer, auf die man zeigt: Quer zu ihr stünde es obenauf.
static func turn_into_wall(pointed: Vector3i, turn: int, world: WorldAccess) -> int:
	return (turn + 1) % 4 if wall_foot(pointed, turn + 1, world).y < wall_foot(pointed, turn, world).y else turn


## Kann man vor und hinter jeder Spalte des Durchgangs stehen, höchstens eine Stufe höher oder tiefer? Sonst wäre es ein Tor, durch das niemand kommt:
## obenauf, in einer Ecke, in einer dicken Mauer, vor einer Hauswand. houses: Spalten mit Gebäuden (Building.blocked_columns).
static func leads_through(origin: Vector3i, size: Vector3i, passage: Array, world: WorldAccess, houses: Dictionary) -> bool:
	var along: Vector3i = Vector3i.RIGHT if size.x > size.z else Vector3i.BACK
	var across: Vector3i = Vector3i.BACK if size.x > size.z else Vector3i.RIGHT
	for i: int in range(int(passage[0]), int(passage[-1]) + 1):
		for side: Vector3i in [across, -across]:
			var cell: Vector3i = origin + along * i + side
			if houses.has(Vector2i(cell.x, cell.z)) or not [0, 1, -1].any(func(step: int) -> bool:
					var feet: Vector3i = cell + Vector3i.UP * step
					return world.is_solid(feet + Vector3i.DOWN) and not world.is_solid(feet) and not world.is_solid(feet + Vector3i.UP)):
				return false
	return true


## Blöcke, die frei werden: das Gebäude selbst und eine Lage Luft darüber.
static func cells_to_clear(origin: Vector3i, size: Vector3i) -> Array[Vector3i]:
	return _cells(origin, Vector3i(size.x, size.y + 1, size.z))


## Blöcke unter dem Gebäude, die aufgefüllt werden, falls dort Luft ist.
static func cells_to_fill(origin: Vector3i, size: Vector3i, depth: int) -> Array[Vector3i]:
	return _cells(origin - Vector3i(0, depth, 0), Vector3i(size.x, depth, size.z))


## Alles, was beim Bauen verändert wird: aufgefüllter Boden darunter, Gebäude, Luftlage darüber.
static func edit_area(origin: Vector3i, size: Vector3i) -> AABB:
	return AABB(Vector3(origin - Vector3i(0, FILL_DEPTH, 0)), Vector3(size + Vector3i(0, FILL_DEPTH + 1, 0)))


## Wilde Pflanze (z. B. Laub): als Pflanze markiert und von keinem Gegenstand setzbar.
## Selbst gesetztes Holz ist derselbe Block wie ein Stamm, darauf darf aber gebaut werden.
static func is_wild_plant(block_name: String, blocks: Dictionary, items: Dictionary) -> bool:
	if not bool(blocks.get(block_name, {}).get("plant", false)):
		return false
	for item: Dictionary in items.values():
		if item.get("places_block", "") == block_name:
			return false
	return true


## Kosten als Text, z. B. „20 Holz, 2 Stöcke“. Zählbares nennt in items.json beide Formen: "counted": ["Stock", "Stöcke"].
static func cost_text(cost: Dictionary, items: Dictionary) -> String:
	var parts: PackedStringArray = []
	for item_id: String in cost:
		var amount: int = int(cost[item_id])
		var item: Dictionary = POINTS if item_id == CostRow.POINTS else items.get(item_id, {})
		var item_name: String = String(item["counted"][0 if amount == 1 else 1] if item.has("counted") else item.get("name", item_id))
		parts.append("%d %s" % [amount, GameData.say(item_name)])
	return ", ".join(parts)


## „Es fehlen: 20 Holz, 2 Stöcke“, bei genau einem Stück „Es fehlt: 1 Eisen“; "" = es fehlt nichts.
static func missing_text(lacking: Dictionary, items: Dictionary) -> String:
	if lacking.is_empty():
		return ""
	return GameData.say("Es fehlt: %s" if lacking.size() == 1 and int(lacking.values()[0]) == 1 else "Es fehlen: %s") % cost_text(lacking, items)


func _process(_delta: float) -> void:
	if not active:
		return
	var data: Dictionary = _buildings.get(building_id, {})
	var size: Vector3i = Building.size_of(data, _turn)
	var hit: VoxelRaycastResult = _map_view.pointed_voxel() if _map_view.active else _interaction.pointed_voxel(BUILD_REACH)
	_ghost.visible = hit != null
	if hit == null:
		_problem = MapView.TOO_FAR if _map_view.active else "Zeig auf den Boden"
	else:
		if data.has("passage"):
			_turn = turn_into_wall(hit.position, _turn, _world)
			size = Building.size_of(data, _turn)
		_origin = footprint_origin(wall_foot(hit.position, _turn, _world) if data.has("passage") else hit.position, size)
		_ghost.position = Vector3(_origin) + Vector3(size) / 2.0
		_ghost.rotation_degrees.y = 90.0 * _turn
		var wild: bool = is_wild_plant(_world.block_at(hit.position), _world.blocks, _items)
		_problem = "Nicht auf Bäumen bauen" if wild else _find_problem(data, size)
	_material.albedo_color = COLOR_OK if _problem.is_empty() else COLOR_BAD
	var text: String = GameData.say("%s bauen (%s) – %s: abbrechen") % [String(data.get("name", building_id)), cost_text(data.get("cost", {}), _items),
		GameData.say("{map_select}: bauen, {rotate_building}: drehen, {map_command}/{release_mouse}" if _map_view.active
		else "{mine}: bauen, {rotate_building}: drehen, {build}/{release_mouse}")]
	if not _problem.is_empty():
		text += "\n" + GameData.say(_problem)
	if text != _shown_hint:
		_shown_hint = text
		hint.emit(text, INF)


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	var place: bool = event.is_action_pressed("map_select") if _map_view.active \
		else Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and event.is_action_pressed("mine")
	if place:
		get_viewport().set_input_as_handled()
		if _problem.is_empty() and _ghost.visible:
			_place()
		else:
			Sounds.ui("denied")
	elif event.is_action_pressed("rotate_building"):
		get_viewport().set_input_as_handled()
		_turn = (_turn + 1) % 4
		Sounds.ui("click")
	elif _map_view.active and event.is_action_pressed("map_command"):
		get_viewport().set_input_as_handled()
		set_active(false)
		Sounds.ui("book_close")


## Hat das Dorf davon schon genug ("limit" in buildings.json: so viele je Dorf, Baustellen zählen mit), oder fehlt der Platz für den Wächter
## ("population" unter 0)? Leer = es geht noch eins. Gilt für die Figur genauso wie für das Gegner-Volk.
static func limit_problem(id: String, data: Dictionary, village: Village) -> String:
	var same: Array = village.buildings.filter(func(building: Building) -> bool: return building.building_id == id)
	if data.has("limit") and same.size() >= int(data["limit"]):
		return "Steht schon" if same.all(func(building: Building) -> bool: return building.is_finished()) else "Im Bau"
	var places: int = -int(data.get("population", 0))
	return "" if places <= 0 or village.has_room_for_unit(places) else village.room_problem()


func _find_problem(data: Dictionary, size: Vector3i) -> String:
	var full: String = limit_problem(building_id, data, _village)
	if not full.is_empty():
		return full
	var reach: float = float(data.get("near_camp", INF))  # so nah am Hauptlager: Weiter draußen käme der Sturm auf ein Portal zu spät
	if reach < INF and _village.main_building == null:
		return "Bau zuerst ein Lager"
	if reach < INF and _village.main_building.global_position.distance_to(Vector3(_origin) + Vector3(size) / 2.0) > reach:
		return GameData.say("Zu weit weg: höchstens %d Blöcke von deinem ersten Lager") % int(reach)
	var lacking: Dictionary = _village.missing(data.get("cost", {}), _inventory)
	if _village.planner != null:
		_village.planner.needs = lacking  # was fehlt, holen die freien Dorfbewohner zuerst
	if not lacking.is_empty():
		return missing_text(lacking, _items)
	if edit_area(_origin, size).intersects(_player.get_body_aabb()):
		return "Du stehst im Weg"
	var problem: String = site_problem(_origin, size, _village, _world)
	if problem.is_empty() and data.has("passage") \
			and not leads_through(_origin, size, data["passage"], _world, Building.blocked_columns(_village.all_buildings(), _village)):
		return "Hier kommt niemand durch: Davor und dahinter muss freier Boden sein"
	return problem


## Was dem Bauplatz im Weg ist (Einheiten und Gebäude aller Völker, ungeladenes Gelände, ein See); leer = frei.
## Gilt für die Figur genauso wie für das Gegner-Volk.
static func site_problem(origin: Vector3i, size: Vector3i, village: Village, world: WorldAccess) -> String:
	var area: AABB = edit_area(origin, size)
	for other: Village in village.enemies:  # Figur oder Anführer eines anderen Volkes (die eigene Figur prüft _find_problem)
		if is_instance_valid(other.leader) and area.intersects(Combat.box_of(other.leader)):
			return "Jemand steht im Weg"
	for unit: Node3D in village.all_units():
		if is_instance_valid(unit) and area.intersects((unit as Villager).get_body_aabb()):
			return "Jemand steht im Weg"
	for building: Node3D in village.all_buildings():
		var other := building as Building
		if area.intersects(edit_area(other.origin, other.size)):
			return "Hier steht schon etwas"
	if world == null:
		return ""
	if not world.is_area_loaded(area):
		return "Gelände lädt noch"
	var level: int = world.generator.water
	if level >= area.position.y and level < area.end.y and _cells(Vector3i(origin.x - 1, level, origin.z - 1), Vector3i(size.x + 2, 1, size.z + 2)).any(world.is_water):
		return "Im Wasser kann man nicht bauen"  # auch nicht gleich daneben: Beim Freiräumen liefe es ins Haus
	return ""


## Setzt ein Gebäude für dieses Dorf: bezahlen, Boden darunter auffüllen, Platz freiräumen.
## null (und nichts bezahlt), wenn es nicht reicht. inventory = null: nur aus dem Dorf-Vorrat.
static func place(id: String, data: Dictionary, origin: Vector3i, village: Village, inventory: Inventory,
		world: WorldAccess, root: Node3D, as_site: bool = true, turn: int = 0) -> Building:
	if not village.pay(data.get("cost", {}), inventory):
		return null
	var size: Vector3i = Building.size_of(data, turn)
	if world != null:
		for cell: Vector3i in cells_to_fill(origin, size, FILL_DEPTH):
			if not world.is_solid(cell):
				world.set_block(cell, String(data.get("foundation", "")))
		var kept: Dictionary = {}  # was die Figur hier gesetzt hat, kommt in den Vorrat
		for cell: Vector3i in _cells(origin, size) if data.has("passage") else cells_to_clear(origin, size):  # über einem Tor geht die Mauer weiter
			var drop: Dictionary = BlockInteraction.get_drop(world.blocks.get(world.block_at(cell), {})) if world.by_hand.has(cell) else {}
			if not drop.is_empty():
				kept[drop["item"]] = int(kept.get(drop["item"], 0)) + int(drop["amount"])
			world.remove(cell)
		village.give_back(kept)
	var building: Building = BUILDING_SCENE.instantiate()
	root.add_child(building)
	building.setup(id, data, origin, as_site, village, turn)
	village.buildings.append(building)
	village.changed.emit()  # „Steht schon“ gilt ab der Baustelle; pay hat sich schon davor gemeldet
	return building


func _place() -> void:
	var building: Building = place(building_id, _buildings[building_id], _origin, _village, _inventory, _world, _root, true, _turn)
	if building == null:
		Sounds.ui("denied")
		return
	set_active(false)
	_placed_at = Time.get_ticks_msec()
	Sounds.ui("build")
	building_placed.emit(building)
	if not building.is_finished():
		var text: String = "Baustelle gesetzt – zum Bauen darauf halten: {mine}"
		if _map_view.active:
			text = "Baustelle gesetzt – zum Bauen {map_view} drücken, dann darauf halten: {mine}" if _village.units.is_empty() \
				else "Baustelle gesetzt. Freie Dorfbewohner bauen sie. Anklicken: abbrechen."
		hint.emit(text, 4.0)


## Gerade erst gesetzt? Der zweite Klick eines Doppelklicks öffnete sonst das Fenster der neuen Baustelle.
func just_placed() -> bool:
	return Time.get_ticks_msec() - _placed_at < DOUBLE_CLICK


static func _cells(origin: Vector3i, size: Vector3i) -> Array[Vector3i]:
	var cells: Array[Vector3i] = []
	for x: int in size.x:
		for y: int in size.y:
			for z: int in size.z:
				cells.append(origin + Vector3i(x, y, z))
	return cells
