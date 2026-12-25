class_name Forest
extends Node
## Gefällte Bäume wachsen nach (data/world.json): nach einer Pause der Stamm Block für Block, zuletzt die Krone.
## Nur Bäume der Welt (WorldGenerator.tree_in_cell), nicht nahe an Gebäuden, nicht in Einheiten hinein.

const RETRY_SECONDS: float = 10.0  ## neuer Versuch, wenn etwas im Weg steht oder das Gelände gerade nicht geladen ist

var _world: WorldAccess
var _village: Village  ## irgendein Dorf: es kennt über enemies auch alle anderen
var _regrow: float = 240.0
var _grow: float = 20.0
var _clearance: float = 6.0
var _left: Dictionary = {}  ## Fußpunkt (Vector3i) -> Sekunden bis zum nächsten Schritt


func setup(world: WorldAccess, village: Village, config: Dictionary) -> void:
	_world = world
	_village = village
	_regrow = float(config.get("regrow_seconds", _regrow))
	_grow = float(config.get("grow_seconds", _grow))
	_clearance = float(config.get("village_clearance", _clearance))
	world.removed.connect(_on_removed)
	world.placed.connect(_on_placed)


## Für den Spielstand: welche Bäume gerade nachwachsen und wie lange es bis zum nächsten Schritt dauert.
func save_state() -> Dictionary:
	return {"left": _left.duplicate(), "growing": _world.growing_trees.duplicate()}


## Fußpunkte, an denen die Welt (nach geänderten Daten) keinen Baum mehr vorsieht, bleiben weg.
func load_state(state: Dictionary) -> void:
	_left.clear()
	_world.growing_trees.clear()
	var left: Dictionary = state.get("left", {})
	for base: Vector3i in left:
		if tree_of(_world.generator, base).get("base") == base:
			_left[base] = float(left[base])
	for base: Vector3i in state.get("growing", {}):
		if _left.has(base):
			_world.growing_trees[base] = true


## Der Welt-Baum des 8×8-Feldes, in dem diese Zelle liegt ({} = keiner).
static func tree_of(generator: WorldGenerator, pos: Vector3i) -> Dictionary:
	return generator.tree_in_cell(floori(pos.x / float(WorldGenerator.TREE_CELL)), floori(pos.z / float(WorldGenerator.TREE_CELL)))


## Fußpunkt des Welt-Baums, zu dessen Stamm dieser Block gehört; null, wenn hier kein Stamm vorgesehen ist.
static func trunk_base(generator: WorldGenerator, pos: Vector3i) -> Variant:
	var tree: Dictionary = tree_of(generator, pos)
	if tree.is_empty():
		return null
	var base: Vector3i = tree["base"]
	return base if pos.x == base.x and pos.z == base.z and pos.y >= base.y and pos.y < base.y + int(tree["height"]) else null


## Was als Nächstes wächst: {"log": Zelle} = unterster fehlender Stammblock, {"crown": true} = Stamm steht,
## {} = aufgeben (kein Boden mehr darunter, oder an der Stelle wurde etwas anderes gebaut). block_at(pos) -> Name.
static func next_step(tree: Dictionary, block_at: Callable) -> Dictionary:
	var base: Vector3i = tree["base"]
	if String(block_at.call(base + Vector3i.DOWN)).is_empty():
		return {}
	for y: int in int(tree["height"]):
		var block: String = block_at.call(base + Vector3i(0, y, 0))
		if block.is_empty() or block == tree["leaves"]:
			return {"log": base + Vector3i(0, y, 0)}
		if block != "log":
			return {}
	return {"crown": true}


## Steht ein Gebäude näher als clearance am Stamm (waagrecht gemessen)? So bleibt das Dorf frei.
static func too_close(base: Vector3i, boxes: Array[AABB], clearance: float) -> bool:
	var trunk := Vector2(base.x + 0.5, base.z + 0.5)
	for box: AABB in boxes:
		var nearest := Vector2(clampf(trunk.x, box.position.x, box.end.x), clampf(trunk.y, box.position.z, box.end.z))
		if nearest.distance_to(trunk) < clearance:
			return true
	return false


func _on_removed(pos: Vector3i, block_name: String) -> void:
	if block_name != "log":
		return
	var base: Variant = trunk_base(_world.generator, pos)
	if base != null:
		_left[base] = _regrow  # jeder gefällte Block startet die Pause neu
		_world.growing_trees.erase(base)  # was noch steht, dürfen die Sammler holen


## Von Hand gesetzter Block im Platz eines Baums (Stamm und Krone): dort wird gebaut, der Baum wächst nicht nach.
## shortcut: gilt nur für schon gefällte Bäume; wer um einen stehenden Baum baut und ihn danach fällt, bekommt ihn
## wieder. Bei Bedarf gesperrte Fußpunkte merken.
func _on_placed(pos: Vector3i) -> void:
	var tree: Dictionary = tree_of(_world.generator, pos)
	if tree.is_empty() or _world.is_torch(pos):  # eine Fackel hindert keinen Baum
		return
	var base: Vector3i = tree["base"]
	var reach: int = tree["reach"]
	if absi(pos.x - base.x) <= reach and absi(pos.z - base.z) <= reach and pos.y >= base.y and pos.y <= base.y + int(tree["top"]):
		_done(base)


func _process(delta: float) -> void:
	for base: Vector3i in _left.keys():
		_left[base] -= delta
		if _left[base] <= 0.0:
			_step(base)


func _step(base: Vector3i) -> void:
	var tree: Dictionary = tree_of(_world.generator, base)
	var reach: int = tree["reach"]
	_left[base] = RETRY_SECONDS
	if not _world.is_area_loaded(AABB(Vector3(base) - Vector3(reach, 1, reach), Vector3(2 * reach + 1, int(tree["top"]) + 3, 2 * reach + 1))):
		return
	if range(tree["height"]).any(func(y: int) -> bool: return _world.is_torch(base + Vector3i(0, y, 0))):
		return  # auf seinem Platz hält sie ihn nur auf
	var block_at: Callable = func(pos: Vector3i) -> String: return "" if _world.is_flora(pos) else _world.block_at(pos)  # Gras hält keinen Baum auf
	var step: Dictionary = next_step(tree, block_at) if _world.is_ground(base + Vector3i.DOWN) else {}
	if step.is_empty():
		_done(base)
		return
	var boxes: Array[AABB] = []
	for building: Node3D in _village.all_buildings():
		boxes.append((building as Building).get_aabb())
	# Platz, der jetzt fest wird: ein Stammblock oder die ganze Krone.
	var crown: Array[Vector3i] = _world.generator.crown_of(tree)
	var lowest: int = crown.reduce(func(least: int, cell: Vector3i) -> int: return mini(least, cell.y), int(tree["top"]))
	var space: AABB = AABB(Vector3(step["log"]), Vector3.ONE) if step.has("log") \
		else AABB(Vector3(base) + Vector3(-reach, lowest, -reach), Vector3(2 * reach + 1, int(tree["top"]) + 1 - lowest, 2 * reach + 1))
	if too_close(base, boxes, _clearance):
		_world.growing_trees.erase(base)  # im Dorf wächst er nicht weiter: was schon steht, dürfen die Sammler holen
		return
	if _someone_in(space):
		return
	if step.has("log"):
		_world.set_block(step["log"], "log")
		_world.growing_trees[base] = true  # bis er fertig ist, lassen ihn die Sammler stehen
		_left[base] = _grow
		return
	for offset: Vector3i in crown:
		if _world.block_at(base + offset).is_empty():
			_world.set_block(base + offset, tree["leaves"])
	_done(base)


func _someone_in(space: AABB) -> bool:
	var villages: Array[Village] = [_village]
	villages.append_array(_village.enemies)
	for body: Node3D in Combat.targets_of(villages, false):
		if is_instance_valid(body) and space.intersects(Combat.box_of(body)):
			return true
	return false


func _done(base: Vector3i) -> void:
	_left.erase(base)
	_world.growing_trees.erase(base)
