class_name WorldAccess
extends RefCounted
## Gemeinsamer Zugriff auf die Blockwelt für Dorfbewohner: Block lesen, abbauen, prüfen ob geladen.

const SECTION: int = 16  ## Kantenlänge eines Gelände-Abschnitts (Vorgabe von VoxelTerrain)
const EYE_SECTIONS: int = 2  ## so viele Abschnitte über und unter sich (WorldGenerator.middle) lädt das Auge der Karte: alle Berge, Täler und Bäume liegen darin
const EYE_HEIGHT: int = EYE_SECTIONS * SECTION
const SIDES: Array[Vector3i] = [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]
const MOST_FLOODED: int = 64  ## so viele Zellen füllt ein See höchstens auf einmal, für mehr reicht sein Wasser nicht

signal removed(pos: Vector3i, block_name: String)  ## ein Block wurde abgebaut (für den Wald: Bäume wachsen nach)
signal placed(pos: Vector3i)  ## ein Block wurde von Hand gesetzt (für den Wald: dort wächst nichts nach)
signal changed(pos: Vector3i)  ## irgendein Block ist weg oder neu, egal durch wen (für SkyMap)

var generator: WorldGenerator
var blocks: Dictionary
var growing_trees: Dictionary = {}  ## Fußpunkte nachwachsender Bäume (pflegt Forest); Sammler lassen sie stehen
var by_hand: Dictionary = {}  ## Zellen, in denen ein Block steht, den die Figur gesetzt hat (Vector3i -> true), für den Spielstand

## Abschnitte des Geländes (16 Blöcke Kantenlänge), in denen etwas abgebaut oder gesetzt wurde, gepackt für den Spielstand
## (Abschnitt -> PackedByteArray, siehe terrain_state).
var saved_sections: Dictionary = {}
var _changed: Dictionary = {}  ## in diesem Bild geänderte Abschnitte, noch nicht gepackt

## true, solange das Auge der Karte (MapView) offen ist. Es lädt Gelände nur zum Ansehen. Dörfer und Kämpfe dürfen davon nichts
## merken, sonst liefe jemand los, nur weil der Spieler hinsieht: Für alle Fragen hier (außer is_visible_around) gibt es solches
## Gelände nicht.
var map_eye: bool = false

var _solid := PackedByteArray([0])  ## je Block-Nummer: 1 = fest. Eine Liste, weil jede Wegsuche tausendfach danach fragt
var _tool: VoxelTool
var _terrain: VoxelTerrain
var _library: VoxelBlockyLibrary


func _init(terrain: VoxelTerrain, library: VoxelBlockyLibrary, block_data: Dictionary, world_generator: WorldGenerator) -> void:
	_terrain = terrain
	_tool = terrain.get_voxel_tool()
	_tool.channel = VoxelBuffer.CHANNEL_TYPE
	_library = library
	blocks = block_data
	for block: Dictionary in block_data.values():
		_solid.append(int(block.get("solid", true)))
	generator = world_generator


## Name des Blocks an dieser Stelle ("" = Luft).
func block_at(pos: Vector3i) -> String:
	var id: int = _tool.get_voxel(pos)
	return _library.models[id].resource_name if id > 0 and id < _library.models.size() and (not map_eye or _is_held(pos)) else ""


## Steht hier ein fester Block? Eine Fackel ist keiner ("solid" in blocks.json): Man läuft hindurch.
func is_solid(pos: Vector3i) -> bool:
	return _solid[_tool.get_voxel(pos)] == 1 and (not map_eye or _is_held(pos))


## Strahl durch die Blockwelt (z. B. von der Kartenkamera durch den Mauszeiger); null ohne Treffer. Fackeln, Gras und Blumen halten ihn nie auf,
## Stamm und Laub mit through_trees auch nicht.
func raycast(from: Vector3, direction: Vector3, max_distance: float, through_trees: bool = false) -> VoxelRaycastResult:
	var hit: VoxelRaycastResult = _tool.raycast(from, direction, max_distance,
		~(BlockLibrary.THIN_LAYER | (BlockLibrary.PLANT_LAYER if through_trees else 0)))
	return hit if hit != null and (not map_eye or _is_held(hit.position)) else null


## Am See läuft das Wasser nach. Wo es keinen Halt fände, bleibt es stehen: Danach fragt vorher, wer dort nicht graben soll (flood_of).
func remove(pos: Vector3i) -> void:
	var block_name: String = block_at(pos)
	var flooded: Variant = flood_of(pos)
	_tool.set_voxel(pos, BlockLibrary.AIR_ID)
	_note_change(pos)
	removed.emit(pos, block_name)
	if is_flora(pos + Vector3i.UP):  # ohne Boden steht keine Pflanze
		remove(pos + Vector3i.UP)
	if flooded:
		for cell: Vector3i in flooded:
			set_block(cell, "water")
		Sounds.at("splash", Vector3(pos) + Vector3.ONE * 0.5)


## Setzt einen Block aus blocks.json; unbekannter Name = nichts.
func set_block(pos: Vector3i, block_name: String) -> void:
	var id: int = _library.get_model_index_from_resource_name(block_name)
	if id > 0:
		_tool.set_voxel(pos, id)
		_note_change(pos)


## Schüttet diese Zelle wieder zu, wie der Boden hier gewachsen ist: ganz oben Gras, Sand oder Schnee, darunter Erde. Erz wächst nicht nach.
func fill_in(pos: Vector3i) -> void:
	_tool.set_voxel(pos, generator.cover(pos.x, pos.z, pos.y == generator.get_height(pos.x, pos.z)))
	_note_change(pos)


## Von Hand gesetzter Block (Figur): wie set_block, und der Wald erfährt davon.
func place(pos: Vector3i, block_name: String) -> void:
	set_block(pos, block_name)
	by_hand[pos] = true
	placed.emit(pos)


## Namen der Blöcke in der Reihenfolge ihrer Nummern im Gelände (ohne Luft), für SaveGame.problem.
static func block_names(block_data: Dictionary) -> Array:
	return block_data.keys()


## Für den Spielstand: jeder geänderte Abschnitt, so wie er jetzt ist. Bewusst nicht aus dem Zwischenspeicher des Geländes: Der
## bekommt Änderungen erst, wenn alles andere geladen ist (gemessen bis zu 84 Sekunden).
func terrain_state() -> Dictionary:
	_pack_changed()
	return saved_sections.duplicate()


## Gepackt wird am Ende des Bildes, dann ist der Abschnitt sicher noch geladen, und eine Explosion zählt nur einmal.
func _note_change(pos: Vector3i) -> void:
	if _changed.is_empty():
		_pack_changed.call_deferred()
	_changed[_terrain.voxel_to_data_block(Vector3(pos))] = true
	by_hand.erase(pos)
	changed.emit(pos)


func _pack_changed() -> void:
	for section: Vector3i in _changed:
		if is_instance_valid(_terrain) and _terrain.has_data_block(section):  # sonst kam die Änderung im Gelände gar nicht an
			var buffer := VoxelBuffer.new()
			buffer.create(SECTION, SECTION, SECTION)
			_tool.copy(section * SECTION, buffer)
			saved_sections[section] = VoxelBlockSerializer.serialize_to_byte_array(buffer, VoxelBlockSerializer.COMPRESSION_LZ4)
	_changed.clear()


## Zwischenspeicher fürs Gelände, in dem die Abschnitte aus dem Spielstand schon liegen.
## Muss dem Gelände zugewiesen werden, bevor es etwas lädt (ein späterer Wechsel verwirft alles Geladene).
static func stream_with(sections: Dictionary) -> VoxelStreamMemory:
	var stream := VoxelStreamMemory.new()
	for section: Vector3i in sections:
		var buffer := VoxelBuffer.new()
		VoxelBlockSerializer.deserialize_from_byte_array(sections[section], buffer, true)
		stream.save_voxel_block(buffer, section, 0)
	return stream


func is_area_loaded(area: AABB) -> bool:
	return _tool.is_area_editable(_beyond_eye(area, EYE_HEIGHT + SECTION) if map_eye else area)  # Daten reichen einen Abschnitt weiter als Bilder


## Das Auge lädt nur bis height über und unter sich, Figur und Dörfer weiter. Nach oben und unten darüber hinaus verlängert,
## ist area also nur dort ganz geladen, wo Figur oder Dorf das Gelände halten.
# shortcut: Steckt die Figur über 50 Blöcke tief (oder hoch), warten Einheiten bei ihr außerhalb der Dörfer, solange das Auge offen ist;
# genauer rechnen, wenn es dort unten etwas zu holen gibt (Erz liegt höchstens 16 Blöcke tief)
func _beyond_eye(area: AABB, height: int) -> AABB:
	return area.merge(AABB(Vector3(area.position.x, generator.middle - height - 1, area.position.z), Vector3(area.size.x, 2 * height + 2, area.size.z)))


## Dasselbe für einen einzelnen Block, den es gibt: Halten ihn Figur oder Dorf? Je Wegsuche tausendfach gefragt, darum kürzer
## (gemessen 0,4 statt 1,5 µs): Nur die Abschnitte gleich über und unter dem Auge nachschlagen.
func _is_held(pos: Vector3i) -> bool:
	var eye: int = generator.middle >> 4
	return _terrain.has_data_block(Vector3i(pos.x >> 4, eye - EYE_SECTIONS - 2, pos.z >> 4)) \
		and _terrain.has_data_block(Vector3i(pos.x >> 4, eye + EYE_SECTIONS + 1, pos.z >> 4))


## true, wenn das Gelände rund um diese Stelle geladen ist (sonst nicht bewegen, nicht abbauen).
func is_loaded(pos: Vector3i, radius: int = 2) -> bool:
	return is_area_loaded(AABB(Vector3(pos - Vector3i.ONE * radius), Vector3.ONE * (radius * 2 + 1)))


## Trägt der Boden hier schon? Geladene Daten allein reichen nicht: die Kollision entsteht erst etwas später
## und reicht einen Block-Abschnitt weniger weit. Ohne diese Prüfung fallen Einheiten dort durch den Boden.
func has_collision(pos: Vector3i) -> bool:
	var area := AABB(Vector3(pos) - Vector3(1, 2, 1), Vector3(3, 4, 3))
	return _terrain.is_area_meshed(_beyond_eye(area, EYE_HEIGHT) if map_eye else area)


## Trägt er auf dem ganzen Weg? Wer ihn verlässt, bleibt dort stehen, bis die Figur in die Nähe kommt.
func has_collision_between(from: Vector3, to: Vector3) -> bool:
	var parts: int = maxi(1, ceili(from.distance_to(to) / SECTION))
	return range(parts + 1).all(func(i: int) -> bool: return has_collision(Vector3i(from.lerp(to, float(i) / parts).floor())))


## Ist rund um diese Stelle in jede Richtung radius weit Gelände zu sehen? Auch solches, das nur das Auge der Karte lädt.
func is_visible_around(pos: Vector3, radius: float) -> bool:
	return _terrain.is_area_meshed(AABB(Vector3(pos.x - radius, generator.middle - EYE_HEIGHT, pos.z - radius), Vector3(radius, EYE_HEIGHT, radius) * 2.0))


## Boden = fester Block, der keine Pflanze ist ("plant" in blocks.json, z. B. Stamm und Laub).
func is_ground(pos: Vector3i) -> bool:
	var block_name: String = block_at(pos)
	var block: Dictionary = blocks.get(block_name, {})
	return not block_name.is_empty() and not bool(block.get("plant", false)) and bool(block.get("solid", true))


## Hat das jemand gebaut? Baublöcke ("made" in blocks.json) wachsen nirgends, und was die Figur gesetzt hat, weiß die Welt. In Ständen von vor
## Dezember 2026 fehlt das. Dort zählt jeder feste Block über dem gewachsenen Boden, der zu keinem Baum der Welt gehört.
func is_built(pos: Vector3i) -> bool:
	var block_name: String = block_at(pos)
	if bool(blocks.get(block_name, {}).get("made", false)) or (by_hand.has(pos) and is_solid(pos)):
		return true
	if not is_solid(pos) or pos.y <= generator.get_height(pos.x, pos.z):
		return false
	return is_ground(pos) or (block_name == "log" and Forest.trunk_base(generator, pos) == null)


## Wächst oder liegt hier etwas Kleines: Gras, eine Blume, Farn, Steinchen ("mesh" in blocks.json)? Man läuft hindurch, und wer hier etwas hinsetzt,
## ersetzt es.
func is_flora(pos: Vector3i) -> bool:
	return blocks.get(block_at(pos), {}).has("mesh")


## Steht hier eine Fackel oder Laterne? Nur sie zeichnet ein eigenes Modell ("model" in blocks.json).
func is_torch(pos: Vector3i) -> bool:
	return blocks.get(block_at(pos), {}).has("model")


## Steht hier Wasser? Das gibt es nur auf einer Höhe, darum kostet die Frage fast nie etwas.
func is_water(pos: Vector3i) -> bool:
	return pos.y == generator.water and block_at(pos) == "water"


## Nach so vielen Blöcken taucht, wer von hier in diese Richtung geht, in einen See ein; INF = nie.
func way_to_water(from: Vector3, direction: Vector3) -> float:
	var top: float = generator.water + 1.0  # knapp über der Oberfläche
	if direction.y >= 0.0 or from.y <= top:
		return INF
	var way: float = (top - from.y) / direction.y
	var at: Vector3 = from + direction * way
	return way if is_water(Vector3i(floori(at.x), generator.water, floori(at.z))) else INF


## So viel vom Tempo bleibt jemandem, dessen Füße hier sind ("speed" in blocks.json): Im Wasser watet er, auch wenn er gerade hochspringt.
func wading(feet: Vector3) -> float:
	var cell := Vector3i((feet + Vector3.UP * 0.1).floor())
	return float(blocks["water"]["speed"]) if is_water(cell) or is_water(cell + Vector3i.DOWN) else 1.0


## Welche Zellen laufen voll, wenn dieser Block verschwindet? [] = keine, null = das Wasser fände keinen Halt.
func flood_of(pos: Vector3i) -> Variant:
	if pos.y == generator.water - 1 and is_water(pos + Vector3i.UP):
		return null
	if pos.y != generator.water or not SIDES.any(func(side: Vector3i) -> bool: return is_water(pos + side)):
		return []
	var cells: Array[Vector3i] = [pos]
	var i: int = 0
	while i < cells.size():
		if cells.size() > MOST_FLOODED or not is_solid(cells[i] + Vector3i.DOWN):
			return null
		for side: Vector3i in SIDES:
			var next: Vector3i = cells[i] + side
			if not is_solid(next) and not is_water(next) and not cells.has(next):  # eine Fackel oder Pflanze geht dabei unter
				cells.append(next)
		i += 1
	return cells


## Käme Wasser, wenn dieser Block verschwindet? Sammler lassen ihn dann stehen.
func holds_water(pos: Vector3i) -> bool:
	return flood_of(pos) != []


## Höhe (y) des ersten Blocks über dem Boden, von oben gesucht; Bäume zählen nicht als Boden.
## -1000, wenn nichts gefunden oder schon from_y im Boden liegt (dann wäre die Stelle in einem Hügel).
func ground_y(x: int, z: int, from_y: int, depth: int = 64) -> int:
	if is_ground(Vector3i(x, from_y, z)):
		return -1000
	for y: int in range(from_y - 1, from_y - depth, -1):
		if is_ground(Vector3i(x, y, z)):
			return y + 1
	return -1000
